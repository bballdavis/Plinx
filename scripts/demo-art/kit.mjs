// Drawing helpers for the sample library artwork. Everything here returns SVG markup.
//
// A scene is drawn in three layers so one drawing serves a portrait poster and a wide backdrop:
//   back(c)   full-bleed background, sized by the canvas `c`
//   focal     the subject, drawn in an 800x800 box whose ground line is y = 700
//   front(c)  full-bleed foreground (usually the ground), placed from `c.gy`, the canvas y of the ground line

export const FONT = "'Arial Rounded MT Bold', 'SF Pro Rounded', 'Avenir Next', 'Helvetica Neue', sans-serif";

/** Deterministic random numbers, so every run draws the same picture. */
export function rng(seed) {
  let s = seed >>> 0;
  return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296);
}

const n = (value) => Number(value.toFixed(1));

export function gradient(id, stops, { x2 = 0, y2 = 1 } = {}) {
  const body = stops.map(([offset, color, opacity]) =>
    `<stop offset="${offset}" stop-color="${color}"${opacity === undefined ? "" : ` stop-opacity="${opacity}"`}/>`).join("");
  return `<linearGradient id="${id}" x1="0" y1="0" x2="${x2}" y2="${y2}">${body}</linearGradient>`;
}

export function radial(id, stops, { cx = 0.5, cy = 0.5, r = 0.5 } = {}) {
  const body = stops.map(([offset, color, opacity]) =>
    `<stop offset="${offset}" stop-color="${color}"${opacity === undefined ? "" : ` stop-opacity="${opacity}"`}/>`).join("");
  return `<radialGradient id="${id}" cx="${cx}" cy="${cy}" r="${r}">${body}</radialGradient>`;
}

export const fill = (c, paint) => `<rect width="${c.w}" height="${c.h}" fill="${paint}"/>`;

export function stars(c, seed, count, maxY, color = "#FFFFFF") {
  const r = rng(seed);
  let out = "";
  for (let i = 0; i < count; i++) {
    out += `<circle cx="${n(r() * c.w)}" cy="${n(r() * maxY)}" r="${n(0.8 + r() * 2.4)}" fill="${color}" opacity="${n(0.35 + r() * 0.65)}"/>`;
  }
  return out;
}

export function cloud(cx, cy, scale, paint = "#FFFFFF", shade = "#CBE6FA") {
  const puffs = [[-150, 20, 70], [-80, -30, 90], [10, -60, 110], [110, -20, 85], [170, 25, 60]];
  const body = puffs.map(([x, y, r]) => `<circle cx="${n(cx + x * scale)}" cy="${n(cy + y * scale)}" r="${n(r * scale)}"/>`).join("");
  const base = `<rect x="${n(cx - 215 * scale)}" y="${n(cy + 10 * scale)}" width="${n(430 * scale)}" height="${n(75 * scale)}" rx="${n(37 * scale)}"/>`;
  return `<g fill="${shade}" transform="translate(0 ${n(14 * scale)})">${body}${base}</g><g fill="${paint}">${body}${base}</g>`;
}

/** Rolling ground from the left edge to the right, filled to the bottom of the canvas. */
export function hills(c, y, amplitude, paint, seed = 1) {
  const r = rng(seed);
  const p1 = r() * 6.28, p2 = r() * 6.28, f1 = 1.2 + r() * 1.2, f2 = 2.6 + r() * 2;
  const steps = 64;
  let d = "";
  for (let i = 0; i <= steps; i++) {
    const t = i / steps;
    const yy = y + amplitude * (Math.sin(t * f1 * 6.28 + p1) * 0.62 + Math.sin(t * f2 * 6.28 + p2) * 0.38);
    d += `${i === 0 ? "M" : "L"}${n(t * c.w)} ${n(yy)} `;
  }
  return `<path d="${d}L${c.w} ${c.h} L0 ${c.h} Z" fill="${paint}"/>`;
}

/** Jagged mountain range across the canvas. */
export function range(c, y, height, paint, seed = 1, peaks = 7) {
  const r = rng(seed);
  let d = `M0 ${n(y)} `;
  for (let i = 0; i < peaks; i++) {
    const x0 = (i / peaks) * c.w, x1 = ((i + 0.5) / peaks) * c.w + (r() - 0.5) * 40;
    d += `L${n(x0)} ${n(y - height * 0.15 * r())} L${n(x1)} ${n(y - height * (0.55 + r() * 0.45))} `;
  }
  return `<path d="${d}L${c.w} ${n(y)} L${c.w} ${c.h} L0 ${c.h} Z" fill="${paint}"/>`;
}

export function pine(x, y, s, paint, trunk = "#5B3A1E") {
  return `<g transform="translate(${x} ${y}) scale(${s})"><rect x="-7" y="-20" width="14" height="24" fill="${trunk}"/>` +
    `<path d="M0 -150 L44 -84 L22 -84 L56 -40 L28 -40 L64 -14 L-64 -14 L-28 -40 L-56 -40 L-22 -84 L-44 -84 Z" fill="${paint}"/></g>`;
}

export function roundTree(x, y, s, paint, trunk = "#6B4423", shade = "#000000") {
  return `<g transform="translate(${x} ${y}) scale(${s})"><rect x="-9" y="-70" width="18" height="74" rx="6" fill="${trunk}"/>` +
    `<circle cx="0" cy="-110" r="62" fill="${paint}"/><circle cx="-44" cy="-78" r="40" fill="${paint}"/><circle cx="46" cy="-80" r="42" fill="${paint}"/>` +
    `<circle cx="22" cy="-96" r="44" fill="${shade}" opacity="0.08"/></g>`;
}

/** A simple standing figure: head and body, feet at (x, y). */
export function kid(x, y, s, paint, { arm = "" } = {}) {
  return `<g transform="translate(${x} ${y}) scale(${s})" fill="${paint}"><circle cx="0" cy="-92" r="17"/>` +
    `<path d="M-15 -72 h30 l8 72 h-46 z"/>${arm}</g>`;
}

export function flower(x, y, s, petal, center = "#FFD84D", stem = "#2E8B57") {
  let petals = "";
  for (let i = 0; i < 6; i++) petals += `<ellipse cx="0" cy="-17" rx="10" ry="16" transform="rotate(${i * 60})"/>`;
  return `<g transform="translate(${x} ${y}) scale(${s})"><path d="M0 0 L0 90" stroke="${stem}" stroke-width="7" stroke-linecap="round"/>` +
    `<path d="M0 60 C 20 40, 40 46, 44 58 C 30 68, 12 68, 0 60 Z" fill="${stem}"/><g fill="${petal}">${petals}</g><circle r="10" fill="${center}"/></g>`;
}

export function sparkle(x, y, s, paint = "#FFFFFF", opacity = 1) {
  return `<path transform="translate(${x} ${y}) scale(${s})" d="M0 -20 C 3 -6, 6 -3, 20 0 C 6 3, 3 6, 0 20 C -3 6, -6 3, -20 0 C -6 -3, -3 -6, 0 -20 Z" fill="${paint}" opacity="${opacity}"/>`;
}

export function star5(x, y, r, paint) {
  let d = "";
  for (let i = 0; i < 10; i++) {
    const a = -Math.PI / 2 + (i * Math.PI) / 5, rr = i % 2 === 0 ? r : r * 0.45;
    d += `${i === 0 ? "M" : "L"}${n(x + Math.cos(a) * rr)} ${n(y + Math.sin(a) * rr)} `;
  }
  return `<path d="${d}Z" fill="${paint}"/>`;
}

export function bird(x, y, s, paint) {
  return `<path transform="translate(${x} ${y}) scale(${s})" d="M-30 0 C -20 -16, -8 -16, 0 0 C 8 -16, 20 -16, 30 0" fill="none" stroke="${paint}" stroke-width="6" stroke-linecap="round"/>`;
}

export function bunting(x1, y, x2, colors, sag = 40) {
  const count = Math.max(4, Math.round((x2 - x1) / 70));
  let flags = "";
  for (let i = 0; i < count; i++) {
    const t = (i + 0.5) / count, x = x1 + (x2 - x1) * t, yy = y + sag * 4 * t * (1 - t);
    flags += `<path d="M${n(x - 22)} ${n(yy)} L${n(x + 22)} ${n(yy)} L${n(x)} ${n(yy + 46)} Z" fill="${colors[i % colors.length]}"/>`;
  }
  return `<path d="M${x1} ${y} Q ${(x1 + x2) / 2} ${y + sag * 2} ${x2} ${y}" fill="none" stroke="#FFFFFF" stroke-width="4" opacity="0.9"/>${flags}`;
}

export const grainDefs =
  `<filter id="grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="7"/>` +
  `<feColorMatrix values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  0 0 0 0.06 0"/></filter>`;

const escapeText = (text) => text.replace(/&/g, "&amp;").replace(/</g, "&lt;");

/** Font size at which the longest line fits `width`, starting from `size`. */
function fit(lines, size, width) {
  const longest = Math.max(...lines.map((line) => line.length));
  return Math.min(size, Math.floor(width / (longest * 0.58)));
}

/** Poster title: the title's lines stacked above a small tagline, at the bottom left of an 800x1200 poster. */
/**
 * Baseline of a poster's tagline, on the 800x1200 canvas. A poster's title block has to fit one band: below the
 * middle three eighths, which a landscape Continue Watching card crops to, and above the bottom sixth, where the
 * app lays a rating chip and a progress bar.
 */
export const POSTER_TAG_Y = 1001;

/** Title and tagline for an 800x1200 poster, at most two lines, set in that band. */
export function posterTitle(title, tagline, { ink = "#FFFFFF", sub = ink, size = 72 } = {}) {
  const lines = title.split("\n");
  const fontSize = fit(lines, size, 680);
  const tagY = POSTER_TAG_Y, lastY = tagY - 40;
  const text = lines.map((line, i) =>
    `<text x="62" y="${lastY - (lines.length - 1 - i) * fontSize * 1.03}" font-family="${FONT}" font-size="${fontSize}" font-weight="700" fill="${ink}" letter-spacing="-1">${escapeText(line)}</text>`).join("");
  const tag = tagline
    ? `<text x="64" y="${tagY}" font-family="${FONT}" font-size="24" fill="${sub}" opacity="0.85" letter-spacing="3">${escapeText(tagline.toUpperCase())}</text>`
    : "";
  return text + tag;
}

/** Title for a wide 1600x900 video thumbnail: large stacked lines at the left. */
export function wideTitle(title, kicker, { ink = "#FFFFFF", sub = ink, size = 118 } = {}) {
  const lines = title.split("\n");
  const fontSize = fit(lines, size, 700);
  const height = lines.length * fontSize * 1.04;
  const top = 470 - height / 2 + fontSize * 0.8;
  const text = lines.map((line, i) =>
    `<text x="84" y="${n(top + i * fontSize * 1.04)}" font-family="${FONT}" font-size="${fontSize}" font-weight="700" fill="${ink}" letter-spacing="-1.5">${escapeText(line)}</text>`).join("");
  const tag = kicker
    ? `<text x="88" y="${n(top - fontSize * 0.8 - 26)}" font-family="${FONT}" font-size="34" fill="${sub}" opacity="0.9" letter-spacing="4">${escapeText(kicker.toUpperCase())}</text>`
    : "";
  return tag + text;
}
