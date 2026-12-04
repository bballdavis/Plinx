#!/usr/bin/env node
// Frames each raw sample-library capture for the App Store, at the capture's own pixel size (which is the size
// App Store Connect expects for that device): a wall of the sample library's own drawings behind, a headline and a
// tag line above, and the capture inside a drawn device.
//
//   node scripts/release/frame_demo_screenshots.mjs <captures folder> <output folder>
//
// Captures are the numbered PNGs of scripts/capture_demo_screenshots.sh. A capture without a caption in
// app_store_captions.json is skipped, which is how the set stays within the ten images App Store Connect takes.
// A caption with a `callout` enlarges the control its capture recorded (the `<NN>-<name>.json` beside the PNG).
// Output is opaque PNG: App Store Connect rejects alpha. Text is set in the system rounded face, so this runs on
// macOS with Xcode's command-line tools.

import {promises as fs} from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

import {acceptedSize} from './app_store_sizes.mjs';
import {BRAND, callout, compose, device, fit, posterWall, shadow, sharp, svg, text} from './frame_kit.mjs';

const scriptDirectory = path.dirname(fileURLToPath(import.meta.url));
const [input, output] = process.argv.slice(2);
if (!input || !output) {
  console.error('Usage: frame_demo_screenshots.mjs <captures folder> <output folder>');
  process.exit(2);
}
const captions = JSON.parse(await fs.readFile(path.join(scriptDirectory, 'app_store_captions.json'), 'utf8'));

// How each device is drawn: bezel and corner radius as fractions of its width, and the widest it may be on the canvas.
const DEVICES = {
  'iPhone 6.9"': {bezel: 0.026, radius: 0.158, island: true, widest: 0.73},
  'iPhone Duo, outer display': {bezel: 0.03, radius: 0.12, widest: 0.72},
  'iPad 13"': {bezel: 0.02, radius: 0.036, widest: 0.84},
  'iPhone Duo, inner display': {bezel: 0.018, radius: 0.04, widest: 0.84},
};
const GENERIC = {bezel: 0.024, radius: 0.06, widest: 0.76};

const captureName = (file) => file.replace(/^\d+-/, '').replace(/\.png$/, '');
const headLines = (caption, portrait) => (portrait ? caption.head : [caption.head.join(' ')]);
const files = (await fs.readdir(input)).filter((name) => name.endsWith('.png') && captions[captureName(name)]).sort();
if (files.length === 0) {
  console.error(`No captioned captures found in ${input}`);
  process.exit(1);
}

// One headline size for the whole set: the largest at which the longest headline still fits.
const headSizes = new Map();
async function headlineSize(W, H) {
  const key = `${W}x${H}`;
  if (!headSizes.has(key)) {
    const u = Math.min(W, H / 2);
    let size = Math.round(u * 0.13);
    for (const file of files) {
      size = Math.min(size, (await fit(headLines(captions[captureName(file)], H > W), {size, weight: 0.62}, W * 0.86)).size);
    }
    headSizes.set(key, size);
  }
  return headSizes.get(key);
}

await fs.mkdir(output, {recursive: true});
let index = 0;
for (const file of files) {
  const name = captureName(file);
  const caption = captions[name];
  index += 1;
  const capture = path.join(input, file);
  const {width: W, height: H} = await sharp(capture).metadata();
  const accepted = acceptedSize(W, H);
  const profile = DEVICES[accepted?.device] ?? GENERIC;
  const portrait = H > W;
  // Type and spacing are sized by `u`: the width of a tall phone, half the height of anything squatter.
  const u = Math.min(W, H / 2);

  // Header: the headline (stacked on a portrait canvas, one line on a landscape one) and the tag line in a pill.
  const lines = headLines(caption, portrait);
  const headSize = await headlineSize(W, H);
  const head = await Promise.all(lines.map((line) => text([line], {size: headSize, weight: 0.62})));
  const tag = await fit([caption.sub], {size: Math.round(u * 0.035), weight: 0.4, color: BRAND.charcoal, tracking: 0}, W * 0.8);
  const step = Math.round(headSize * 1.05), headTop = Math.round(u * (portrait ? 0.136 : 0.11));
  const pillH = Math.round(u * 0.073), pillW = tag.w + Math.round(u * 0.03), pillTop = headTop + step * lines.length + Math.round(u * 0.03);
  const pill = await sharp(svg(pillW, pillH, `<defs><linearGradient id="p" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${BRAND.lime}"/><stop offset="1" stop-color="#6FD3A0"/></linearGradient></defs><rect width="${pillW}" height="${pillH}" rx="${pillH / 2}" fill="url(#p)"/>`))
    .composite([{input: tag.buf, left: Math.round((pillW - tag.w) / 2), top: Math.round((pillH - tag.h) / 2) + 2}]).png().toBuffer();
  const headerBottom = pillTop + pillH;

  // The device fills what is left, whole, with a little air under it.
  const deviceTop = headerBottom + Math.round(u * 0.055), room = H - deviceTop - Math.round(u * 0.035);
  let deviceW = Math.round(W * profile.widest);
  for (let pass = 0; pass < 3; pass++) {
    const edge = Math.round(deviceW * profile.bezel), tall = (deviceW - 2 * edge) * H / W + 2 * edge;
    if (tall > room) deviceW = Math.floor(deviceW * room / tall);
  }
  const drawn = await device(capture, deviceW, profile);
  const placed = {...drawn, left: Math.round((W - drawn.w) / 2), top: deviceTop};
  const dark = await shadow(drawn.buf, {blur: 90, opacity: 0.9}), glow = await shadow(drawn.buf, {blur: 50, opacity: 0.22, color: BRAND.lime});

  // Background: a different part of the wall for each frame, dark behind the header and dimmed elsewhere.
  const {turned, width: wallW, height: wallH, slack} = await posterWall(W, H, u);
  const shiftX = Math.round(((index * 3) % 5 - 2) / 2 * slack * 0.9), shiftY = Math.round(((index * 2) % 5 - 2) / 2 * slack * 0.9);
  const backdrop = await sharp(turned).extract({left: Math.round((wallW - W) / 2) + shiftX, top: Math.round((wallH - H) / 2) + shiftY, width: W, height: H}).png().toBuffer();
  const header = headerBottom / H;
  const scrim = svg(W, H, `<defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="${BRAND.shell}" stop-opacity="0.96"/><stop offset="${header.toFixed(3)}" stop-color="${BRAND.shell}" stop-opacity="0.9"/>
    <stop offset="${Math.min(0.7, header + 0.16).toFixed(3)}" stop-color="${BRAND.shell}" stop-opacity="0.5"/><stop offset="0.82" stop-color="${BRAND.shell}" stop-opacity="0.42"/>
    <stop offset="1" stop-color="${BRAND.shell}" stop-opacity="0.8"/></linearGradient>
    <radialGradient id="t" cx="0.5" cy="0.1" r="0.6"><stop offset="0" stop-color="${BRAND.teal}" stop-opacity="0.35"/><stop offset="1" stop-color="${BRAND.teal}" stop-opacity="0"/></radialGradient></defs>
    <rect width="${W}" height="${H}" fill="url(#s)"/><rect width="${W}" height="${H}" fill="url(#t)"/>`);
  const base = await sharp(backdrop).composite([{input: scrim}]).png().toBuffer();

  const layers = [
    ...head.map((line, i) => ({input: line.buf, left: (W - line.w) / 2, top: headTop + step * i - line.pad})),
    {input: pill, left: (W - pillW) / 2, top: pillTop},
    {input: dark.buf, left: placed.left - dark.pad, top: placed.top - dark.pad + 60}, {input: glow.buf, left: placed.left - glow.pad, top: placed.top - glow.pad},
    {input: drawn.buf, left: placed.left, top: placed.top},
  ];
  if (caption.callout) {
    const note = capture.replace(/\.png$/, '.json');
    const area = await fs.readFile(note, 'utf8').then((raw) => JSON.parse(raw).highlight, () => null);
    if (area) layers.push(...await callout(capture, area, caption.callout, placed, W));
    else console.log(`  ${file}: no recorded control, so no callout`);
  }
  const target = path.join(output, `${String(index).padStart(2, '0')}-${name}.png`);
  await compose(W, H, base, layers, target);
  console.log(`${path.basename(target)}  ${W}x${H}  ${accepted?.device ?? 'NOT an accepted App Store size'}`);
}
