// Serves the built web app for testing several people side by side.
//
// A browser keeps one sign-in per address and opens at most 6 connections to
// each host, and every open app holds one or two to the database. So each
// person gets a host name of their own; browsers send every *.localhost name
// to this computer.
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { extname, join, normalize, sep } from 'node:path';

const SITE = 'talabatak.localhost';
export const WEB_PAGE = `http://${SITE}:8100`;

const PEOPLE = [
  { port: 8101, host: 'customer', title: 'العميل', email: 'customer@talabatak.test' },
  { port: 8102, host: 'store', title: 'المتجر: بيتزا التحرير', email: 'store2@talabatak.test' },
  { port: 8103, host: 'driver', title: 'السائق', email: 'driver@talabatak.test' },
  { port: 8104, host: 'admin', title: 'الأدمن', email: 'admin@talabatak.test' },
  { port: 8105, host: 'store-b', title: 'متجر تاني: هايبر الشريف', email: 'store3@talabatak.test', extra: true },
];

const TYPES = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png', '.ttf': 'font/ttf',
  '.otf': 'font/otf', '.css': 'text/css', '.svg': 'image/svg+xml',
};

const page = `<!doctype html>
<html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>طلباتك: تجربة كل الأدوار</title>
<style>
  * { box-sizing: border-box }
  body { margin: 0; height: 100vh; display: flex; gap: 10px; padding: 10px; overflow-x: auto;
         background: #1b2233; color: #fff; font: 14px system-ui, sans-serif }
  section { flex: 1 0 340px; max-width: 460px; display: flex; flex-direction: column }
  section[hidden] { display: none }
  header { padding: 4px 4px 8px; display: flex; flex-wrap: wrap; gap: 6px; align-items: center }
  h2 { font-size: 15px; margin: 0; flex: 1 0 100% }
  iframe { flex: 1; border: 0; border-radius: 14px; background: #030814 }
  button { font: inherit; font-size: 12px; color: #fff; background: #33415e; border: 0; border-radius: 6px;
           padding: 5px 8px; cursor: pointer }
  #more { flex: none; align-self: start }
</style></head><body>
${PEOPLE.map((p) => `<section ${p.extra ? 'id="extra" hidden' : ''}><header><h2>${p.title}</h2>
<button data-copy="${p.email}">${p.email}</button><button data-copy="Test@1234">Test@1234</button></header>
<iframe ${p.extra ? 'data-src' : 'src'}="http://${p.host}.${SITE}:${p.port}/" title="${p.title}"
  allow="geolocation; clipboard-read; clipboard-write"></iframe></section>`).join('\n')}
<button id="more">+ متجر تاني</button>
<script>
  document.querySelectorAll('[data-copy]').forEach((b) => (b.onclick = async () => {
    await navigator.clipboard.writeText(b.dataset.copy);
    const text = b.textContent; b.textContent = 'اتنسخ ✓'; setTimeout(() => (b.textContent = text), 900);
  }));
  more.onclick = () => {
    extra.hidden = false; more.remove();
    const frame = extra.querySelector('iframe'); frame.src = frame.dataset.src;
  };
</script></body></html>`;

// With a saved sign-in, the Firebase library asks Google's live server about it
// while loading, before the app can point it to the emulator, and from then on
// it refuses to switch: every sign-in after a refresh failed. Sending those
// requests to the emulator from the first moment avoids that.
const AUTH_TO_EMULATOR = `<script>
  (() => {
    const live = /^https:\\/\\/((identitytoolkit|securetoken)\\.googleapis\\.com\\/)/;
    const local = (url) => String(url).replace(live, 'http://' + location.hostname + ':9099/$1');
    const send = window.fetch;
    window.fetch = (input, init) =>
      input instanceof Request ? send(live.test(input.url) ? new Request(local(input.url), input) : input, init) : send(local(input), init);
  })();
</script>`;

/** Starts all the addresses. Only this computer can open them. */
export async function serveWeb(folder) {
  const send = (res, status, type, body) =>
    res.writeHead(status, { 'Content-Type': type, 'Cache-Control': 'no-cache' }).end(body);

  const app = async (req, res) => {
    try {
      const path = decodeURIComponent(new URL(req.url, WEB_PAGE).pathname);
      const file = normalize(join(folder, path === '/' ? 'index.html' : path));
      if (!file.startsWith(folder + sep)) return send(res, 403, 'text/plain', '');
      let body = await readFile(file);
      if (path === '/' || path === '/index.html') body = String(body).replace('<head>', () => '<head>' + AUTH_TO_EMULATOR);
      send(res, 200, TYPES[extname(file)] ?? 'application/octet-stream', body);
    } catch {
      send(res, 404, 'text/plain', 'Not found');
    }
  };
  const listen = (port, handler) =>
    new Promise((resolve, reject) =>
      createServer(handler).on('error', reject).listen(port, '127.0.0.1', resolve),
    );
  await listen(8100, (req, res) =>
    req.headers.host?.startsWith(SITE)
      ? send(res, 200, TYPES['.html'], page)
      : res.writeHead(302, { Location: WEB_PAGE }).end(),
  );
  await Promise.all(PEOPLE.map((p) => listen(p.port, app)));
}
