#!/usr/bin/env node
// Draws the repository README's art in the documentation site's look: a banner with the lockup, the headline and
// the tag line beside the app on iPad and iPhone, and one card for each highlight below it.
//
//   node scripts/release/frame_readme_art.mjs
//
// Everything is made from the site's home-page art (website/static/home, from frame_site_art.mjs) and the brand
// lockup, so refresh that art first when the app's look changes. Writes to docs/assets/readme/. Images have
// rounded corners on a transparent canvas, so they sit cleanly on GitHub's light and dark pages. Text is set in
// the system rounded face, so this runs on macOS with Xcode's command-line tools.

import {promises as fs} from 'node:fs';
import path from 'node:path';

import {BRAND, repositoryRoot, shadow, sharp, svg, text, visibleLayers} from './frame_kit.mjs';

const home = path.join(repositoryRoot, 'website/static/home');
const output = path.join(repositoryRoot, 'docs/assets/readme');
await fs.mkdir(output, {recursive: true});

const wallFile = path.join(home, 'wall.jpg');
const art = (name) => path.join(home, name);

/** A pill in the identity gradient with `label` set on it in charcoal. */
async function pill(label, size) {
  const tag = await text([label], {size, weight: 0.4, color: BRAND.charcoal, tracking: 0});
  const h = Math.round(size * 2.05), w = tag.w + Math.round(size * 0.9);
  const buf = await sharp(svg(w, h, `<defs><linearGradient id="p" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${BRAND.lime}"/><stop offset="1" stop-color="#6FD3A0"/></linearGradient></defs><rect width="${w}" height="${h}" rx="${h / 2}" fill="url(#p)"/>`))
    .composite([{input: tag.buf, left: Math.round((w - tag.w) / 2), top: Math.round((h - tag.h) / 2) + 1}]).png().toBuffer();
  return {buf, w, h};
}

/** A W by H piece of the wall, starting `x` and `y` of the way across what is left over, darkened by `scrim`. */
async function backdrop(W, H, x, y, scrim) {
  const meta = await sharp(wallFile).metadata();
  const scale = Math.max(W / meta.width, H / meta.height) * 1.15;
  const w = Math.round(meta.width * scale), h = Math.round(meta.height * scale);
  const wall = await sharp(wallFile).resize(w, h).extract({left: Math.round((w - W) * x), top: Math.round((h - H) * y), width: W, height: H}).png().toBuffer();
  return sharp(wall).composite([{input: svg(W, H, scrim)}]).png().toBuffer();
}

/** An image scaled to `width`, with its height. */
async function scaled(file, width) {
  const buf = await sharp(file).resize({width}).png().toBuffer();
  const {height} = await sharp(buf).metadata();
  return {buf, w: width, h: height};
}

/** A device image with its soft shadow and lime glow, at `left`, `top`. */
async function lifted(image, left, top) {
  const dark = await shadow(image.buf, {blur: 50, opacity: 0.85}), glow = await shadow(image.buf, {blur: 34, opacity: 0.16, color: BRAND.lime});
  return [
    {input: dark.buf, left: left - dark.pad, top: top - dark.pad + 34},
    {input: glow.buf, left: left - glow.pad, top: top - glow.pad},
    {input: image.buf, left, top},
  ];
}

/** Lays `layers` over `base`, rounds the corners, and writes a WebP with transparent corners. */
async function finish(W, H, base, layers, radius, name) {
  const flat = await sharp(base).composite(await visibleLayers(W, H, layers)).png().toBuffer();
  const target = path.join(output, name);
  await sharp(flat).composite([{input: svg(W, H, `<rect width="${W}" height="${H}" rx="${radius}"/>`), blend: 'dest-in'}])
    .webp({quality: 86, alphaQuality: 100, effort: 6}).toFile(target);
  const {size} = await fs.stat(target);
  console.log(`${name}  ${W}x${H}  ${Math.round(size / 1024)} KB`);
}

// The banner: text on the darkened left, the app on the wall to the right.
{
  const W = 1760, H = 760, left = 104;
  const scrim = `<defs><linearGradient id="s" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="${BRAND.shell}" stop-opacity="0.97"/><stop offset="0.4" stop-color="${BRAND.shell}" stop-opacity="0.9"/>
      <stop offset="0.62" stop-color="${BRAND.shell}" stop-opacity="0.55"/><stop offset="1" stop-color="${BRAND.shell}" stop-opacity="0.35"/></linearGradient>
      <radialGradient id="l" cx="0.08" cy="0.05" r="0.55"><stop offset="0" stop-color="${BRAND.lime}" stop-opacity="0.12"/><stop offset="1" stop-color="${BRAND.lime}" stop-opacity="0"/></radialGradient>
      <radialGradient id="t" cx="0.75" cy="1" r="0.6"><stop offset="0" stop-color="${BRAND.teal}" stop-opacity="0.32"/><stop offset="1" stop-color="${BRAND.teal}" stop-opacity="0"/></radialGradient></defs>
    <rect width="${W}" height="${H}" fill="url(#s)"/><rect width="${W}" height="${H}" fill="url(#l)"/><rect width="${W}" height="${H}" fill="url(#t)"/>`;
  const base = await backdrop(W, H, 0.55, 0.4, scrim);

  // The lockup's drawing sits inside its canvas with some air, so it is cropped to its ink before it is placed.
  const lockupWidth = 400;
  const lockupRaw = await sharp(path.join(repositoryRoot, 'assets/branding/plinx-lockup-on-dark.svg'), {density: 300}).resize({width: lockupWidth * 2}).png().toBuffer();
  const lockup = await sharp(await sharp(lockupRaw).trim().png().toBuffer()).resize({width: lockupWidth}).png().toBuffer();
  const lockupH = (await sharp(lockup).metadata()).height;

  const head = await text(['Family media,', 'thoughtfully managed.'], {size: 72, weight: 0.62, align: 'left', lineHeight: 1.08});
  const tag = await pill('For iPhone, iPad, and Apple TV', 30);
  const lede = await text(['Your Plex or Jellyfin library, with the', 'rating limits and libraries a parent chooses.'], {size: 30, weight: 0.3, color: '#FFFFFFC4', align: 'left', tracking: 0, lineHeight: 1.3});

  const blockH = lockupH + 50 + (head.h - 2 * head.pad) + 34 + tag.h + 34 + (lede.h - 2 * lede.pad);
  let y = Math.round((H - blockH) / 2);
  const layers = [{input: lockup, left, top: y}];
  y += lockupH + 50;
  layers.push({input: head.buf, left: left - head.pad, top: y - head.pad});
  y += head.h - 2 * head.pad + 34;
  layers.push({input: tag.buf, left, top: y});
  y += tag.h + 34;
  layers.push({input: lede.buf, left: left - lede.pad, top: y - lede.pad});

  // The iPad leans off the right edge; the iPhone stands in front of it.
  const tablet = await scaled(art('tablet-home.webp'), 980);
  layers.push(...await lifted(tablet, W - tablet.w + 190, Math.round((H - tablet.h) / 2) + 40));
  const phone = await scaled(art('phone-home.webp'), 420);
  layers.push(...await lifted(phone, 975, H - phone.h + 150));

  await finish(W, H, base, layers, 36, 'banner.webp');
}

// The highlight cards: a tag line and a headline above the screen that shows it.
const cards = [
  {name: 'card-seerr.webp', art: 'phone-ask.webp', tag: 'Optional Seerr', head: ['Kids ask.', 'You decide.'], x: 0.15, y: 0.2},
  {name: 'card-youtarr.webp', art: 'phone-videos.webp', tag: 'Optional Youtarr', head: ['Videos you', 'approve.'], x: 0.5, y: 0.7},
  {name: 'card-controls.webp', art: 'phone-limits.webp', tag: 'For parents', head: ['Clear controls,', 'no clutter.'], x: 0.85, y: 0.35},
];
{
  const W = 720, H = 900;
  const head = await Promise.all(cards.map((card) => text(card.head, {size: 62, weight: 0.62, lineHeight: 1.06})));
  // One headline size for every card: the largest at which the widest headline fits.
  const widest = Math.max(...head.map((h) => h.w - 2 * h.pad));
  const size = widest > W * 0.86 ? Math.floor(62 * W * 0.86 / widest) : 62;
  for (const card of cards) {
    const scrim = `<defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="${BRAND.shell}" stop-opacity="0.95"/><stop offset="0.3" stop-color="${BRAND.shell}" stop-opacity="0.88"/>
        <stop offset="0.55" stop-color="${BRAND.shell}" stop-opacity="0.55"/><stop offset="1" stop-color="${BRAND.shell}" stop-opacity="0.72"/></linearGradient>
        <radialGradient id="t" cx="0.5" cy="0.05" r="0.7"><stop offset="0" stop-color="${BRAND.teal}" stop-opacity="0.35"/><stop offset="1" stop-color="${BRAND.teal}" stop-opacity="0"/></radialGradient></defs>
      <rect width="${W}" height="${H}" fill="url(#s)"/><rect width="${W}" height="${H}" fill="url(#t)"/>`;
    const base = await backdrop(W, H, card.x, card.y, scrim);
    const tag = await pill(card.tag, 26);
    const lines = await text(card.head, {size, weight: 0.62, lineHeight: 1.06});
    const layers = [{input: tag.buf, left: Math.round((W - tag.w) / 2), top: 56}];
    const headTop = 56 + tag.h + 26;
    layers.push({input: lines.buf, left: Math.round((W - lines.w) / 2), top: headTop - lines.pad});
    // The phone stands below the words and runs off the bottom edge.
    const phone = await scaled(art(card.art), 600);
    layers.push(...await lifted(phone, Math.round((W - phone.w) / 2), headTop + lines.h - 2 * lines.pad - 6));
    await finish(W, H, base, layers, 32, card.name);
  }
}
