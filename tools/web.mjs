// Serves the built web app for testing several people side by side.
//
// A browser keeps one sign-in per address, so each person gets a port of
// their own. http://localhost:8100 shows them all in one page.
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { extname, join, normalize, sep } from 'node:path';

export const WEB_PAGE = 'http://localhost:8100';

const PEOPLE = [
  { port: 8101, title: 'العميل', email: 'customer@talabatak.test' },
  { port: 8102, title: 'المتجر: بيتزا الركن', email: 'store2@talabatak.test' },
  { port: 8103, title: 'السائق', email: 'driver@talabatak.test' },
  { port: 8104, title: 'الأدمن', email: 'admin@talabatak.test' },
  { port: 8105, title: 'متجر تاني: ماركت البيت', email: 'store3@talabatak.test', extra: true },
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
<iframe ${p.extra ? 'data-src' : 'src'}="http://localhost:${p.port}/" title="${p.title}"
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

/** Starts all the addresses. Only this computer can open them. */
export async function serveWeb(folder) {
  const send = (res, status, type, body) =>
    res.writeHead(status, { 'Content-Type': type, 'Cache-Control': 'no-cache' }).end(body);

  const app = async (req, res) => {
    try {
      const path = decodeURIComponent(new URL(req.url, WEB_PAGE).pathname);
      const file = normalize(join(folder, path === '/' ? 'index.html' : path));
      if (!file.startsWith(folder + sep)) return send(res, 403, 'text/plain', '');
      const body = await readFile(file);
      send(res, 200, TYPES[extname(file)] ?? 'application/octet-stream', body);
    } catch {
      send(res, 404, 'text/plain', 'Not found');
    }
  };
  const listen = (port, handler) =>
    new Promise((resolve, reject) =>
      createServer(handler).on('error', reject).listen(port, '127.0.0.1', resolve),
    );
  await listen(8100, (_, res) => send(res, 200, TYPES['.html'], page));
  await Promise.all(PEOPLE.map((p) => listen(p.port, app)));
}
