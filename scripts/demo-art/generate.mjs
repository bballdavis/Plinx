#!/usr/bin/env node
// Draws the sample library's artwork into PlinxApp/Resources/DemoMedia/Artwork.
//
//   node scripts/demo-art/generate.mjs                  write every image
//   node scripts/demo-art/generate.mjs --sheet <dir>    also write contact sheets for review
//   node scripts/demo-art/generate.mjs --only id,id     limit to some ids (for iterating on a drawing)
//
// Text is set in a rounded system font of the Mac that runs this, so output is not byte-stable across
// machines. The committed images are the source of truth; rerun this only to change the artwork.

import {createRequire} from 'node:module';
import {promises as fs} from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

import {FONT, POSTER_TAG_Y, grainDefs, gradient, posterTitle, wideTitle} from './kit.mjs';
import {scenes} from './scenes.mjs';
import {films} from './films.mjs';
import {channels, ratingSamples} from './badges.mjs';

const scriptDirectory = path.dirname(fileURLToPath(import.meta.url));
const repositoryRoot = path.resolve(scriptDirectory, '../..');
const require = createRequire(path.join(repositoryRoot, 'website/package.json'));
const sharp = require('sharp');

const outputRoot = path.join(repositoryRoot, 'PlinxApp/Resources/DemoMedia/Artwork');
const argument = (name) => {
  const index = process.argv.indexOf(name);
  return index === -1 ? undefined : process.argv[index + 1];
};
const sheetDirectory = argument('--sheet');
const only = argument('--only')?.split(',');

const POSTER = {w: 800, h: 1200, gy: 830, fx: 0, fy: 130, fs: 1, portrait: true};
const WIDE = {w: 1600, h: 900, gy: 750, fx: 770, fy: 50, fs: 1, portrait: false};

const layer = (value, c) => (typeof value === 'function' ? value(c) : value ?? '');

function sceneSVG(scene, c, {titled = false} = {}) {
  const scrim = scene.scrim ?? '#06121A';
  const ink = scene.ink ?? '#FFFFFF';
  const sub = scene.sub ?? ink;
  let overlay = '';
  let scrimDefs = '';
  if (c.portrait) {
    scrimDefs = gradient('scrim', [[0, scrim, 0], [0.55, scrim, 0.72], [1, scrim, 0.92]]);
    overlay = `<rect y="640" width="${c.w}" height="560" fill="url(#scrim)"/>${posterTitle(scene.title, scene.tagline, {ink, sub})}`;
  } else if (titled) {
    scrimDefs = gradient('scrim', [[0, scrim, 0.9], [0.6, scrim, 0.55], [1, scrim, 0]], {x2: 1, y2: 0});
    overlay = `<rect width="940" height="${c.h}" fill="url(#scrim)"/>${wideTitle(scene.title, scene.kicker, {ink, sub})}`;
  }
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${c.w}" height="${c.h}" viewBox="0 0 ${c.w} ${c.h}">` +
    `<defs>${grainDefs}${scrimDefs}${layer(scene.defs, c)}</defs>` +
    layer(scene.back, c) +
    `<g transform="translate(${c.fx} ${c.fy}) scale(${c.fs})">${layer(scene.focal, c)}</g>` +
    layer(scene.front, c) + overlay +
    `<rect width="${c.w}" height="${c.h}" filter="url(#grain)"/></svg>`;
}

const jpeg = (image, quality) => image.flatten({background: '#000000'}).jpeg({quality, mozjpeg: true}).toBuffer();

async function renderScene(scene) {
  const poster = await jpeg(sharp(Buffer.from(sceneSVG(scene, POSTER))).resize(600, 900), 84);
  const backdrop = await jpeg(sharp(Buffer.from(sceneSVG(scene, WIDE))).resize(1280, 720), 80);
  // A video's thumbnail carries its title, as a video thumbnail does; its backdrop stays clean for the app's own text.
  const thumb = scene.thumbnail
    ? await jpeg(sharp(Buffer.from(sceneSVG(scene, WIDE, {titled: true}))).resize(1280, 720), 80)
    : undefined;
  return {poster, backdrop, thumb};
}

/** An open film's poster: its key art across the top, fading into a panel with a title set here. */
async function renderFilm(film) {
  const source = path.join(scriptDirectory, 'sources/blender', film.source);
  const trimmed = await sharp(source).trim({background: '#000000', threshold: 24}).toBuffer();
  const {width, height} = await sharp(trimmed).metadata();
  const crop = async (w, h, focusX) => {
    const scale = Math.max(w / width, h / height);
    const cropW = Math.min(width, Math.round(w / scale)), cropH = Math.min(height, Math.round(h / scale));
    const left = Math.max(0, Math.min(width - cropW, Math.round(width * focusX - cropW / 2)));
    const top = Math.round((height - cropH) / 2);
    return sharp(trimmed).extract({left, top, width: cropW, height: cropH}).resize(w, h).png().toBuffer();
  };
  const art = await crop(800, 880, film.focus);
  const overlay = `<svg xmlns="http://www.w3.org/2000/svg" width="800" height="1200"><defs>` +
    gradient('fade', [[0, film.panel, 0], [0.7, film.panel, 1]]) + `</defs>` +
    `<rect y="560" width="800" height="330" fill="url(#fade)"/><rect y="880" width="800" height="320" fill="${film.panel}"/>` +
    posterTitle(film.title, 'A Blender Studio open movie', {ink: film.ink, sub: film.sub}) +
    `<text x="64" y="${POSTER_TAG_Y + 36}" font-family="${FONT}" font-size="17" fill="${film.sub}" opacity="0.7">${film.credit}</text></svg>`;
  const composed = await sharp({create: {width: 800, height: 1200, channels: 3, background: film.panel}})
    .composite([{input: art, left: 0, top: 0}, {input: Buffer.from(overlay), left: 0, top: 0}])
    .png().toBuffer();
  const poster = await jpeg(sharp(composed).resize(600, 900), 86);
  const backdrop = await jpeg(sharp(await crop(1280, 720, film.wideFocus ?? 0.5)), 82);
  return {poster, backdrop};
}

async function emit(kind, id, data) {
  const destination = path.join(outputRoot, kind, `${id}.jpg`);
  await fs.mkdir(path.dirname(destination), {recursive: true});
  await fs.writeFile(destination, data);
}

async function sheet(name, images, {cardW, cardH, columns, radius}) {
  if (!sheetDirectory || images.length === 0) return;
  const gap = 28, pad = 40;
  const rows = Math.ceil(images.length / columns);
  const mask = Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${cardW}" height="${cardH}"><rect width="${cardW}" height="${cardH}" rx="${radius}"/></svg>`);
  const cards = await Promise.all(images.map((image) =>
    sharp(image).resize(cardW, cardH).composite([{input: mask, blend: 'dest-in'}]).png().toBuffer()));
  await fs.mkdir(sheetDirectory, {recursive: true});
  await sharp({create: {width: pad * 2 + columns * cardW + (columns - 1) * gap, height: pad * 2 + rows * cardH + (rows - 1) * gap, channels: 4, background: '#0B120E'}})
    .composite(cards.map((input, i) => ({input, left: pad + (i % columns) * (cardW + gap), top: pad + Math.floor(i / columns) * (cardH + gap)})))
    .png().toFile(path.join(sheetDirectory, `${name}.png`));
}

const wanted = (id) => !only || only.includes(id);
const posters = [], backdrops = [], squares = [];
let bytes = 0, count = 0;
const write = async (kind, id, data) => { await emit(kind, id, data); bytes += data.length; count += 1; };

for (const scene of scenes.filter((scene) => wanted(scene.id))) {
  const {poster, backdrop, thumb} = await renderScene(scene);
  for (const id of [scene.id, ...(scene.aliases ?? [])]) {
    await write('poster', id, poster);
    await write('backdrop', id, backdrop);
    if (thumb) await write('thumb', id, thumb);
  }
  posters.push(poster);
  backdrops.push(thumb ?? backdrop);
}

for (const film of films.filter((film) => wanted(film.id))) {
  const {poster, backdrop} = await renderFilm(film);
  await write('poster', film.id, poster);
  await write('backdrop', film.id, backdrop);
  posters.push(poster);
  backdrops.push(backdrop);
}

for (const sample of ratingSamples.filter((sample) => wanted(sample.id))) {
  const poster = await jpeg(sharp(Buffer.from(sample.poster)).resize(600, 900), 84);
  const backdrop = await jpeg(sharp(Buffer.from(sample.backdrop)).resize(1280, 720), 80);
  await write('poster', sample.id, poster);
  await write('backdrop', sample.id, backdrop);
  posters.push(poster);
}

for (const channel of channels.filter((channel) => wanted(channel.id))) {
  const square = await jpeg(sharp(Buffer.from(channel.svg)).resize(360, 360), 86);
  await write('square', channel.id, square);
  squares.push(square);
}

await sheet('posters', posters, {cardW: 300, cardH: 450, columns: 8, radius: 26});
await sheet('backdrops', backdrops, {cardW: 480, cardH: 270, columns: 5, radius: 22});
await sheet('squares', squares, {cardW: 180, cardH: 180, columns: 9, radius: 90});

console.log(`Wrote ${count} images, ${(bytes / 1024 / 1024).toFixed(2)} MB, to ${path.relative(repositoryRoot, outputRoot)}`);
