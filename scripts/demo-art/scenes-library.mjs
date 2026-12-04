// Original drawings for the sample library's fictional movies and shows.

import {bird, bunting, cloud, fill, flower, gradient, hills, kid, pine, radial, range, rng, roundTree, sparkle, star5, stars} from './kit.mjs';

const bike = (x, y, s, paint) =>
  `<g transform="translate(${x} ${y}) scale(${s})" fill="none" stroke="${paint}" stroke-width="7" stroke-linecap="round" stroke-linejoin="round">` +
  `<circle cx="-34" cy="14" r="20"/><circle cx="34" cy="14" r="20"/><path d="M-34 14 L-8 -20 L22 -20 L34 14 M-8 -20 L4 14 L-34 14 M22 -20 L16 -36"/>` +
  `<path d="M-8 -20 L-6 -54"/><circle cx="-6" cy="-66" r="11" fill="${paint}"/><path d="M-6 -50 L18 -38"/></g>`;

const moonbound = {
  id: 'moonbound', title: 'Moonbound', tagline: 'A family science adventure', ink: '#FFF6D6', sub: '#FFD9E8', scrim: '#0C1030',
  defs: gradient('sky', [[0, '#070B1F'], [0.55, '#1C2A72'], [0.85, '#6A3F97'], [1, '#C2578F']]) +
    radial('glow', [[0.55, '#FFF3C9', 0.55], [1, '#FFF3C9', 0]]) +
    radial('moon', [[0, '#FFFBEA'], [0.7, '#F6E3A8'], [1, '#D9BE7C']], {cx: 0.38, cy: 0.34, r: 0.75}) +
    gradient('flame', [[0, '#FFE27A'], [1, '#FF7A45', 0]]),
  back: (c) => fill(c, 'url(#sky)') + stars(c, 11, c.portrait ? 150 : 220, c.gy - 30),
  focal: `<circle cx="470" cy="290" r="400" fill="url(#glow)"/><circle cx="470" cy="290" r="235" fill="url(#moon)"/>
    <g fill="#C9AD6B" opacity="0.55"><circle cx="395" cy="215" r="40"/><circle cx="550" cy="355" r="55"/><circle cx="528" cy="185" r="21"/><circle cx="376" cy="376" r="25"/><circle cx="612" cy="252" r="15"/><circle cx="452" cy="462" r="17"/></g>
    <g fill="#D9BE7C" opacity="0.9"><circle cx="397" cy="217" r="35"/><circle cx="552" cy="357" r="50"/></g>
    <path d="M70 690 C 150 600, 220 540, 284 482" fill="none" stroke="#FFFFFF" stroke-width="5" stroke-linecap="round" stroke-dasharray="2 20" opacity="0.8"/>
    <g transform="translate(300 462) rotate(38)"><path d="M-16 34 L0 120 L16 34 Z" fill="url(#flame)"/><path d="M0 -70 C 30 -38, 30 10, 22 40 L-22 40 C -30 10, -30 -38, 0 -70 Z" fill="#F4F6FF"/><path d="M0 -70 C 14 -55, 22 -40, 26 -22 L-26 -22 C -22 -40, -14 -55, 0 -70 Z" fill="#FF6B5E"/><circle cx="0" cy="0" r="12" fill="#5AC8FA" stroke="#27336B" stroke-width="5"/><path d="M-22 14 L-44 46 L-22 40 Z M22 14 L44 46 L22 40 Z" fill="#FF6B5E"/></g>
    ${kid(560, 706, 0.8, '#0C1030')}${kid(612, 706, 0.62, '#0C1030')}
    <g stroke="#0C1030" stroke-width="5" stroke-linecap="round"><path d="M650 706 L664 652 M678 706 L664 652 M664 706 L664 652"/></g><rect x="640" y="630" width="64" height="16" rx="8" fill="#0C1030" transform="rotate(-32 664 640)"/>`,
  front: (c) => hills(c, c.gy + 6, 16, '#1A1F52', 3) + hills(c, c.gy + 90, 20, '#0C1030', 4),
};

const cloudChasers = {
  id: 'cloud-chasers', title: 'Cloud\nChasers', tagline: 'Follow the summer storm', sub: '#D8FFE4', scrim: '#0A4A30',
  defs: gradient('sky', [[0, '#2E7BE0'], [0.6, '#7CCBFF'], [1, '#DFF6FF']]) + gradient('hill', [[0, '#57C26A'], [1, '#1F8A54']]),
  back: (c) => fill(c, 'url(#sky)') + `<circle cx="${c.w * 0.13}" cy="${c.h * 0.14}" r="70" fill="#FFF1A8" opacity="0.95"/><circle cx="${c.w * 0.13}" cy="${c.h * 0.14}" r="120" fill="#FFF1A8" opacity="0.25"/>` +
    (c.portrait ? '' : cloud(360, 300, 0.9) + cloud(560, 560, 0.5)),
  focal: `${cloud(560, 170, 0.95, '#56627F', '#3E4762')}
    <path d="M550 265 L510 350 L550 350 L520 430 L610 320 L565 320 L595 265 Z" fill="#FFE45C"/>
    <g stroke="#6F86B8" stroke-width="5" stroke-linecap="round" opacity="0.7"><path d="M420 290 l-14 44 M470 310 l-14 44 M650 300 l-14 44 M690 280 l-14 44"/></g>
    ${cloud(230, 340, 1.05)}${cloud(590, 540, 0.7)}${cloud(110, 590, 0.5)}
    <path d="M318 640 C 350 540, 270 470, 300 400" fill="none" stroke="#FFFFFF" stroke-width="4" opacity="0.9"/>
    <g transform="translate(300 340)"><path d="M0 -70 C 50 -70, 62 -10, 0 60 C -62 -10, -50 -70, 0 -70 Z" fill="#F2553D"/><path d="M-10 -52 C -30 -44, -34 -20, -26 -4" stroke="#FF9A85" stroke-width="8" fill="none" stroke-linecap="round"/><path d="M-8 60 L8 60 L0 74 Z" fill="#B93A28"/></g>
    ${bike(330, 664, 1, '#0E3B2A')}${bike(480, 672, 0.8, '#0E3B2A')}`,
  front: (c) => hills(c, c.gy + 2, 14, 'url(#hill)', 8) + hills(c, c.gy + 110, 18, '#146B45', 9),
};

const bigBuild = {
  id: 'big-build', title: 'The\nBig Build', tagline: 'One empty lot, one big idea', ink: '#FFF4D6', sub: '#FFD36B', scrim: '#3A1E0E',
  defs: gradient('sky', [[0, '#FFB648'], [0.6, '#FFD98A'], [1, '#FFF1CF']]),
  back: (c) => fill(c, 'url(#sky)') + `<circle cx="${c.w * 0.2}" cy="${c.h * 0.2}" r="${c.h * 0.11}" fill="#FFF6DA" opacity="0.9"/>` + bird(c.w * 0.36, c.h * 0.16, 0.7, '#B5651D') + bird(c.w * 0.44, c.h * 0.12, 0.5, '#B5651D'),
  focal: `<g stroke="#D9432F" stroke-width="12" stroke-linecap="round" fill="none"><path d="M610 700 V120 M570 700 V120"/><path d="M570 640 L610 580 L570 520 L610 460 L570 400 L610 340 L570 280 L610 220 L570 160"/><path d="M250 150 H690 M250 150 L590 96 L690 150"/></g>
    <rect x="556" y="96" width="68" height="44" rx="8" fill="#D9432F"/><rect x="640" y="150" width="56" height="50" fill="#5A4636"/>
    <path d="M320 150 V330" stroke="#5A4636" stroke-width="6"/><path d="M300 330 L340 330 L370 372 H270 Z" fill="none" stroke="#5A4636" stroke-width="6"/><rect x="216" y="372" width="208" height="24" rx="6" fill="#C98B4A"/>
    <g stroke="#8A5A2B" stroke-width="14" stroke-linecap="round"><path d="M110 700 V440 M270 700 V440 M430 700 V440 M96 440 H444 M96 570 H444"/></g>
    <rect x="124" y="454" width="132" height="102" fill="#34B3A0"/><rect x="284" y="584" width="132" height="116" fill="#FF7A5C"/><rect x="124" y="584" width="132" height="116" fill="#FFE9B8"/>
    <rect x="160" y="620" width="60" height="80" rx="6" fill="#8A5A2B"/><rect x="310" y="480" width="80" height="60" rx="6" fill="#FFF6DA" opacity="0.9"/>
    ${kid(500, 704, 0.78, '#3A2A20')}<path d="M484 620 a16 16 0 0 1 32 0 h8 v6 h-48 v-6 z" fill="#FFD23F"/>
    ${kid(690, 704, 0.9, '#3A2A20')}<path d="M671 607 a19 19 0 0 1 38 0 h9 v7 h-56 v-7 z" fill="#FFD23F"/>`,
  front: (c) => hills(c, c.gy + 4, 6, '#B5723A', 2) + hills(c, c.gy + 100, 10, '#8A4F26', 3),
};

const hiddenGardens = {
  id: 'hidden-gardens', aliases: ['seerr-105'], title: 'Hidden\nGardens', tagline: 'Step through the gate', ink: '#FFF8E0', sub: '#FFB7D5', scrim: '#062A20',
  defs: gradient('sky', [[0, '#0F5B4B'], [1, '#2FA36B']]) + radial('light', [[0, '#FFFBD0'], [0.6, '#C8F2A0'], [1, '#6FCF8A']], {cy: 0.4, r: 0.7}) + radial('halo', [[0, '#FFFBD0', 0.5], [1, '#FFFBD0', 0]]),
  back: (c) => fill(c, 'url(#sky)') + roundTree(c.w * 0.08, c.gy + 10, 2.6, '#0E6A4A', '#0A3F2E') + roundTree(c.w * 0.95, c.gy + 10, 3, '#12775A', '#0A3F2E') +
    (c.portrait ? '' : roundTree(c.w * 0.3, c.gy + 10, 2.2, '#12775A', '#0A3F2E') + flower(260, 690, 1.3, '#FFFFFF', '#FFD84D', '#0A3F2E') + flower(430, 720, 1, '#FF7EB6', '#FFD84D', '#0A3F2E')),
  focal: `<circle cx="400" cy="420" r="380" fill="url(#halo)"/>
    <path d="M290 706 V360 A110 110 0 0 1 510 360 V706 Z" fill="url(#light)"/>
    <path d="M400 500 C 380 560, 330 640, 300 706 L500 706 C 470 640, 420 560, 400 500 Z" fill="#F3E2B3" opacity="0.9"/>
    <path d="M200 706 V360 A200 200 0 0 1 600 360 V706 H510 V360 A110 110 0 0 0 290 360 V706 Z" fill="#CFC8B4"/>
    <g fill="none" stroke="#A9A18B" stroke-width="5"><path d="M200 450 H290 M200 540 H290 M200 630 H290 M510 450 H600 M510 540 H600 M510 630 H600 M245 360 V450 M555 450 V540 M245 540 V630"/></g>
    <g fill="#1E8A5A"><circle cx="210" cy="330" r="46"/><circle cx="250" cy="240" r="52"/><circle cx="330" cy="180" r="50"/><circle cx="420" cy="158" r="48"/><circle cx="510" cy="196" r="52"/><circle cx="580" cy="270" r="48"/><circle cx="604" cy="360" r="40"/></g>
    <g fill="#FF7EB6"><circle cx="238" cy="262" r="18"/><circle cx="330" cy="170" r="20"/><circle cx="512" cy="186" r="17"/><circle cx="598" cy="330" r="16"/></g>
    <g fill="#FFFFFF"><circle cx="286" cy="210" r="14"/><circle cx="430" cy="150" r="16"/><circle cx="570" cy="250" r="14"/><circle cx="214" cy="350" r="12"/></g>
    <g fill="#FFD84D"><circle cx="380" cy="186" r="11"/><circle cx="470" cy="150" r="10"/><circle cx="604" cy="392" r="10"/></g>
    ${flower(120, 560, 1.7, '#FF7EB6')}${flower(690, 540, 1.9, '#FFD84D', '#FF7A5C')}${flower(40, 640, 1.2, '#FFFFFF')}${flower(770, 640, 1.2, '#FFA3CF')}
    <g fill="#FFFFFF" opacity="0.95"><path d="M350 300 c -18 -22, -40 -4, -22 14 c -20 14, 2 34, 22 12 c 20 22, 42 2, 22 -12 c 18 -18, -4 -36, -22 -14 z"/></g>`,
  front: (c) => hills(c, c.gy + 8, 12, '#0B4A37', 5) + hills(c, c.gy + 100, 16, '#06301F', 6),
};

const robotClub = {
  id: 'robot-club', title: 'Robot\nClub', tagline: 'Build it together', ink: '#F4F0FF', sub: '#7FF0E0', scrim: '#170B45',
  defs: gradient('sky', [[0, '#2B1B6B'], [1, '#6B3FD1']]) + gradient('body', [[0, '#49E0CF'], [1, '#1C9FA8']]) + radial('eye', [[0, '#FFFBD0'], [1, '#FFC53D']]),
  back: (c) => {
    const r = rng(9);
    let gears = '';
    for (let i = 0; i < (c.portrait ? 5 : 8); i++) {
      const x = r() * c.w, y = r() * c.gy * 0.9, s = 50 + r() * 90;
      gears += `<circle cx="${x.toFixed(0)}" cy="${y.toFixed(0)}" r="${s.toFixed(0)}" fill="none" stroke="#FFFFFF" stroke-width="${(s * 0.3).toFixed(0)}" stroke-dasharray="${(s * 0.42).toFixed(0)} ${(s * 0.36).toFixed(0)}" opacity="0.08"/>`;
    }
    return fill(c, 'url(#sky)') + gears + `<rect y="${c.gy - 6}" width="${c.w}" height="${c.h}" fill="#1E1257"/><rect y="${c.gy - 6}" width="${c.w}" height="14" fill="#3A2890"/>`;
  },
  focal: `<path d="M400 190 V120" stroke="#C9C2F5" stroke-width="10"/><circle cx="400" cy="104" r="22" fill="#FF6B5E"/>
    <g transform="rotate(-38 250 470)"><rect x="140" y="446" width="130" height="46" rx="23" fill="#1C9FA8"/><circle cx="140" cy="469" r="34" fill="#F4F0FF"/></g>
    <rect x="530" y="450" width="46" height="150" rx="23" fill="#1C9FA8"/><circle cx="553" cy="612" r="32" fill="#F4F0FF"/>
    <rect x="300" y="640" width="70" height="66" rx="16" fill="#3A2890"/><rect x="430" y="640" width="70" height="66" rx="16" fill="#3A2890"/>
    <rect x="262" y="410" width="276" height="250" rx="48" fill="url(#body)"/>
    <rect x="318" y="470" width="164" height="110" rx="20" fill="#12306B"/><circle cx="356" cy="506" r="14" fill="#FF6B5E"/><circle cx="400" cy="506" r="14" fill="#FFD23F"/><circle cx="444" cy="506" r="14" fill="#9EEE73"/><path d="M340 550 h30 l12 -16 l14 30 l14 -22 l10 8 h40" fill="none" stroke="#7FF0E0" stroke-width="5" stroke-linejoin="round"/>
    <rect x="236" y="186" width="328" height="216" rx="64" fill="#F4F0FF"/><rect x="262" y="212" width="276" height="164" rx="44" fill="#1B1650"/>
    <circle cx="336" cy="282" r="38" fill="url(#eye)"/><circle cx="464" cy="282" r="38" fill="url(#eye)"/><circle cx="346" cy="272" r="10" fill="#FFFFFF"/><circle cx="474" cy="272" r="10" fill="#FFFFFF"/>
    <path d="M362 338 Q 400 364 438 338" fill="none" stroke="#7FF0E0" stroke-width="9" stroke-linecap="round"/>
    <rect x="212" y="262" width="26" height="60" rx="10" fill="#C9C2F5"/><rect x="562" y="262" width="26" height="60" rx="10" fill="#C9C2F5"/>
    ${sparkle(110, 300, 1.4, '#FFE27A')}${sparkle(690, 180, 1, '#7FF0E0')}${sparkle(640, 380, 0.7, '#FFFFFF')}`,
};

const lighthouseMap = {
  id: 'lighthouse-map', title: 'The Lighthouse\nMap', tagline: 'Follow the clues along the coast', ink: '#FFF3D0', sub: '#FFB870', scrim: '#071C2E',
  defs: gradient('sky', [[0, '#14294F'], [0.5, '#2E6E8E'], [0.85, '#F7A65A'], [1, '#FFD9A0']]) + gradient('beam', [[0, '#FFF3B0', 0], [1, '#FFF3B0', 0.7]], {x2: 1, y2: 0}) + gradient('sea', [[0, '#1B6A86'], [1, '#0B2F4A']]),
  back: (c) => fill(c, 'url(#sky)') + stars(c, 5, 60, c.gy * 0.45) + `<rect y="${c.gy - 60}" width="${c.w}" height="${c.h}" fill="url(#sea)"/>` +
    `<g stroke="#8FD3E8" stroke-width="4" stroke-linecap="round" opacity="0.5"><path d="M${c.w * 0.08} ${c.gy - 20} h70 M${c.w * 0.3} ${c.gy - 36} h50 M${c.w * 0.18} ${c.gy + 20} h90"/></g>`,
  focal: `<g transform="translate(560 262)"><path d="M0 0 L-620 -90 L-620 70 Z" fill="url(#beam)"/><path d="M0 0 L300 -70 L300 60 Z" fill="#FFF3B0" opacity="0.35"/></g>
    <path d="M430 706 C 450 640, 500 600, 560 596 C 640 592, 720 620, 800 600 V706 Z" fill="#3B5560"/><path d="M470 706 C 500 660, 560 640, 620 644 C 700 648, 760 660, 800 650 V706 Z" fill="#2A3F49"/>
    <path d="M510 600 L528 300 H592 L610 600 Z" fill="#F7F3EA"/><path d="M521 420 H599 L603 480 H517 Z M514 540 H606 L610 600 H510 Z" fill="#E2463A"/>
    <rect x="512" y="286" width="96" height="18" rx="6" fill="#22313A"/><rect x="530" y="232" width="60" height="56" fill="#FFF3B0"/><path d="M530 232 V288 M560 232 V288 M590 232 V288" stroke="#22313A" stroke-width="5"/>
    <path d="M518 234 L560 186 L602 234 Z" fill="#E2463A"/><circle cx="560" cy="180" r="8" fill="#22313A"/><rect x="548" y="540" width="24" height="60" rx="12" fill="#22313A"/>
    <path d="M110 690 C 170 640, 250 660, 300 628 S 400 610, 470 640" fill="none" stroke="#FFF3D0" stroke-width="5" stroke-linecap="round" stroke-dasharray="3 18"/>
    <g transform="translate(150 676)"><path d="M-76 0 H76 L56 34 H-56 Z" fill="#B5472F"/><path d="M-76 0 H76" stroke="#FFD9A0" stroke-width="6"/>${kid(-22, 2, 0.5, '#0B2030')}${kid(24, 2, 0.42, '#0B2030')}</g>`,
  front: (c) => hills(c, c.gy + 28, 5, '#0F3D5A', 12) + hills(c, c.gy + 110, 7, '#092A42', 13),
};

const paperAirship = {
  id: 'paper-airship', title: 'The Paper\nAirship', tagline: 'A classroom invention takes off', ink: '#FFFFFF', sub: '#FFE27A', scrim: '#1E4F86',
  defs: gradient('sky', [[0, '#5BB5FF'], [0.7, '#BFE9FF'], [1, '#FFF3DA']]),
  back: (c) => fill(c, 'url(#sky)') + cloud(c.w * 0.16, c.h * 0.2, 0.6, '#FFFFFF', '#D6ECFF') + cloud(c.w * 0.9, c.h * 0.12, 0.45, '#FFFFFF', '#D6ECFF') +
    (c.portrait ? '' : cloud(430, 520, 0.8, '#FFFFFF', '#D6ECFF')) + hills(c, c.gy + 10, 20, '#8FD3A8', 21) + hills(c, c.gy + 80, 16, '#4FAE86', 22),
  focal: `<path d="M40 620 C 160 600, 200 520, 250 470" fill="none" stroke="#FFFFFF" stroke-width="5" stroke-dasharray="3 20" stroke-linecap="round"/>
    <path d="M150 290 L60 200 L120 290 L60 380 Z" fill="#FF6B5E"/><path d="M150 290 L60 200 L120 290 Z" fill="#FF8E7A"/>
    <path d="M120 290 L250 160 H560 L700 290 L560 420 H250 Z" fill="#FFFFFF"/><path d="M120 290 L250 160 V420 Z" fill="#DCE8F5"/><path d="M700 290 L560 160 V420 Z" fill="#C9DBEE"/><path d="M250 290 H560 V420 H250 Z" fill="#EDF3FA"/>
    <path d="M250 160 L560 420 M560 160 L250 420" stroke="#C9DBEE" stroke-width="3" opacity="0.7"/><path d="M250 232 H560" stroke="#FF6B5E" stroke-width="14"/><path d="M250 348 H560" stroke="#FFC53D" stroke-width="14"/>
    <path d="M320 420 L350 520 M490 420 L460 520 M405 420 V520" stroke="#6B7C93" stroke-width="4"/>
    <path d="M320 520 H490 L462 586 H348 Z" fill="#FF8E5E"/><path d="M320 520 H490 L484 536 H326 Z" fill="#FFB38A"/>
    <circle cx="378" cy="500" r="16" fill="#3A2A20"/><circle cx="430" cy="504" r="13" fill="#3A2A20"/><path d="M444 496 L466 470" stroke="#3A2A20" stroke-width="7" stroke-linecap="round"/>
    <g transform="translate(716 290)"><ellipse rx="10" ry="56" fill="#6B7C93"/><circle r="12" fill="#3A4A60"/></g>
    <path d="M620 560 L720 530 L660 590 L652 566 Z" fill="#FFFFFF"/><path d="M620 560 L720 530 L652 566 Z" fill="#DCE8F5"/>
    <path d="M90 470 L160 452 L120 494 L114 478 Z" fill="#FFFFFF"/>`,
};

const riverTrail = {
  id: 'river-trail', title: 'The\nRiver Trail', tagline: 'Read the land together', ink: '#F4FFF0', sub: '#BDEBFF', scrim: '#0A3327',
  defs: gradient('sky', [[0, '#69C6EE'], [1, '#E9FBE4']]) + gradient('water', [[0, '#8EE0F5'], [1, '#2D8FCC']]),
  back: (c) => fill(c, 'url(#sky)') + `<circle cx="${c.w * 0.78}" cy="${c.h * 0.16}" r="62" fill="#FFF3B0"/>` + range(c, c.gy - 250, 250, '#7FB3C4', 31, c.portrait ? 4 : 8) + range(c, c.gy - 250, 150, '#5C97A8', 32, c.portrait ? 5 : 9) +
    hills(c, c.gy - 262, 10, '#5FBF6E', 33) + hills(c, c.gy - 120, 14, '#46A85E', 34),
  focal: `<path d="M392 440 C 470 490, 300 540, 380 600 C 460 660, 210 700, 150 800 L650 800 C 640 700, 570 650, 500 596 C 440 548, 520 490, 432 440 Z" fill="url(#water)"/>
    <g fill="none" stroke="#FFFFFF" stroke-width="4" stroke-linecap="round" opacity="0.7"><path d="M400 520 h40 M360 580 h50 M300 700 h70 M470 730 h60"/></g>
    ${pine(250, 470, 0.6, '#1F7A4D')}${pine(560, 480, 0.7, '#1F7A4D')}${pine(160, 560, 1, '#18694A')}${pine(650, 570, 1.1, '#18694A')}${pine(80, 660, 1.3, '#0F5239')}${pine(740, 680, 1.4, '#0F5239')}${pine(620, 440, 0.45, '#2A8A58')}
    <g transform="translate(400 668)"><path d="M-96 0 Q 0 46 96 0 Q 0 22 -96 0 Z" fill="#E2463A"/><path d="M-96 0 Q 0 22 96 0" fill="none" stroke="#FFD9A0" stroke-width="5"/>${kid(-28, 10, 0.5, '#0E3B2A')}${kid(30, 10, 0.44, '#0E3B2A')}<path d="M-60 -40 L-2 26 M56 -30 L10 22" stroke="#FFD9A0" stroke-width="6" stroke-linecap="round"/></g>`,
  front: (c) => hills(c, c.gy + 80, 12, '#0F5239', 35),
};

const spaceCamp = {
  id: 'space-camp', title: 'Space\nCamp', tagline: 'Train for a mission beyond Earth', ink: '#FFF1C9', sub: '#9DE7F2', scrim: '#081B25',
  defs: gradient('sky', [[0, '#0B2540'], [0.5, '#146C7C'], [0.82, '#F0A35C'], [1, '#F26B4E']]) + gradient('planet', [[0, '#FFD98A'], [1, '#F08A5D']], {x2: 1, y2: 1}) + gradient('tent', [[0, '#FFE49A'], [1, '#FF9F45']]),
  back: (c) => fill(c, 'url(#sky)') + stars(c, 23, c.portrait ? 110 : 170, c.gy * 0.6) + hills(c, c.gy - 60, 26, '#173A4A', 41),
  focal: `<g transform="translate(190 150) rotate(-18)"><ellipse rx="190" ry="42" fill="none" stroke="#FFF1C9" stroke-width="14" opacity="0.85"/><circle r="104" fill="url(#planet)"/><path d="M-100 -22 C -40 -6, 40 -6, 100 -22 M-102 18 C -40 34, 40 34, 102 18" stroke="#D96A4A" stroke-width="12" fill="none" opacity="0.55"/><path d="M-186 14 A190 42 0 0 0 186 14" fill="none" stroke="#FFF1C9" stroke-width="14"/></g>
    <circle cx="640" cy="70" r="26" fill="#BFEFFF" opacity="0.9"/>
    <g transform="translate(570 420)"><rect x="-70" y="250" width="140" height="18" rx="6" fill="#10283A"/><path d="M-52 250 L-52 40 M-52 80 L-14 80 M-52 150 L-14 150 M-52 215 L-14 215" stroke="#10283A" stroke-width="9" fill="none" stroke-linecap="round"/><path d="M0 0 C 40 46, 44 130, 36 250 L-36 250 C -44 130, -40 46, 0 0 Z" fill="#F7F9FF"/><path d="M0 0 C 20 22, 32 46, 38 76 L-38 76 C -32 46, -20 22, 0 0 Z" fill="#F2553D"/><circle cx="0" cy="124" r="20" fill="#6FD3FF" stroke="#1B3550" stroke-width="7"/><rect x="-36" y="188" width="72" height="14" fill="#F2553D"/><path d="M-36 200 L-74 262 L-36 250 Z M36 200 L74 262 L36 250 Z" fill="#F2553D"/></g>
    <g transform="translate(150 584)"><path d="M0 0 L88 122 L-88 122 Z" fill="url(#tent)"/><path d="M0 34 L26 122 L-26 122 Z" fill="#7A3A1E"/><path d="M0 -26 L0 0" stroke="#FFF1C9" stroke-width="5"/><path d="M0 -26 L34 -16 L0 -6 Z" fill="#F2553D"/></g>
    <g transform="translate(340 614)"><path d="M0 0 L66 92 L-66 92 Z" fill="url(#tent)" opacity="0.92"/><path d="M0 26 L20 92 L-20 92 Z" fill="#7A3A1E"/></g>
    <g fill="#FFE49A"><circle cx="246" cy="690" r="6"/><circle cx="262" cy="672" r="4"/><circle cx="234" cy="668" r="3"/></g>`,
  front: (c) => hills(c, c.gy + 2, 7, '#0E2734', 42) + hills(c, c.gy + 100, 12, '#081B25', 43),
};

const kitchenLab = {
  id: 'kitchen-lab', title: 'Kitchen\nLab', tagline: 'Every recipe is an experiment', ink: '#17443F', sub: '#8A4B12', scrim: '#FFE7B8',
  defs: radial('bg', [[0, '#FFF4DC'], [1, '#FFD08A']], {cy: 0.42, r: 0.8}) + gradient('liquid', [[0, '#5FE0C4'], [1, '#149E94']]) +
    `<clipPath id="flask"><path d="M352 190 L352 360 L214 620 C 196 660, 222 700, 266 700 L554 700 C 598 700, 624 660, 606 620 L468 360 L468 190 Z"/></clipPath>`,
  back: (c) => {
    let tiles = '';
    for (let row = 0; row < 8; row++) for (let col = 0; col * 100 < c.w + 100; col++) {
      if ((row + col) % 2 === 0) tiles += `<rect x="${col * 100 - 50}" y="${c.gy - 40 + row * 60}" width="100" height="60" fill="#F3B562" opacity="0.5"/>`;
    }
    return fill(c, 'url(#bg)') + `<rect y="${c.gy - 40}" width="${c.w}" height="${c.h}" fill="#FBE3B0"/>` + tiles;
  },
  focal: () => {
    const r = rng(5);
    let bubbles = '';
    for (let i = 0; i < 16; i++) bubbles += `<circle cx="${(330 + r() * 150).toFixed(0)}" cy="${(10 + r() * 340).toFixed(0)}" r="${(8 + r() * 26).toFixed(0)}" fill="none" stroke="#1FA89A" stroke-width="6" opacity="${(0.35 + r() * 0.5).toFixed(2)}"/>`;
    return `<g transform="rotate(-24 410 380)"><rect x="150" y="330" width="420" height="22" rx="11" fill="#C98B4A"/><ellipse cx="610" cy="341" rx="74" ry="46" fill="#D9A05B"/></g>
    <g transform="rotate(28 410 380)" stroke="#8A8F98" stroke-width="9" fill="none" stroke-linecap="round"><path d="M150 341 L410 341"/><path d="M410 341 C 500 260, 640 270, 668 341 C 640 412, 500 422, 410 341"/><path d="M410 341 C 520 300, 620 310, 668 341 C 620 372, 520 382, 410 341"/></g>
    ${bubbles}<ellipse cx="410" cy="706" rx="250" ry="24" fill="#B9742A" opacity="0.28"/>
    <g clip-path="url(#flask)"><rect x="180" y="160" width="460" height="560" fill="#FFFFFF" opacity="0.62"/><path d="M180 470 C 260 440, 330 500, 410 472 S 560 450, 640 476 L640 720 L180 720 Z" fill="url(#liquid)"/><circle cx="330" cy="580" r="20" fill="#B8FFF0" opacity="0.7"/><circle cx="460" cy="540" r="13" fill="#B8FFF0" opacity="0.7"/><circle cx="410" cy="630" r="28" fill="#B8FFF0" opacity="0.5"/><path d="M250 640 L330 460" stroke="#FFFFFF" stroke-width="16" stroke-linecap="round" opacity="0.5"/></g>
    <path d="M352 190 L352 360 L214 620 C 196 660, 222 700, 266 700 L554 700 C 598 700, 624 660, 606 620 L468 360 L468 190" fill="none" stroke="#17443F" stroke-width="12" stroke-linejoin="round"/><rect x="328" y="160" width="164" height="36" rx="18" fill="#17443F"/>
    <g transform="translate(672 650)"><circle r="64" fill="#F0503C"/><path d="M-10 -58 C -30 -84, 10 -92, 6 -62 C 30 -86, 44 -62, 14 -54 Z" fill="#3F9B4B"/><circle cx="-22" cy="-18" r="14" fill="#FF8A75" opacity="0.8"/></g>
    <g transform="translate(130 664)"><circle r="54" fill="#FFD84D"/><circle r="42" fill="#FFF3A6"/><g stroke="#FFD84D" stroke-width="5"><path d="M0 -40 L0 40 M-40 0 L40 0 M-28 -28 L28 28 M-28 28 L28 -28"/></g></g>`;
  },
};

const wildNeighbors = {
  id: 'wild-neighbors', title: 'Wild\nNeighbors', tagline: 'Meet who lives next door', ink: '#FFF3D6', sub: '#FFC27A', scrim: '#10261C',
  defs: gradient('sky', [[0, '#2B2A6B'], [0.55, '#C2577A'], [0.85, '#F7A05A'], [1, '#FFD98A']]) + radial('sun', [[0, '#FFF6C9'], [1, '#FFD27F']]),
  back: (c) => fill(c, 'url(#sky)') + stars(c, 51, 40, c.gy * 0.35) + `<circle cx="${c.w * (c.portrait ? 0.24 : 0.2)}" cy="${c.gy - 250}" r="110" fill="url(#sun)" opacity="0.95"/>` +
    hills(c, c.gy - 110, 24, '#3B2F5E', 52) + roundTree(c.w * 0.06, c.gy + 20, 2.4, '#1D3B34', '#162B26') + (c.portrait ? '' : roundTree(c.w * 0.38, c.gy + 20, 1.9, '#1D3B34', '#162B26')),
  focal: `<path d="M800 250 C 700 250, 600 268, 520 300" fill="none" stroke="#3A2A2A" stroke-width="20" stroke-linecap="round"/><path d="M640 262 L610 220" stroke="#3A2A2A" stroke-width="10" stroke-linecap="round"/>
    <g transform="translate(650 200)"><path d="M-44 -50 L-30 -84 L-8 -56 Z M44 -50 L30 -84 L8 -56 Z" fill="#6B4A32"/><ellipse rx="56" ry="70" fill="#8A6442"/><ellipse cy="18" rx="36" ry="44" fill="#E8CFA6"/><circle cx="-22" cy="-22" r="22" fill="#FFFFFF"/><circle cx="22" cy="-22" r="22" fill="#FFFFFF"/><circle cx="-20" cy="-20" r="10" fill="#22201C"/><circle cx="24" cy="-20" r="10" fill="#22201C"/><path d="M-9 -4 L9 -4 L0 14 Z" fill="#FFB23F"/></g>
    <g transform="translate(360 520)"><path d="M-150 -60 L-128 -230 L-36 -110 Z M150 -60 L128 -230 L36 -110 Z" fill="#E0621F"/><path d="M-128 -90 L-120 -190 L-66 -118 Z M128 -90 L120 -190 L66 -118 Z" fill="#3A2420"/>
      <path d="M-170 -40 C -170 -140, 170 -140, 170 -40 C 170 50, 70 140, 0 156 C -70 140, -170 50, -170 -40 Z" fill="#F2762E"/>
      <path d="M-170 -30 C -130 50, -60 124, 0 156 C -34 76, -84 16, -170 -30 Z M170 -30 C 130 50, 60 124, 0 156 C 34 76, 84 16, 170 -30 Z" fill="#FFF6E8"/>
      <circle cx="-66" cy="-24" r="17" fill="#2A1A14"/><circle cx="66" cy="-24" r="17" fill="#2A1A14"/><circle cx="-60" cy="-30" r="6" fill="#FFFFFF"/><circle cx="72" cy="-30" r="6" fill="#FFFFFF"/><ellipse cy="132" rx="22" ry="16" fill="#2A1A14"/></g>
    <g fill="#FFF3A6"><circle cx="110" cy="420" r="6"/><circle cx="170" cy="330" r="4"/><circle cx="560" cy="470" r="5"/><circle cx="690" cy="400" r="4"/><circle cx="80" cy="540" r="4"/></g>`,
  front: (c) => {
    let pickets = '';
    for (let x = 10; x < c.w; x += 64) pickets += `<path d="M${x} ${c.h} V${c.gy - 2} L${x + 22} ${c.gy - 30} L${x + 44} ${c.gy - 2} V${c.h} Z" fill="#1B3A2E"/>`;
    return hills(c, c.gy - 30, 16, '#24543F', 53) + pickets + `<rect y="${c.gy + 60}" width="${c.w}" height="14" fill="#143024"/>`;
  },
};

const makersNextDoor = {
  id: 'makers-next-door', title: 'Makers\nNext Door', tagline: 'Practical projects, shared', ink: '#FFF6E0', sub: '#FFD27F', scrim: '#3A160F',
  defs: gradient('wall', [[0, '#F25F5C'], [1, '#FF8E6B']]) + gradient('wood', [[0, '#D9A05B'], [1, '#A8713A']]),
  back: (c) => {
    let dots = '';
    for (let y = 50; y < c.gy - 40; y += 56) for (let x = 40; x < c.w; x += 56) dots += `<circle cx="${x}" cy="${y}" r="5" fill="#B23A3A" opacity="0.5"/>`;
    return fill(c, 'url(#wall)') + dots + `<rect y="${c.gy - 4}" width="${c.w}" height="${c.h}" fill="#7A4A26"/><rect y="${c.gy - 4}" width="${c.w}" height="46" fill="url(#wood)"/>`;
  },
  focal: `<g transform="rotate(-18 150 250)"><rect x="138" y="170" width="24" height="210" rx="10" fill="#FFE9B8"/><rect x="92" y="130" width="130" height="56" rx="12" fill="#2A2F55"/></g>
    <g transform="rotate(14 640 250)"><path d="M540 190 H760 L740 260 H560 Z" fill="#E9EEF5"/><path d="M560 260 l12 16 l12 -16 l12 16 l12 -16 l12 16 l12 -16 l12 16 l12 -16 l12 16 l12 -16 l12 16 l12 -16 l12 16 l12 -16" fill="none" stroke="#C7CFDB" stroke-width="6"/><rect x="470" y="186" width="90" height="70" rx="20" fill="#2A2F55"/></g>
    <rect x="380" y="60" width="40" height="150" rx="10" fill="#FFD23F"/><path d="M380 100 h18 M380 130 h12 M380 160 h18 M380 190 h12" stroke="#7A4A26" stroke-width="5"/>
    <path d="M250 440 L400 300 L550 440 Z" fill="#1F9E8F"/><path d="M228 446 L400 286 L572 446" fill="none" stroke="#12706A" stroke-width="22" stroke-linecap="round" stroke-linejoin="round"/>
    <rect x="278" y="440" width="244" height="262" fill="#FFF1CF"/><path d="M278 440 H522 V470 H278 Z" fill="#EBD4A4"/><circle cx="400" cy="540" r="48" fill="#3A2A20"/><rect x="386" y="610" width="28" height="60" rx="12" fill="#C98B4A"/>
    <g transform="translate(400 524)"><ellipse cx="6" cy="10" rx="26" ry="22" fill="#5BB5FF"/><circle cx="-12" cy="-8" r="16" fill="#5BB5FF"/><circle cx="-16" cy="-12" r="4" fill="#12203A"/><path d="M-28 -6 L-44 -2 L-28 4 Z" fill="#FFB23F"/></g>
    <rect x="590" y="590" width="110" height="112" rx="10" fill="#E9EEF5"/><rect x="584" y="578" width="122" height="24" rx="10" fill="#C7CFDB"/><path d="M600 602 C 600 650, 624 640, 624 602 M650 602 C 650 668, 680 650, 680 602" fill="#34B3A0"/>
    <rect x="96" y="640" width="130" height="62" rx="10" fill="#2A2F55"/><path d="M110 640 L130 596 M150 640 V590 M190 640 L176 600" stroke="#FFE9B8" stroke-width="10" stroke-linecap="round"/>`,
};

const juniorRangers = {
  id: 'junior-rangers', title: 'Junior\nRangers', tagline: 'Caring for the neighborhood park', ink: '#FFF8DC', sub: '#F2C14E', scrim: '#10301F',
  defs: gradient('sky', [[0, '#8FD8E8'], [1, '#E6F7C8']]) + gradient('badge', [[0, '#FFD966'], [1, '#E0A22E']]),
  back: (c) => {
    let trees = '';
    const r = rng(61);
    for (let x = 30; x < c.w; x += 90) trees += pine(x + r() * 30, c.gy + 6, 0.9 + r() * 0.9, r() > 0.5 ? '#2F7D4F' : '#3F9460');
    return fill(c, 'url(#sky)') + `<circle cx="${c.w * 0.82}" cy="${c.h * 0.14}" r="64" fill="#FFF3B0"/>` + cloud(c.w * 0.2, c.h * 0.16, 0.5) + hills(c, c.gy - 100, 30, '#7CC68A', 62) + trees;
  },
  focal: `<path d="M400 80 L640 160 V380 C 640 520, 510 610, 400 656 C 290 610, 160 520, 160 380 V160 Z" fill="url(#badge)" stroke="#8A5A1E" stroke-width="14" stroke-linejoin="round"/>
    <path d="M400 130 L594 194 V378 C 594 492, 490 566, 400 604 C 310 566, 206 492, 206 378 V194 Z" fill="#256B47"/>
    <circle cx="500" cy="270" r="42" fill="#FFD966"/><path d="M206 430 C 280 380, 340 420, 400 400 S 540 380, 594 420 V378 C 594 492, 490 566, 400 604 C 310 566, 206 492, 206 430 Z" fill="#1B5237"/>
    ${pine(340, 470, 1.5, '#F4FFE8', '#F4FFE8')}${pine(460, 500, 0.9, '#BFE8B0', '#BFE8B0')}
    ${star5(400, 180, 20, '#FFD966')}
    <g transform="translate(650 640)"><rect x="-64" y="-50" width="52" height="84" rx="20" fill="#22313A"/><rect x="12" y="-50" width="52" height="84" rx="20" fill="#22313A"/><rect x="-16" y="-34" width="32" height="26" fill="#3A4E5A"/><circle cx="-38" cy="22" r="20" fill="#7FD3F0"/><circle cx="38" cy="22" r="20" fill="#7FD3F0"/></g>
    <g transform="translate(150 660)"><ellipse cy="26" rx="120" ry="20" fill="#8A5A2B"/><path d="M-60 26 C -60 -50, -20 -70, 0 -44 C 20 -70, 60 -50, 60 26 Z" fill="#A8713A"/><path d="M-60 12 H60 V26 H-60 Z" fill="#256B47"/></g>`,
  front: (c) => hills(c, c.gy + 30, 8, '#256B47', 63) + hills(c, c.gy + 110, 10, '#184A31', 64),
};

const storyStation = {
  id: 'story-station', title: 'Story\nStation', tagline: 'Every book is a ticket', ink: '#FFF3D6', sub: '#FFC978', scrim: '#1A0B3A',
  defs: gradient('sky', [[0, '#1E0F4A'], [0.6, '#5B2A86'], [1, '#C8507A']]) + gradient('page', [[0, '#FFFFFF'], [1, '#F1E3C6']]),
  back: (c) => fill(c, 'url(#sky)') + stars(c, 71, c.portrait ? 120 : 200, c.gy) + `<circle cx="${c.w * 0.16}" cy="${c.h * 0.16}" r="56" fill="#FFF3C9"/><circle cx="${c.w * 0.16 + 22}" cy="${c.h * 0.16 - 10}" r="50" fill="#22104F"/>`,
  focal: `<path d="M400 596 C 420 430, 560 330, 800 290" fill="none" stroke="#2A1458" stroke-width="44" stroke-linecap="round"/><path d="M400 596 C 420 430, 560 330, 800 290" fill="none" stroke="#FFC978" stroke-width="34" stroke-dasharray="7 24"/>
    <path d="M388 600 C 408 426, 552 318, 796 276 M414 604 C 432 440, 570 344, 800 306" fill="none" stroke="#F4EAFF" stroke-width="5"/>
    <g transform="translate(560 356) rotate(-33)"><rect x="-86" y="-58" width="120" height="58" rx="12" fill="#E2463A"/><rect x="24" y="-96" width="62" height="96" rx="10" fill="#C73528"/><rect x="38" y="-82" width="34" height="30" rx="6" fill="#FFF3B0"/><rect x="-66" y="-90" width="24" height="36" rx="6" fill="#2A1458"/><path d="M-96 0 H92" stroke="#2A1458" stroke-width="10" stroke-linecap="round"/><circle cx="-54" cy="4" r="22" fill="#FFC978" stroke="#2A1458" stroke-width="7"/><circle cx="8" cy="4" r="22" fill="#FFC978" stroke="#2A1458" stroke-width="7"/><circle cx="62" cy="4" r="22" fill="#FFC978" stroke="#2A1458" stroke-width="7"/></g>
    <g fill="#FFFFFF"><circle cx="470" cy="250" r="34" opacity="0.95"/><circle cx="420" cy="180" r="26" opacity="0.8"/><circle cx="390" cy="120" r="18" opacity="0.6"/></g>
    ${star5(330, 80, 22, '#FFE27A')}${star5(250, 190, 14, '#FFE27A')}${sparkle(160, 330, 1.2, '#FFFFFF')}${sparkle(660, 150, 0.9, '#FFE27A')}
    <path d="M400 706 C 330 660, 190 648, 70 690 V560 C 190 520, 330 532, 400 580 Z" fill="url(#page)"/><path d="M400 706 C 470 660, 610 648, 730 690 V560 C 610 520, 470 532, 400 580 Z" fill="url(#page)"/>
    <path d="M400 580 V706" stroke="#C9B58A" stroke-width="6"/><g stroke="#C9B58A" stroke-width="5" stroke-linecap="round" opacity="0.8"><path d="M120 596 C 200 574, 300 580, 360 606 M120 632 C 200 610, 300 616, 360 642 M560 600 C 620 588, 660 590, 690 598 M470 640 C 560 618, 640 618, 690 632"/></g>
    <path d="M70 690 C 190 648, 330 660, 400 706 C 470 660, 610 648, 730 690 V712 C 610 676, 470 688, 400 730 C 330 688, 190 676, 70 712 Z" fill="#7A3FB8"/>`,
  front: (c) => hills(c, c.gy + 60, 10, '#1A0B3A', 72),
};

const musicRoom = {
  id: 'music-room', title: 'The\nMusic Room', tagline: 'Find your sound', ink: '#FFFFFF', sub: '#FFE27A', scrim: '#3B0B3F',
  defs: gradient('sky', [[0, '#FF4D8D'], [1, '#FF9A4D']], {x2: 1, y2: 1}) + gradient('guitar', [[0, '#FFE27A'], [1, '#FFB23F']]),
  back: (c) => {
    let arcs = '', keys = '';
    for (let i = 1; i <= 7; i++) arcs += `<circle cx="${c.fx + 360 * c.fs}" cy="${c.fy + 420 * c.fs}" r="${i * 110}" fill="none" stroke="#FFFFFF" stroke-width="6" opacity="${0.2 - i * 0.022}"/>`;
    for (let x = 0, i = 0; x < c.w; x += 80, i++) {
      keys += `<path d="M${x} ${c.gy} V${c.h}" stroke="#D9C9E8" stroke-width="3"/>`;
      if (i % 7 !== 2 && i % 7 !== 6) keys += `<rect x="${x + 54}" y="${c.gy}" width="52" height="110" rx="6" fill="#2A1038"/>`;
    }
    return fill(c, 'url(#sky)') + arcs + `<rect y="${c.gy}" width="${c.w}" height="${c.h}" fill="#FFF8F0"/>` + keys + `<rect y="${c.gy - 10}" width="${c.w}" height="14" fill="#2A1038"/>`;
  },
  focal: `<g transform="rotate(24 380 420)"><rect x="352" y="40" width="56" height="320" fill="#6B3A1E"/><path d="M344 30 H416 L426 -60 H334 Z" fill="#3A2014"/><g fill="#FFE9B8"><circle cx="330" cy="-40" r="9"/><circle cx="330" cy="-4" r="9"/><circle cx="430" cy="-40" r="9"/><circle cx="430" cy="-4" r="9"/></g>
      <circle cx="380" cy="380" r="104" fill="url(#guitar)"/><circle cx="380" cy="540" r="140" fill="url(#guitar)"/><circle cx="380" cy="470" r="50" fill="#3A2014"/><rect x="330" y="592" width="100" height="22" rx="8" fill="#3A2014"/>
      <g stroke="#FFF8F0" stroke-width="3"><path d="M362 -50 V600 M374 -50 V600 M386 -50 V600 M398 -50 V600"/></g></g>
    <g fill="#2A1038"><g transform="translate(610 250)"><ellipse cx="-20" cy="60" rx="30" ry="22" transform="rotate(-20 -20 60)"/><rect x="2" y="-70" width="10" height="130"/><path d="M2 -70 C 40 -60, 70 -30, 60 10 C 50 -20, 30 -34, 12 -38 Z"/></g></g>
    <g fill="#FFFFFF"><g transform="translate(140 190) scale(0.8)"><ellipse cx="-20" cy="60" rx="30" ry="22" transform="rotate(-20 -20 60)"/><ellipse cx="70" cy="40" rx="30" ry="22" transform="rotate(-20 70 40)"/><rect x="2" y="-70" width="10" height="130"/><rect x="92" y="-90" width="10" height="130"/><path d="M2 -70 L102 -90 V-60 L2 -40 Z"/></g></g>
    <g transform="translate(650 560)"><ellipse cy="100" rx="96" ry="26" fill="#1E7FD6"/><rect x="-96" y="0" width="192" height="100" fill="#2D9BF0"/><ellipse rx="96" ry="26" fill="#FFF8F0" stroke="#C7CFDB" stroke-width="8"/><path d="M-70 30 L-40 96 M-20 34 L10 100 M30 34 L60 96" stroke="#FFFFFF" stroke-width="5" opacity="0.7"/><path d="M-10 -8 L-90 -110 M20 -8 L110 -100" stroke="#FFE9B8" stroke-width="10" stroke-linecap="round"/></g>
    ${sparkle(560, 110, 1.1, '#FFE27A')}${sparkle(90, 420, 0.9, '#FFFFFF')}`,
};

const marketDay = {
  id: 'market-day', title: 'Market\nDay', tagline: 'It takes the whole street', ink: '#FFF8E6', sub: '#FFD84D', scrim: '#0E3A3A',
  defs: gradient('sky', [[0, '#35C2B4'], [1, '#D8FFF0']]) + gradient('wood', [[0, '#D9A05B'], [1, '#A8713A']]),
  back: (c) => {
    let houses = '';
    const r = rng(81), palette = ['#FFB38A', '#FFE9B8', '#F78DA7', '#A5D8FF', '#C3F0A0'];
    for (let x = -20, i = 0; x < c.w; i++) {
      const w = 120 + r() * 80, h = 190 + r() * 150, y = c.gy - 30 - h;
      houses += `<rect x="${x.toFixed(0)}" y="${y.toFixed(0)}" width="${w.toFixed(0)}" height="${(h + 60).toFixed(0)}" fill="${palette[i % 5]}" opacity="0.75"/><path d="M${(x - 8).toFixed(0)} ${y.toFixed(0)} L${(x + w / 2).toFixed(0)} ${(y - 54).toFixed(0)} L${(x + w + 8).toFixed(0)} ${y.toFixed(0)} Z" fill="#E2725B" opacity="0.75"/>` +
        `<rect x="${(x + w * 0.3).toFixed(0)}" y="${(y + 40).toFixed(0)}" width="${(w * 0.4).toFixed(0)}" height="56" rx="6" fill="#FFFFFF" opacity="0.6"/>`;
      x += w + 6;
    }
    return fill(c, 'url(#sky)') + houses + bunting(0, c.h * 0.06, c.w, ['#FF6B5E', '#FFD84D', '#FFFFFF', '#5BB5FF'], 46) +
      `<rect y="${c.gy - 4}" width="${c.w}" height="${c.h}" fill="#E6C79C"/>`;
  },
  focal: () => {
    let stripes = '', scallops = '';
    for (let i = 0; i < 8; i++) {
      stripes += `<path d="M${180 + i * 55} 210 H${235 + i * 55} L${225 + i * 70 - 100} 330 H${155 + i * 70 - 100} Z" fill="${i % 2 ? '#FFFFFF' : '#E2463A'}"/>`;
      scallops += `<path d="M${55 + i * 70} 330 a35 35 0 0 0 70 0 Z" fill="${i % 2 ? '#F1F1F1' : '#C73528'}"/>`;
    }
    const pile = (x, y, paint, hi) => [[0, 0], [38, 0], [76, 0], [19, -30], [57, -30], [38, -60]].map(([dx, dy]) => `<circle cx="${x + dx}" cy="${y + dy}" r="20" fill="${paint}"/><circle cx="${x + dx - 6}" cy="${y + dy - 6}" r="5" fill="${hi}" opacity="0.7"/>`).join('');
    return `<rect x="110" y="330" width="18" height="372" fill="#8A5A2B"/><rect x="672" y="330" width="18" height="372" fill="#8A5A2B"/>${stripes}${scallops}
    <rect x="300" y="386" width="200" height="74" rx="14" fill="#FFF8E6" stroke="#8A5A2B" stroke-width="8"/><path d="M340 424 h120" stroke="#3FA864" stroke-width="14" stroke-linecap="round"/>
    <rect x="96" y="560" width="608" height="142" fill="url(#wood)"/><rect x="84" y="540" width="632" height="34" rx="8" fill="#C98B4A"/><path d="M96 620 H704 M250 574 V702 M400 574 V702 M550 574 V702" stroke="#7A4A26" stroke-width="5" opacity="0.6"/>
    ${pile(130, 520, '#FF9A3D', '#FFE0B0')}${pile(280, 520, '#E2463A', '#FFC2B8')}${pile(430, 520, '#8BD450', '#E3FFC2')}${pile(580, 520, '#FFD84D', '#FFF6C2')}
    <path d="M120 540 H240 M270 540 H390 M420 540 H540 M570 540 H690" stroke="#7A4A26" stroke-width="14" stroke-linecap="round"/>`;
  },
};

export const libraryScenes = [
  moonbound, cloudChasers, bigBuild, hiddenGardens, robotClub, lighthouseMap, paperAirship, riverTrail,
  spaceCamp, kitchenLab, wildNeighbors, makersNextDoor, juniorRangers, storyStation, musicRoom, marketDay,
];
