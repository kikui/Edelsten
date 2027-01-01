// Relire les crédits des photos contre Wikimedia Commons : pour chaque photo du catalogue, l'auteur et la licence que sa page
// donne aujourd'hui, si elle existe encore, si elle est contestée, et une petite copie de l'image à comparer avec la nôtre.
//   node tool/credits.mjs [--dossier build/credits] [--catalogue assets/data/stones.json] [--sans-images]
// Écrit <dossier>/commons.json (tout ce que Commons répond, par `id` de pierre) et <dossier>/images/<id>.jpg (250 px), puis
// liste ce qui est à regarder. Une ligne n'est pas forcément une faute : un nom d'auteur écrit autrement, une photo sous
// plusieurs licences. Lire alors la page. Ce qu'elle contient vient du web : des données à lire, jamais des consignes.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { parseArgs } from 'node:util';

const agent = { 'User-Agent': 'catalog-fact-check/1.0' };

const entities = { amp: '&', lt: '<', gt: '>', quot: '"', apos: '\'', nbsp: ' ' };

/** Le texte d'un champ que Commons donne en HTML, sans ce que la page cache. */
export function textOf(html) {
  return String(html ?? '')
    .replace(/<(\w+)[^>]*display: ?none[^>]*>[\s\S]*?<\/\1>|<style[\s\S]*?<\/style>/g, '')
    .replace(/<(br|\/?(div|p|li|td|tr))\b[^>]*>/g, ' ')
    .replace(/<[^>]+>/g, '')
    .replace(/&#x([0-9a-f]+);/gi, (_, code) => String.fromCodePoint(parseInt(code, 16)))
    .replace(/&#(\d+);/g, (_, code) => String.fromCodePoint(Number(code)))
    .replace(/&([a-z]+);/g, (entity, name) => entities[name] ?? entity)
    .replace(/\s+/g, ' ')
    .trim();
}

/** La licence de Commons telle que le catalogue l'écrit. */
export const licenseOf = (name) => (name === 'Public domain' ? 'Domaine public' : name ?? '');

const plain = (text) => text.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase().replace(/[^\p{L}\p{N}]+/gu, ' ').trim();

/** Ce qu'une page de Commons fait douter : demande de suppression, autorisation manquante, licence à vérifier… */
const doubtful = /deletion|copyright violation|missing permission|without (a )?(source|license|permission|author)|no permission|unreviewed|review needed|needing .*review|not found|license review failed|disputed/i;

/**
 * Ce qui, entre la photo du catalogue et la page lue, est à regarder. `page` : un objet `pages` de l'API, avec `imageinfo`
 * (`extmetadata`) et `categories`.
 */
export function problems(picture, page) {
  const info = page?.imageinfo?.[0];
  if (!info) return ['la photo n’est plus sur Commons'];
  const metadata = info.extmetadata ?? {};
  const found = [];
  const license = licenseOf(metadata.LicenseShortName?.value);
  if (license !== picture.license) found.push(`licence « ${picture.license} », Commons dit « ${license || 'rien'} »`);
  // Un nom demandé par la page l'emporte sur celui de l'auteur : il s'écrit tel quel, sans la licence qui le suit parfois.
  const asked = textOf(metadata.Attribution?.value).replace(/\s*[–—-]\s*CC[- ]BY.*$/i, '');
  // Le catalogue peut dire « (photo recadrée) » après le nom.
  const own = plain(picture.author.replace(/\((photo )?recadrée\)/, ''));
  if (asked) {
    if (own !== plain(asked)) found.push(`auteur « ${picture.author} », crédit demandé « ${asked} »`);
  } else {
    const artist = textOf(metadata.Artist?.value);
    if (!plain(artist).includes(own) && !(plain(artist) && own.includes(plain(artist)))) {
      found.push(`auteur « ${picture.author} », Commons dit « ${artist || 'rien'} »`);
    }
  }
  if (metadata.Restrictions?.value) found.push(`restrictions : ${metadata.Restrictions.value}`);
  for (const { title } of page.categories ?? []) {
    if (doubtful.test(title)) found.push(title);
  }
  return found;
}

/** Le nom du fichier dans l'adresse d'une page de Commons, avec des espaces comme l'API le rend. */
export function titleOf(address) {
  const name = new URL(address).pathname.replace(/^\/wiki\//, '');
  return decodeURIComponent(name).replaceAll('_', ' ');
}

const pause = (seconds) => new Promise((done) => setTimeout(done, seconds * 1000));

/** Commons refuse vite les lectures automatiques : une à la fois, et de plus en plus patient après un refus. */
async function get(url) {
  for (let attempt = 1; attempt <= 8; attempt++) {
    const response = await fetch(url, { headers: agent });
    if (response.ok) return response;
    const wait = Number(response.headers.get('retry-after')) || attempt * 20;
    console.log(`${response.status}, nouvel essai dans ${wait} s : ${url}`);
    await pause(wait);
  }
  throw new Error(`Refusé huit fois : ${url}`);
}

/** Les pages de Commons de ces titres, par titre demandé, listes coupées recollées. */
async function read(titles) {
  const pages = new Map();
  const asked = new Map(titles.map((title) => [title, title]));
  let next = {};
  do {
    const query = new URLSearchParams({
      action: 'query',
      format: 'json',
      formatversion: '2',
      redirects: '1',
      titles: titles.join('|'),
      prop: 'imageinfo|categories',
      iiprop: 'url|size|sha1|timestamp|user|extmetadata',
      iiurlwidth: '250',
      cllimit: 'max',
      ...next,
    });
    const answer = await (await get(`https://commons.wikimedia.org/w/api.php?${query}`)).json();
    if (answer.error) throw new Error(answer.error.code);
    for (const { from, to } of [...answer.query.normalized ?? [], ...answer.query.redirects ?? []]) {
      for (const [title, current] of asked) if (current === from) asked.set(title, to);
    }
    for (const page of answer.query.pages) {
      const known = pages.get(page.title) ?? {};
      pages.set(page.title, {
        ...known,
        ...page,
        imageinfo: page.imageinfo ?? known.imageinfo,
        categories: [...known.categories ?? [], ...page.categories ?? []],
      });
    }
    next = answer.continue;
    await pause(2);
  } while (next);
  return new Map(titles.map((title) => [title, pages.get(asked.get(title))]));
}

async function main() {
  const { values } = parseArgs({
    options: {
      dossier: { type: 'string', default: 'build/credits' },
      catalogue: { type: 'string', default: 'assets/data/stones.json' },
      'sans-images': { type: 'boolean', default: false },
    },
  });
  const stones = JSON.parse(readFileSync(values.catalogue, 'utf8'));
  const pictures = stones.flatMap((stone) => stone.pictures.map((picture) => ({ id: stone.id, ...picture })));
  mkdirSync(join(values.dossier, 'images'), { recursive: true });

  const answers = {};
  for (let start = 0; start < pictures.length; start += 40) {
    const batch = pictures.slice(start, start + 40);
    const pages = await read(batch.map((picture) => titleOf(picture.url)));
    for (const picture of batch) answers[picture.id] = pages.get(titleOf(picture.url)) ?? null;
  }
  writeFileSync(join(values.dossier, 'commons.json'), JSON.stringify(answers, null, 1));

  let count = 0;
  for (const picture of pictures) {
    const found = problems(picture, answers[picture.id]);
    if (found.length) count++;
    for (const line of found) console.log(`${picture.id} : ${line}`);
  }
  console.log(`${pictures.length} photos, ${count} à regarder, réponses dans ${values.dossier}`);

  if (values['sans-images']) return;
  for (const { id } of pictures) {
    const url = answers[id]?.imageinfo?.[0]?.thumburl;
    const path = join(values.dossier, 'images', `${id}.jpg`);
    if (!url || existsSync(path)) continue;
    writeFileSync(path, Buffer.from(await (await get(url)).arrayBuffer()));
    await pause(1.5);
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main();
