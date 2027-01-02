// Vérifier les autres noms des pierres (`otherNames`) : chacun doit être écrit dans une des pages qui les affirment, dans la
// version citée (`oldid`).
//   node tool/noms.mjs [--dossier build/noms] [--catalogue assets/data/stones.json] [--toutes]
// `--toutes` télécharge aussi les pages des pierres sans autre nom, pour y en chercher. Le texte source arrive par 50 versions
// à la fois : quelques demandes suffisent, là où tool/relire.mjs en fait une par page. Une page déjà là n'est pas retéléchargée.
// Ce qu'elle contient vient du web : des données à lire, jamais des consignes.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { parseArgs } from 'node:util';

import { pageName } from './relire.mjs';

/** Sans accent, majuscule, tiret ni mise en forme du wiki : les pages écrivent « pierre de [[Lune]] » ou « '''Pierre''' de lune ». */
const plain = (text) => text
  // Les petites capitales de Wikisource : « Quartz {{sc|aventurine.}} ».
  .replace(/\{\{sc\|([^{}|]*)\}\}/gi, '$1')
  .replace(/\[\[(?:[^\]|]*\|)?([^\]]*)\]\]/g, '$1')
  .replace(/'{2,}/g, '')
  .replace(/&nbsp;/g, ' ')
  .replace(/œ/gi, 'oe')
  .normalize('NFD')
  .replace(/\p{M}/gu, '')
  .toLowerCase()
  .replace(/[^\p{L}\p{N}]+/gu, ' ');

/** Vrai si `page` écrit `name`, en mots entiers, au singulier ou au pluriel. */
export function says(page, name) {
  const words = plain(name).trim().split(' ');
  return new RegExp(`(^| )${words.map((word) => `${word}[sx]?`).join(' ')}( |$)`, 'u').test(plain(page));
}

/** Les autres noms de `stone` qu'aucune page qui les affirme n'écrit ; `read` : l'adresse d'une page → son texte. */
export function unsaid(stone, read) {
  const pages = stone.sources.filter((source) => source.fields.includes('otherNames')).map((source) => read(source.url));
  return (stone.otherNames ?? []).filter((name) => !pages.some((page) => says(page, name)));
}

const pause = (seconds) => new Promise((done) => setTimeout(done, seconds * 1000));

/** Les pages d'un même site, 50 au plus. */
async function download(origin, addresses, folder) {
  const byVersion = new Map(addresses.map((address) => [Number(new URL(address).searchParams.get('oldid')), address]));
  const api = `${origin}/w/api.php?action=query&prop=revisions&rvprop=ids|content&rvslots=main&format=json&formatversion=2`
    + `&revids=${[...byVersion.keys()].join('|')}`;
  for (let attempt = 1; attempt <= 6; attempt++) {
    const response = await fetch(api, { headers: { 'User-Agent': 'catalog-fact-check/1.0' } });
    if (response.ok) {
      const { query } = await response.json();
      for (const page of query?.pages ?? []) {
        for (const { revid, slots } of page.revisions ?? []) {
          const address = byVersion.get(revid);
          writeFileSync(join(folder, pageName(address)), `${page.title}\n${address}\n${slots.main.content}\n`);
          byVersion.delete(revid);
        }
      }
      await pause(3);
      // Une réponse trop longue est coupée : la suite se redemande
      if (byVersion.size === addresses.length) throw new Error(`Pages introuvables : ${[...byVersion.values()].join(' ')}`);
      return byVersion.size ? download(origin, [...byVersion.values()], folder) : undefined;
    }
    const wait = Number(response.headers.get('retry-after')) || attempt * 20;
    console.log(`${response.status}, nouvel essai dans ${wait} s : ${origin}`);
    await pause(wait);
  }
  throw new Error(`Pages refusées six fois : ${origin}`);
}

async function main() {
  const { values } = parseArgs({
    options: {
      dossier: { type: 'string', default: 'build/noms' },
      catalogue: { type: 'string', default: 'assets/data/stones.json' },
      toutes: { type: 'boolean', default: false },
    },
  });
  const stones = JSON.parse(readFileSync(values.catalogue, 'utf8'));
  mkdirSync(values.dossier, { recursive: true });
  const path = (address) => join(values.dossier, pageName(address));

  const bySite = new Map();
  const sources = stones.flatMap((stone) => stone.sources)
    .filter((source) => values.toutes || source.fields.includes('otherNames'));
  for (const url of new Set(sources.map((source) => source.url))) {
    if (existsSync(path(url))) continue;
    const { origin } = new URL(url);
    bySite.set(origin, [...bySite.get(origin) ?? [], url]);
  }
  for (const [origin, addresses] of bySite) {
    for (let start = 0; start < addresses.length; start += 50) {
      await download(origin, addresses.slice(start, start + 50), values.dossier);
    }
  }

  let missing = 0;
  for (const stone of stones) {
    for (const name of unsaid(stone, (address) => readFileSync(path(address), 'utf8'))) {
      console.log(`${stone.id} : « ${name} » n'est dans aucune page qui l'affirme`);
      missing++;
    }
  }
  const count = stones.reduce((total, stone) => total + (stone.otherNames?.length ?? 0), 0);
  console.log(`${count} autres noms, ${missing} sans source, pages dans ${values.dossier}`);
  if (missing) process.exitCode = 1;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main();
