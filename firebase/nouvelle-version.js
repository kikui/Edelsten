// Une version suivante inventée, tirée d'un site compilé avec `--web-content-hash` : le code, le catalogue, les licences et les images de
// quelques pierres y changent, donc leurs noms, et ceux des fichiers qui les citent. Évite une seconde compilation à essai.version.js.
import { createHash } from 'node:crypto';
import { appendFileSync, cpSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { engine } from './navigateur.js';

/** Les fichiers publiés dont la liste est tenue par Flutter. */
export const filesOf = (folder) => JSON.parse(readFileSync(`${folder}/precache_manifest.json`, 'utf8')).entries.map(({ url }) => url);

const codeFile = /^main\.dart\.[0-9a-f]{8}\.(js|mjs|wasm)$/;
/** Le code que sa page charge dans ce navigateur : en WebAssembly dans Chromium, s'il y est, en JavaScript ailleurs. */
export const codeOf = (folder) => {
  const ends = (end) => filesOf(folder).find((path) => codeFile.test(path) && path.endsWith(end));
  return (engine === 'chromium' && ends('.wasm')) || ends('.js');
};

const hash = /\.([0-9a-f]{8})(?=(\.\w+){0,2}$)/;
const isPicture = (path) => /\.(webp|png|jpg)$/.test(path);
/** La liste des images, que le web lit en base64. */
const isPacked = (path) => /\/AssetManifest\.bin\.[0-9a-f]{8}\.json$/.test(path);

const read = (path) => {
  const content = readFileSync(path);
  return isPacked(path) ? Buffer.from(JSON.parse(content.toString()), 'base64').toString('latin1') : content.toString('latin1');
};
const write = (path, text) => {
  const content = Buffer.from(text, 'latin1');
  writeFileSync(path, isPacked(path) ? JSON.stringify(content.toString('base64')) : content);
};

/** Les pierres dont les images changent : elles prennent celles de la suivante dans la liste des fichiers. */
const repainted = 12;

/**
 * Un autre moteur de dessin, comme après une montée de version de Flutter : celui de Flutter 3.50.3, que Google sert toujours. Si l'appli
 * ne s'ouvre plus avec lui, mettre celui de la version de Flutter juste avant la nôtre (`bin/internal/engine.version` dans son dépôt).
 */
const otherEngine = '95122026668d749d712dbdb069255e7385e5029f';

/** Écrit dans [target] la version qui suit celle de [source], et rend [target]. */
export function nextVersion(source, target) {
  cpSync(source, target, { recursive: true });
  const files = filesOf(source);
  const seeds = new Set(files.filter((path) => codeFile.test(path) || /\/NOTICES\.|\/data\/stones\./.test(path)));
  for (const size of ['stones', 'thumbnails', 'miniatures']) {
    const pictures = files.filter((path) => path.includes(`/images/${size}/`)).sort();
    for (let i = 0; i < repainted; i++) {
      writeFileSync(`${target}/${pictures[i]}`, readFileSync(`${source}/${pictures[i + 1]}`));
      seeds.add(pictures[i]);
    }
  }
  for (const path of seeds) {
    // Une section de plus, que WebAssembly ignore : son type (0), sa longueur, puis un nom précédé de la sienne
    if (/\.wasm$/.test(path)) appendFileSync(`${target}/${path}`, '\x00\x09\x08suivante');
    if (/\.m?js$/.test(path)) write(`${target}/${path}`, `${read(`${target}/${path}`)}\n// La version suivante\n`);
    if (/\/NOTICES\.|\/stones\.[0-9a-f]{8}\.json$/.test(path)) write(`${target}/${path}`, `${read(`${target}/${path}`)}\n`);
  }

  write(`${target}/index.html`, read(`${target}/index.html`).replace(/("engineRevision":\s*")[0-9a-f]+/, `$1${otherEngine}`));

  // Citer un fichier renommé change aussi le nom de qui le cite
  const texts = [...files, 'index.html', 'precache_manifest.json'].filter((path) => !isPicture(path) && !/\.(otf|ttf|wasm)$/.test(path));
  const content = new Map([...new Set(texts)].map((path) => [path, read(`${target}/${path}`)]));
  const renamed = new Set(seeds);
  const base = (path) => path.split('/').at(-1);
  for (let before = 0; before !== renamed.size;) {
    before = renamed.size;
    for (const [path, text] of content) {
      if (hash.test(path) && !renamed.has(path) && [...renamed].some((one) => text.includes(base(one)))) renamed.add(path);
    }
  }
  const names = [...renamed].map((path) => {
    const fresh = createHash('sha1').update(`${path} suivante`).digest('hex').slice(0, 8);
    return [path, path.replace(hash, `.${fresh}`)];
  });
  for (const [path, text] of content) {
    write(`${target}/${path}`, names.reduce((all, [from, to]) => all.replaceAll(base(from), base(to)), text));
  }
  for (const [from, to] of names) renameSync(`${target}/${from}`, `${target}/${to}`);
  return target;
}
