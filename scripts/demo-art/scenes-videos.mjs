// Original thumbnails for the sample Learning Videos library and the sample Youtarr catalog.
// `thumbnail` adds a wide image with the title on it, as a video thumbnail has it, next to the clean backdrop.

import {bird, cloud, fill, gradient, hills, pine, radial, rng, roundTree, sparkle, star5, stars} from './kit.mjs';

const video = (scene) => ({thumbnail: true, ...scene});

const bridgeBasics = video({
  id: 'bridge-basics', title: 'How\nBridges\nWork', tagline: 'Engineering', kicker: 'Engineering', ink: '#FFF6E0', sub: '#FFD27F', scrim: '#3A1420',
  defs: gradient('sky', [[0, '#5B3A8C'], [0.5, '#F2708A'], [1, '#FFD27F']]) + gradient('sea', [[0, '#F7A65A'], [0.25, '#7A5AA8'], [1, '#2A2F6B']]),
  back: (c) => fill(c, 'url(#sky)') + `<circle cx="${c.fx + 400 * c.fs}" cy="${c.gy - 90}" r="130" fill="#FFF3C9" opacity="0.9"/>` + `<rect y="${c.gy - 60}" width="${c.w}" height="${c.h}" fill="url(#sea)"/>` +
    `<rect y="${c.gy - 150}" width="${c.w}" height="24" fill="#B5302A"/><rect y="${c.gy - 126}" width="${c.w}" height="8" fill="#7A1F22"/>`,
  focal: () => {
    let hangers = '';
    for (let x = 250; x < 560; x += 30) {
      const t = (x - 220) / 360, y = 260 + 4 * 260 * t * (1 - t) * 1.0;
      hangers += `<path d="M${x} ${y.toFixed(0)} V552"/>`;
    }
    for (let x = 20; x < 220; x += 30) {
      const t = x / 220, y = 548 - (548 - 260) * t * t;
      hangers += `<path d="M${x} ${y.toFixed(0)} V552"/><path d="M${800 - x} ${y.toFixed(0)} V552"/>`;
    }
    return `<g fill="none" stroke="#FFE0D0" stroke-width="4" opacity="0.9">${hangers}</g>
    <g fill="none" stroke="#E2463A" stroke-width="12" stroke-linecap="round"><path d="M220 260 Q 400 780 580 260"/><path d="M220 260 Q 150 520 0 548"/><path d="M580 260 Q 650 520 800 548"/></g>
    <g fill="#C73528"><rect x="196" y="230" width="48" height="480" rx="6"/><rect x="556" y="230" width="48" height="480" rx="6"/></g>
    <g fill="#8A1F22"><rect x="190" y="300" width="60" height="16"/><rect x="190" y="420" width="60" height="16"/><rect x="550" y="300" width="60" height="16"/><rect x="550" y="420" width="60" height="16"/></g>
    <g transform="translate(400 660)"><path d="M-70 0 H70 L50 30 H-50 Z" fill="#FFF6E0"/><path d="M0 0 V-90 L50 -20 H0" fill="#FFF6E0" stroke="#3A1420" stroke-width="4"/></g>`;
  },
  front: (c) => hills(c, c.gy + 60, 5, '#23265A', 3),
});

const backyardSky = video({
  id: 'backyard-sky', title: 'Backyard\nAstronomy', tagline: 'Space', kicker: 'Space', ink: '#F2F6FF', sub: '#9EDBFF', scrim: '#050A22',
  defs: gradient('sky', [[0, '#050A22'], [0.7, '#1B2A6B'], [1, '#3C4FA8']]),
  back: (c) => fill(c, 'url(#sky)') + stars(c, 91, c.portrait ? 140 : 240, c.gy) + roundTree(c.w * 0.04, c.gy + 20, 2.2, '#0B1535', '#000000'),
  focal: `<g fill="none" stroke="#9EDBFF" stroke-width="4" opacity="0.8"><path d="M120 120 L230 90 L330 150 L300 250 L190 270 Z M330 150 L450 110"/></g>
    <g fill="#FFFFFF"><circle cx="120" cy="120" r="9"/><circle cx="230" cy="90" r="7"/><circle cx="330" cy="150" r="10"/><circle cx="300" cy="250" r="7"/><circle cx="190" cy="270" r="8"/><circle cx="450" cy="110" r="8"/></g>
    <path d="M660 110 A80 80 0 1 0 720 250 A62 62 0 1 1 660 110 Z" fill="#FFE9A8"/>
    <g stroke="#C7CFDB" stroke-width="12" stroke-linecap="round"><path d="M400 500 L300 706 M400 500 L500 706 M400 500 V706"/></g>
    <g transform="rotate(-36 400 470)"><rect x="210" y="420" width="330" height="100" rx="20" fill="#F2F6FF"/><rect x="520" y="404" width="90" height="132" rx="20" fill="#E2463A"/><rect x="150" y="446" width="70" height="48" rx="10" fill="#2A3A7A"/><rect x="300" y="420" width="26" height="100" fill="#E2463A"/><circle cx="604" cy="470" r="44" fill="#9EDBFF" opacity="0.6"/></g>
    <circle cx="400" cy="500" r="20" fill="#2A3A7A"/>${sparkle(560, 340, 1, '#FFE9A8')}${sparkle(90, 400, 0.8, '#FFFFFF')}`,
  front: (c) => hills(c, c.gy + 2, 8, '#0B1535', 92) + hills(c, c.gy + 100, 12, '#060B22', 93),
});

const tinyGarden = video({
  id: 'tiny-garden', title: 'Make a\nTiny\nGarden', tagline: 'Growing', kicker: 'Growing', ink: '#103D2A', sub: '#1F7A4D', scrim: '#E6FBE0',
  defs: gradient('sky', [[0, '#C8F4D8'], [1, '#F4FFE0']]) + gradient('glass', [[0, '#FFFFFF', 0.75], [1, '#D8F5F0', 0.5]]) + `<clipPath id="jar"><path d="M250 300 C 180 330, 170 420, 170 520 V620 C 170 680, 200 700, 250 700 H550 C 600 700, 630 680, 630 620 V520 C 630 420, 620 330, 550 300 Z"/></clipPath>`,
  back: (c) => fill(c, 'url(#sky)') + `<circle cx="${c.w * 0.86}" cy="${c.h * 0.14}" r="60" fill="#FFE27A"/>` + `<rect y="${c.gy - 4}" width="${c.w}" height="${c.h}" fill="#F2C48A"/><rect y="${c.gy - 4}" width="${c.w}" height="18" fill="#D9A05B"/>`,
  focal: `<g clip-path="url(#jar)"><rect x="150" y="280" width="500" height="440" fill="url(#glass)"/><path d="M150 600 C 250 570, 350 610, 450 590 S 600 580, 650 600 V720 H150 Z" fill="#6B4423"/><path d="M150 650 C 260 630, 380 660, 650 640 V720 H150 Z" fill="#4A2F18"/>
      <path d="M300 600 C 300 520, 290 470, 300 430" stroke="#2E8B57" stroke-width="10" fill="none" stroke-linecap="round"/><path d="M300 470 C 240 460, 216 420, 220 390 C 270 394, 298 430, 300 470 Z M300 520 C 350 510, 380 474, 378 446 C 334 450, 304 482, 300 520 Z" fill="#3FB56B"/>
      <path d="M470 600 V500" stroke="#2E8B57" stroke-width="10" stroke-linecap="round"/><path d="M470 520 C 430 500, 420 470, 430 446 C 462 458, 474 490, 470 520 Z M470 540 C 510 524, 524 496, 518 470 C 486 480, 470 508, 470 540 Z" fill="#7FD957"/>
      <rect x="376" y="548" width="20" height="50" rx="8" fill="#FFF1CF"/><path d="M340 552 C 340 510, 432 510, 432 552 Z" fill="#E2463A"/><circle cx="366" cy="536" r="7" fill="#FFFFFF"/><circle cx="400" cy="528" r="6" fill="#FFFFFF"/>
      <ellipse cx="560" cy="600" rx="38" ry="22" fill="#A9B4AE"/><path d="M230 420 L260 520" stroke="#FFFFFF" stroke-width="16" stroke-linecap="round" opacity="0.6"/></g>
    <path d="M250 300 C 180 330, 170 420, 170 520 V620 C 170 680, 200 700, 250 700 H550 C 600 700, 630 680, 630 620 V520 C 630 420, 620 330, 550 300" fill="none" stroke="#2A6B5A" stroke-width="12"/>
    <rect x="236" y="250" width="328" height="58" rx="20" fill="#C98B4A"/><rect x="236" y="250" width="328" height="20" rx="10" fill="#E0A865"/>
    <g transform="translate(700 620)"><rect x="-56" y="-60" width="100" height="140" rx="14" fill="#5BB5FF"/><path d="M-56 -30 L-110 -80 M-112 -84 l-16 -6 M-112 -84 l-8 -16 M-112 -84 l-18 -14" stroke="#2D7FD0" stroke-width="12" stroke-linecap="round"/><path d="M44 -30 C 90 -30, 90 40, 44 40" fill="none" stroke="#2D7FD0" stroke-width="12"/></g>
    <g transform="translate(96 650)"><path d="M-50 -40 H50 L38 54 H-38 Z" fill="#E07A4A"/><rect x="-58" y="-56" width="116" height="24" rx="8" fill="#C7613A"/><path d="M0 -56 C 0 -100, -30 -120, -44 -130 M0 -80 C 10 -110, 34 -116, 46 -116" stroke="#2E8B57" stroke-width="8" fill="none" stroke-linecap="round"/></g>`,
});

const scienceSound = video({
  id: 'science-sound', title: 'The\nScience\nof Sound', tagline: 'Experiments', kicker: 'Experiments', ink: '#FFFFFF', sub: '#FFE27A', scrim: '#160B3F',
  defs: gradient('sky', [[0, '#2A1470'], [1, '#7B2FBE']], {x2: 1, y2: 1}) + radial('cone', [[0, '#12082E'], [0.6, '#2A1A5A'], [1, '#12082E']]),
  back: (c) => {
    let wave = `M0 ${c.h * 0.5} `;
    for (let x = 0; x <= c.w; x += 20) wave += `L${x} ${(c.h * 0.5 + Math.sin(x / 46) * 60 * Math.sin(x / 300)).toFixed(1)} `;
    return fill(c, 'url(#sky)') + `<path d="${wave}" fill="none" stroke="#FFE27A" stroke-width="7" opacity="0.5"/>`;
  },
  focal: `<g fill="none" stroke="#7FF0E0" stroke-width="10" stroke-linecap="round"><path d="M560 250 A220 220 0 0 1 560 590" opacity="0.9"/><path d="M620 190 A300 300 0 0 1 620 650" opacity="0.6"/><path d="M680 130 A380 380 0 0 1 680 710" opacity="0.35"/></g>
    <rect x="150" y="150" width="380" height="556" rx="44" fill="#F25F8C"/><rect x="172" y="172" width="336" height="512" rx="30" fill="#D9457A"/>
    <circle cx="340" cy="500" r="140" fill="#FFF1F6"/><circle cx="340" cy="500" r="118" fill="url(#cone)"/><circle cx="340" cy="500" r="44" fill="#F25F8C"/>
    <circle cx="340" cy="270" r="64" fill="#FFF1F6"/><circle cx="340" cy="270" r="48" fill="url(#cone)"/><circle cx="340" cy="270" r="16" fill="#F25F8C"/>
    <g fill="#FFE27A"><g transform="translate(640 420)"><ellipse cx="-16" cy="50" rx="26" ry="19" transform="rotate(-20 -16 50)"/><rect x="2" y="-60" width="9" height="112"/><path d="M2 -60 C 36 -52, 60 -26, 52 8 C 44 -18, 26 -30, 11 -32 Z"/></g></g>
    ${sparkle(90, 220, 1.2, '#FFFFFF')}${sparkle(700, 90, 0.9, '#FFE27A')}`,
});

const friendlyDragons = video({
  id: 'friendly-dragons', title: 'Drawing\nFriendly\nDragons', tagline: 'Art', kicker: 'Art', ink: '#3A2A14', sub: '#B5651D', scrim: '#FFF3CC',
  defs: gradient('paper', [[0, '#FFF6D6'], [1, '#FFE49A']]) + gradient('dragon', [[0, '#7FE08A'], [1, '#2FA36B']]),
  back: (c) => {
    let grid = '';
    for (let x = 40; x < c.w; x += 60) grid += `<path d="M${x} 0 V${c.h}"/>`;
    for (let y = 40; y < c.h; y += 60) grid += `<path d="M0 ${y} H${c.w}"/>`;
    return fill(c, 'url(#paper)') + `<g stroke="#F0C36B" stroke-width="2" opacity="0.5">${grid}</g>`;
  },
  focal: `<path d="M560 520 C 700 520, 740 620, 690 680 C 664 640, 620 620, 560 620 Z" fill="#2FA36B"/><path d="M690 680 l34 -30 l-4 44 z" fill="#FFB23F"/>
    <path d="M250 330 C 170 230, 90 240, 60 300 C 120 300, 150 340, 170 400 C 200 380, 232 370, 260 380 Z" fill="#FFB23F"/>
    <path d="M250 706 C 200 640, 210 440, 330 400 C 460 360, 600 440, 600 590 C 600 660, 560 700, 520 706 Z" fill="url(#dragon)"/>
    <path d="M320 706 C 290 640, 300 520, 380 490 C 460 470, 520 540, 510 620 C 504 670, 480 700, 460 706 Z" fill="#FFF1B8"/><g stroke="#F0C36B" stroke-width="6" fill="none"><path d="M330 560 H500 M318 620 H508 M330 676 H486"/></g>
    <g fill="#FFB23F"><path d="M560 430 l34 -50 l14 58 z M596 500 l46 -34 l-6 60 z M604 580 l48 -14 l-22 50 z"/></g>
    <path d="M190 330 C 150 220, 250 130, 360 150 C 470 170, 500 280, 440 350 C 390 410, 240 420, 190 330 Z" fill="url(#dragon)"/>
    <path d="M250 160 l-6 -70 l52 46 z M370 152 l34 -62 l22 68 z" fill="#FFB23F"/>
    <circle cx="280" cy="250" r="34" fill="#FFFFFF"/><circle cx="390" cy="256" r="34" fill="#FFFFFF"/><circle cx="288" cy="256" r="16" fill="#1E2A1A"/><circle cx="398" cy="262" r="16" fill="#1E2A1A"/><circle cx="294" cy="250" r="5" fill="#FFFFFF"/><circle cx="404" cy="256" r="5" fill="#FFFFFF"/>
    <path d="M250 330 Q 330 380 410 336" fill="none" stroke="#1E5A3A" stroke-width="9" stroke-linecap="round"/><circle cx="238" cy="304" r="8" fill="#1E5A3A"/><circle cx="270" cy="312" r="8" fill="#1E5A3A"/><circle cx="216" cy="330" r="20" fill="#FF8FA8" opacity="0.6"/><circle cx="446" cy="330" r="20" fill="#FF8FA8" opacity="0.6"/>
    <g transform="rotate(34 690 300)"><rect x="668" y="120" width="44" height="250" fill="#5BB5FF"/><path d="M668 370 H712 L690 430 Z" fill="#FFE9C7"/><path d="M680 404 H700 L690 430 Z" fill="#3A2A14"/><rect x="668" y="96" width="44" height="40" rx="12" fill="#FF8FA8"/></g>
    <path d="M560 470 C 600 440, 630 450, 650 430" fill="none" stroke="#3A2A14" stroke-width="5" stroke-linecap="round" stroke-dasharray="2 14"/>`,
});

const birdFeeder = video({
  id: 'bird-feeder', title: 'Build a\nBird\nFeeder', tagline: 'Woodwork', kicker: 'Woodwork', ink: '#FFFFFF', sub: '#FFE27A', scrim: '#0F4A63',
  defs: gradient('sky', [[0, '#3FA9D9'], [1, '#C8F0FF']]) + gradient('wood', [[0, '#E0A865'], [1, '#B5773A']]),
  back: (c) => fill(c, 'url(#sky)') + cloud(c.w * 0.2, c.h * 0.2, 0.55) + cloud(c.w * 0.62, c.h * 0.74, 0.45) +
    `<path d="M${c.w} ${c.fy + 60} C ${c.fx + 620} ${c.fy + 40}, ${c.fx + 420} ${c.fy + 110}, ${c.fx + 150} ${c.fy + 70}" fill="none" stroke="#6B4423" stroke-width="30" stroke-linecap="round"/>`,
  focal: `<g fill="#3FB56B"><ellipse cx="210" cy="60" rx="56" ry="24" transform="rotate(-24 210 60)"/><ellipse cx="560" cy="50" rx="60" ry="26" transform="rotate(18 560 50)"/><ellipse cx="680" cy="110" rx="50" ry="22" transform="rotate(-10 680 110)"/></g>
    <path d="M400 80 V230" stroke="#3A2A20" stroke-width="7"/>
    <path d="M180 330 L400 210 L620 330 Z" fill="#E2463A"/><path d="M160 344 L400 214 L640 344" fill="none" stroke="#B5302A" stroke-width="22" stroke-linecap="round" stroke-linejoin="round"/>
    <rect x="250" y="340" width="300" height="200" fill="url(#wood)"/><rect x="270" y="360" width="260" height="130" rx="10" fill="#FFF6DA" opacity="0.55"/>
    <path d="M270 490 C 320 440, 380 470, 420 450 S 500 440, 530 490 Z" fill="#F2C14E"/><g fill="#B5773A"><circle cx="320" cy="474" r="6"/><circle cx="370" cy="468" r="6"/><circle cx="430" cy="470" r="6"/><circle cx="480" cy="476" r="6"/><circle cx="400" cy="482" r="6"/></g>
    <rect x="150" y="536" width="500" height="34" rx="12" fill="#C98B4A"/><rect x="150" y="536" width="500" height="12" rx="6" fill="#E0A865"/>
    <g transform="translate(210 490)"><ellipse cx="0" cy="0" rx="54" ry="46" fill="#F2553D"/><circle cx="34" cy="-34" r="30" fill="#F2553D"/><path d="M58 -38 L92 -30 L58 -20 Z" fill="#FFB23F"/><circle cx="42" cy="-40" r="7" fill="#22201C"/><path d="M-50 -6 L-98 -30 L-80 10 Z" fill="#C73528"/><path d="M-20 -6 C 0 -24, 30 -10, 30 14 C 10 20, -14 14, -20 -6 Z" fill="#C73528"/><path d="M-8 44 V60 M14 44 V60" stroke="#3A2A20" stroke-width="5"/></g>
    <g transform="translate(590 492) scale(-0.86 0.86)"><ellipse cx="0" cy="0" rx="54" ry="46" fill="#2D9BF0"/><circle cx="34" cy="-34" r="30" fill="#2D9BF0"/><path d="M58 -38 L92 -30 L58 -20 Z" fill="#FFB23F"/><circle cx="42" cy="-40" r="7" fill="#22201C"/><path d="M-50 -6 L-98 -30 L-80 10 Z" fill="#1E7FD6"/><ellipse cx="6" cy="14" rx="30" ry="22" fill="#FFF6DA"/><path d="M-8 44 V60 M14 44 V60" stroke="#3A2A20" stroke-width="5"/></g>
    ${bird(120, 240, 0.8, '#FFFFFF')}${bird(700, 300, 0.6, '#FFFFFF')}`,
  front: (c) => hills(c, c.gy + 60, 14, '#3FB56B', 95) + hills(c, c.gy + 120, 12, '#2E8B57', 96),
});

const cloudJournal = video({
  id: 'cloud-journal', title: 'Start a\nCloud\nJournal', tagline: 'Weather', kicker: 'Weather', ink: '#FFFFFF', sub: '#FFF1A8', scrim: '#1B4FA8',
  defs: gradient('sky', [[0, '#2E7BE0'], [1, '#9BD8FF']]),
  back: (c) => fill(c, 'url(#sky)') + cloud(c.w * 0.2, c.h * 0.16, 0.7) + cloud(c.w * 0.86, c.h * 0.2, 0.5) + cloud(c.w * 0.5, c.h * 0.86, 0.9) + cloud(c.w * 0.06, c.h * 0.78, 0.6),
  focal: `<g transform="rotate(-8 400 400)"><rect x="150" y="110" width="500" height="600" rx="24" fill="#12306B" opacity="0.25" transform="translate(16 18)"/>
      <rect x="150" y="110" width="500" height="600" rx="24" fill="#FFFDF4"/><rect x="150" y="110" width="500" height="70" rx="24" fill="#FF7A5C"/><rect x="150" y="150" width="500" height="30" fill="#FF7A5C"/>
      <g fill="#12306B">${[200, 260, 320, 380, 440, 500, 560, 600].map((x) => `<circle cx="${x}" cy="110" r="12"/>`).join('')}</g>
      <g fill="none" stroke="#12306B" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"><path d="M220 330 C 190 330, 190 290, 222 290 C 226 250, 286 246, 296 282 C 330 270, 356 306, 330 330 Z"/><path d="M430 300 h150 M430 330 h110"/>
        <path d="M210 470 C 250 440, 290 500, 330 470 M210 500 C 250 470, 290 530, 330 500"/><path d="M430 470 h150 M430 500 h90"/>
        <path d="M220 640 C 200 640, 196 610, 222 606 C 222 560, 300 552, 306 600 C 340 596, 348 640, 320 640 Z M250 660 l-12 26 M286 660 l-12 26"/><path d="M430 620 h150 M430 650 h120"/></g>
      <path d="M200 400 H600 M200 560 H600" stroke="#C9D6EA" stroke-width="4"/></g>
    <g transform="rotate(38 670 500)"><rect x="648" y="330" width="44" height="260" fill="#FFD23F"/><path d="M648 590 H692 L670 650 Z" fill="#FFE9C7"/><path d="M660 624 H680 L670 650 Z" fill="#12306B"/><rect x="648" y="306" width="44" height="40" rx="12" fill="#FF8FA8"/></g>`,
});

const paperCircuits = video({
  id: 'paper-circuits', title: 'Make a\nPaper\nCircuit', tagline: 'Electronics', kicker: 'Electronics', ink: '#FFFFFF', sub: '#FFD27F', scrim: '#0A1433',
  defs: gradient('sky', [[0, '#0A1433'], [1, '#1F3A8A']], {x2: 1, y2: 1}) + radial('led', [[0, '#FFFBD0', 0.95], [0.4, '#FFE27A', 0.6], [1, '#FFE27A', 0]]),
  back: (c) => {
    const r = rng(101);
    let traces = '';
    for (let i = 0; i < (c.portrait ? 7 : 12); i++) {
      const x = r() * c.w, y = r() * c.h, len = 80 + r() * 160;
      traces += `<path d="M${x.toFixed(0)} ${y.toFixed(0)} h${len.toFixed(0)} v${(60 + r() * 80).toFixed(0)}" fill="none" stroke="#5B8CFF" stroke-width="4" opacity="0.25"/><circle cx="${x.toFixed(0)}" cy="${y.toFixed(0)}" r="8" fill="#5B8CFF" opacity="0.3"/>`;
    }
    return fill(c, 'url(#sky)') + traces;
  },
  focal: `<g transform="rotate(-7 400 420)"><rect x="130" y="150" width="540" height="540" rx="18" fill="#000000" opacity="0.25" transform="translate(14 18)"/><rect x="130" y="150" width="540" height="540" rx="18" fill="#FFF8E6"/>
      <path d="M230 580 H560 V300 H400" fill="none" stroke="#E08A3C" stroke-width="20" stroke-linejoin="round"/><path d="M230 580 V300 H330" fill="none" stroke="#E08A3C" stroke-width="20" stroke-linejoin="round"/>
      <path d="M230 580 H560 V300 H400 M230 580 V300 H330" fill="none" stroke="#FFC27A" stroke-width="5" stroke-dasharray="14 12"/>
      <circle cx="366" cy="290" r="170" fill="url(#led)"/>${star5(366, 290, 78, '#FFE27A')}<circle cx="366" cy="290" r="26" fill="#FFFBD0"/><path d="M330 300 H346 M386 300 H402" stroke="#8A8F98" stroke-width="8"/>
      <circle cx="230" cy="580" r="54" fill="#C7CFDB"/><circle cx="230" cy="580" r="42" fill="#E9EEF5"/><path d="M212 580 H248 M230 562 V598" stroke="#8A8F98" stroke-width="8" stroke-linecap="round"/>
      <rect x="470" y="556" width="96" height="48" rx="10" fill="#9EEE73"/><path d="M490 580 h56" stroke="#1F7A4D" stroke-width="8" stroke-linecap="round"/></g>
    ${sparkle(120, 110, 1.1, '#FFE27A')}${sparkle(700, 160, 0.9, '#FFFFFF')}${sparkle(690, 640, 0.7, '#FFE27A')}`,
});

const breadScience = video({
  id: 'bread-science', title: 'The\nScience\nof Bread', tagline: 'Kitchen', kicker: 'Kitchen', ink: '#4A2A0E', sub: '#A8551E', scrim: '#FFE9BE',
  defs: gradient('sky', [[0, '#FFE9BE'], [1, '#F7B267']]) + gradient('loaf', [[0, '#E9A04B'], [1, '#B5651D']]),
  back: (c) => fill(c, 'url(#sky)') + `<rect y="${c.gy - 10}" width="${c.w}" height="${c.h}" fill="#C98B4A"/><rect y="${c.gy - 10}" width="${c.w}" height="20" fill="#E0A865"/>`,
  focal: `<g transform="translate(150 300) rotate(-14)" fill="none" stroke="#C98B2E" stroke-width="9" stroke-linecap="round"><path d="M0 300 V0"/><g fill="#F2C14E" stroke="none"><ellipse cx="-22" cy="20" rx="14" ry="28" transform="rotate(-24 -22 20)"/><ellipse cx="22" cy="20" rx="14" ry="28" transform="rotate(24 22 20)"/><ellipse cx="-22" cy="76" rx="14" ry="28" transform="rotate(-24 -22 76)"/><ellipse cx="22" cy="76" rx="14" ry="28" transform="rotate(24 22 76)"/><ellipse cx="-22" cy="132" rx="14" ry="28" transform="rotate(-24 -22 132)"/><ellipse cx="22" cy="132" rx="14" ry="28" transform="rotate(24 22 132)"/><ellipse cx="0" cy="-22" rx="14" ry="30"/></g></g>
    <g fill="#FFFFFF" opacity="0.9"><circle cx="560" cy="250" r="34"/><circle cx="620" cy="180" r="24"/><circle cx="520" cy="160" r="18"/><circle cx="600" cy="110" r="12"/></g><g fill="none" stroke="#F2C14E" stroke-width="5"><circle cx="560" cy="250" r="34"/><circle cx="620" cy="180" r="24"/><circle cx="520" cy="160" r="18"/></g>
    <path d="M120 700 C 90 560, 150 400, 400 400 C 650 400, 710 560, 680 700 Z" fill="url(#loaf)"/><path d="M150 660 C 140 540, 200 440, 400 440 C 600 440, 660 540, 650 660" fill="none" stroke="#F7C97A" stroke-width="12" opacity="0.6" stroke-linecap="round"/>
    <g fill="none" stroke="#FFE9BE" stroke-width="16" stroke-linecap="round"><path d="M270 470 C 300 520, 300 570, 280 620"/><path d="M400 450 C 430 510, 430 570, 410 630"/><path d="M530 470 C 560 520, 560 570, 540 620"/></g>
    <g fill="#FFFFFF" opacity="0.8"><circle cx="210" cy="560" r="5"/><circle cx="340" cy="500" r="4"/><circle cx="480" cy="540" r="5"/><circle cx="600" cy="590" r="4"/><circle cx="360" cy="640" r="5"/></g>`,
});

const mapCompass = video({
  id: 'map-compass', title: 'Maps and\nCompasses', tagline: 'Outdoors', kicker: 'Outdoors', ink: '#FFFFFF', sub: '#FFE27A', scrim: '#0C3B36',
  defs: gradient('sky', [[0, '#1F8A7A'], [1, '#7FD6A8']], {x2: 1, y2: 1}) + radial('face', [[0, '#FFFFFF'], [1, '#EAF2F0']]),
  back: (c) => {
    let lines = '';
    for (let i = 0; i < 9; i++) lines += `<ellipse cx="${c.w * 0.3}" cy="${c.h * 0.4}" rx="${120 + i * 150}" ry="${70 + i * 100}" fill="none" stroke="#FFFFFF" stroke-width="4" opacity="0.14" transform="rotate(-18 ${c.w * 0.3} ${c.h * 0.4})"/>`;
    return fill(c, 'url(#sky)') + lines + pine(c.w * 0.1, c.h * 0.9, 1.2, '#0F5A4F', '#0F5A4F') + pine(c.w * 0.18, c.h * 0.96, 0.9, '#136B5E', '#136B5E');
  },
  focal: `<path d="M60 690 C 160 600, 120 480, 220 420 S 320 300, 280 200" fill="none" stroke="#FFF6DA" stroke-width="7" stroke-linecap="round" stroke-dasharray="4 22"/><path d="M262 176 l36 48 M298 176 l-36 48" stroke="#E2463A" stroke-width="12" stroke-linecap="round"/>
    <circle cx="430" cy="430" r="262" fill="#0C3B36" opacity="0.3" transform="translate(14 18)"/><circle cx="430" cy="430" r="262" fill="#F2C14E"/><circle cx="430" cy="430" r="232" fill="url(#face)"/>
    <g stroke="#0C3B36" stroke-width="8" stroke-linecap="round">${Array.from({length: 16}, (_, i) => `<path d="M430 214 V${i % 4 === 0 ? 250 : 234}" transform="rotate(${i * 22.5} 430 430)"/>`).join('')}</g>
    <g transform="rotate(32 430 430)"><path d="M430 240 L474 430 H386 Z" fill="#E2463A"/><path d="M430 620 L474 430 H386 Z" fill="#12306B"/><path d="M430 240 L430 430 H386 Z" fill="#FF7A6B"/></g>
    <circle cx="430" cy="430" r="26" fill="#F2C14E" stroke="#0C3B36" stroke-width="8"/><rect x="398" y="130" width="64" height="50" rx="16" fill="#F2C14E"/><circle cx="430" cy="126" r="34" fill="none" stroke="#F2C14E" stroke-width="14"/>`,
});

const shadowTheater = video({
  id: 'shadow-theater', title: 'Build a\nShadow\nTheater', tagline: 'Craft', kicker: 'Craft', ink: '#FFF3D6', sub: '#FFC978', scrim: '#160A2E',
  defs: gradient('sky', [[0, '#160A2E'], [1, '#3B1D6B']]) + radial('screen', [[0, '#FFF6C9'], [0.7, '#FFD27F'], [1, '#F7A65A']]) + radial('halo', [[0, '#FFD27F', 0.45], [1, '#FFD27F', 0]]),
  back: (c) => fill(c, 'url(#sky)') + `<circle cx="${c.fx + 400 * c.fs}" cy="${c.fy + 400 * c.fs}" r="${560 * c.fs}" fill="url(#halo)"/>` + `<rect y="${c.gy - 4}" width="${c.w}" height="${c.h}" fill="#241043"/>`,
  focal: `<rect x="90" y="130" width="620" height="576" rx="16" fill="#B5773A"/><rect x="90" y="130" width="620" height="60" rx="16" fill="#C98B4A"/>
    <rect x="150" y="210" width="500" height="400" rx="10" fill="url(#screen)"/>
    <path d="M90 130 H710 L650 210 H150 Z" fill="#E2463A"/><path d="M150 210 C 150 300, 190 330, 230 330 C 200 290, 200 240, 220 210 Z M650 210 C 650 300, 610 330, 570 330 C 600 290, 600 240, 580 210 Z" fill="#C73528"/>
    <g fill="#3A1D10"><path d="M300 520 C 250 520, 240 450, 290 440 C 280 400, 290 330, 308 330 C 322 330, 324 400, 318 436 C 330 400, 348 340, 364 346 C 376 352, 356 420, 340 448 C 390 460, 380 520, 340 520 Z"/><circle cx="262" cy="486" r="18"/><rect x="306" y="516" width="8" height="110"/>
      <path d="M500 520 V470 C 440 470, 440 380, 480 380 C 470 320, 560 310, 560 370 C 610 370, 610 470, 520 470 V520 Z"/><rect x="506" y="516" width="8" height="110"/></g>
    ${star5(420, 300, 30, '#3A1D10')}<path d="M420 326 V626" stroke="#3A1D10" stroke-width="6"/>
    <path d="M150 560 C 240 530, 320 570, 400 550 S 580 540, 650 566 V610 H150 Z" fill="#3A1D10"/>
    ${sparkle(60, 80, 1, '#FFE27A')}${sparkle(740, 100, 0.8, '#FFFFFF')}`,
});

const pondWatch = video({
  id: 'pond-watch', title: 'Life in\na Small\nPond', tagline: 'Nature', kicker: 'Nature', ink: '#FFFFFF', sub: '#D8FFB0', scrim: '#0A3B3A',
  defs: gradient('sky', [[0, '#7FD6C0'], [1, '#D8FFE0']]) + gradient('water', [[0, '#3FB5C9'], [1, '#146B8A']]),
  back: (c) => fill(c, 'url(#sky)') + hills(c, c.gy - 300, 30, '#5FBF7A', 111) + roundTree(c.w * 0.08, c.gy - 260, 1.6, '#2E8B57', '#000000') + roundTree(c.w * 0.92, c.gy - 280, 1.3, '#3FA864', '#000000') +
    hills(c, c.gy - 240, 12, 'url(#water)', 112),
  focal: `<g stroke="#2E7A4A" stroke-width="10" stroke-linecap="round"><path d="M90 700 V330 M140 700 V400 M700 700 V360 M740 700 V430"/></g><g fill="#7A4A26"><rect x="76" y="290" width="28" height="90" rx="14"/><rect x="126" y="360" width="28" height="80" rx="14"/><rect x="686" y="320" width="28" height="90" rx="14"/><rect x="726" y="392" width="28" height="76" rx="14"/></g>
    <g fill="none" stroke="#FFFFFF" stroke-width="5" opacity="0.5"><ellipse cx="560" cy="610" rx="90" ry="18"/><ellipse cx="560" cy="610" rx="140" ry="30"/><ellipse cx="220" cy="520" rx="60" ry="12"/></g>
    <path d="M400 610 m-190 0 a190 60 0 1 0 380 0 a190 60 0 1 0 -380 0 M400 610 L560 560 L590 610 Z" fill="#3FB56B" fill-rule="evenodd"/><ellipse cx="620" cy="500" rx="80" ry="24" fill="#58C97E"/><ellipse cx="170" cy="640" rx="90" ry="26" fill="#58C97E"/>
    <g transform="translate(630 486)"><path d="M0 0 C -30 -30, -20 -60, 0 -66 C 20 -60, 30 -30, 0 0 Z" fill="#FF8FB8"/><path d="M0 0 C -50 -10, -56 -40, -44 -54 C -20 -48, -6 -24, 0 0 Z M0 0 C 50 -10, 56 -40, 44 -54 C 20 -48, 6 -24, 0 0 Z" fill="#FFB8D4"/></g>
    <g transform="translate(370 560)"><ellipse cx="0" cy="20" rx="120" ry="76" fill="#4FBF4A"/><path d="M-110 60 C -160 60, -170 100, -120 100 H-60 Z M110 60 C 160 60, 170 100, 120 100 H60 Z" fill="#3FA03C"/><ellipse cx="0" cy="44" rx="74" ry="46" fill="#D8F5A0"/>
      <circle cx="-56" cy="-50" r="42" fill="#4FBF4A"/><circle cx="56" cy="-50" r="42" fill="#4FBF4A"/><circle cx="-56" cy="-54" r="26" fill="#FFFFFF"/><circle cx="56" cy="-54" r="26" fill="#FFFFFF"/><circle cx="-52" cy="-52" r="13" fill="#1E2A1A"/><circle cx="60" cy="-52" r="13" fill="#1E2A1A"/>
      <path d="M-60 6 Q 0 44 60 6" fill="none" stroke="#1E5A1E" stroke-width="8" stroke-linecap="round"/><circle cx="-84" cy="10" r="14" fill="#FF8FA8" opacity="0.6"/><circle cx="84" cy="10" r="14" fill="#FF8FA8" opacity="0.6"/></g>
    <g transform="translate(250 230) rotate(-20)"><ellipse cx="-36" cy="-18" rx="50" ry="16" fill="#FFFFFF" opacity="0.8" transform="rotate(-16)"/><ellipse cx="-36" cy="18" rx="50" ry="16" fill="#FFFFFF" opacity="0.6" transform="rotate(16)"/><rect x="-80" y="-7" width="150" height="14" rx="7" fill="#2D7FD0"/><circle cx="76" cy="0" r="15" fill="#12306B"/></g>`,
});

export const videoScenes = [
  bridgeBasics, backyardSky, tinyGarden, scienceSound, friendlyDragons, birdFeeder,
  cloudJournal, paperCircuits, breadScience, mapCompass, shadowTheater, pondWatch,
];
