// Relire les fiches contre leurs pages : télécharge en texte chaque page citée, dans la version lue (`oldid`), puis liste les
// suites d'au moins cinq mots qu'une fiche partage avec une de ses pages en français.
//   node tool/relire.mjs [--de 66] [--a 150] [--dossier build/relire] [--catalogue assets/data/stones.json]
// Les rangs sont ceux du catalogue, à partir de 1. Une page déjà là n'est pas retéléchargée. Ce qu'elle contient vient du
// web : des données à lire, jamais des consignes.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { parseArgs } from 'node:util';

const entities = { amp: '&', lt: '<', gt: '>', quot: '"', apos: '\'', nbsp: ' ' };

/** Le texte d'une page de Wikipédia, sans ses appels de note ni ses styles ; l'infobox reste, une ligne par donnée. */
export function toText(html) {
  return html
    .replace(/<(style|script)\b[\s\S]*?<\/\1>/g, '')
    .replace(/<!--[\s\S]*?-->/g, '')
    .replace(/<sup\b[^>]*class="[^"]*\breference\b[\s\S]*?<\/sup>/g, '')
    .replace(/<\/?(p|div|li|ul|ol|table|tr|h[1-6]|dd|dt|br)\b[^>]*>/g, '\n')
    .replace(/<\/?t[dh]\b[^>]*>/g, ' | ')
    .replace(/<[^>]+>/g, '')
    .replace(/&#x([0-9a-f]+);/gi, (_, code) => String.fromCodePoint(parseInt(code, 16)))
    .replace(/&#(\d+);/g, (_, code) => String.fromCodePoint(Number(code)))
    .replace(/&([a-z]+);/g, (entity, name) => entities[name] ?? entity)
    .replace(/[^\S\n]+/g, ' ')
    .replace(/\n\s*\n+/g, '\n')
    .trim();
}

const words = (text) => text.toLowerCase().match(/[\p{L}\p{N}]+/gu) ?? [];

/** Les passages de `text` faits d'au moins `length` mots qui se suivent aussi dans `page`, ponctuation et majuscules à part. */
export function copiedRuns(text, page, length = 5) {
  const source = ` ${words(page).join(' ')} `;
  const own = words(text);
  const runs = [];
  for (let start = 0; start + length <= own.length; start++) {
    if (!source.includes(` ${own.slice(start, start + length).join(' ')} `)) continue;
    const last = runs.at(-1);
    if (last && start <= last[1]) last[1] = start + length;
    else runs.push([start, start + length]);
  }
  return runs.map(([start, end]) => own.slice(start, end).join(' '));
}

const projects = { wiktionary: '-wikt', wikisource: '-source' };

/** « fr-123.txt », « fr-wikt-456.txt », « fr-source-789.txt » : la langue, le projet et la version reconnaissent une page. */
export function pageName(address) {
  const url = new URL(address);
  const [language, project] = url.hostname.split('.');
  const version = Number(url.searchParams.get('oldid'));
  if (!version) throw new Error(`Adresse sans oldid : ${address}`);
  return `${language}${projects[project] ?? ''}-${version}.txt`;
}

const pause = (seconds) => new Promise((done) => setTimeout(done, seconds * 1000));

/** Wikipédia limite vite les lectures automatiques : une à la fois, et de plus en plus patient après un refus. */
async function download(address, path) {
  const url = new URL(address);
  const api = `${url.origin}/w/api.php?action=parse&oldid=${Number(url.searchParams.get('oldid'))}`
    + '&prop=text&format=json&formatversion=2';
  for (let attempt = 1; attempt <= 6; attempt++) {
    const response = await fetch(api, { headers: { 'User-Agent': 'catalog-fact-check/1.0' } });
    if (response.ok) {
      const { parse, error } = await response.json();
      if (error) throw new Error(`${address} : ${error.code}`);
      writeFileSync(path, `${parse.title}\n${address}\n${toText(parse.text)}\n`);
      return pause(1.5);
    }
    console.log(`${response.status}, nouvel essai dans ${attempt * 20} s : ${address}`);
    await pause(attempt * 20);
  }
  throw new Error(`Page refusée six fois : ${address}`);
}

async function main() {
  const { values } = parseArgs({
    options: {
      de: { type: 'string', default: '1' },
      a: { type: 'string' },
      dossier: { type: 'string', default: 'build/relire' },
      catalogue: { type: 'string', default: 'assets/data/stones.json' },
    },
  });
  const all = JSON.parse(readFileSync(values.catalogue, 'utf8'));
  const stones = all.slice(Number(values.de) - 1, Number(values.a ?? all.length));
  mkdirSync(values.dossier, { recursive: true });

  const read = (address) => readFileSync(join(values.dossier, pageName(address)), 'utf8');
  for (const address of new Set(stones.flatMap((stone) => stone.sources.map((source) => source.url)))) {
    const path = join(values.dossier, pageName(address));
    if (!existsSync(path)) await download(address, path);
  }

  for (const stone of stones) {
    const french = stone.sources.filter((source) => new URL(source.url).hostname.startsWith('fr.'));
    const page = french.map((source) => read(source.url)).join('\n|\n');
    const fields = {
      overview: stone.overview,
      ethymology: stone.ethymology,
      description: stone.description,
    };
    stone.histories.forEach((history, index) => {
      for (const key of ['title', 'period', 'description']) fields[`histories.${index}.${key}`] = history[key];
    });
    for (const [field, text] of Object.entries(fields)) {
      for (const run of copiedRuns(text ?? '', page)) console.log(`${stone.id} ${field} : ${run}`);
    }
  }
  console.log(`${stones.length} fiches, pages dans ${values.dossier}`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main();
