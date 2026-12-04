#!/usr/bin/env python3
"""Build the sample library's bundled film, "Moonbound".

Usage: python3 scripts/release/generate_demo_media.py [path/to/ffmpeg]

Requires ffmpeg with libx264, and Node with the website's packages installed
(`npm ci --prefix website`). The film contains no downloaded artwork, fonts,
audio, or video: scripts/demo-art/film.mjs draws its frames and
scripts/demo-art/sound.mjs synthesizes its sound effects. It has no music.

The thirty-second film is looped three times to the ninety seconds the sample
library reports, with two audio tracks (its sound effects, and the same quieter)
and a caption track, so the player's seeking, audio and caption controls all
have something to act on. Every sample movie, episode and video plays it.
"""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
LOOPS = 3
CAPTIONS = (
    '1\n00:00:00,500 --> 00:00:05,000\nMoonbound, a Plinx sample film. Try pause, seeking, and captions.\n\n'
    '2\n00:00:30,000 --> 00:00:40,000\nThis caption is thirty seconds into the sample.\n\n'
    '3\n00:01:10,000 --> 00:01:25,000\nDownload this sample to try offline playback.\n'
)


def main():
    ffmpeg = sys.argv[1] if len(sys.argv) > 1 else shutil.which('ffmpeg')
    if not ffmpeg:
        raise SystemExit('Install ffmpeg or pass its path as the first argument.')
    node = shutil.which('node')
    if not node:
        raise SystemExit('Install Node: the frames and the sound are made by scripts/demo-art.')
    output = ROOT / 'PlinxApp/Resources/DemoMedia'
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='plinx-demo-') as temporary:
        work = Path(temporary)
        subprocess.run([node, str(ROOT / 'scripts/demo-art/film.mjs'), '--frames', str(work / 'frames')], check=True)
        subprocess.run([node, str(ROOT / 'scripts/demo-art/sound.mjs'), str(work / 'sound')], check=True)
        captions = work / 'captions.srt'
        captions.write_text(CAPTIONS)
        generate(ffmpeg, work, captions, output / 'movie.mp4')


def generate(ffmpeg, work, captions, target):
    repeat = ['-stream_loop', str(LOOPS - 1)]
    subprocess.run([
        ffmpeg, '-y', '-hide_banner', '-loglevel', 'error',
        *repeat, '-framerate', '24', '-i', str(work / 'frames/frame-%04d.png'),
        *repeat, '-i', str(work / 'sound/effects.wav'),
        *repeat, '-i', str(work / 'sound/effects-quiet.wav'),
        '-i', str(captions),
        '-map', '0:v', '-map', '1:a', '-map', '2:a', '-map', '3:s', '-t', str(30 * LOOPS),
        # A keyframe every two seconds keeps seeking quick; flat drawn colour compresses well at this quality.
        '-c:v', 'libx264', '-preset', 'veryslow', '-tune', 'animation', '-crf', '27', '-g', '48',
        '-pix_fmt', 'yuv420p', '-r', '24',
        '-c:a', 'aac', '-b:a', '64k', '-c:s', 'mov_text',
        '-map_metadata', '-1',
        '-metadata:s:a:0', 'title=Sound effects', '-metadata:s:a:1', 'title=Sound effects, quiet',
        '-metadata:s:s:0', 'language=eng', '-metadata:s:s:0', 'title=Sample captions',
        '-disposition:a:0', 'default', '-disposition:a:1', '0',
        '-movflags', '+faststart',
        str(target),
    ], check=True)
    print(f'Wrote {target} ({target.stat().st_size / 1_000_000:.1f} MB)')


if __name__ == '__main__':
    main()
