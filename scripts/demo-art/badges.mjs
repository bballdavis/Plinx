// Label cards for the rating test libraries and round avatars for the sample Youtarr channels.

import {FONT, cloud, gradient, radial, star5} from './kit.mjs';

const levels = {
  low: '#9EEE73',
  mid: '#5AD1C1',
  teen: '#FFC857',
  mature: '#FF6B5E',
  none: '#A9B4AE',
};

function ratingCard(w, h, label, color, kind) {
  const cx = w / 2, cy = h * (h > w ? 0.4 : 0.5), r = Math.min(w, h) * 0.3;
  let rings = '';
  for (let i = 1; i <= 5; i++) rings += `<circle cx="${cx}" cy="${cy}" r="${r + i * r * 0.32}" fill="none" stroke="${color}" stroke-width="3" opacity="${0.26 - i * 0.04}"/>`;
  const size = label.length > 5 ? r * 0.42 : label.length > 3 ? r * 0.56 : r * 0.82;
  const caption = h > w
    ? `<text x="62" y="1090" font-family="${FONT}" font-size="78" font-weight="700" fill="#F2F7F0">${kind} Sample</text>` +
      `<text x="64" y="1148" font-family="${FONT}" font-size="27" fill="${color}" letter-spacing="3">RATING LABEL TEST</text>`
    : '';
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><defs>` +
    gradient('bg', [[0, '#18211D'], [1, '#0B120E']]) + radial('glow', [[0, color, 0.28], [1, color, 0]]) + `</defs>` +
    `<rect width="${w}" height="${h}" fill="url(#bg)"/><circle cx="${cx}" cy="${cy}" r="${r * 2.6}" fill="url(#glow)"/>${rings}` +
    `<circle cx="${cx}" cy="${cy}" r="${r}" fill="#0B120E" stroke="${color}" stroke-width="${r * 0.07}"/>` +
    `<text x="${cx}" y="${cy + size * 0.35}" text-anchor="middle" font-family="${FONT}" font-size="${size}" font-weight="700" fill="${color}">${label}</text>` +
    caption + `</svg>`;
}

const sample = (id, label, level, kind) => ({
  id,
  poster: ratingCard(800, 1200, label, levels[level], kind),
  backdrop: ratingCard(1600, 900, label, levels[level], kind),
});

export const ratingSamples = [
  sample('rating-example', 'PG-13', 'teen', 'Rating'),
  sample('unrated-example', 'Unrated', 'none', 'Rating'),
  sample('rating-movie-g', 'G', 'low', 'Movie'),
  sample('rating-movie-pg', 'PG', 'mid', 'Movie'),
  sample('rating-movie-pg13', 'PG-13', 'teen', 'Movie'),
  sample('rating-movie-r', 'R', 'mature', 'Movie'),
  sample('rating-movie-unrated', 'Unrated', 'none', 'Movie'),
  sample('rating-tv-tvy', 'TV-Y', 'low', 'TV'),
  sample('rating-tv-tvy7', 'TV-Y7', 'mid', 'TV'),
  sample('rating-tv-tvg', 'TV-G', 'low', 'TV'),
  sample('rating-tv-tvpg', 'TV-PG', 'mid', 'TV'),
  sample('rating-tv-tv14', 'TV-14', 'teen', 'TV'),
  sample('rating-tv-tvma', 'TV-MA', 'mature', 'TV'),
  sample('rating-tv-unrated', 'Unrated', 'none', 'TV'),
  // Titles the family's filters keep off every screen still need an image if a test shows them.
  sample('sample', 'Sample', 'none', 'Plinx'),
];

function avatar(id, from, to, icon) {
  return {
    id: `channel-${id}`,
    svg: `<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512"><defs>` +
      gradient('bg', [[0, from], [1, to]], {x2: 1, y2: 1}) + `</defs><rect width="512" height="512" fill="url(#bg)"/>` +
      `<circle cx="256" cy="256" r="190" fill="#FFFFFF" opacity="0.12"/>${icon}</svg>`,
  };
}

function gear(cx, cy, r, paint) {
  let teeth = '';
  for (let i = 0; i < 8; i++) teeth += `<rect x="${cx - r * 0.2}" y="${cy - r * 1.28}" width="${r * 0.4}" height="${r * 0.5}" rx="${r * 0.08}" transform="rotate(${i * 45} ${cx} ${cy})"/>`;
  return `<g fill="${paint}">${teeth}<circle cx="${cx}" cy="${cy}" r="${r}"/></g>`;
}

export const channels = [
  avatar('curious-workshop', '#FF8A4C', '#E2472F',
    gear(232, 232, 92, '#FFFFFF') + `<circle cx="232" cy="232" r="40" fill="#EC5B37"/>` +
    `<g transform="rotate(45 350 350)"><rect x="326" y="270" width="48" height="150" rx="20" fill="#FFE9B8"/><circle cx="350" cy="262" r="42" fill="#FFE9B8"/><rect x="336" y="212" width="28" height="48" fill="#E9502F"/></g>`),
  avatar('sky-club', '#27336B', '#0B1030',
    `<path d="M300 110 A150 150 0 1 0 402 330 A118 118 0 1 1 300 110 Z" fill="#FFE9A8"/>` + star5(352, 176, 44, '#FFFFFF') + star5(408, 262, 20, '#9EDBFF') + star5(150, 150, 16, '#9EDBFF')),
  avatar('green-things', '#7FD957', '#1F9A5A',
    `<path d="M256 420 L256 250" stroke="#FFFFFF" stroke-width="26" stroke-linecap="round"/>` +
    `<path d="M256 270 C 150 270, 100 200, 96 120 C 190 116, 256 170, 256 270 Z" fill="#FFFFFF"/>` +
    `<path d="M256 310 C 340 310, 400 258, 416 180 C 330 172, 262 224, 256 310 Z" fill="#E8FFD0"/>` +
    `<ellipse cx="256" cy="424" rx="110" ry="22" fill="#0F5B36" opacity="0.5"/>`),
  avatar('everyday-lab', '#3FD0C0', '#157F8C',
    `<path d="M214 110 L214 220 L120 380 C 104 410, 124 440, 158 440 L354 440 C 388 440, 408 410, 392 380 L298 220 L298 110 Z" fill="#FFFFFF"/>` +
    `<path d="M168 330 L344 330 L384 400 C 392 416, 380 426, 366 426 L146 426 C 132 426, 120 416, 128 400 Z" fill="#FFC857"/>` +
    `<rect x="194" y="92" width="124" height="34" rx="17" fill="#FFFFFF"/><circle cx="230" cy="372" r="16" fill="#FFF3C9"/><circle cx="286" cy="398" r="10" fill="#FFF3C9"/>`),
  avatar('art-table', '#FF7EB6', '#B5399B',
    `<g transform="rotate(40 256 256)"><rect x="226" y="96" width="60" height="250" fill="#FFD84D"/><path d="M226 346 L286 346 L256 420 Z" fill="#FFE9C7"/><path d="M244 392 L268 392 L256 420 Z" fill="#3B2440"/><rect x="226" y="72" width="60" height="44" rx="14" fill="#FFFFFF"/></g>` +
    `<circle cx="150" cy="170" r="30" fill="#7FE3FF"/><circle cx="380" cy="350" r="24" fill="#9EEE73"/>`),
  avatar('weather-watch', '#5BB5FF', '#2A6FD6',
    `<circle cx="330" cy="190" r="86" fill="#FFD84D"/>` + cloud(240, 310, 0.72, '#FFFFFF', '#CFE6FF')),
  avatar('circuit-corner', '#7C6CF2', '#3A2B9E',
    `<rect x="136" y="136" width="240" height="240" rx="34" fill="#FFFFFF"/>` +
    `<g stroke="#FFFFFF" stroke-width="18" stroke-linecap="round"><path d="M196 136 V84 M256 136 V84 M316 136 V84 M196 376 V428 M256 376 V428 M316 376 V428 M136 196 H84 M136 256 H84 M136 316 H84 M376 196 H428 M376 256 H428 M376 316 H428"/></g>` +
    `<path d="M272 172 L204 268 L250 268 L236 340 L310 238 L262 238 Z" fill="#FFC857"/>`),
  avatar('kitchen-lab', '#FFC857', '#F0862E',
    `<path d="M156 300 C 96 300, 84 210, 150 196 C 150 120, 250 100, 280 160 C 330 110, 420 150, 388 222 C 440 250, 410 300, 356 300 Z" fill="#FFFFFF"/>` +
    `<rect x="156" y="286" width="200" height="110" rx="14" fill="#FFFFFF"/><path d="M196 320 V376 M256 320 V376 M316 320 V376" stroke="#F3A245" stroke-width="12" stroke-linecap="round"/>`),
  avatar('trail-guides', '#4FB286', '#1F5E4B',
    `<path d="M70 400 L206 180 L262 268 L310 200 L442 400 Z" fill="#FFFFFF"/><path d="M206 180 L244 240 L212 262 L180 240 Z" fill="#CFEFE0"/>` +
    `<circle cx="372" cy="150" r="44" fill="#FFD84D"/><path d="M110 430 C 200 380, 300 470, 410 420" fill="none" stroke="#FFE9B8" stroke-width="14" stroke-linecap="round" stroke-dasharray="4 30"/>`),
];
