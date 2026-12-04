#!/usr/bin/env node
// Draws the documentation site's home-page art from the same pieces as the App Store frames: the wall of sample
// drawings, and sample-library captures inside drawn devices.
//
//   node scripts/release/frame_site_art.mjs <iPhone captures folder> <iPad captures folder>
//
// The folders are those of scripts/capture_demo_screenshots.sh. Writes to website/static/home/. The site lays its
// own text over these images, so nothing here has words; a device image is transparent around the device.

import {promises as fs} from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

import {callout, device, posterWall, repositoryRoot, sharp, visibleLayers} from './frame_kit.mjs';

const scriptDirectory = path.dirname(fileURLToPath(import.meta.url));
const [phoneCaptures, tabletCaptures] = process.argv.slice(2);
if (!phoneCaptures || !tabletCaptures) {
  console.error('Usage: frame_site_art.mjs <iPhone captures folder> <iPad captures folder>');
  process.exit(2);
}
const captions = JSON.parse(await fs.readFile(path.join(scriptDirectory, 'app_store_captions.json'), 'utf8'));
const output = path.join(repositoryRoot, 'website/static/home');
await fs.mkdir(output, {recursive: true});

const PHONE = {bezel: 0.026, radius: 0.158, island: true};
const TABLET = {bezel: 0.02, radius: 0.036};

/** The capture named `name` in a folder, whatever number it carries. */
async function capture(folder, name) {
  const file = (await fs.readdir(folder)).find((entry) => entry.replace(/^\d+-/, '') === `${name}.png`);
  if (!file) throw new Error(`No ${name} capture in ${folder}`);
  return path.join(folder, file);
}

/** One device, with its capture's callout when the captions give it one, on a transparent canvas. */
async function deviceImage(folder, name, width, profile, target) {
  const file = await capture(folder, name);
  const drawn = await device(file, width, profile);
  // Room around the device for a callout that is wider than it, and for that callout's glow.
  const margin = Math.round(width * 0.09);
  const W = drawn.w + 2 * margin, H = drawn.h + 2 * margin;
  const layers = [{input: drawn.buf, left: margin, top: margin}];
  const options = captions[name]?.callout;
  if (options) {
    const area = await fs.readFile(file.replace(/\.png$/, '.json'), 'utf8').then((raw) => JSON.parse(raw).highlight, () => null);
    if (area) {
      layers.push(...await callout(file, area, options, {...drawn, left: margin, top: margin}, W));
    }
  }
  await sharp({create: {width: W, height: H, channels: 4, background: {r: 0, g: 0, b: 0, alpha: 0}}})
    .composite(await visibleLayers(W, H, layers)).webp({quality: 86, alphaQuality: 90}).toFile(path.join(output, target));
  console.log(`${target}  ${W}x${H}`);
}

// The wall, without a scrim: the page darkens it where its text sits.
const wallW = 2400, wallH = 1500;
const {turned, width, height} = await posterWall(wallW, wallH, 1100);
await sharp(turned).extract({left: Math.round((width - wallW) / 2), top: Math.round((height - wallH) / 2), width: wallW, height: wallH})
  .jpeg({quality: 74, mozjpeg: true}).toFile(path.join(output, 'wall.jpg'));
console.log(`wall.jpg  ${wallW}x${wallH}`);

await deviceImage(phoneCaptures, 'home', 720, PHONE, 'phone-home.webp');
await deviceImage(phoneCaptures, 'discover-title', 720, PHONE, 'phone-ask.webp');
await deviceImage(phoneCaptures, 'discover-videos', 720, PHONE, 'phone-videos.webp');
await deviceImage(phoneCaptures, 'parental-controls', 720, PHONE, 'phone-limits.webp');
await deviceImage(tabletCaptures, 'home', 1500, TABLET, 'tablet-home.webp');
