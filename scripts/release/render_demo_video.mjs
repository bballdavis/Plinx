#!/usr/bin/env node
// Renders the landscape demo video: the app in use inside a drawn device, on the wall of sample drawings, with a
// headline beside it for each beat and a closing card.
//
//   node scripts/release/render_demo_video.mjs <recordings folder> <output.mp4> [--size 1920x1080]
//
// The folder is one written by scripts/record_demo_video.sh: a recording for each beat, and marks.json. The beats,
// their words and their lengths are in demo_video.json. A beat plays its recording between two marks at the speed
// it was used (`from` and `to` move its ends; `fastest`, 1.1 unless set, is the most it is sped up to fit, and a
// beat that still does not fit loses its end and says so); a beat with a `turn`
// mark (the player) starts upright and turns the device on its side at that mark.
//
// Every frame is composed here and piped to ffmpeg, so the motion is exact: the wall drifts, the device pans down
// its own screen, slides in and out, and the words rise in. The video is silent (it carries a silent stereo track,
// which App Store Connect expects). 1920x1080 is for the web; 1920x886 and 1600x1200 are the landscape sizes App
// Store Connect takes for an iPhone and a 13-inch iPad preview. Needs ffmpeg, and macOS for the text.

import {execFileSync, spawn} from 'node:child_process';
import {promises as fs, mkdtempSync, readdirSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

import {BRAND, fit, posterWall, repositoryRoot, shadow, sharp, svg, text} from './frame_kit.mjs';

const scriptDirectory = path.dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
const sizeFlag = args.indexOf('--size');
const [W, H] = (sizeFlag >= 0 ? args.splice(sizeFlag, 2)[1] : '1920x1080').split('x').map(Number);
const [folder, output] = args;
if (!folder || !output || !W || !H) {
  console.error('Usage: render_demo_video.mjs <recordings folder> <output.mp4> [--size 1920x1080]');
  process.exit(2);
}
const FPS = 30;
const marks = JSON.parse(await fs.readFile(path.join(folder, 'marks.json'), 'utf8'));
const plan = JSON.parse(await fs.readFile(path.join(scriptDirectory, 'demo_video.json'), 'utf8'));
const work = mkdtempSync(path.join(os.tmpdir(), 'plinx-demo-video-'));

const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const easeOut = (x) => 1 - (1 - clamp(x)) ** 3;
const easeInOut = (x) => { const c = clamp(x); return c < 0.5 ? 4 * c ** 3 : 1 - (-2 * c + 2) ** 3 / 2; };
const mix = (a, b, x) => a + (b - a) * x;
const at = (name) => {
  if (!(name in marks)) throw new Error(`No "${name}" mark; marks: ${Object.keys(marks).join(', ')}`);
  return marks[name];
};

// ── Layout. The words take the left of the frame and the device the right.
const textLeft = Math.round(W * 0.07), textWidth = Math.round(W * 0.46);
const phoneW = Math.round(W * 0.3 / 2) * 2, phoneCenter = Math.round(W * 0.77);
const wideW = Math.round(W * 0.46 / 2) * 2, wideCenter = Math.round(W * 0.735);
const PHONE = {bezel: 0.026, radius: 0.158};

/** A device body with a hole where its screen is: laid over a square frame of footage, it rounds the corners. */
async function body(outerW, screenW, screenH, {island}) {
  const edge = Math.round((outerW - screenW) / 2), outerH = screenH + 2 * edge;
  const outer = Math.round(Math.min(outerW, outerH) * PHONE.radius), inner = outer - edge;
  const shell = svg(outerW, outerH, `<defs><linearGradient id="t" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#6B7A72"/><stop offset="0.25" stop-color="#232C27"/><stop offset="0.7" stop-color="#1A211D"/><stop offset="1" stop-color="#55635B"/></linearGradient></defs>
    <rect width="${outerW}" height="${outerH}" rx="${outer}" fill="url(#t)"/><rect x="4" y="4" width="${outerW - 8}" height="${outerH - 8}" rx="${outer - 4}" fill="#030504"/>`);
  const hole = svg(outerW, outerH, `<rect x="${edge}" y="${edge}" width="${screenW}" height="${screenH}" rx="${inner}"/>`);
  const layers = [{input: hole, blend: 'dest-out'}];
  if (island) {
    const w = Math.round(screenW * 0.285), h = Math.round(screenW * 0.083);
    layers.push({input: svg(w, h, `<rect width="${w}" height="${h}" rx="${h / 2}" fill="#000"/>`), left: Math.round((outerW - w) / 2), top: edge + Math.round(screenW * 0.028)});
  }
  const buf = await sharp(shell).composite(layers).png().toBuffer();
  const cast = await shadow(await sharp(shell).png().toBuffer(), {blur: 60, opacity: 0.75});
  return {buf, w: outerW, h: outerH, edge, cast};
}

const probe = (file) => execFileSync('ffprobe', ['-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height', '-of', 'csv=p=0', file]).toString().trim().split(',').map(Number);
const firstFile = path.join(folder, at(plan.beats[0].clip[0]).file);
const [sourceW, sourceH] = probe(firstFile);
const phoneEdge = Math.round(phoneW * PHONE.bezel);
const screenW = phoneW - 2 * phoneEdge, screenH = Math.round(screenW * sourceH / sourceW / 2) * 2;
const phone = await body(phoneW, screenW, screenH, {island: true});
// The same phone on its side, for the player.
const wideEdge = Math.round(wideW * PHONE.bezel * sourceW / sourceH);
const wideScreenW = wideW - 2 * wideEdge, wideScreenH = Math.round(wideScreenW * sourceW / sourceH / 2) * 2;
const wide = await body(wideW, wideScreenW, wideScreenH, {island: false});

/** Frames of a recording between two times, at the video's rate, as JPEG files in a new folder. */
function footage(file, start, length, speed, {width, height, turned}) {
  const folderOut = mkdtempSync(path.join(work, 'clip-'));
  const filter = [`fps=${FPS}`, `trim=start=${start.toFixed(3)}:duration=${length.toFixed(3)}`, `setpts=(PTS-STARTPTS)/${speed.toFixed(4)}`, `fps=${FPS}`,
    ...(turned ? ['transpose=2'] : []), `scale=${width}:${height}:flags=lanczos`].join(',');
  execFileSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-i', path.join(folder, file), '-vf', filter, '-q:v', '3', path.join(folderOut, '%05d.jpg')]);
  return readdirSync(folderOut).sort().map((name) => path.join(folderOut, name));
}

/** An image at eight strengths, so a layer can fade without redrawing it. */
const STEPS = 8;
async function fades(buf) {
  const {width, height} = await sharp(buf).metadata();
  const levels = [null];
  for (let step = 1; step <= STEPS; step++) {
    levels.push(step === STEPS ? buf : await sharp(buf).ensureAlpha().composite([{input: Buffer.from([0, 0, 0, Math.round(255 * step / STEPS)]), raw: {width: 1, height: 1, channels: 4}, tile: true, blend: 'dest-in'}]).png().toBuffer());
  }
  return {levels, w: width, h: height};
}
const faded = (image, opacity) => image.levels[Math.round(clamp(opacity) * STEPS)];

// ── Words. One headline size for the whole video: the largest at which every beat's headline fits its column.
let headSize = Math.round(H * 0.135);
for (const beat of plan.beats) headSize = Math.min(headSize, (await fit(beat.head, {size: headSize, weight: 0.62, align: 'left'}, textWidth)).size);
const closingSize = (await fit(plan.outro.head, {size: Math.round(H * 0.12), weight: 0.62}, W * 0.8)).size;
async function words(beat, {centered = false, size = headSize} = {}) {
  const lines = [];
  for (const line of beat.head) {
    const drawn = await text([line], {size, weight: 0.62, align: centered ? 'center' : 'left'});
    lines.push({...(await fades(drawn.buf)), pad: drawn.pad});
  }
  let pill = null;
  if (beat.sub) {
    const tag = await fit([beat.sub], {size: Math.round(H * 0.036), weight: 0.4, color: BRAND.charcoal, tracking: 0}, textWidth * 0.94);
    const pillH = Math.round(H * 0.074), pillW = tag.w + Math.round(H * 0.034);
    const drawn = await sharp(svg(pillW, pillH, `<defs><linearGradient id="p" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${BRAND.lime}"/><stop offset="1" stop-color="#6FD3A0"/></linearGradient></defs><rect width="${pillW}" height="${pillH}" rx="${pillH / 2}" fill="url(#p)"/>`))
      .composite([{input: tag.buf, left: Math.round((pillW - tag.w) / 2), top: Math.round((pillH - tag.h) / 2) + 2}]).png().toBuffer();
    pill = await fades(drawn);
  }
  return {lines, pill, size};
}

// ── Beats: each one's words, its footage, and where on the device the picture should rest.
const beats = [];
let cursor = 0;
for (const item of plan.beats) {
  const [first, second] = item.clip.map(at);
  if (first.file !== second.file) throw new Error(`"${item.clip.join('" and "')}" are in different recordings`);
  // `from` and `to` are in seconds of use; a recording's own second is a little shorter (marks.json gives its rate).
  const rate = first.rate ?? 1;
  const from = {file: first.file, at: first.at + (item.from ?? 0) * rate}, to = {at: second.at + (item.to ?? 0) * rate};
  const beat = {...item, start: cursor, words: await words(item)};
  if (item.turn) {
    // Upright until the turn, then on its side for the rest. The upright part is kept short.
    // The upright footage stops short of the mark, before the screen itself starts to turn.
    const turn = {at: at(item.turn).at - (item.turnLead ?? 0.7)};
    const uprightSeconds = Math.min(item.uprightSeconds ?? 1.5, turn.at - from.at);
    const uprightSpeed = Math.max(1, (turn.at - from.at) / uprightSeconds);
    beat.turnAt = (turn.at - from.at) / uprightSpeed;
    beat.upright = footage(from.file, from.at, turn.at - from.at, uprightSpeed, {width: screenW, height: screenH});
    const sideStart = at(item.turn).at + (item.turnSkip ?? 0.3);
    beat.side = footage(from.file, sideStart, Math.min(to.at - sideStart, item.seconds - beat.turnAt), 1, {width: wideScreenW, height: wideScreenH, turned: true});
  } else {
    // At the speed it was used, or a little faster: a beat that needs more than `fastest` to fit loses its end,
    // and says so, because use that is sped up to fit reads as rushed.
    const length = to.at - from.at, fastest = item.fastest ?? plan.fastest ?? 1.1;
    const speed = Math.min(fastest, Math.max(1, length / item.seconds));
    beat.frames = footage(from.file, from.at, length, speed, {width: screenW, height: screenH});
    const shown = Math.min(length, item.seconds * speed);
    console.error(`${item.clip[0]}: ${length.toFixed(1)} s of use in ${item.seconds} s at ${speed.toFixed(2)}x`
      + (shown < length - 0.05 ? `, the last ${(length - shown).toFixed(1)} s cut` : length < item.seconds - 0.05 ? `, holding its last frame ${(item.seconds - length / speed).toFixed(1)} s` : ''));
  }
  cursor += item.seconds;
  beats.push(beat);
}
const outro = {...plan.outro, start: cursor, words: await words(plan.outro, {centered: true, size: closingSize})};
const total = cursor + plan.outro.seconds;
if (total > 29.9 && H !== 1080) {
  console.error(`The video is ${total.toFixed(1)} s; an App Store preview is 15 to 30. Change demo_video.json.`);
  process.exit(1);
}
const lockup = await fades(await sharp(path.join(repositoryRoot, 'assets/branding/plinx-lockup-on-dark.png')).resize({width: Math.round(W * 0.2)}).png().toBuffer());

// ── Backdrop: the wall, wider than the frame so it can drift, under a scrim that is darkest behind the words.
const drift = Math.round(total * 14) + 8;
const wall = await posterWall(W + drift, H + Math.round(drift / 2), H * 0.62);
const wallImage = await sharp(wall.turned).extract({left: Math.round((wall.width - W - drift) / 2), top: Math.round((wall.height - H - drift / 2) / 2), width: W + drift, height: H + Math.round(drift / 2)}).png().toBuffer();
const scrim = await sharp(svg(W, H, `<defs><linearGradient id="s" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${BRAND.shell}" stop-opacity="0.95"/><stop offset="0.46" stop-color="${BRAND.shell}" stop-opacity="0.88"/><stop offset="1" stop-color="${BRAND.shell}" stop-opacity="0.5"/></linearGradient>
  <radialGradient id="t" cx="0.2" cy="0.1" r="0.8"><stop offset="0" stop-color="${BRAND.teal}" stop-opacity="0.3"/><stop offset="1" stop-color="${BRAND.teal}" stop-opacity="0"/></radialGradient></defs>
  <rect width="${W}" height="${H}" fill="url(#s)"/><rect width="${W}" height="${H}" fill="url(#t)"/>`)).png().toBuffer();

/** A layer cut down to the part of it on the frame, or nothing. */
async function onFrame(input, left, top, size) {
  left = Math.round(left); top = Math.round(top);
  const {w, h} = size;
  const x0 = Math.max(0, -left), y0 = Math.max(0, -top), x1 = Math.min(w, W - left), y1 = Math.min(h, H - top);
  if (x1 <= x0 || y1 <= y0) return null;
  if (x0 === 0 && y0 === 0 && x1 === w && y1 === h) return {input, left, top};
  return {input: await sharp(input).extract({left: x0, top: y0, width: x1 - x0, height: y1 - y0}).toBuffer(), left: left + x0, top: top + y0};
}

/** The layers of a device and the footage frame inside it, with its top-left corner at (x, y). */
async function deviceLayers(shape, frameFile, x, y, screen) {
  return [
    await onFrame(shape.cast.buf, x - shape.cast.pad, y - shape.cast.pad + 36, {w: shape.w + 2 * shape.cast.pad, h: shape.h + 2 * shape.cast.pad}),
    await onFrame(frameFile, x + shape.edge, y + shape.edge, screen),
    await onFrame(shape.buf, x, y, {w: shape.w, h: shape.h}),
  ];
}

/** The words of a beat: each line rises into place a moment after the one above, and all fade out together. */
async function wordLayers(block, local, seconds, {centered = false, top}) {
  const out = clamp((seconds - local) / 0.28), layers = [];
  const step = Math.round(block.size * 1.05);
  for (const [i, line] of block.lines.entries()) {
    const rise = easeOut((local - 0.1 - i * 0.09) / 0.45), opacity = rise * out;
    const image = faded(line, opacity);
    if (image) layers.push(await onFrame(image, (centered ? (W - line.w) / 2 : textLeft - line.pad), top + step * i - line.pad + (1 - rise) * block.size * 0.25, line));
  }
  if (block.pill) {
    const rise = easeOut((local - 0.1 - block.lines.length * 0.09) / 0.45), image = faded(block.pill, rise * out);
    if (image) layers.push(await onFrame(image, centered ? (W - block.pill.w) / 2 : textLeft, top + step * block.lines.length + Math.round(H * 0.03) + (1 - rise) * block.size * 0.25, block.pill));
  }
  return layers;
}

const phoneTop = (focus) => mix(Math.round(H * 0.06), H - phone.h - Math.round(H * 0.06), focus);
const blockTop = Math.round(H * 0.5 - headSize * 1.05 - H * 0.05);
const SLIDE = 0.45;

async function frame(t) {
  const layers = [{input: scrim, left: 0, top: 0}];
  if (t < outro.start) {
    const index = Math.max(0, beats.findLastIndex((beat) => t >= beat.start));
    const beat = beats[index], local = t - beat.start, last = index === beats.length - 1;
    layers.push(...await wordLayers(beat.words, local, beat.seconds, {top: blockTop}));
    const focus = beat.focus ?? [0.1, 0.5];
    const along = easeInOut(local / beat.seconds) * (focus.length - 1), key = Math.min(focus.length - 2, Math.floor(along));
    // The device comes up from under the frame at the start of the video and leaves to the right at its end.
    let x = phoneCenter - phone.w / 2, y = phoneTop(mix(focus[key], focus[key + 1], along - key));
    if (index === 0) y = mix(H + 40, y, easeOut(local / 0.7));
    if (last) x = mix(x, W + 60, easeInOut((local - (beat.seconds - SLIDE)) / SLIDE));
    if (beat.turnAt === undefined) {
      const file = beat.frames[Math.min(beat.frames.length - 1, Math.floor(local * FPS))];
      layers.push(...await deviceLayers(phone, file, x, y, {w: screenW, h: screenH}));
    } else {
      // Upright, then out the bottom as the same phone comes in on its side; the reverse at the beat's end.
      const turning = easeInOut((local - beat.turnAt) / SLIDE), back = easeInOut((local - (beat.seconds - SLIDE)) / SLIDE);
      const upright = turning - back;
      if (upright < 1) {
        const returning = local > beat.seconds - SLIDE;
        const file = returning ? beats[index + 1]?.frames?.[0] ?? beat.upright.at(-1) : beat.upright[Math.min(beat.upright.length - 1, Math.floor(local * FPS))];
        layers.push(...await deviceLayers(phone, file, x, mix(y, H + 40, upright), {w: screenW, h: screenH}));
      }
      if (upright > 0) {
        const file = beat.side[clamp(Math.floor((local - beat.turnAt) * FPS), 0, beat.side.length - 1)];
        layers.push(...await deviceLayers(wide, file, mix(W + 60, wideCenter - wide.w / 2, upright), (H - wide.h) / 2, {w: wideScreenW, h: wideScreenH}));
      }
    }
  } else {
    const local = t - outro.start, show = easeOut((local - 0.15) / 0.5);
    const logo = faded(lockup, show), step = Math.round(closingSize * 1.05), top = Math.round(H * 0.5 - step * 0.6);
    if (logo) layers.push(await onFrame(logo, (W - lockup.w) / 2, top - lockup.h - Math.round(H * 0.07) + (1 - show) * 20, lockup));
    layers.push(...await wordLayers(outro.words, local, Infinity, {centered: true, top}));
  }
  const pan = Math.round(t * 14);
  return sharp(wallImage).extract({left: pan, top: Math.round(pan / 2), width: W, height: H}).composite(layers.filter(Boolean)).removeAlpha().raw().toBuffer();
}

await fs.mkdir(path.dirname(path.resolve(output)), {recursive: true});
const encoder = spawn('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y',
  '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', `${W}x${H}`, '-r', String(FPS), '-i', '-',
  '-f', 'lavfi', '-i', 'anullsrc=r=44100:cl=stereo',
  '-c:v', 'libx264', '-profile:v', 'high', '-level:v', '4.0', '-pix_fmt', 'yuv420p', '-r', String(FPS),
  '-b:v', '10M', '-maxrate', '12M', '-bufsize', '20M', '-preset', 'slow',
  '-c:a', 'aac', '-b:a', '256k', '-ar', '44100', '-ac', '2', '-shortest', '-movflags', '+faststart', '-map_metadata', '-1', output],
  {stdio: ['pipe', 'inherit', 'inherit']});
const frames = Math.round(total * FPS);
for (let i = 0; i < frames; i++) {
  if (!encoder.stdin.write(await frame(i / FPS))) await new Promise((resolve) => encoder.stdin.once('drain', resolve));
}
encoder.stdin.end();
await new Promise((resolve, reject) => encoder.on('close', (code) => (code === 0 ? resolve() : reject(new Error(`ffmpeg exited ${code}`)))));
await fs.rm(work, {recursive: true, force: true});
console.log(`${output}  ${W}x${H}  ${total.toFixed(1)} s`);
