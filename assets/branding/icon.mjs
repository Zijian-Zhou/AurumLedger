// Single source for the app icon artwork. Each export is an SVG string on a
// 1024x1024 canvas; scripts/render_icons.mjs rasterizes them.

const defs = `
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#26272D"/>
      <stop offset="1" stop-color="#0C0D10"/>
    </linearGradient>
    <radialGradient id="glow" cx="0.5" cy="0.42" r="0.55">
      <stop offset="0" stop-color="#D4A853" stop-opacity="0.22"/>
      <stop offset="1" stop-color="#D4A853" stop-opacity="0"/>
    </radialGradient>
    <linearGradient id="gold" x1="0.15" y1="0.05" x2="0.85" y2="0.95">
      <stop offset="0" stop-color="#F7DE9C"/>
      <stop offset="0.45" stop-color="#E0B25C"/>
      <stop offset="1" stop-color="#A9772B"/>
    </linearGradient>
    <linearGradient id="rim" x1="0.85" y1="0.95" x2="0.15" y2="0.05">
      <stop offset="0" stop-color="#F7DE9C"/>
      <stop offset="1" stop-color="#8E6222"/>
    </linearGradient>
    <mask id="cut">
      <rect width="1024" height="1024" fill="white"/>
      ${bookShapes('black', 'white')}
    </mask>
  </defs>`;

/** Open ledger: two curved pages around a spine, with ruled lines. */
function bookShapes(page, line) {
  return `
    <path d="M504 622 C446 586 372 576 296 590 L296 402 C372 386 446 396 504 438 Z" fill="${page}"/>
    <path d="M520 622 C578 586 652 576 728 590 L728 402 C652 386 578 396 520 438 Z" fill="${page}"/>
    <g stroke="${line}" stroke-width="16" stroke-linecap="round" fill="none">
      <path d="M560 470 C600 452 640 446 684 448"/>
      <path d="M560 518 C600 500 640 494 684 496"/>
      <path d="M560 566 C600 548 636 542 684 544"/>
      <path d="M340 448 C384 446 424 452 464 470"/>
      <path d="M340 496 C384 494 424 500 464 518"/>
      <path d="M340 544 C384 542 420 548 464 566"/>
    </g>`;
}

const coin = `
  <circle cx="512" cy="512" r="300" fill="url(#rim)"/>
  <circle cx="512" cy="512" r="282" fill="url(#gold)"/>
  <circle cx="512" cy="512" r="250" fill="none" stroke="#8E6222" stroke-opacity="0.35" stroke-width="6"/>
  ${bookShapes('#17181C', 'url(#gold)')}`;

const svg = (body) =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="100%" height="100%">${defs}${body}</svg>`;

const background = `<rect width="1024" height="1024" fill="url(#bg)"/><rect width="1024" height="1024" fill="url(#glow)"/>`;

export const icons = {
  // Full-bleed square (maskable web icon, Android adaptive background+fg).
  full: svg(`${background}${coin}`),
  // Rounded square for places that show the icon unmasked.
  rounded: svg(
    `<clipPath id="r"><rect width="1024" height="1024" rx="230"/></clipPath><g clip-path="url(#r)">${background}${coin}</g>`,
  ),
  // Android adaptive layers.
  background: svg(background),
  foreground: svg(coin),
  // Android 13 themed icon: a single-colour silhouette (alpha only).
  monochrome: svg(
    `<circle cx="512" cy="512" r="300" fill="white" mask="url(#cut)"/>`,
  ),
};
