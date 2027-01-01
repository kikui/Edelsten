// Le réseau des essais qui le coupent (essai.hors-ligne.js, essai.version.js) : un relais entre le navigateur et le reste.
import http from 'node:http';
import net from 'node:net';

/** Google : moteur de dessin, polices et code de Firebase. */
export const outside = ['www.gstatic.com', 'fonts.gstatic.com'];

/**
 * Tout le réseau du navigateur, service worker compris. Coupé, il ne répond plus à rien : `setOffline` seul ne dirait que ce que
 * Playwright sait couper. Il ne mène qu'à [site] et à [outside].
 */
export async function network(site) {
  const sockets = new Set();
  const state = { cut: false };
  const keep = (socket) => {
    sockets.add(socket);
    socket.on('close', () => sockets.delete(socket)).on('error', () => socket.destroy());
  };
  const server = http.createServer((request, response) => {
    if (state.cut || !request.url.startsWith(`${site}/`)) return request.socket.destroy();
    const forward = http.request(request.url, { method: request.method, headers: request.headers, agent: false }, (answer) => {
      response.writeHead(answer.statusCode, answer.headers);
      answer.pipe(response);
    });
    forward.on('error', () => response.destroy());
    request.pipe(forward);
  });
  server.on('connection', keep);
  server.on('connect', ({ url }, socket, head) => {
    const [host, port] = url.split(':');
    if (state.cut || port !== '443' || !outside.includes(host)) return socket.destroy();
    const far = net.connect(443, host, () => {
      socket.write('HTTP/1.1 200 OK\r\n\r\n');
      far.write(head);
      far.pipe(socket).pipe(far);
    });
    keep(far);
    socket.on('close', () => far.destroy());
    far.on('close', () => socket.destroy());
  });
  await new Promise((ready) => server.listen(0, '127.0.0.1', ready));
  const drop = () => sockets.forEach((socket) => socket.destroy());
  return {
    address: `http://127.0.0.1:${server.address().port}`,
    cut: () => {
      state.cut = true;
      drop();
    },
    restore: () => (state.cut = false),
    close: () => {
      drop();
      server.close();
    },
  };
}
