// Refait toutes les icônes (web, Android, iOS) à partir de assets/images/logo.png.
// À lancer après avoir changé le logo, depuis la racine du dépôt : node tool/icones.mjs
// Sans aucun paquet : Node suffit.
//
// Le logo est petit (181 × 194) et fait d'aplats. L'agrandir tel quel le rendrait flou : on agrandit la part de chaque
// couleur séparément, puis on resserre les bords, qui restent nets jusqu'à 1024 px.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { crc32, deflateSync, inflateSync } from 'node:zlib';

const LOGO = 'assets/images/logo.png';
/** Les couleurs du logo : orange, bleu marine, gris. */
const INKS = [
  [248, 171, 75],
  [43, 55, 90],
  [190, 190, 190],
];
/** Fond des icônes : la forme bleu marine disparaîtrait sur le bleu de l'appli. */
const BACKGROUND = [255, 255, 255];

// --- PNG ---

const SIGNATURE = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);

/** Lit un PNG RGBA 8 bits non entrelacé, le format du logo. */
function decode(file) {
  const png = readFileSync(file);
  const width = png.readUInt32BE(16);
  const height = png.readUInt32BE(20);
  if (png[24] !== 8 || png[25] !== 6 || png[28] !== 0) throw new Error(`${file} : RGBA 8 bits attendu`);
  const data = [];
  for (let at = 8; at < png.length; at += 12 + png.readUInt32BE(at)) {
    if (png.toString('ascii', at + 4, at + 8) === 'IDAT') data.push(png.subarray(at + 8, at + 8 + png.readUInt32BE(at)));
  }
  const raw = inflateSync(Buffer.concat(data));
  const stride = width * 4;
  const pixels = Buffer.alloc(stride * height);
  for (let y = 0; y < height; y++) {
    const filter = raw[y * (stride + 1)];
    for (let x = 0; x < stride; x++) {
      const at = y * stride + x;
      const left = x >= 4 ? pixels[at - 4] : 0;
      const up = y > 0 ? pixels[at - stride] : 0;
      const corner = x >= 4 && y > 0 ? pixels[at - stride - 4] : 0;
      let predicted = 0;
      if (filter === 1) predicted = left;
      else if (filter === 2) predicted = up;
      else if (filter === 3) predicted = (left + up) >> 1;
      else if (filter === 4) {
        const p = left + up - corner;
        const [a, b, c] = [Math.abs(p - left), Math.abs(p - up), Math.abs(p - corner)];
        predicted = a <= b && a <= c ? left : b <= c ? up : corner;
      }
      pixels[at] = (raw[y * (stride + 1) + 1 + x] + predicted) & 255;
    }
  }
  return { width, height, pixels };
}

function chunk(type, data) {
  const body = Buffer.concat([Buffer.from(type, 'ascii'), data]);
  const length = Buffer.alloc(4);
  length.writeUInt32BE(data.length);
  const check = Buffer.alloc(4);
  check.writeUInt32BE(crc32(body));
  return Buffer.concat([length, body, check]);
}

/** Écrit une image carrée. Sans transparence, le canal alpha est retiré : l'App Store le refuse. */
function write(file, size, rgba, { alpha }) {
  const channels = alpha ? 4 : 3;
  const stride = size * channels;
  const raw = Buffer.alloc((stride + 1) * size);
  for (let y = 0; y < size; y++) {
    raw[y * (stride + 1)] = 2; // filtre « up » : les aplats se compressent bien
    for (let x = 0; x < stride; x++) {
      const value = (row) => rgba[(row * size + Math.floor(x / channels)) * 4 + (x % channels)];
      raw[y * (stride + 1) + 1 + x] = (value(y) - (y > 0 ? value(y - 1) : 0)) & 255;
    }
  }
  const header = Buffer.alloc(13);
  header.writeUInt32BE(size, 0);
  header.writeUInt32BE(size, 4);
  header.set([8, alpha ? 6 : 2, 0, 0, 0], 8);
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(
    file,
    Buffer.concat([
      SIGNATURE,
      chunk('IHDR', header),
      chunk('IDAT', deflateSync(raw, { level: 9 })),
      chunk('IEND', Buffer.alloc(0)),
    ]),
  );
}

// --- Le logo, à n'importe quelle taille ---

const logo = decode(LOGO);

const rgbaAt = (x, y) => logo.pixels.subarray((y * logo.width + x) * 4, (y * logo.width + x) * 4 + 4);

/** La part de chaque couleur dans un pixel opaque : un bord entre deux formes les mélange. */
function inks(x, y) {
  const [r, g, b] = rgbaAt(x, y);
  let best;
  for (let first = 0; first < INKS.length; first++) {
    for (let second = first + 1; second < INKS.length; second++) {
      const from = INKS[first];
      const step = INKS[second].map((v, c) => v - from[c]);
      const dot = [r, g, b].reduce((sum, v, c) => sum + (v - from[c]) * step[c], 0);
      const t = Math.min(1, Math.max(0, dot / step.reduce((sum, v) => sum + v * v, 0)));
      const error = [r, g, b].reduce((sum, v, c) => sum + (v - from[c] - t * step[c]) ** 2, 0);
      if (!best || error < best.error) best = { error, first, second, t };
    }
  }
  const shares = INKS.map(() => 0);
  shares[best.first] = 1 - best.t;
  shares[best.second] += best.t;
  return shares;
}

const opaque = (x, y) => x >= 0 && y >= 0 && x < logo.width && y < logo.height && rgbaAt(x, y)[3] >= 250;

/**
 * Au bord du logo, les pixels à demi transparents tirent vers le blanc et feraient un liseré gris une fois agrandis :
 * ils prennent la couleur de leurs voisins opaques, et ne gardent que leur transparence.
 */
function edgeInks(x, y) {
  const shares = INKS.map(() => 0);
  let total = 0;
  for (let dy = -3; dy <= 3; dy++) {
    for (let dx = -3; dx <= 3; dx++) {
      if (!opaque(x + dx, y + dy)) continue;
      const near = 1 / (dx * dx + dy * dy) ** 2;
      inks(x + dx, y + dy).forEach((share, ink) => (shares[ink] += share * near));
      total += near;
    }
  }
  return total ? shares.map((share) => share / total) : inks(x, y);
}

/** Pour chaque couleur, la part de chaque pixel qu'elle couvre (0 à 1). */
const layers = INKS.map(() => new Float32Array(logo.width * logo.height));
for (let y = 0; y < logo.height; y++) {
  for (let x = 0; x < logo.width; x++) {
    const alpha = rgbaAt(x, y)[3] / 255;
    if (alpha === 0) continue;
    (opaque(x, y) ? inks(x, y) : edgeInks(x, y)).forEach((share, ink) => {
      layers[ink][y * logo.width + x] = alpha * share;
    });
  }
}

/** Le plus petit rectangle qui contient le logo, en pixels du logo. */
const box = { left: logo.width, top: logo.height, right: 0, bottom: 0 };
for (let y = 0; y < logo.height; y++) {
  for (let x = 0; x < logo.width; x++) {
    if (logo.pixels[(y * logo.width + x) * 4 + 3] < 128) continue;
    box.left = Math.min(box.left, x);
    box.top = Math.min(box.top, y);
    box.right = Math.max(box.right, x + 1);
    box.bottom = Math.max(box.bottom, y + 1);
  }
}
const center = { x: (box.left + box.right) / 2, y: (box.top + box.bottom) / 2 };
/** Distance du centre au point du logo le plus éloigné : ce qui doit tenir dans la zone sûre d'une icône découpée. */
let radius = 0;
for (let y = box.top; y < box.bottom; y++) {
  for (let x = box.left; x < box.right; x++) {
    if (logo.pixels[(y * logo.width + x) * 4 + 3] >= 128) {
      radius = Math.max(radius, Math.hypot(x + 0.5 - center.x, y + 0.5 - center.y));
    }
  }
}

/** Interpolation de Mitchell : lisse sans arrondir les pointes. */
function weight(distance) {
  const d = Math.abs(distance);
  if (d < 1) return (7 * d ** 3 - 12 * d ** 2 + 16 / 3) / 6;
  if (d < 2) return ((-7 / 3) * d ** 3 + 12 * d ** 2 - 20 * d + 32 / 3) / 6;
  return 0;
}

function sample(layer, x, y) {
  let sum = 0;
  for (let row = Math.floor(y) - 1; row <= Math.floor(y) + 2; row++) {
    if (row < 0 || row >= logo.height) continue;
    for (let column = Math.floor(x) - 1; column <= Math.floor(x) + 2; column++) {
      if (column < 0 || column >= logo.width) continue;
      sum += layer[row * logo.width + column] * weight(x - column) * weight(y - row);
    }
  }
  return sum;
}

const clamp = (v) => Math.min(1, Math.max(0, v));

/** La couleur du logo en (x, y), avec ses bords resserrés d'un facteur `sharpness`. */
function color(x, y, sharpness) {
  const parts = layers.map((layer) => Math.max(0, sample(layer, x - 0.5, y - 0.5)));
  const covered = parts[0] + parts[1] + parts[2];
  const alpha = clamp((covered - 0.5) * sharpness + 0.5);
  if (alpha === 0) return [0, 0, 0, 0];
  const [first, second] = [0, 1, 2].sort((a, b) => parts[b] - parts[a]);
  const share = clamp((parts[second] / (parts[first] + parts[second]) - 0.5) * sharpness + 0.5);
  return [...INKS[first].map((v, c) => v + (INKS[second][c] - v) * share), alpha];
}

// --- Les icônes ---

/** Vrai si le point est dans le carré arrondi de côté `side`, centré dans une image de côté `size`. */
function inPlate(x, y, size, { side, corner }) {
  const half = (side * size) / 2;
  const round = corner * side * size;
  const dx = Math.max(Math.abs(x - size / 2) - (half - round), 0);
  const dy = Math.max(Math.abs(y - size / 2) - (half - round), 0);
  return Math.hypot(dx, dy) <= round;
}

/**
 * Une icône de `size` px. `height` : hauteur du logo, en part du côté. `reach` : à la place, le rayon (en part du côté)
 * du cercle dans lequel il doit tenir. `plate` : fond blanc (carré arrondi) ; sans lui, le reste est transparent.
 */
function icon(file, size, { height, reach, plate }) {
  const scale = height ? (height * size) / (box.bottom - box.top) : (reach * size) / radius;
  const samples = 4; // par côté de pixel, pour adoucir les bords
  const sharpness = Math.max(1, scale / 1.3);
  const rgba = Buffer.alloc(size * size * 4);
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const sum = [0, 0, 0, 0];
      for (let sy = 0; sy < samples; sy++) {
        for (let sx = 0; sx < samples; sx++) {
          const px = x + (sx + 0.5) / samples;
          const py = y + (sy + 0.5) / samples;
          const [r, g, b, a] = color(
            center.x + (px - size / 2) / scale,
            center.y + (py - size / 2) / scale,
            sharpness,
          );
          const under = plate && inPlate(px, py, size, plate) ? 1 - a : 0;
          [r, g, b].forEach((v, c) => (sum[c] += v * a + BACKGROUND[c] * under));
          sum[3] += a + under;
        }
      }
      const at = (y * size + x) * 4;
      for (let c = 0; c < 3; c++) rgba[at + c] = sum[3] ? Math.round(sum[c] / sum[3]) : 0;
      rgba[at + 3] = Math.round((sum[3] / samples ** 2) * 255);
    }
  }
  const solid = plate?.side === 1 && plate.corner === 0;
  write(file, size, rgba, { alpha: !solid });
}

/** Fond plein jusqu'aux bords : le système découpe lui-même la forme. */
const full = { side: 1, corner: 0 };

// Web. Icon-192 sert aussi d'apple-touch-icon, qui doit être opaque.
icon('web/favicon.png', 96, { height: 0.86, plate: { side: 1, corner: 0.18 } });
for (const size of [192, 512]) {
  icon(`web/icons/Icon-${size}.png`, size, { height: 0.72, plate: full });
  // Zone sûre d'une icône « maskable » : un cercle de rayon 40 %.
  icon(`web/icons/Icon-maskable-${size}.png`, size, { reach: 0.38, plate: full });
}

// Android. L'icône adaptative (8.0 et plus) : 108 dp, dont un cercle central de 66 dp jamais découpé.
const densities = { mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 };
for (const [density, factor] of Object.entries(densities)) {
  const folder = `android/app/src/main/res/mipmap-${density}`;
  icon(`${folder}/ic_launcher.png`, 48 * factor, { height: 0.68, plate: { side: 44 / 48, corner: 0.18 } });
  icon(`${folder}/ic_launcher_foreground.png`, 108 * factor, { reach: 31 / 108 });
}

// iOS : les tailles que demande Contents.json.
const appIcons = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
for (const image of JSON.parse(readFileSync(`${appIcons}/Contents.json`, 'utf8')).images) {
  const size = Math.round(parseFloat(image.size) * parseInt(image.scale, 10));
  icon(`${appIcons}/${image.filename}`, size, { height: 0.72, plate: full });
}
