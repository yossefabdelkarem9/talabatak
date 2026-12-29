// Starts the whole local server (Firebase emulators) with one command:
//   node tools/local.mjs          keeps the data of the last run
//   node tools/local.mjs --reset  starts again from the demo data
//
// Nothing here can reach the real project: "demo-" projects are offline.
import { execSync, spawn } from 'node:child_process';
import { existsSync, rmSync } from 'node:fs';
import { networkInterfaces } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { WEB_PAGE, serveWeb } from './web.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const functions = join(root, 'functions');
const data = join(root, '.emulator-data');
const HUB = 'http://127.0.0.1:4400/emulators';

const stop = (message) => {
  console.error(`\n[X] ${message}\n`);
  process.exit(1);
};
const run = (command, cwd = root) => execSync(command, { cwd, stdio: 'inherit' });

/** Names of the emulators that are up, or null when none is running. */
const running = async () => {
  try {
    // While starting, the port can accept a connection and never answer it.
    const response = await fetch(HUB, { signal: AbortSignal.timeout(2000) });
    return Object.keys(await response.json());
  } catch {
    return null;
  }
};
const pause = (ms) => new Promise((r) => setTimeout(r, ms));

if (Number(process.versions.node.split('.')[0]) < 22) stop('Node.js 22 or newer is needed: https://nodejs.org');
try {
  execSync('java -version', { stdio: 'pipe' });
} catch {
  stop('Java 21 or newer is needed: https://adoptium.net');
}
if (await running()) stop('The local server is already running.');
if (process.argv.includes('--reset')) rmSync(data, { recursive: true, force: true });
if (!existsSync(join(functions, 'node_modules'))) {
  console.log('First run: installing the server packages...');
  run('npm ci', functions);
}

// Relative paths: a space in the project's own path would break the command.
const saved = existsSync(data);
const emulators = spawn(
  [
    'npx --yes firebase-tools@14 emulators:start --project demo-talabatak',
    saved ? '--import .emulator-data' : '',
    '--export-on-exit .emulator-data',
  ].join(' '),
  { cwd: root, stdio: 'inherit', shell: true },
);
emulators.on('exit', (code) => process.exit(code ?? 0));
// Ctrl+C reaches the emulators too; wait for them to save their data.
process.on('SIGINT', () => {});
process.on('SIGTERM', () => emulators.kill('SIGINT'));

let up = [];
const NEEDED = ['auth', 'firestore', 'database', 'storage', 'functions'];
while (!NEEDED.every((name) => up.includes(name))) {
  await pause(1000);
  up = (await running()) ?? [];
}
await pause(8000); // the functions finish loading last
if (!saved) {
  try {
    run('npm run seed', functions);
  } catch {
    emulators.kill('SIGINT');
    stop('The demo data could not be written. Run this again with --reset.');
  }
}

// The web app, when it has been built (flutter build web --release).
const web = join(root, 'build', 'web');
let webLine = 'not built (flutter build web --release)';
if (existsSync(join(web, 'index.html'))) {
  try {
    await serveWeb(web);
    webLine = WEB_PAGE;
    const opener = { win32: 'start ""', darwin: 'open' }[process.platform] ?? 'xdg-open';
    if (!process.argv.includes('--no-open')) spawn(`${opener} ${WEB_PAGE}`, { shell: true, stdio: 'ignore' });
  } catch (error) {
    webLine = `not started: ${error.message}`;
  }
}

const addresses = Object.values(networkInterfaces())
  .flat()
  .filter((a) => a.family === 'IPv4' && !a.internal)
  .map((a) => a.address);
console.log(`
============================================================
  The local server is ready. Keep this window open.

  All roles in one browser page:    ${webLine}
  Address to type in the phone app: ${addresses.join('  or  ') || 'no network found'}
  Data and accounts:                http://localhost:4000

  Password of every demo account: Test@1234
    customer@talabatak.test   driver@talabatak.test
    store1@talabatak.test  ... store138 (one for each store)
    admin@talabatak.test

  Ctrl+C saves the data and stops.
============================================================
`);
