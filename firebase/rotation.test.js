// web/index.html : tourner un téléphone Android pendant qu'on écrit, avec un faux écran. Flutter est imité par ce qu'il lit à chaque
// « resize » ; la page entière se vérifie dans essai.telephone.js.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import vm from 'node:vm';

const page = readFileSync(new URL('../web/index.html', import.meta.url), 'utf8');
const start = page.indexOf('(function () {\n      var view = window.visualViewport;');
const script = page.slice(start, page.indexOf('})();', start) + 5);
const android = 'Mozilla/5.0 (Linux; Android 16; Pixel 10)';

/** Un téléphone de 360 sur 640 ; `read` : la largeur et la hauteur que Flutter voit, événement après événement. */
function phone(userAgent = android) {
  const state = { width: 360, height: 640, keyboard: 0 };
  class VisualViewport extends EventTarget {
    get height() { return state.height - state.keyboard; }
  }
  const view = new VisualViewport();
  const window = {
    visualViewport: view,
    get innerWidth() { return state.width; },
    get innerHeight() { return state.height; },
  };
  vm.runInNewContext(script, { window, navigator: { userAgent }, VisualViewport, Event, setTimeout });
  const read = [];
  view.addEventListener('resize', () => read.push([state.width, view.height]));
  return {
    async change(next) {
      read.length = 0;
      Object.assign(state, next);
      view.dispatchEvent(new Event('resize'));
      await new Promise((done) => setTimeout(done, 10));
      return [...read];
    },
  };
}

const lying = { width: 640, height: 360, keyboard: 190 };
const upright = { width: 360, height: 640, keyboard: 280 };

test('redressé clavier ouvert : la hauteur entière d’abord, puis ce que laisse le clavier', async () => {
  const { change } = phone();
  await change(lying);
  // 360 sur 360 : Flutter n'y verrait pas un téléphone debout
  assert.deepEqual(await change(upright), [[360, 640], [360, 360]]);
  assert.deepEqual(await change(lying), [[640, 360], [640, 170]]);
});

test('le clavier qui s’ouvre ou se ferme, et un tour sans clavier, passent tels quels', async () => {
  const { change } = phone();
  assert.deepEqual(await change({ keyboard: 280 }), [[360, 360]]);
  assert.deepEqual(await change({ keyboard: 0 }), [[360, 640]]);
  assert.deepEqual(await change({ width: 640, height: 360 }), [[640, 360]]);
});

test('un navigateur qui change la largeur avant la hauteur', async () => {
  const { change } = phone();
  await change(lying);
  assert.deepEqual(await change({ width: 300, height: 290 }), [[300, 100]]);
  assert.deepEqual(await change(upright), [[360, 640], [360, 360]]);
});

test('un iPhone n’est pas touché', async () => {
  const { change } = phone('Mozilla/5.0 (iPhone; CPU iPhone OS 19_0 like Mac OS X)');
  await change(lying);
  assert.deepEqual(await change(upright), [[360, 360]]);
});
