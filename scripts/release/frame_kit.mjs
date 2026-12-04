// Drawing helpers for the App Store caption frames and the documentation site's art: rounded-face text, a device
// around a capture, soft shadows, the wall of sample drawings, a control lifted off a capture, and layering that
// tolerates pieces hanging off the canvas.

import {createRequire} from 'node:module';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {existsSync, mkdtempSync, readFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

import {discoverScenes} from '../demo-art/scenes-discover.mjs';
import {libraryScenes} from '../demo-art/scenes-library.mjs';

const scriptDirectory = path.dirname(fileURLToPath(import.meta.url));
export const repositoryRoot = path.resolve(scriptDirectory, '../..');
export const sharp = createRequire(path.join(repositoryRoot, 'website/package.json'))('sharp');

/** Brand colors, from assets/branding/brand-manifest.json. */
export const BRAND = JSON.parse(readFileSync(path.join(repositoryRoot, 'assets/branding/brand-manifest.json'), 'utf8')).palette;

export const svg = (w, h, body) => Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}">${body}</svg>`);

// The text renderer is built once per version of its source, outside the repository.
let textTool;
function textRenderer() {
  if (textTool) return textTool;
  const source = path.join(scriptDirectory, 'frame_text.swift');
  const version = createHash('sha256').update(readFileSync(source)).digest('hex').slice(0, 12);
  const tool = path.join(os.tmpdir(), `plinx-frame-text-${version}`);
  if (!existsSync(tool)) execFileSync('xcrun', ['swiftc', '-O', source, '-o', tool], {stdio: ['ignore', 'ignore', 'inherit']});
  return (textTool = tool);
}
const scratch = mkdtempSync(path.join(os.tmpdir(), 'plinx-frames-'));
let textCount = 0;

/**
 * Lines of text as a transparent PNG. A line is a string, or spans of `{t, color}`. `gradient` is two colors
 * laid left to right across the text. Returns the image, its size, its padding and the font size used.
 */
export async function text(lines, {size, weight = 0.56, color = '#FFFFFF', tracking = -size * 0.02, lineHeight = 1.06, align = 'center', gradient = null} = {}) {
  const spec = {size, weight, tracking, lineHeight, align, lines: lines.map((line) => (typeof line === 'string' ? [{t: line, color}] : line))};
  const file = path.join(scratch, `text-${textCount++}.png`);
  execFileSync(textRenderer(), [file, JSON.stringify(spec)]);
  let buf = await sharp(file).png().toBuffer();
  const {width, height} = await sharp(buf).metadata();
  if (gradient) {
    const fill = svg(width, height, `<defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="0.35"><stop offset="0" stop-color="${gradient[0]}"/><stop offset="1" stop-color="${gradient[1]}"/></linearGradient></defs><rect width="100%" height="100%" fill="url(#g)"/>`);
    buf = await sharp(fill).composite([{input: buf, blend: 'dest-in'}]).png().toBuffer();
  }
  return {buf, w: width, h: height, pad: Math.round(size * 0.25), size};
}

/** `text`, set smaller, in one size for all its lines, when its ink would be wider than `maxWidth`. */
export async function fit(lines, options, maxWidth) {
  const first = await text(lines, options);
  const ink = first.w - 2 * first.pad;
  return ink <= maxWidth ? first : text(lines, {...options, size: Math.floor(options.size * maxWidth / ink), tracking: undefined});
}

/**
 * A device drawn around a capture. `width` is the outer width; `bezel` and `radius` are fractions of it, and
 * `island` adds a phone's sensor pill. Returns the image, its size and where the screen sits inside it.
 */
export async function device(capture, width, {bezel = 0.026, radius = 0.158, island = false} = {}) {
  const meta = await sharp(capture).metadata();
  const edge = Math.round(width * bezel);
  const screenW = width - 2 * edge, screenH = Math.round(screenW * meta.height / meta.width);
  const height = screenH + 2 * edge;
  const outer = Math.round(width * radius), inner = Math.max(0, outer - edge);
  const body = svg(width, height, `<defs><linearGradient id="t" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#6B7A72"/><stop offset="0.25" stop-color="#232C27"/><stop offset="0.7" stop-color="#1A211D"/><stop offset="1" stop-color="#55635B"/></linearGradient></defs>
    <rect width="${width}" height="${height}" rx="${outer}" fill="url(#t)"/><rect x="5" y="5" width="${width - 10}" height="${height - 10}" rx="${outer - 5}" fill="#030504"/>`);
  const mask = svg(screenW, screenH, `<rect width="${screenW}" height="${screenH}" rx="${inner}"/>`);
  const screen = await sharp(capture).resize(screenW, screenH).composite([{input: mask, blend: 'dest-in'}]).png().toBuffer();
  const layers = [{input: screen, left: edge, top: edge}];
  if (island) {
    const w = Math.round(screenW * 0.285), h = Math.round(screenW * 0.083);
    layers.push({input: svg(w, h, `<rect width="${w}" height="${h}" rx="${h / 2}" fill="#000"/>`), left: Math.round((width - w) / 2), top: edge + Math.round(screenW * 0.028)});
  }
  return {buf: await sharp(body).composite(layers).png().toBuffer(), w: width, h: height, edge, scale: screenW / meta.width};
}

/** The blurred silhouette of an image, as a shadow or a glow, with `pad` extra pixels on every side. */
export async function shadow(buf, {blur = 60, opacity = 0.6, color = '#000000'} = {}) {
  const {width, height} = await sharp(buf).metadata();
  // Blurred at a quarter of the size. Each step is its own pipeline: sharp resizes, extends and blurs before it
  // extracts or joins a channel, whatever order the calls are written in.
  const k = 4, pad = Math.ceil(blur * 3 / k) * k, p = pad / k;
  const smallW = Math.round(width / k), smallH = Math.round(height / k);
  const silhouette = await sharp(buf).ensureAlpha().extractChannel('alpha').png().toBuffer();
  const padded = await sharp(silhouette).resize(smallW, smallH).extend({top: p, bottom: p, left: p, right: p, background: '#000000'}).png().toBuffer();
  const alpha = await sharp(padded).blur(blur / k).linear(opacity, 0).toColourspace('b-w').png().toBuffer();
  const w = smallW + 2 * p, h = smallH + 2 * p;
  const small = await sharp({create: {width: w, height: h, channels: 3, background: color}}).joinChannel(alpha).png().toBuffer();
  return {buf: await sharp(small).resize(w * k, h * k).png().toBuffer(), pad};
}

/** An image file cropped to cover w by h, with rounded corners. */
export const rounded = (file, w, h, r) => sharp(file).resize(w, h, {fit: 'cover'})
  .composite([{input: svg(w, h, `<rect width="${w}" height="${h}" rx="${r}"/>`), blend: 'dest-in'}]).png().toBuffer();

// The wall shows only drawings that are original to Plinx: no open-movie stills, rating cards or channel pictures.
const POSTERS = path.join(repositoryRoot, 'PlinxApp/Resources/DemoMedia/Artwork/poster');
const wallPosters = [...libraryScenes, ...discoverScenes].map((scene) => path.join(POSTERS, `${scene.id}.jpg`)).filter((file) => existsSync(file));
const TILT = -11;

/** The tilted poster grid for one canvas size, larger than the canvas so each frame can show a different part. */
const walls = new Map();
export async function posterWall(W, H, u) {
  if (wallPosters.length === 0) throw new Error(`No sample posters in ${POSTERS}; run scripts/demo-art/generate.mjs first.`);
  const key = `${W}x${H}`;
  if (walls.has(key)) return walls.get(key);
  const cellW = Math.round(u * 0.25), cellH = Math.round(cellW * 1.5), gap = Math.round(u * 0.02), slack = Math.round(u * 0.3);
  const a = Math.abs(TILT) * Math.PI / 180;
  const needW = W * Math.cos(a) + H * Math.sin(a) + 2 * slack, needH = W * Math.sin(a) + H * Math.cos(a) + 2 * slack;
  const cols = Math.ceil(needW / (cellW + gap)) + 1, rows = Math.ceil(needH / (cellH + gap)) + 2;
  const cells = await Promise.all(wallPosters.map((file) => rounded(file, cellW, cellH, Math.round(cellW * 0.1))));
  const layers = [];
  for (let c = 0; c < cols; c++) {
    for (let r = 0; r < rows; r++) {
      // Alternate columns sit half a cell lower, and the order never puts a drawing beside itself.
      layers.push({input: cells[(c * 7 + r * 3 + c * r) % cells.length], left: c * (cellW + gap), top: Math.round(r * (cellH + gap) - (c % 2 ? (cellH + gap) / 2 : 0))});
    }
  }
  const gridW = cols * (cellW + gap), gridH = rows * (cellH + gap);
  const visible = [];
  for (const layer of layers) {
    if (layer.top >= gridH || layer.top + cellH <= 0) continue;
    const y0 = Math.max(0, -layer.top), y1 = Math.min(cellH, gridH - layer.top);
    const piece = y0 === 0 && y1 === cellH ? layer.input : await sharp(layer.input).extract({left: 0, top: y0, width: cellW, height: y1 - y0}).png().toBuffer();
    visible.push({input: piece, left: layer.left, top: layer.top + y0});
  }
  const grid = await sharp({create: {width: gridW, height: gridH, channels: 3, background: BRAND.shell}}).composite(visible).png().toBuffer();
  const turned = await sharp(grid).rotate(TILT, {background: BRAND.shell}).png().toBuffer();
  const meta = await sharp(turned).metadata();
  const built = {turned, width: meta.width, height: meta.height, slack};
  walls.set(key, built);
  return built;
}

/** A capture's key control, lifted off the device and enlarged where it sits. */
export async function callout(capture, area, options, placed, W) {
  const meta = await sharp(capture).metadata();
  const [padX, padY] = options.pad ?? [0, 0];
  const left = Math.max(0, Math.round((area.x - padX) * meta.width)), top = Math.max(0, Math.round(area.y * meta.height - padY * meta.width));
  const width = Math.min(meta.width - left, Math.round((area.w + 2 * padX) * meta.width));
  const height = Math.min(meta.height - top, Math.round(area.h * meta.height + 2 * padY * meta.width));
  const k = placed.scale * (options.grow ?? 1.15);
  const w = Math.round(width * k), h = Math.round(height * k), r = Math.round(Math.min(h / 2, h * (options.radius ?? 0.25)));
  const crop = await sharp(capture).extract({left, top, width, height}).resize(w, h).png().toBuffer();
  const card = await sharp(crop).composite([
    {input: svg(w, h, `<rect width="${w}" height="${h}" rx="${r}"/>`), blend: 'dest-in'},
    {input: svg(w, h, `<rect x="2" y="2" width="${w - 4}" height="${h - 4}" rx="${r - 2}" fill="none" stroke="#FFFFFF" stroke-opacity="0.28" stroke-width="4"/>`)},
  ]).png().toBuffer();
  // Centred on the control's own place on the device, and kept inside the canvas.
  const centerX = placed.left + placed.edge + (left + width / 2) * placed.scale, centerY = placed.top + placed.edge + (top + height / 2) * placed.scale;
  const margin = Math.round(W * 0.025);
  const x = Math.min(W - margin - w, Math.max(margin, centerX - w / 2)), y = centerY - h / 2;
  const dark = await shadow(card, {blur: 46, opacity: 0.8}), glow = await shadow(card, {blur: 34, opacity: 0.45, color: BRAND.lime});
  return [{input: dark.buf, left: x - dark.pad, top: y - dark.pad + 36}, {input: glow.buf, left: x - glow.pad, top: y - glow.pad}, {input: card, left: x, top: y}];
}

/** `layers` cut down to what shows on a W by H canvas: a layer may hang off the canvas, and sharp takes none that does. */
export async function visibleLayers(W, H, layers) {
  const placed = [];
  for (const layer of layers) {
    if (!layer) continue;
    const {width, height} = await sharp(layer.input).metadata();
    const left = Math.round(layer.left), top = Math.round(layer.top);
    const x0 = Math.max(0, -left), y0 = Math.max(0, -top), x1 = Math.min(width, W - left), y1 = Math.min(height, H - top);
    if (x1 <= x0 || y1 <= y0) continue;
    const whole = x0 === 0 && y0 === 0 && x1 === width && y1 === height;
    const input = whole ? layer.input : await sharp(layer.input).extract({left: x0, top: y0, width: x1 - x0, height: y1 - y0}).png().toBuffer();
    placed.push({input, left: left + x0, top: top + y0});
  }
  return placed;
}

/** Lays `layers` over `base` and writes an opaque PNG. */
export async function compose(W, H, base, layers, file) {
  await sharp(base).composite(await visibleLayers(W, H, layers)).flatten({background: BRAND.shell}).removeAlpha().png({compressionLevel: 9}).toFile(file);
}
