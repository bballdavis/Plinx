#!/usr/bin/env node
// Turns the screenshot attachments of AppStoreCaptureUITests into numbered, upload-ready PNGs.
//
//   node scripts/release/normalize_demo_captures.mjs <exported attachments> <output folder> <capture name>...
//
// Each image is turned upright (XCTest stores a landscape display sideways with an orientation tag), brought to
// the exact App Store size when the display reports a pixel or two less, and written opaque without metadata.
// A capture's `<name>.highlight` note (where its key control sits, as fractions of the screen) is written beside
// it as `<NN>-<name>.json`.

import {createRequire} from 'node:module';
import {promises as fs} from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

import {acceptedSize} from './app_store_sizes.mjs';

const repositoryRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const sharp = createRequire(path.join(repositoryRoot, 'website/package.json'))('sharp');

const [source, output, ...order] = process.argv.slice(2);
const manifest = JSON.parse(await fs.readFile(path.join(source, 'manifest.json'), 'utf8'));
const found = new Map();
const highlights = new Map();
for (const test of manifest) {
  for (const attachment of test.attachments ?? []) {
    // "home_0_<uuid>.png", and "home_0_<uuid>.highlight" for the note named "home.highlight": the capture's name
    // comes first, and the note's own extension last.
    const suggested = attachment.suggestedHumanReadableName;
    const name = suggested.split('_').slice(0, -2).join('_');
    const file = path.join(source, attachment.exportedFileName);
    if (suggested.endsWith('.highlight')) highlights.set(name, file);
    else found.set(name, file);
  }
}

await fs.mkdir(output, {recursive: true});
let index = 0;
for (const name of order.filter((name) => found.has(name))) {
  index += 1;
  const upright = await sharp(found.get(name)).rotate().png().toBuffer();
  const {width, height} = await sharp(upright).metadata();
  const size = acceptedSize(width, height, 2);
  const target = path.join(output, `${String(index).padStart(2, '0')}-${name}.png`);
  let image = sharp(upright);
  if (size && (size.width !== width || size.height !== height)) image = image.resize(size.width, size.height, {fit: 'fill'});
  await image.flatten({background: '#000000'}).removeAlpha().png({compressionLevel: 9}).toFile(target);
  if (highlights.has(name)) {
    const area = JSON.parse(await fs.readFile(highlights.get(name), 'utf8'));
    await fs.writeFile(target.replace(/\.png$/, '.json'), JSON.stringify({highlight: area}) + '\n');
  }
  const note = size ? size.device : 'NOT an accepted App Store size';
  console.log(`  ${path.basename(target)}  ${size?.width ?? width}x${size?.height ?? height}  ${note}`);
}
const missing = order.filter((name) => !found.has(name));
if (missing.length > 0) {
  console.log(`Not captured: ${missing.join(', ')}`);
  process.exit(3);
}
