// Illustrated, faceless characters and "moment" scenes, drawn as flat SVG in the same
// style as the app's own scene art (website/project/*.dc.html). Faceless by design:
// a common, respectful convention in Islamic illustration.

export type Person = {
  she?: boolean;
  skin: string;
  top: string;      // garment
  hijab?: string;   // she
  hair?: string;    // he
  beard?: string;   // he
  kufi?: string;    // he, optional cap
};

export const cast = {
  yusuf: { skin: '#C68B5E', top: '#2F4A5E', hair: '#1E1612', beard: '#1E1612' },
  maryam: { she: true, skin: '#B97B52', top: '#7A3E48', hijab: '#E9A6A0' },
  omar: { skin: '#E0B48C', top: '#3C5A3C', hair: '#3A2A1E', beard: '#3A2A1E', kufi: '#F4EFE6' },
  aisha: { she: true, skin: '#E8C29C', top: '#3A3F6B', hijab: '#1F2A44' },
  bilal: { skin: '#6E4630', top: '#5A4632', hair: '#140E0B', beard: '#140E0B' },
  zainab: { she: true, skin: '#7C5038', top: '#2E5B57', hijab: '#E3C26F' },
} satisfies Record<string, Person>;

/** A head-and-shoulders figure in a 100×120 box, anchored bottom-centre. */
export function bust(p: Person): string {
  const torso = `<path d="M6 120 Q8 86 50 80 Q92 86 94 120Z" fill="${p.top}"/>`;
  const neck = `<rect x="43" y="64" width="14" height="20" rx="6" fill="${p.skin}"/>`;
  if (p.she) {
    return `${torso}
      <path d="M50 18 C27 18 22 40 24 60 C25 76 30 88 18 104 Q50 118 82 104 C70 88 75 76 76 60 C78 40 73 18 50 18Z" fill="${p.hijab}"/>
      <ellipse cx="50" cy="52" rx="14" ry="17" fill="${p.skin}"/>
      <path d="M36 44 Q50 30 64 44" fill="none" stroke="${p.hijab}" stroke-width="5" stroke-linecap="round"/>
      <path d="M24 60 C30 82 40 90 50 92 C60 90 70 82 76 60" fill="none" stroke="rgba(0,0,0,.12)" stroke-width="2"/>`;
  }
  return `${torso}${neck}
    <ellipse cx="50" cy="48" rx="17" ry="20" fill="${p.skin}"/>
    <path d="M33 44 C32 28 42 24 50 24 C60 24 69 29 67 44 C64 36 58 33 50 34 C42 33 36 37 33 44Z" fill="${p.hair}"/>
    <path d="M33 50 C34 68 42 74 50 74 C58 74 66 68 67 50 C63 60 57 62 50 62 C43 62 37 60 33 50Z" fill="${p.beard}"/>
    ${p.kufi ? `<path d="M33 38 C34 26 66 26 67 38 C60 34 40 34 33 38Z" fill="${p.kufi}"/>` : ''}`;
}

const bg: Record<string, string> = {
  kitchen: `<rect width="180" height="260" fill="#6B4A33"/><rect x="18" y="24" width="70" height="86" rx="6" fill="#F3D2A2"/><path d="M53 24v86M18 67h70" stroke="#6B4A33" stroke-width="4"/><rect y="196" width="180" height="64" fill="#3E2A1D"/><circle cx="140" cy="60" r="30" fill="#F3D2A2" opacity=".25"/>`,
  sunset: `<defs><linearGradient id="SUN" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3B2A5C"/><stop offset=".55" stop-color="#D9786A"/><stop offset="1" stop-color="#F6C27A"/></linearGradient></defs><rect width="180" height="260" fill="url(#SUN)"/><circle cx="130" cy="120" r="22" fill="#FFE2A8"/><path d="M0 170h30v-30h16v30h20v-50l4-10 4 10v50h24v-24h22v24h20v-40h18v40h22v90H0Z" fill="#2A1C2A"/>`,
  street: `<defs><linearGradient id="STR" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#E9A25B"/><stop offset="1" stop-color="#8A3E1E"/></linearGradient></defs><rect width="180" height="260" fill="url(#STR)"/><path d="M20 260V90l10-6 10 6v170ZM130 260V70l14-8 14 8v190Z" fill="#5A2A14"/><g fill="#F2C14E" opacity=".9"><circle cx="30" cy="80" r="16"/><circle cx="144" cy="58" r="20"/><circle cx="60" cy="40" r="5"/><circle cx="96" cy="30" r="4"/><circle cx="110" cy="110" r="4"/></g>`,
  dinner: `<rect width="180" height="260" fill="#4A2510"/><circle cx="90" cy="40" r="60" fill="#F2C46D" opacity=".18"/><rect y="200" width="180" height="60" fill="#2B1608"/><ellipse cx="128" cy="212" rx="38" ry="12" fill="#F4EFE6"/><ellipse cx="128" cy="206" rx="28" ry="9" fill="#E3A24B"/><circle cx="120" cy="204" r="3" fill="#5C8A3A"/><circle cx="134" cy="207" r="3" fill="#B8402A"/>`,
  rain: `<defs><linearGradient id="RN" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1D2733"/><stop offset="1" stop-color="#46627A"/></linearGradient></defs><rect width="180" height="260" fill="url(#RN)"/><g fill="#F2C14E" opacity=".35"><circle cx="30" cy="70" r="10"/><circle cx="150" cy="50" r="14"/><circle cx="120" cy="100" r="8"/></g><g stroke="#9FB6C8" stroke-width="1.5" opacity=".6" stroke-linecap="round"><path d="M20 20l-4 14M60 40l-4 14M100 16l-4 14M150 90l-4 14M40 120l-4 14M170 30l-4 14M130 140l-4 14"/></g><rect x="0" y="0" width="180" height="260" fill="none" stroke="#11161D" stroke-width="14"/>`,
  night: `<rect width="180" height="260" fill="#0B1024"/><g fill="#FFF" opacity=".8"><circle cx="20" cy="30" r="1"/><circle cx="60" cy="18" r="1.2"/><circle cx="150" cy="24" r="1"/><circle cx="100" cy="50" r="1"/><circle cx="168" cy="70" r="1.2"/></g><circle cx="132" cy="62" r="18" fill="#FFE9B0"/><circle cx="140" cy="56" r="15" fill="#0B1024"/><path d="M0 180h24v-40h18v40h14v-60l6-12 6 12v60h30v-30h24v30h20v-50h20v50h18v80H0Z" fill="#141A33"/><g fill="#F2C14E" opacity=".7"><rect x="28" y="150" width="4" height="5"/><rect x="104" y="160" width="4" height="5"/><rect x="146" y="148" width="4" height="5"/></g>`,
  masjid: `<defs><linearGradient id="MSJ" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0D1B16"/><stop offset=".7" stop-color="#1F5A45"/><stop offset="1" stop-color="#C9A24B"/></linearGradient></defs><rect width="180" height="260" fill="url(#MSJ)"/><circle cx="40" cy="40" r="10" fill="#FFE9B0"/><circle cx="45" cy="36" r="9" fill="#0D1B16"/><path d="M40 200v-50a50 50 0 0 1 100 0v50ZM20 200V90l6-16 6 16v110ZM148 200V90l6-16 6 16v110Z" fill="#081410"/><rect y="196" width="180" height="64" fill="#081410"/><g fill="#F2C14E"><rect x="78" y="160" width="8" height="14" rx="4"/><rect x="94" y="160" width="8" height="14" rx="4"/></g>`,
  dawn: `<defs><linearGradient id="DWN" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2A3A6B"/><stop offset=".6" stop-color="#E3A0A0"/><stop offset="1" stop-color="#FFE2A8"/></linearGradient></defs><rect width="180" height="260" fill="url(#DWN)"/><circle cx="50" cy="150" r="26" fill="#FFF1C9" opacity=".9"/><rect x="100" y="40" width="60" height="90" rx="30" fill="#FFF1C9" opacity=".25"/><rect y="200" width="180" height="60" fill="#6B3A4A"/><path d="M20 230h140" stroke="#E3C26F" stroke-width="3" stroke-dasharray="6 6"/>`,
  park: `<rect width="180" height="260" fill="#9ED0C0"/><circle cx="140" cy="44" r="20" fill="#FFF1C9"/><path d="M0 170 Q60 130 120 160 T180 150 V260H0Z" fill="#4E8A5E"/><path d="M0 210 Q80 180 180 205 V260H0Z" fill="#2F6B45"/><circle cx="36" cy="120" r="26" fill="#2F6B45"/><rect x="33" y="130" width="6" height="40" fill="#3E2A1D"/>`,
};

const props: Record<string, string> = {
  chai: `<g transform="translate(112 176)"><rect width="30" height="30" rx="5" fill="#F4EFE6"/><path d="M30 8h6a6 6 0 0 1 0 12h-6" fill="none" stroke="#F4EFE6" stroke-width="4"/><rect x="4" y="4" width="22" height="6" rx="3" fill="#B87A3E"/><path d="M8-4q4-8 0-14M18-4q4-8 0-14" stroke="#fff" stroke-width="2" fill="none" opacity=".6"/></g>`,
  tasbih: `<g fill="#E3C26F"><circle cx="70" cy="214" r="3.5"/><circle cx="78" cy="220" r="3.5"/><circle cx="88" cy="223" r="3.5"/><circle cx="98" cy="221" r="3.5"/><circle cx="106" cy="215" r="3.5"/></g>`,
  phone: `<g transform="translate(122 168) rotate(-12)"><rect width="24" height="42" rx="5" fill="#111"/><rect x="2" y="3" width="20" height="35" rx="3" fill="#F2C14E" opacity=".8"/></g>`,
};

export type Scene = { bg: keyof typeof bg; who: Person; prop?: keyof typeof props; x?: number; s?: number };

/** A full "moment" photo: background, figure and optional prop, in a 180×260 frame. */
export function scene({ bg: b, who, prop, x = 40, s = 1 }: Scene): string {
  return `<svg viewBox="0 0 180 260" preserveAspectRatio="xMidYMax slice" aria-hidden="true">${bg[b]}<g transform="translate(${x} ${260 - 120 * s * 1.15}) scale(${s * 1.15})">${bust(who)}</g>${prop ? props[prop] : ''}</svg>`;
}

/** Two figures side by side for persona cards. */
export function couple(a: Person, b: Person, backdrop = 'park'): string {
  return `<svg viewBox="0 0 180 130" preserveAspectRatio="xMidYMax slice" aria-hidden="true">${bg[backdrop].replace(/<rect width="180" height="260"/, '<rect width="180" height="260"')}<g transform="translate(8 26) scale(.86)">${bust(a)}</g><g transform="translate(78 26) scale(.86)">${bust(b)}</g></svg>`;
}
