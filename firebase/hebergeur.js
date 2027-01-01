// Le site compilé dans public/, servi compressé comme chez Firebase : son émulateur ne compresse rien. Pour mesurer ce que pèse
// (essai.poids.js) et ce que dure (essai.ouverture.js) une visite.
import { createHash } from 'node:crypto';
import { existsSync, readFileSync } from 'node:fs';
import http from 'node:http';
import { brotliCompressSync, constants } from 'node:zlib';
import { database } from './navigateur.js';

const types = {
  html: 'text/html; charset=utf-8', js: 'text/javascript', json: 'application/json', webp: 'image/webp', png: 'image/png',
  jpg: 'image/jpeg', otf: 'font/otf', ttf: 'font/ttf', mjs: 'text/javascript', wasm: 'application/wasm',
};
const packed = new Map();

/** `DOSSIER=../build/essai` : une autre version que celle de public/, pour les comparer. */
export const folder = process.env.DOSSIER || 'public';

/** Un fichier du site compilé dans [from], compressé une seule fois ; les images le sont déjà. */
export function file(path, from = folder) {
  const key = `${from}/${path}`;
  if (!packed.has(key)) {
    const content = readFileSync(key);
    const small = !/\.(webp|png|jpg)$/.test(path);
    packed.set(key, {
      small,
      etag: `"${createHash('sha1').update(content).digest('hex')}"`,
      body: small ? brotliCompressSync(content, { params: { [constants.BROTLI_PARAM_QUALITY]: 9 } }) : content,
    });
  }
  return packed.get(key);
}

/**
 * Sert le site. [onSent] reçoit l'adresse et les octets de chaque fichier parti ; `cut(true)` coupe l'hébergeur. `publish(dossier)` met
 * une autre version en ligne : comme chez Firebase, ce qu'elle n'a plus répond aussitôt 404. [before] passe avant chaque réponse, avec
 * son adresse : pour publier au milieu d'une ouverture, ou la faire attendre.
 */
export async function hosting(onSent = () => {}, before = async () => {}) {
  let down = false;
  let current = folder;
  const server = http.createServer(async (request, response) => {
    if (down) return request.socket.destroy();
    const path = decodeURIComponent(new URL(request.url, 'http://site').pathname).slice(1) || 'index.html';
    await before(path);
    if (path.includes('..') || !existsSync(`${current}/${path}`)) return response.writeHead(404).end();
    const { small, etag, body } = file(path, current);
    const headers = {
      etag,
      'content-type': types[path.split('.').at(-1)] ?? 'application/octet-stream',
      // Comme dans firebase.json
      'cache-control': path.startsWith('assets/') ? 'public, max-age=31536000, immutable' : 'no-cache',
      ...(small && { 'content-encoding': 'br' }),
    };
    if (request.headers['if-none-match'] === etag) return response.writeHead(304, headers).end();
    onSent({ path, size: body.length });
    response.writeHead(200, headers).end(body);
  });
  await new Promise((ready) => server.listen(0, '127.0.0.1', ready));
  return {
    site: `http://127.0.0.1:${server.address().port}`,
    cut: (value) => {
      down = value;
    },
    publish: (value) => {
      current = value;
    },
    close: () => {
      server.closeAllConnections();
      server.close();
    },
  };
}

/** Une communauté qui a déjà parlé : l'accueil montre alors ces pierres et leurs photos. */
export async function talkAbout(ids) {
  const count = (value) => ({ integerValue: String(value) });
  const stones = Object.fromEntries(ids.map((stone) => [stone, {
    mapValue: { fields: { people: count(9), words: { mapValue: { fields: { calme: count(7) } } } } },
  }]));
  await database('/trends/all', { method: 'PATCH', body: { fields: { stones: { mapValue: { fields: stones } } } } });
}
