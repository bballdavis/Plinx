#!/usr/bin/env node
// Makes the sound of "Moonbound", the sample library's short film: the rocket's rumble as it lifts off and a
// chime when the flag goes up, synthesized here from sine waves and noise, so nothing is sampled or downloaded.
// The film has no music. Thirty seconds, like the film, and it loops without a seam.
//
//   node scripts/demo-art/sound.mjs <folder>
//
// Writes two stereo WAV files, the film's two audio tracks, so the player's audio menu has two to switch between:
//   effects.wav         the rumble and the chime
//   effects-quiet.wav   the same, much quieter
// The times follow film.mjs: the engine lights at 4.6 s and the flag goes up at 23.7 s.

import {promises as fs} from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

import {rng} from './kit.mjs';

const RATE = 44100, SECONDS = 30, TOTAL = RATE * SECONDS;
const hz = (midi) => 440 * 2 ** ((midi - 69) / 12);

/** A stereo buffer the length of the film. Sound written past its end wraps to the start. */
const track = () => [new Float32Array(TOTAL), new Float32Array(TOTAL)];
function add(buffer, start, seconds, pan, voice) {
  const first = Math.round(start * RATE), count = Math.round(seconds * RATE);
  const left = Math.cos((pan + 1) * Math.PI / 4), right = Math.sin((pan + 1) * Math.PI / 4);
  for (let i = 0; i < count; i++) {
    const sample = voice(i / RATE), at = ((first + i) % TOTAL + TOTAL) % TOTAL;
    buffer[0][at] += sample * left;
    buffer[1][at] += sample * right;
  }
}

/** A bell-like note: a sine with a few bright partials that die away faster than it does. */
const chime = (midi, gain, ring) => (t) => {
  const f = hz(midi), attack = Math.min(1, t / 0.004);
  return gain * attack * (
    Math.sin(2 * Math.PI * f * t) * Math.exp(-t / ring) +
    0.32 * Math.sin(2 * Math.PI * 2 * f * t) * Math.exp(-t / (ring * 0.5)) +
    0.12 * Math.sin(2 * Math.PI * 3 * f * t) * Math.exp(-t / (ring * 0.3)));
};

function effects() {
  const mix = track();
  // The engine: low, smoothed noise that swells at ignition and fades as the rocket leaves the frame (10.8 s).
  const random = rng(404);
  let slow = 0, slower = 0;
  add(mix, 4.6, 6.4, 0.2, (t) => {
    const white = random() * 2 - 1;
    slow += 0.035 * (white - slow);
    slower += 0.008 * (white - slower);
    const swell = Math.min(1, t / 0.9) * Math.min(1, Math.max(0, (6.4 - t) / 3.2));
    return swell * (slow * 1.1 + slower * 2.4) * 0.5;
  });
  // The flag: four rising notes.
  [84, 88, 91, 96].forEach((midi, i) => add(mix, 23.7 + i * 0.09, 2.5, i % 2 ? 0.5 : -0.5, chime(midi, 0.12, 0.9)));
  return mix;
}

/** 16-bit stereo WAV at `gain` times the buffer, which never clips at 1. */
function wav(buffer, gain) {
  const data = Buffer.alloc(44 + TOTAL * 4);
  data.write('RIFF', 0); data.writeUInt32LE(36 + TOTAL * 4, 4); data.write('WAVEfmt ', 8);
  data.writeUInt32LE(16, 16); data.writeUInt16LE(1, 20); data.writeUInt16LE(2, 22);
  data.writeUInt32LE(RATE, 24); data.writeUInt32LE(RATE * 4, 28); data.writeUInt16LE(4, 32); data.writeUInt16LE(16, 34);
  data.write('data', 36); data.writeUInt32LE(TOTAL * 4, 40);
  for (let i = 0; i < TOTAL; i++) {
    data.writeInt16LE(Math.round(Math.tanh(buffer[0][i] * gain) * 32767), 44 + i * 4);
    data.writeInt16LE(Math.round(Math.tanh(buffer[1][i] * gain) * 32767), 46 + i * 4);
  }
  return data;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const folder = process.argv[2];
  if (!folder) {
    console.error('Usage: sound.mjs <folder>');
    process.exit(2);
  }
  await fs.mkdir(folder, {recursive: true});
  const mix = effects();
  for (const [name, gain] of [['effects.wav', 1.6], ['effects-quiet.wav', 0.45]]) {
    await fs.writeFile(path.join(folder, name), wav(mix, gain));
    console.log(`${name}  ${SECONDS} s  stereo ${RATE} Hz`);
  }
}
