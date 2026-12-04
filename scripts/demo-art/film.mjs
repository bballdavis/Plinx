#!/usr/bin/env node
// Draws "Moonbound", the sample library's own short film: a rocket leaves a camp at dusk, crosses the sky and
// lands on the moon. Thirty seconds that loop, drawn frame by frame with the kit the sample posters use. Its
// sound is sound.mjs.
//
//   node scripts/demo-art/film.mjs --sheet <out.jpg>      a contact sheet, one frame every two seconds
//   node scripts/demo-art/film.mjs --frames <folder>      every frame, as frame-0001.png onward
//
// scripts/release/generate_demo_media.py turns the frames into the bundled clips. Nothing here is downloaded:
// every shape is written below or comes from kit.mjs, the mark is the project's own, and the words are set in the
// system rounded face (so this runs on macOS with Xcode's command-line tools).

import {createRequire} from 'node:module';
import {promises as fs} from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

import {cloud, gradient, hills, kid, radial, rng, sparkle} from './kit.mjs';
import {text as roundedText} from '../release/frame_kit.mjs';

const scriptDirectory = path.dirname(fileURLToPath(import.meta.url));
const repositoryRoot = path.resolve(scriptDirectory, '../..');
const sharp = createRequire(path.join(repositoryRoot, 'website/package.json'))('sharp');

export const FPS = 24, SECONDS = 30, W = 1280, H = 720;
const c = {w: W, h: H};
const NIGHT = '#070B1F';

// ── Timing helpers. Everything periodic divides the thirty seconds, so the film loops without a seam.
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const span = (t, a, b) => clamp((t - a) / (b - a));
const smooth = (x) => x * x * (3 - 2 * x);
const easeIn = (x) => x * x * x;
const easeOut = (x) => 1 - (1 - x) ** 3;
const mix = (a, b, x) => a + (b - a) * x;
const n = (x) => Math.round(x * 100) / 100;
const wave = (t, period, phase = 0) => Math.sin(2 * Math.PI * (t / period + phase));

// ── Pieces.
const defs =
  gradient('dusk', [[0, '#050A1C'], [0.45, '#0B2540'], [0.72, '#146C7C'], [0.9, '#F0A35C'], [1, '#F26B4E']]) +
  gradient('space', [[0, '#050818'], [0.6, '#131E5C'], [1, '#3B2A7A']]) +
  gradient('flame', [[0, '#FFE27A'], [1, '#FF7A45', 0]]) +
  gradient('planet', [[0, '#FFD98A'], [1, '#F08A5D']], {x2: 1, y2: 1}) +
  gradient('tent', [[0, '#FFE49A'], [1, '#FF9F45']]) +
  radial('glow', [[0.55, '#FFF3C9', 0.5], [1, '#FFF3C9', 0]]) +
  radial('moon', [[0, '#FFFBEA'], [0.7, '#F6E3A8'], [1, '#D9BE7C']], {cx: 0.38, cy: 0.34, r: 0.75}) +
  radial('lime', [[0, '#9EEE73', 0.28], [1, '#9EEE73', 0]]) + radial('teal', [[0, '#399E91', 0.42], [1, '#399E91', 0]]);

/** The rocket, nose up, centred on its window. `burn` is the flame's length, 0 to 1. */
function rocket(x, y, scale, turn, burn, t) {
  const flame = burn > 0
    ? `<path d="M-16 34 L0 ${n(40 + 110 * burn * (1 + 0.12 * wave(t, 0.125)))} L16 34 Z" fill="url(#flame)"/><path d="M-8 34 L0 ${n(40 + 60 * burn * (1 + 0.2 * wave(t, 0.1, 0.3)))} L8 34 Z" fill="#FFF6C8" opacity="0.9"/>`
    : '';
  return `<g transform="translate(${n(x)} ${n(y)}) rotate(${n(turn)}) scale(${n(scale)})">${flame}` +
    `<path d="M0 -70 C 30 -38, 30 10, 22 40 L-22 40 C -30 10, -30 -38, 0 -70 Z" fill="#F4F6FF"/>` +
    `<path d="M0 -70 C 14 -55, 22 -40, 26 -22 L-26 -22 C -22 -40, -14 -55, 0 -70 Z" fill="#FF6B5E"/>` +
    `<circle cx="0" cy="0" r="12" fill="#5AC8FA" stroke="#27336B" stroke-width="5"/>` +
    `<path d="M-22 14 L-44 46 L-22 40 Z M22 14 L44 46 L22 40 Z" fill="#FF6B5E"/></g>`;
}

/** Stars that twinkle on periods dividing the film. `dx`, `dy` slide the field, which wraps. */
function starField(seed, count, t, {dx = 0, dy = 0, top = 0, bottom = H, size = 1} = {}) {
  const random = rng(seed);
  let out = '';
  for (let i = 0; i < count; i++) {
    const x0 = random() * W, y0 = top + random() * (bottom - top), r = (0.7 + random() * 1.6) * size;
    const period = [2, 3, 5, 6][Math.floor(random() * 4)], phase = random();
    const x = ((x0 + dx) % W + W) % W, y = top + (((y0 - top + dy) % (bottom - top)) + (bottom - top)) % (bottom - top);
    out += `<circle cx="${n(x)}" cy="${n(y)}" r="${n(r)}" fill="#FFFFFF" opacity="${n(0.45 + 0.4 * (0.5 + 0.5 * wave(t, period, phase)))}"/>`;
  }
  return out;
}

// Words are drawn once, in the face the app uses, and placed as images.
const words = {};
async function loadWords() {
  const set = async (key, body, options) => {
    const drawn = await roundedText([body], options);
    words[key] = {href: `data:image/png;base64,${drawn.buf.toString('base64')}`, w: drawn.w, h: drawn.h, pad: drawn.pad};
  };
  await set('title', 'Moonbound', {size: 104, weight: 0.62, color: '#FFF6D6', align: 'left'});
  await set('kicker', 'A PLINX SAMPLE FILM', {size: 26, weight: 0.4, color: '#FFD9E8', tracking: 4, align: 'left'});
  await set('end', 'An original sample film', {size: 42, weight: 0.56});
  await set('endNote', 'Pause, seek, switch audio and captions, or download it.', {size: 25, weight: 0.3, color: '#9EEE73', tracking: 0});
}
/** A drawn line: `x`, `y` is its top-left ink corner, or its top centre with `centered`. */
function line(key, x, y, opacity, centered = false) {
  const word = words[key];
  return `<image href="${word.href}" x="${n((centered ? x - word.w / 2 : x - word.pad))}" y="${n(y - word.pad)}" width="${word.w}" height="${word.h}" opacity="${n(opacity)}"/>`;
}

// ── Shot 1 and 2: the camp, the countdown, the launch. The camera follows the rocket up.
function camp(t) {
  const launch = span(t, 5.2, 10.8);
  const rise = easeIn(launch);
  const cameraY = 300 * smooth(span(t, 6.4, 10.8));
  const rocketY = 462 - 1500 * rise;
  const burn = clamp(span(t, 4.6, 5.6));
  const shake = launch > 0 && launch < 0.35 ? 2.5 * wave(t, 0.08) : 0;
  const title = smooth(span(t, 0.9, 1.7)) * (1 - smooth(span(t, 4.0, 4.8)));
  // Three lights on the gantry count down.
  const lights = [0, 1, 2].map((i) => {
    const on = t > 2 + i * 0.9 && t < 5.6;
    return `<circle cx="868" cy="${330 + i * 62}" r="8" fill="${on ? '#9EEE73' : '#27455A'}"/>`;
  }).join('');
  // Smoke rolls out from the pad once the engine lights.
  let smoke = '';
  const random = rng(77);
  for (let i = 0; i < 14; i++) {
    const side = random() < 0.5 ? -1 : 1, reach = 60 + random() * 230, size = 26 + random() * 46, delay = random() * 0.25;
    const p = clamp((span(t, 4.8, 9.5) - delay) / (1 - delay));
    if (p <= 0) continue;
    smoke += `<circle cx="${n(920 + side * reach * easeOut(p))}" cy="${n(552 - 30 * easeOut(p) * random())}" r="${n(size * easeOut(p))}" fill="#E8EEF6" opacity="${n(0.75 * (1 - p))}"/>`;
  }
  const push = 1 + 0.045 * smooth(span(t, 0, 5.2));
  const streak = span(t, 2.2, 3.0);
  const shootingStar = streak > 0 && streak < 1
    ? `<path d="M${n(mix(520, 300, streak))} ${n(mix(70, 190, streak))} l46 -25" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round" opacity="${n(Math.sin(Math.PI * streak))}"/>`
    : '';
  return `<g transform="translate(${n(W / 2 + shake)} ${n(H * 0.62 + cameraY)}) scale(${n(push)}) translate(${-W / 2} ${n(-H * 0.62)})">` +
    `<rect x="-80" y="-720" width="${W + 160}" height="1500" fill="url(#dusk)"/>` + shootingStar +
    `<g transform="translate(0 -720)">${starField(11, 150, t, {bottom: 1050})}</g>` +
    hills(c, 520, 26, '#173A4A', 41) +
    // Tents, their lantern light, and two kids with a telescope.
    `<g transform="translate(250 498)"><path d="M0 0 L88 122 L-88 122 Z" fill="url(#tent)"/><path d="M0 34 L26 122 L-26 122 Z" fill="#7A3A1E"/><path d="M0 -26 L0 0" stroke="#FFF1C9" stroke-width="5"/><path d="M0 -26 L34 -16 L0 -6 Z" fill="#F2553D"/></g>` +
    `<g transform="translate(420 528)"><path d="M0 0 L66 92 L-66 92 Z" fill="url(#tent)" opacity="0.92"/><path d="M0 26 L20 92 L-20 92 Z" fill="#7A3A1E"/></g>` +
    `<g fill="#FFE49A" opacity="${n(0.75 + 0.25 * wave(t, 2))}"><circle cx="336" cy="604" r="6"/><circle cx="352" cy="586" r="4"/><circle cx="324" cy="582" r="3"/></g>` +
    kid(600, 622, 0.8, '#0C1030') + kid(652, 622, 0.62, '#0C1030') +
    `<g stroke="#0C1030" stroke-width="5" stroke-linecap="round"><path d="M690 622 L704 568 M718 622 L704 568 M704 622 L704 568"/></g><rect x="680" y="546" width="64" height="16" rx="8" fill="#0C1030" transform="rotate(-32 704 556)"/>` +
    // The pad and its gantry.
    `<rect x="850" y="250" width="12" height="320" fill="#10283A"/><path d="M856 300 L900 300 M856 380 L900 380 M856 460 L900 460" stroke="#10283A" stroke-width="9" stroke-linecap="round"/>${lights}` +
    `<rect x="840" y="566" width="170" height="18" rx="6" fill="#10283A"/>` +
    rocket(920, rocketY, 1.25, 0, burn, t) + smoke +
    hills(c, 606, 7, '#0E2734', 42) + hills(c, 700, 12, '#081B25', 43) +
    `</g>` +
    line('title', 96, 210 - 10 * (1 - title), title) + line('kicker', 100, 326, title * 0.9);
}

// ── Shot 3: the flight. Stars, clouds and a ringed planet slide past a rocket that holds the middle of the frame.
function flight(t) {
  const s = t - 11;
  const drift = s * 1;
  const bob = 10 * wave(t, 2), tilt = 24 + 2.5 * wave(t, 3, 0.2);
  // Leaving the clouds behind in the first seconds.
  const leave = easeIn(span(s, 0, 2.6));
  const clouds = leave < 1
    ? `<g opacity="${n(1 - leave * leave)}">` +
      [[150, 610, 1.5, 0.75], [470, 690, 1.9, 1], [800, 630, 1.4, 0.7], [1090, 700, 2.1, 1.05], [1260, 600, 1.2, 0.6], [-20, 720, 1.8, 0.95]]
        .map(([x, y, size, speed]) => cloud(x - 120 * leave * speed, y + 640 * leave * speed, size, speed > 0.9 ? '#EEF3FF' : '#C8D6FA', speed > 0.9 ? '#B9C8F0' : '#9FB3E6')).join('') + `</g>`
    : '';
  const p = span(s, 1.6, 7.6);
  const planet = `<g transform="translate(${n(mix(1420, -260, p))} ${n(mix(-140, 820, p))}) rotate(-18) scale(1.5)">` +
    `<ellipse rx="190" ry="42" fill="none" stroke="#FFF1C9" stroke-width="14" opacity="0.85"/><circle r="104" fill="url(#planet)"/>` +
    `<path d="M-100 -22 C -40 -6, 40 -6, 100 -22 M-102 18 C -40 34, 40 34, 102 18" fill="none" stroke="#E0703F" stroke-width="10" opacity="0.5"/>` +
    `<path d="M-186 14 A 190 42 0 0 0 186 14" fill="none" stroke="#FFF1C9" stroke-width="14" opacity="0.85"/></g>`;
  // Speed lines along the line of flight.
  let lines = '';
  const random = rng(5);
  for (let i = 0; i < 9; i++) {
    const offset = random(), lane = -420 + random() * 840, length = 60 + random() * 120;
    const along = ((s * 0.9 + offset) % 1) * 1500 - 750;
    lines += `<path d="M${n(lane)} ${n(along)} L${n(lane)} ${n(along + length)}" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round" opacity="0.22"/>`;
  }
  return `<rect width="${W}" height="${H}" fill="url(#space)"/>` +
    starField(31, 110, t, {dx: -drift * 26, dy: drift * 58, size: 0.9}) +
    starField(32, 60, t, {dx: -drift * 52, dy: drift * 116, size: 1.3}) +
    planet + clouds +
    `<g transform="translate(640 ${n(370 + bob)}) rotate(${n(tilt)})">${lines}</g>` +
    rocket(640, 370 + bob, 1.5, tilt, 1, t) +
    starField(33, 16, t, {dx: -drift * 110, dy: drift * 245, size: 2});
}

// ── Shot 4: the moon. The rocket shrinks along its course and plants a flag.
function moonfall(t) {
  const s = t - 19;
  const arrive = easeOut(span(s, 0, 3));
  const moonX = mix(1180, 800, arrive), moonY = mix(-260, 330, arrive), R = 250;
  const p = smooth(span(s, 0.6, 4.6));
  // A curve from the lower left to a point on the moon's left shoulder.
  const landX = moonX - R * 0.62, landY = moonY - R * 0.62;
  const x = mix(mix(-60, 420, p), mix(420, landX, p), p), y = mix(mix(760, 200, p), mix(200, landY, p), p);
  const ahead = Math.min(1, p + 0.02);
  const x2 = mix(mix(-60, 420, ahead), mix(420, landX, ahead), ahead), y2 = mix(mix(760, 200, ahead), mix(200, landY, ahead), ahead);
  const heading = p < 0.98 ? Math.atan2(y2 - y, x2 - x) * 180 / Math.PI + 90 : -45;
  const landed = span(s, 4.6, 5.2);
  const pop = landed > 0 ? 1 + 0.35 * Math.sin(Math.PI * landed) * (1 - landed) : 0;
  const flag = landed > 0
    ? `<g transform="translate(${n(landX + 26)} ${n(landY - 6)}) rotate(-38) scale(${n(pop * smooth(landed))})"><path d="M0 0 L0 -64" stroke="#FFF1C9" stroke-width="5" stroke-linecap="round"/><path d="M0 -64 L44 -52 L0 -40 Z" fill="#9EEE73"/></g>` +
      sparkle(landX - 30, landY - 60, 1.4, '#FFFFFF', (1 - span(s, 5.0, 6.4)) * smooth(landed)) + sparkle(landX + 90, landY - 30, 1, '#FFF3C9', (1 - span(s, 5.2, 6.6)) * smooth(landed))
    : '';
  return `<rect width="${W}" height="${H}" fill="url(#space)"/>` + starField(51, 150, t, {dy: s * 6}) +
    `<circle cx="${n(moonX)}" cy="${n(moonY)}" r="${R * 1.7}" fill="url(#glow)"/><circle cx="${n(moonX)}" cy="${n(moonY)}" r="${R}" fill="url(#moon)"/>` +
    `<g transform="translate(${n(moonX)} ${n(moonY)})"><g fill="#C9AD6B" opacity="0.55"><circle cx="-80" cy="-80" r="42"/><circle cx="86" cy="70" r="58"/><circle cx="62" cy="-112" r="22"/><circle cx="-100" cy="92" r="26"/><circle cx="150" cy="-40" r="16"/><circle cx="-18" cy="184" r="18"/></g>` +
    `<g fill="#D9BE7C" opacity="0.9"><circle cx="-78" cy="-78" r="37"/><circle cx="88" cy="72" r="53"/></g></g>` +
    rocket(x, y, mix(1.3, 0.42, p), heading, 1 - smooth(span(s, 4.0, 4.6)), t) + flag;
}

// ── Shot 5: the end card.
let mark;
async function loadMark() {
  const source = await fs.readFile(path.join(repositoryRoot, 'assets/branding/plinx-lockup-on-dark.svg'));
  mark = `data:image/svg+xml;base64,${source.toString('base64')}`;
}
function endCard(t) {
  const s = t - 26;
  const show = smooth(span(s, 0.3, 1.1));
  return `<rect width="${W}" height="${H}" fill="#0B120E"/><circle cx="${W * 0.2}" cy="${H * 0.15}" r="640" fill="url(#teal)"/><circle cx="${W * 0.9}" cy="${H * 0.8}" r="560" fill="url(#lime)"/>` +
    `<image href="${mark}" x="${(W - 420) / 2}" y="${n(232 - 14 * (1 - show))}" width="420" height="112" opacity="${n(show)}"/>` +
    line('end', W / 2, 384, show, true) + line('endNote', W / 2, 444, show * 0.95, true);
}

// ── The cut. Shots meet through a short dip to night.
const SHOTS = [[0, 11, camp], [11, 19, flight], [19, 26, moonfall], [26, 30, endCard]];
const DIP = 0.4;

/** The frame at time `t` seconds, as SVG. */
export function frameSVG(t) {
  const [start, end, draw] = SHOTS.find(([a, b]) => t >= a && t < b) ?? SHOTS[0];
  const dip = Math.max(1 - span(t, start, start + DIP), span(t, end - DIP, end));
  return `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}"><defs>${defs}</defs>` +
    draw(t) + (dip > 0 ? `<rect width="${W}" height="${H}" fill="${NIGHT}" opacity="${n(smooth(dip))}"/>` : '') + `</svg>`;
}

const render = (t) => sharp(Buffer.from(frameSVG(t)));

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2);
  const value = (flag) => (args.includes(flag) ? args[args.indexOf(flag) + 1] : null);
  await loadMark();
  await loadWords();
  const sheet = value('--sheet'), frames = value('--frames');
  if (sheet) {
    const times = Array.from({length: 15}, (_, i) => i * 2 + 1);
    const tiles = await Promise.all(times.map((t) => render(t).resize(640, 360).png().toBuffer()));
    await sharp({create: {width: 5 * 650 + 10, height: 3 * 370 + 10, channels: 3, background: '#202020'}})
      .composite(tiles.map((input, i) => ({input, left: 10 + (i % 5) * 650, top: 10 + Math.floor(i / 5) * 370}))).jpeg({quality: 88}).toFile(sheet);
    console.log(`Wrote ${sheet}: frames at ${times.join(', ')} s`);
  } else if (frames) {
    await fs.mkdir(frames, {recursive: true});
    const total = FPS * SECONDS;
    for (let i = 0; i < total; i++) {
      await render(i / FPS).png({compressionLevel: 3}).toFile(path.join(frames, `frame-${String(i + 1).padStart(4, '0')}.png`));
    }
    console.log(`Wrote ${total} frames (${W}x${H}, ${FPS} fps) to ${frames}`);
  } else {
    console.error('Usage: film.mjs --sheet <out.jpg> | --frames <folder>');
    process.exit(2);
  }
}
