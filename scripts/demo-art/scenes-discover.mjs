// Original drawings for the titles of the Debug Seerr fixture (`SeerrUITestFixture`), named `seerr-<TMDB id>`.

import {bird, cloud, fill, gradient, hills, kid, pine, radial, range, rng, roundTree, sparkle, star5, stars} from './kit.mjs';

const lantern = (x, y, s, opacity = 1) =>
  `<g transform="translate(${x} ${y}) scale(${s})" opacity="${opacity}"><circle r="90" fill="url(#lanternGlow)"/><path d="M-30 -44 H30 L40 40 H-40 Z" fill="url(#lantern)"/><rect x="-26" y="40" width="52" height="10" rx="4" fill="#B5472F"/><path d="M-30 -44 H30" stroke="#B5472F" stroke-width="6"/></g>`;

const lanternValley = {
  id: 'seerr-101', title: 'Lantern\nValley', tagline: 'One night, a thousand lights', ink: '#FFF3D6', sub: '#FFC978', scrim: '#08142E',
  defs: gradient('sky', [[0, '#08142E'], [0.6, '#1E3A6B'], [1, '#4A5FA8']]) + gradient('lantern', [[0, '#FFF3B0'], [1, '#FF9A4D']]) + radial('lanternGlow', [[0, '#FFC978', 0.5], [1, '#FFC978', 0]]),
  back: (c) => {
    const r = rng(121);
    let lights = '';
    for (let i = 0; i < (c.portrait ? 10 : 20); i++) lights += lantern((r() * c.w).toFixed(0), (r() * (c.gy - 160)).toFixed(0), (0.18 + r() * 0.34).toFixed(2), (0.5 + r() * 0.4).toFixed(2));
    return fill(c, 'url(#sky)') + stars(c, 122, 80, c.gy * 0.5) + range(c, c.gy - 60, 300, '#162B55', 123, c.portrait ? 3 : 6) + range(c, c.gy - 30, 180, '#0F1F42', 124, c.portrait ? 4 : 8) + lights;
  },
  focal: `${lantern(400, 250, 2.1)}${lantern(170, 420, 1)}${lantern(640, 400, 1.2)}${lantern(560, 130, 0.7)}${lantern(230, 150, 0.6)}
    ${kid(330, 706, 0.9, '#060E22', {arm: '<path d="M12 -64 L44 -108" stroke="#060E22" stroke-width="12" stroke-linecap="round"/>'})}${kid(420, 706, 0.7, '#060E22', {arm: '<path d="M-12 -64 L-40 -104" stroke="#060E22" stroke-width="12" stroke-linecap="round"/>'})}${kid(490, 706, 1, '#060E22')}`,
  front: (c) => hills(c, c.gy + 2, 10, '#0A1838', 125) + hills(c, c.gy + 100, 14, '#060E22', 126),
};

const kite = (x, y, s, a, b, rotate = 0) =>
  `<g transform="translate(${x} ${y}) scale(${s}) rotate(${rotate})"><path d="M0 -90 L60 0 L0 110 L-60 0 Z" fill="${a}"/><path d="M0 -90 L60 0 L0 0 Z M0 110 L-60 0 L0 0 Z" fill="${b}"/><path d="M0 110 C 30 150, -30 180, 0 230 C 20 260, -10 280, 0 300" fill="none" stroke="#FFFFFF" stroke-width="5"/>` +
  `<path d="M-6 160 l-22 -8 l8 20 z M8 214 l22 -8 l-8 20 z M-4 262 l-22 -6 l10 18 z" fill="${a}"/></g>`;

const paperKites = {
  id: 'seerr-102', title: 'Paper\nKites', tagline: 'Catch the wind', ink: '#FFFFFF', sub: '#FFE27A', scrim: '#0E5A6B',
  defs: gradient('sky', [[0, '#19A7C9'], [1, '#C8F7E8']]),
  back: (c) => fill(c, 'url(#sky)') + cloud(c.w * 0.2, c.h * 0.24, 0.6) + cloud(c.w * 0.9, c.h * 0.4, 0.5) + (c.portrait ? '' : kite(300, 240, 0.8, '#FFFFFF', '#E6F7FF', 14) + cloud(520, 620, 0.5)),
  focal: `${kite(400, 220, 1.5, '#FF6B5E', '#FF9A85', -12)}${kite(160, 300, 0.9, '#FFD84D', '#FFF0A0', 16)}${kite(650, 180, 0.8, '#7C6CF2', '#B0A6FF', 10)}
    <path d="M330 560 C 300 610, 290 650, 300 690 M640 400 C 600 520, 560 600, 520 690" fill="none" stroke="#FFFFFF" stroke-width="3" opacity="0.8"/>
    ${kid(300, 706, 0.8, '#0E3B2A', {arm: '<path d="M12 -64 L40 -100" stroke="#0E3B2A" stroke-width="12" stroke-linecap="round"/>'})}${kid(520, 706, 0.66, '#0E3B2A', {arm: '<path d="M12 -64 L44 -96" stroke="#0E3B2A" stroke-width="12" stroke-linecap="round"/>'})}`,
  front: (c) => hills(c, c.gy + 4, 20, '#4FBF6E', 131) + hills(c, c.gy + 100, 18, '#2E8B57', 132),
};

const tidepoolFriends = {
  id: 'seerr-103', title: 'Tidepool\nFriends', tagline: 'Small pool, big world', ink: '#FFFFFF', sub: '#FFE27A', scrim: '#0B3F5A',
  defs: gradient('sky', [[0, '#7FE8E0'], [1, '#1E9FC2']]) + gradient('star', [[0, '#FFB23F'], [1, '#FF7A45']]),
  back: (c) => {
    const r = rng(141);
    let bubbles = '', rays = '';
    for (let i = 0; i < (c.portrait ? 14 : 26); i++) bubbles += `<circle cx="${(r() * c.w).toFixed(0)}" cy="${(r() * c.gy).toFixed(0)}" r="${(6 + r() * 20).toFixed(0)}" fill="none" stroke="#FFFFFF" stroke-width="4" opacity="${(0.3 + r() * 0.4).toFixed(2)}"/>`;
    for (let i = 0; i < 6; i++) rays += `<path d="M${c.w * (0.1 + i * 0.18)} 0 l${80} 0 l${-160} ${c.h} l${-120} 0 Z" fill="#FFFFFF" opacity="0.07"/>`;
    return fill(c, 'url(#sky)') + rays + bubbles + hills(c, c.gy - 20, 16, '#F2D9A0', 142);
  },
  focal: `<path d="M80 706 C 60 560, 120 540, 140 620 C 150 520, 210 520, 200 640 C 230 580, 260 620, 240 706 Z" fill="#FF7EB6"/><path d="M640 706 C 620 600, 660 560, 680 640 C 700 540, 760 560, 740 706 Z" fill="#9EEE73"/>
    <g transform="translate(300 420) rotate(-10)"><path d="M0 -170 C 20 -90, 40 -60, 160 -52 C 80 -10, 60 20, 100 136 C 30 80, -30 80, -100 136 C -60 20, -80 -10, -160 -52 C -40 -60, -20 -90, 0 -170 Z" fill="url(#star)" stroke="#E0621F" stroke-width="8" stroke-linejoin="round"/>
      <circle cx="-30" cy="-30" r="20" fill="#FFFFFF"/><circle cx="34" cy="-30" r="20" fill="#FFFFFF"/><circle cx="-26" cy="-28" r="10" fill="#2A1A14"/><circle cx="38" cy="-28" r="10" fill="#2A1A14"/><path d="M-24 14 Q 2 38 28 14" fill="none" stroke="#B5472F" stroke-width="8" stroke-linecap="round"/>
      <g fill="#FFE0B0" opacity="0.8"><circle cx="0" cy="-110" r="7"/><circle cx="100" cy="-40" r="7"/><circle cx="-100" cy="-40" r="7"/><circle cx="62" cy="80" r="7"/><circle cx="-62" cy="80" r="7"/></g></g>
    <g transform="translate(560 600)"><path d="M-90 -20 C -150 -60, -150 -130, -100 -140 C -70 -120, -100 -90, -70 -50 Z M90 -20 C 150 -60, 150 -130, 100 -140 C 70 -120, 100 -90, 70 -50 Z" fill="#E2463A"/><ellipse cx="0" cy="10" rx="110" ry="72" fill="#F2553D"/>
      <path d="M-30 -56 V-100 M30 -56 V-100" stroke="#C73528" stroke-width="10"/><circle cx="-30" cy="-108" r="22" fill="#FFFFFF"/><circle cx="30" cy="-108" r="22" fill="#FFFFFF"/><circle cx="-28" cy="-106" r="10" fill="#2A1A14"/><circle cx="32" cy="-106" r="10" fill="#2A1A14"/>
      <path d="M-34 14 Q 0 40 34 14" fill="none" stroke="#8A1F22" stroke-width="8" stroke-linecap="round"/><g stroke="#C73528" stroke-width="12" stroke-linecap="round"><path d="M-96 40 L-140 80 M-80 62 L-110 104 M96 40 L140 80 M80 62 L110 104"/></g></g>
    <g transform="translate(140 690)"><path d="M0 0 C -60 -10, -70 -70, 0 -80 C 70 -70, 60 -10, 0 0 Z" fill="#FFF1E0"/><path d="M0 0 V-80 M0 0 L-34 -66 M0 0 L34 -66" stroke="#F0B8A0" stroke-width="5"/></g>`,
  front: (c) => hills(c, c.gy + 30, 10, '#E0BF80', 143) + hills(c, c.gy + 110, 12, '#C29A5A', 144),
};

const cometGarden = {
  id: 'seerr-104', title: 'Comet\nGarden', tagline: 'What falls from the sky can grow', ink: '#FFF6E0', sub: '#B8FFD0', scrim: '#140A38',
  defs: gradient('sky', [[0, '#140A38'], [0.7, '#3B1F7A'], [1, '#7A3FA8']]) + gradient('tail', [[0, '#FFFFFF', 0], [1, '#B8FFF0', 0.9]], {x2: 1, y2: 0}) + radial('bloom', [[0, '#FFFBD0', 0.7], [1, '#FFFBD0', 0]]),
  back: (c) => fill(c, 'url(#sky)') + stars(c, 151, c.portrait ? 140 : 240, c.gy),
  focal: () => {
    const glow = (x, y, s, petal, stem = '#2FA36B') => {
      let petals = '';
      for (let i = 0; i < 6; i++) petals += `<ellipse cx="0" cy="-22" rx="13" ry="22" transform="rotate(${i * 60})"/>`;
      return `<g transform="translate(${x} ${y}) scale(${s})"><path d="M0 0 C 10 60, -10 120, 0 200" stroke="${stem}" stroke-width="8" fill="none" stroke-linecap="round"/><circle r="80" fill="url(#bloom)"/><g fill="${petal}">${petals}</g><circle r="13" fill="#FFFBD0"/></g>`;
    };
    return `<g transform="rotate(-24 520 200)"><path d="M0 170 L520 150 L520 250 Z" fill="url(#tail)"/><path d="M120 190 L520 170 L520 230 Z" fill="#FFFFFF" opacity="0.5"/><circle cx="540" cy="200" r="62" fill="#B8FFF0"/><circle cx="540" cy="200" r="40" fill="#FFFFFF"/></g>
    ${glow(160, 520, 1.2, '#7FF0E0')}${glow(330, 460, 1.6, '#FF8FD0')}${glow(520, 540, 1.1, '#FFE27A')}${glow(660, 480, 1.4, '#9EEE73')}${glow(60, 600, 0.8, '#FF8FD0')}${glow(760, 610, 0.8, '#7FF0E0')}
    ${sparkle(250, 300, 1, '#FFFFFF')}${sparkle(600, 330, 0.8, '#B8FFF0')}${sparkle(120, 180, 0.7, '#FFE27A')}`;
  },
  front: (c) => hills(c, c.gy + 4, 14, '#1B0F4A', 152) + hills(c, c.gy + 100, 14, '#0F082E', 153),
};

const pebble = (x, y, s, paint, shade, rotate = 0) =>
  `<g transform="translate(${x} ${y}) scale(${s}) rotate(${rotate})"><ellipse cx="0" cy="92" rx="100" ry="14" fill="#000000" opacity="0.15"/><path d="M-100 20 C -100 -60, -40 -100, 20 -96 C 80 -92, 110 -40, 100 30 C 92 80, 40 96, -20 94 C -70 92, -100 70, -100 20 Z" fill="${paint}"/>` +
  `<path d="M-60 60 C -20 90, 50 90, 88 50 C 70 90, 20 96, -20 94 C -40 92, -52 80, -60 60 Z" fill="${shade}"/><circle cx="-28" cy="-14" r="22" fill="#FFFFFF"/><circle cx="34" cy="-14" r="22" fill="#FFFFFF"/><circle cx="-22" cy="-10" r="11" fill="#22201C"/><circle cx="40" cy="-10" r="11" fill="#22201C"/>` +
  `<path d="M-18 34 Q 6 54 30 34" fill="none" stroke="#22201C" stroke-width="7" stroke-linecap="round"/><path d="M-40 92 V116 M36 92 V116" stroke="#22201C" stroke-width="9" stroke-linecap="round"/></g>`;

const pebblePatrol = {
  id: 'seerr-301', title: 'Pebble\nPatrol', tagline: 'Small rocks, big jobs', ink: '#FFFFFF', sub: '#FFE27A', scrim: '#0E4A5A',
  defs: gradient('sky', [[0, '#2DB5C9'], [1, '#B8F5E8']]),
  back: (c) => fill(c, 'url(#sky)') + `<circle cx="${c.w * 0.16}" cy="${c.h * 0.16}" r="66" fill="#FFF3B0"/>` + cloud(c.w * 0.72, c.h * 0.16, 0.5) + hills(c, c.gy - 150, 8, '#1E8FB0', 161) + hills(c, c.gy - 100, 6, '#3FB5C9', 162) + hills(c, c.gy - 30, 10, '#F7DFA8', 163),
  focal: `<path d="M330 420 V180" stroke="#7A4A26" stroke-width="10" stroke-linecap="round"/><path d="M330 184 C 380 170, 420 210, 470 190 V270 C 420 290, 380 250, 330 264 Z" fill="#7C6CF2"/><circle cx="398" cy="228" r="20" fill="#FFFFFF"/>
    ${pebble(330, 520, 1.25, '#9AA7B5', '#7C8896', -4)}${pebble(580, 590, 0.86, '#E0A07A', '#C27E5A', 6)}${pebble(120, 600, 0.74, '#B8C4A0', '#96A47E', -8)}${pebble(720, 640, 0.5, '#C9B8E0', '#A894C4', 4)}`,
  front: (c) => hills(c, c.gy + 40, 8, '#EBCB8A', 164) + hills(c, c.gy + 110, 10, '#D9B26B', 165),
};

const mossAndMo = {
  id: 'seerr-303', title: 'Moss\nand Mo', tagline: 'Best friends in the big woods', ink: '#FFF8E0', sub: '#FFD27F', scrim: '#0C2A1A',
  defs: gradient('sky', [[0, '#1E5A3A'], [1, '#7FC27A']]) + radial('moss', [[0, '#9EDB6B'], [1, '#4F9A3F']], {cx: 0.4, cy: 0.35, r: 0.8}) + radial('light', [[0, '#FFFBD0', 0.5], [1, '#FFFBD0', 0]]),
  back: (c) => {
    let trunks = '';
    const r = rng(171);
    for (let x = 20; x < c.w; x += 150 + r() * 80) trunks += `<rect x="${x.toFixed(0)}" y="0" width="${(50 + r() * 50).toFixed(0)}" height="${c.gy}" fill="#17402A" opacity="0.6"/>`;
    return fill(c, 'url(#sky)') + trunks + `<circle cx="${c.w * 0.5}" cy="${c.h * 0.2}" r="${c.h * 0.5}" fill="url(#light)"/>`;
  },
  focal: `<g transform="translate(90 700)"><rect x="-12" y="-60" width="24" height="62" rx="8" fill="#FFF1CF"/><path d="M-56 -56 C -56 -110, 56 -110, 56 -56 Z" fill="#E2463A"/><circle cx="-20" cy="-78" r="8" fill="#FFFFFF"/><circle cx="18" cy="-84" r="7" fill="#FFFFFF"/></g>
    <g transform="translate(720 704) scale(0.7)"><rect x="-12" y="-60" width="24" height="62" rx="8" fill="#FFF1CF"/><path d="M-56 -56 C -56 -110, 56 -110, 56 -56 Z" fill="#FFB23F"/><circle cx="-18" cy="-80" r="8" fill="#FFFFFF"/></g>
    <path d="M110 706 C 80 480, 180 300, 340 300 C 500 300, 590 480, 560 706 Z" fill="url(#moss)"/>
    <g fill="#6FBF52"><circle cx="150" cy="520" r="34"/><circle cx="210" cy="380" r="40"/><circle cx="340" cy="310" r="44"/><circle cx="470" cy="370" r="40"/><circle cx="540" cy="520" r="34"/><circle cx="120" cy="640" r="30"/><circle cx="556" cy="640" r="30"/></g>
    <g fill="#FF8FB8"><circle cx="220" cy="350" r="12"/><circle cx="470" cy="340" r="10"/></g><g fill="#FFFFFF"><circle cx="300" cy="290" r="9"/><circle cx="150" cy="490" r="8"/></g>
    <circle cx="270" cy="470" r="48" fill="#FFFFFF"/><circle cx="410" cy="470" r="48" fill="#FFFFFF"/><circle cx="280" cy="478" r="24" fill="#1E2A1A"/><circle cx="420" cy="478" r="24" fill="#1E2A1A"/><circle cx="288" cy="468" r="8" fill="#FFFFFF"/><circle cx="428" cy="468" r="8" fill="#FFFFFF"/>
    <path d="M290 570 Q 340 612 390 570" fill="none" stroke="#1E4A1E" stroke-width="11" stroke-linecap="round"/><circle cx="224" cy="550" r="24" fill="#FF8FA8" opacity="0.5"/><circle cx="456" cy="550" r="24" fill="#FF8FA8" opacity="0.5"/>
    <g transform="translate(640 590)"><path d="M-50 -60 L-64 -130 L-14 -84 Z M50 -60 L64 -130 L14 -84 Z" fill="#F2762E"/><ellipse cx="0" cy="20" rx="78" ry="96" fill="#FF9A3D"/><ellipse cx="0" cy="50" rx="46" ry="56" fill="#FFF1CF"/>
      <circle cx="-26" cy="-22" r="18" fill="#FFFFFF"/><circle cx="26" cy="-22" r="18" fill="#FFFFFF"/><circle cx="-24" cy="-20" r="9" fill="#2A1A14"/><circle cx="28" cy="-20" r="9" fill="#2A1A14"/><path d="M-14 10 Q 0 24 14 10" fill="none" stroke="#2A1A14" stroke-width="6" stroke-linecap="round"/><path d="M70 60 C 130 40, 140 -20, 100 -30" fill="none" stroke="#F2762E" stroke-width="22" stroke-linecap="round"/></g>
    ${sparkle(80, 240, 1, '#FFFBD0')}${sparkle(700, 300, 0.8, '#FFFBD0')}${sparkle(600, 160, 0.6, '#FFFFFF')}`,
  front: (c) => hills(c, c.gy + 6, 10, '#17402A', 172) + hills(c, c.gy + 100, 12, '#0C2A1A', 173),
};

const sailboat = (x, y, s, hull, sail) =>
  `<g transform="translate(${x} ${y}) scale(${s})"><path d="M-90 0 H90 L64 44 H-64 Z" fill="${hull}"/><path d="M-4 -10 V-200" stroke="#5A3A1E" stroke-width="8"/><path d="M6 -196 L96 -20 H6 Z" fill="${sail}"/><path d="M-12 -170 L-80 -20 H-12 Z" fill="#FFFFFF"/><path d="M-90 0 H90" stroke="#FFFFFF" stroke-width="6"/></g>`;

const harborKids = {
  id: 'seerr-304', title: 'Harbor\nKids', tagline: 'Every boat has a story', ink: '#FFFFFF', sub: '#FFE27A', scrim: '#0C2F55',
  defs: gradient('sky', [[0, '#FFB86B'], [0.6, '#FFE0A8'], [1, '#FFF3D6']]) + gradient('sea', [[0, '#2D9BC9'], [1, '#12477A']]),
  back: (c) => {
    let houses = '';
    const r = rng(181), palette = ['#F2553D', '#FFD84D', '#5BB5FF', '#FFFFFF', '#7FD957'];
    for (let x = 0, i = 0; x < c.w; i++) {
      const w = 90 + r() * 50, h = 110 + r() * 90, y = c.gy - 190 - h;
      houses += `<rect x="${x.toFixed(0)}" y="${y.toFixed(0)}" width="${w.toFixed(0)}" height="${(h + 10).toFixed(0)}" fill="${palette[i % 5]}"/><path d="M${x.toFixed(0)} ${y.toFixed(0)} L${(x + w / 2).toFixed(0)} ${(y - 44).toFixed(0)} L${(x + w).toFixed(0)} ${y.toFixed(0)} Z" fill="#8A3A2A"/><rect x="${(x + w * 0.35).toFixed(0)}" y="${(y + 30).toFixed(0)}" width="${(w * 0.3).toFixed(0)}" height="36" fill="#12477A" opacity="0.6"/>`;
      x += w + 4;
    }
    return fill(c, 'url(#sky)') + `<circle cx="${c.w * 0.8}" cy="${c.h * 0.16}" r="70" fill="#FFF6DA"/>` + bird(c.w * 0.3, c.h * 0.14, 0.9, '#FFFFFF') + bird(c.w * 0.4, c.h * 0.2, 0.6, '#FFFFFF') + houses +
      `<rect y="${c.gy - 190}" width="${c.w}" height="20" fill="#7A4A26"/><rect y="${c.gy - 170}" width="${c.w}" height="${c.h}" fill="url(#sea)"/>`;
  },
  focal: `${sailboat(250, 560, 1.3, '#E2463A', '#FFE27A')}${sailboat(590, 610, 0.9, '#12306B', '#FF8FA8')}
    <g fill="none" stroke="#FFFFFF" stroke-width="5" stroke-linecap="round" opacity="0.6"><path d="M60 650 h80 M420 590 h60 M660 690 h90 M330 690 h70"/></g>
    <circle cx="220" cy="536" r="20" fill="#12306B"/><circle cx="286" cy="540" r="16" fill="#12306B"/>`,
  front: (c) => {
    let posts = '';
    for (let x = 30; x < c.w; x += 180) posts += `<rect x="${x}" y="${c.gy + 20}" width="26" height="${c.h}" rx="8" fill="#5A3A1E"/>`;
    return posts + `<rect y="${c.gy + 50}" width="${c.w}" height="34" fill="#C98B4A"/><rect y="${c.gy + 84}" width="${c.w}" height="${c.h}" fill="#7A4A26"/>`;
  },
};

const balloon = (x, y, s, a, b) =>
  `<g transform="translate(${x} ${y}) scale(${s})"><path d="M-40 150 L-22 200 M40 150 L22 200" stroke="#5A3A1E" stroke-width="5"/><rect x="-26" y="200" width="52" height="40" rx="8" fill="#C98B4A"/>` +
  `<path d="M0 -150 C 110 -150, 150 -40, 110 60 C 90 110, 50 140, 40 160 H-40 C -50 140, -90 110, -110 60 C -150 -40, -110 -150, 0 -150 Z" fill="${a}"/>` +
  `<path d="M0 -150 C 50 -150, 66 -40, 50 60 C 42 110, 22 140, 18 160 H-18 C -22 140, -42 110, -50 60 C -66 -40, -50 -150, 0 -150 Z" fill="${b}"/><path d="M-40 160 H40" stroke="#5A3A1E" stroke-width="8" stroke-linecap="round"/></g>`;

const skyRangers = {
  id: 'seerr-305', title: 'Sky\nRangers', tagline: 'On patrol above the clouds', ink: '#FFFFFF', sub: '#FFF1A8', scrim: '#3A2A7A',
  defs: gradient('sky', [[0, '#5B4FD9'], [0.5, '#F28CB0'], [1, '#FFD98A']]),
  back: (c) => fill(c, 'url(#sky)') + `<circle cx="${c.w * 0.2}" cy="${c.gy - 40}" r="120" fill="#FFF6C9" opacity="0.9"/>` + range(c, c.gy + 20, 220, '#8A6FD0', 191, c.portrait ? 3 : 6) +
    (c.portrait ? '' : balloon(330, 260, 0.6, '#FFFFFF', '#5BB5FF')) + cloud(c.w * 0.14, c.gy - 60, 0.7, '#FFFFFF', '#F2C9E0') + cloud(c.w * 0.86, c.gy + 10, 0.9, '#FFFFFF', '#F2C9E0'),
  focal: `${balloon(400, 280, 1.5, '#E2463A', '#FFD84D')}${balloon(140, 420, 0.7, '#2FA36B', '#B8FFD0')}${balloon(680, 340, 0.8, '#FF8A4C', '#FFF1CF')}
    ${star5(400, 250, 40, '#FFFFFF')}${bird(250, 150, 0.8, '#FFFFFF')}${bird(600, 120, 0.6, '#FFFFFF')}`,
  front: (c) => cloud(c.w * 0.3, c.gy + 90, 1.2, '#FFFFFF', '#F2C9E0') + cloud(c.w * 0.75, c.gy + 130, 1.4, '#FFFFFF', '#F2C9E0') + cloud(c.w * 0.02, c.gy + 150, 1, '#FFFFFF', '#F2C9E0'),
};

export const discoverScenes = [lanternValley, paperKites, tidepoolFriends, cometGarden, pebblePatrol, mossAndMo, harborKids, skyRangers];
