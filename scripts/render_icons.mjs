// Renders assets/branding/icon.mjs into every launcher/web icon size using
// headless Chrome (no image libraries needed). Run: node scripts/render_icons.mjs
import { execFileSync } from 'node:child_process';
import { mkdtempSync, writeFileSync, mkdirSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { icons } from '../assets/branding/icon.mjs';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const chrome =
  process.env.CHROME ?? 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const work = mkdtempSync(join(tmpdir(), 'icons-'));

function render(name, size, out) {
  const html = join(work, `${name}-${size}.html`);
  writeFileSync(
    html,
    `<!doctype html><html><head><style>html,body{margin:0;background:transparent;overflow:hidden}div{width:${size}px;height:${size}px}</style></head><body><div>${icons[name]}</div></body></html>`,
  );
  const target = join(root, out);
  mkdirSync(dirname(target), { recursive: true });
  execFileSync(chrome, [
    '--headless=new',
    '--disable-gpu',
    '--hide-scrollbars',
    '--force-device-scale-factor=1',
    '--default-background-color=00000000',
    `--window-size=${size},${size}`,
    `--screenshot=${target}`,
    pathToFileURL(html).href,
  ], { stdio: 'ignore' });
  const png = readFileSync(target);
  const w = png.readUInt32BE(16);
  const h = png.readUInt32BE(20);
  if (w !== size || h !== size) throw new Error(`${out}: ${w}x${h}, want ${size}`);
  console.log(`${out} ${size}px`);
}

const res = 'android/app/src/main/res';
const densities = { mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 };
for (const [density, scale] of Object.entries(densities)) {
  render('rounded', 48 * scale, `${res}/mipmap-${density}/ic_launcher.png`);
  for (const layer of ['foreground', 'background', 'monochrome']) {
    render(layer, 108 * scale, `${res}/mipmap-${density}/ic_launcher_${layer}.png`);
  }
}
render('rounded', 192, 'web/icons/Icon-192.png');
render('rounded', 512, 'web/icons/Icon-512.png');
render('full', 192, 'web/icons/Icon-maskable-192.png');
render('full', 512, 'web/icons/Icon-maskable-512.png');
render('rounded', 32, 'web/favicon.png');
render('rounded', 1024, 'assets/branding/app_icon_1024.png');
