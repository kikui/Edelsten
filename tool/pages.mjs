// Une petite page par pierre, pour l'aperçu de son lien dans une messagerie : ce qui suit `#` n'est jamais envoyé au site, donc
// `…/#/stones/ruby` montre l'aperçu de l'accueil. `…/pierre/ruby.html` montre le nom et la photo du rubis, puis ouvre sa fiche.
// Lancé par tool/publier.sh, depuis la racine du dépôt, sur le site compilé avec `--web-content-hash` :
//   node tool/pages.mjs firebase/public https://exemple.web.app/
// Sans aucun paquet : Node suffit.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

/** Le dossier des pages. Des liens déjà partagés y mènent : ne plus le renommer (aussi dans stone_sharing.dart et service_worker.js). */
const FOLDER = 'pierre';

const escape = (text) => text.replace(/[&<>"]/g, (sign) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[sign]);

/** Largeur et hauteur d'un JPEG, lues dans son en-tête. */
export function jpegSize(bytes) {
  for (let at = 2; bytes[at] === 0xff; at += 2 + bytes.readUInt16BE(at + 2)) {
    const kind = bytes[at + 1];
    // Le début de l'image, dans toutes ses variantes ; C4, C8 et CC sont autre chose
    if (kind >= 0xc0 && kind <= 0xcf && ![0xc4, 0xc8, 0xcc].includes(kind)) {
      return { width: bytes.readUInt16BE(at + 7), height: bytes.readUInt16BE(at + 5) };
    }
  }
  throw new Error('Taille du JPEG introuvable.');
}

/** La page d'une pierre. [image] : `path` depuis la racine du site, `width`, `height` ; [licenses] : nom → adresse. */
export function pageOf(stone, { site, image, licenses }) {
  const [picture] = stone.pictures;
  const free = picture.license === 'Domaine public';
  const license = licenses[picture.license];
  if (!free && !license) throw new Error(`${stone.id} : licence sans lien, « ${picture.license} » (lib/core/licenses.dart).`);

  const title = escape(`${stone.title} : les ressentis partagés`);
  const overview = escape(stone.overview);
  const name = escape(stone.title);
  const author = escape(picture.author);
  // Une messagerie ne montre que du texte : le crédit doit y tenir en entier, sans lien
  const description = `${overview}. Photo : ${author}, ${escape(picture.license)}.`;
  const sheet = `../#/stones/${stone.id}`;
  return `<!DOCTYPE html>
<html lang="fr">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${name} · Edelsten</title>
  <meta name="description" content="${description}">
  <meta property="og:type" content="article">
  <meta property="og:locale" content="fr_FR">
  <meta property="og:site_name" content="Edelsten">
  <meta property="og:title" content="${title}">
  <meta property="og:description" content="${description}">
  <meta property="og:url" content="${site}${FOLDER}/${stone.id}.html">
  <meta property="og:image" content="${site}${image.path}">
  <meta property="og:image:type" content="image/jpeg">
  <meta property="og:image:width" content="${image.width}">
  <meta property="og:image:height" content="${image.height}">
  <meta property="og:image:alt" content="${name}">
  <meta name="twitter:card" content="summary_large_image">
  <link rel="icon" type="image/png" href="../favicon.png">
  <!-- Pas de balise « refresh » : des messageries la suivent, et montreraient l'aperçu de l'accueil.
       « replace » : le bouton Retour ne ramène pas ici. -->
  <script>location.replace('${sheet}');</script>
  <style>
    body { margin: 0 auto; max-width: 640px; padding: 20px; background: #021534; color: #B8C8E3; font: 16px Roboto, system-ui, sans-serif; }
    a { color: #FFFFFF; }
    img { max-width: 100%; height: auto; }
  </style>
</head>
<body>
  <noscript>
    <h1>${name}</h1>
    <p>${overview}</p>
    <img src="../${image.path}" alt="${name}" width="${image.width}" height="${image.height}">
    <p>Photo : <a href="${escape(picture.url)}">${author}</a>, ${free ? 'domaine public' : `<a href="${license}">${escape(picture.license)}</a>`}</p>
    <p><a href="${sheet}">Ouvrir la fiche dans Edelsten</a> (demande JavaScript)</p>
  </noscript>
</body>
</html>
`;
}

/** Écrit toutes les pages dans [folder], le site compilé ; rend leur nombre. */
export function writePages(folder, site) {
  if (!/^https?:\/\/.+\/$/.test(site)) throw new Error(`Adresse du site incomplète : « ${site} » (https://…/).`);
  const stones = JSON.parse(readFileSync('assets/data/stones.json', 'utf8'));
  const licenses = Object.fromEntries(
    [...readFileSync('lib/core/licenses.dart', 'utf8').matchAll(/'([^']+)':\s*'(https:[^']+)'/g)].map(([, name, url]) => [name, url]),
  );
  // Les photos changent de nom avec leur contenu
  const published = JSON.parse(readFileSync(join(folder, 'precache_manifest.json'), 'utf8')).entries.map(({ url }) => url);

  const pages = stones.map((stone) => {
    if (!/^[a-z-]+$/.test(stone.id)) throw new Error(`Identifiant inattendu : « ${stone.id} ».`);
    const start = `assets/${stone.pictures[0].file.replace(/jpg$/, '')}`;
    const path = published.find((url) => url.startsWith(start) && url.endsWith('.jpg'));
    if (!path) throw new Error(`${stone.id} : sa photo n'est pas dans le site compilé.`);
    const image = { path, ...jpegSize(readFileSync(join(folder, path))) };
    return [`${stone.id}.html`, pageOf(stone, { site, image, licenses })];
  });
  mkdirSync(join(folder, FOLDER), { recursive: true });
  for (const [file, page] of pages) writeFileSync(join(folder, FOLDER, file), page);
  return pages.length;
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const [folder, site] = process.argv.slice(2);
  if (!folder || !site) {
    console.error('node tool/pages.mjs <site compilé> <https://adresse/>');
    process.exit(1);
  }
  console.log(`${writePages(folder, site)} pages de pierres.`);
}
