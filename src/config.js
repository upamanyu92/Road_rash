// Game data: levels, bikes, weapons, perks and the rival roster.
export const GAME_TITLE = 'REDLINE RIOT';

// The four hand-tuned routes. Everything after level 4 is generated from these in LEVELS below.
const BASE = [
  {
    id: 'coast', name: 'Coral Coast', tag: 'Golden hour · Sea cliffs', level: 1, seed: 1207, length: 5200,
    straight: [70, 260], radius: [120, 340], turn: [0.25, 0.85], maxHeading: 0.7, bank: 6,
    baseY: 17, hillAmp: 7, hillLen: 520, roadSmooth: 84, detailAmp: 1.2,
    mtn: [60, 300, 16, 38], blendEnd: 46, sea: true, biome: 'coast', guard: 'L',
    sky: { type: 'day', elev: 11, azim: 34, turbidity: 6.5, rayleigh: 2.2, mie: 0.006, mieG: 0.86 },
    exposure: 0.36, sun: { color: '#ffc68e', intensity: 16 }, envI: 1.5,
    fog: { color: '#d7b59a', near: 120, far: 1500 },
    clouds: { cover: 0.02, sharp: 0.42, lit: '#ffd0a2', dark: '#7d6676', alpha: 0.92, scale: 1.0 },
    backdrop: null,
    grade: { tint: [1.05, 1.0, 0.93], sat: 1.12 }, bloom: [0.28, 0.6, 1.0], glare: 0.2, dust: '#cdb48f',
    traffic: { same: 4, onc: 3, speed: [21, 29] }, rivals: [50, 58], cops: 1, prize: 1,
  },
  {
    id: 'desert', name: 'Dust Devil Run', tag: 'High noon · Red canyon', level: 2, seed: 4471, length: 6000,
    straight: [120, 420], radius: [130, 380], turn: [0.3, 1.0], maxHeading: 0.85, bank: 6,
    baseY: 30, hillAmp: 11, hillLen: 640, roadSmooth: 90, detailAmp: 1.6,
    mtn: [70, 320, 10, 52], blendEnd: 50, biome: 'desert', guard: null,
    sky: { type: 'day', elev: 52, azim: -120, turbidity: 3.2, rayleigh: 1.1, mie: 0.004, mieG: 0.8 },
    exposure: 0.38, sun: { color: '#fff1dc', intensity: 9.5 }, envI: 1.25,
    fog: { color: '#d8c7b4', near: 250, far: 2200 },
    clouds: { cover: 0.16, sharp: 0.3, lit: '#ffffff', dark: '#a9b4c6', alpha: 0.85, scale: 0.8 },
    backdrop: ['#c9b3a6', '#b89a8c', '#a37c68'],
    grade: { tint: [1.03, 1.0, 0.95], sat: 1.1 }, bloom: [0.22, 0.6, 1.05], glare: 0.14, dust: '#d2b48c',
    traffic: { same: 5, onc: 4, speed: [23, 32] }, rivals: [54, 63], cops: 1, prize: 1.6,
  },
  {
    id: 'forest', name: 'Pinewood Pass', tag: 'Misty dawn · Mountain forest', level: 3, seed: 9034, length: 6400,
    straight: [50, 200], radius: [95, 260], turn: [0.35, 1.1], maxHeading: 0.9, bank: 7,
    baseY: 60, hillAmp: 16, hillLen: 560, roadSmooth: 84, detailAmp: 1.8,
    mtn: [55, 280, 22, 60], blendEnd: 44, biome: 'forest', guard: null,
    sky: { type: 'day', elev: 19, azim: -30, turbidity: 8, rayleigh: 1.6, mie: 0.009, mieG: 0.88 },
    exposure: 0.38, sun: { color: '#ffdcae', intensity: 13 }, envI: 1.5,
    fog: { color: '#b4c0c2', near: 70, far: 950 },
    clouds: { cover: 0.08, sharp: 0.5, lit: '#fff0dc', dark: '#8c97a6', alpha: 0.9, scale: 1.2 },
    backdrop: ['#a9b6ba', '#8fa0a6', '#748a8f'],
    grade: { tint: [1.0, 1.02, 1.0], sat: 1.05 }, bloom: [0.28, 0.6, 1.0], glare: 0.26, dust: '#8a7a62',
    traffic: { same: 5, onc: 5, speed: [22, 30] }, rivals: [58, 68], cops: 2, prize: 2.4,
  },
  {
    id: 'city', name: 'Neon Monsoon', tag: 'Midnight · Rain-slick downtown', level: 4, seed: 2718, length: 6800,
    straight: [120, 380], radius: [110, 300], turn: [0.3, 0.9], maxHeading: 0.8, bank: 3,
    baseY: 8, hillAmp: 2.5, hillLen: 700, roadSmooth: 100, detailAmp: 0,
    mtn: [400, 500, 0, 0], blendEnd: 40, biome: 'city', guard: null, city: true, wet: true, rain: true, night: true,
    sky: { type: 'night', elev: 38, azim: 150, zenith: '#04060d', horizon: '#2a1830', glow: '#5a2a4a' },
    exposure: 0.8, sun: { color: '#8fa6ff', intensity: 0.5 }, envI: 0.9,
    fog: { color: '#150f1c', near: 40, far: 620 },
    clouds: { cover: -0.25, sharp: 0.6, lit: '#3a2a44', dark: '#0c0a14', alpha: 0.95, scale: 1.0 },
    backdrop: null,
    grade: { tint: [0.96, 1.0, 1.08], sat: 1.18 }, bloom: [0.5, 0.7, 0.95], glare: 0, dust: '#9aa4b0',
    traffic: { same: 6, onc: 5, speed: [20, 28] }, rivals: [62, 74], cops: 2, prize: 3.4,
  },
];

// ------------------------------------------------------------------ moods
// Time-of-day / weather sets that can be laid over any biome's terrain.
const MOODS = {
  sunset: {
    sky: { type: 'day', elev: 4.5, azim: 22, turbidity: 9, rayleigh: 3.1, mie: 0.011, mieG: 0.9 },
    exposure: 0.4, sun: { color: '#ff9a5c', intensity: 13 }, envI: 1.5,
    fog: { color: '#c98d70', near: 110, far: 1400 },
    clouds: { cover: 0.12, sharp: 0.4, lit: '#ffb07a', dark: '#5c4666', alpha: 0.95, scale: 1.0 },
    back: ['#b98a7a', '#9a6a62', '#77504f'],
    grade: { tint: [1.07, 0.99, 0.9], sat: 1.15 }, bloom: [0.34, 0.62, 0.98], glare: 0.3,
  },
  golden: {
    sky: { type: 'day', elev: 14, azim: -48, turbidity: 6, rayleigh: 2.0, mie: 0.006, mieG: 0.86 },
    exposure: 0.37, sun: { color: '#ffd09a', intensity: 14 }, envI: 1.5,
    fog: { color: '#d3bb9c', near: 130, far: 1600 },
    clouds: { cover: 0.06, sharp: 0.42, lit: '#ffe0b4', dark: '#84728a', alpha: 0.9, scale: 1.1 },
    back: ['#c2ad9c', '#a68e80', '#8a7264'],
    grade: { tint: [1.04, 1.0, 0.94], sat: 1.1 }, bloom: [0.28, 0.6, 1.0], glare: 0.22,
  },
  noon: {
    sky: { type: 'day', elev: 58, azim: 140, turbidity: 2.8, rayleigh: 1.0, mie: 0.004, mieG: 0.8 },
    exposure: 0.38, sun: { color: '#fff4e2', intensity: 9.5 }, envI: 1.3,
    fog: { color: '#cfd6dc', near: 260, far: 2300 },
    clouds: { cover: 0.2, sharp: 0.32, lit: '#ffffff', dark: '#a4b0c4', alpha: 0.86, scale: 0.85 },
    back: ['#bcc6cf', '#a3b0bb', '#8898a5'],
    grade: { tint: [1.01, 1.0, 0.98], sat: 1.1 }, bloom: [0.22, 0.6, 1.05], glare: 0.14,
  },
  mist: {
    sky: { type: 'day', elev: 16, azim: -24, turbidity: 9, rayleigh: 1.5, mie: 0.01, mieG: 0.88 },
    exposure: 0.39, sun: { color: '#ffdfb6', intensity: 11 }, envI: 1.5,
    fog: { color: '#b9c3c4', near: 45, far: 620 },
    clouds: { cover: 0.14, sharp: 0.5, lit: '#fff2e0', dark: '#8f9aa8', alpha: 0.9, scale: 1.2 },
    back: ['#b0bcbf', '#98a8ad', '#7f9296'],
    grade: { tint: [1.0, 1.01, 1.0], sat: 1.0 }, bloom: [0.3, 0.6, 1.0], glare: 0.24,
  },
  storm: {
    sky: { type: 'day', elev: 30, azim: 70, turbidity: 14, rayleigh: 0.55, mie: 0.02, mieG: 0.7 },
    exposure: 0.33, sun: { color: '#c9d2dc', intensity: 3.2 }, envI: 0.85,
    fog: { color: '#727c84', near: 50, far: 760 },
    clouds: { cover: 0.52, sharp: 0.36, lit: '#8a939b', dark: '#3c434b', alpha: 0.98, scale: 0.8 },
    back: ['#8b959c', '#76828a', '#636f77'],
    grade: { tint: [0.96, 1.0, 1.04], sat: 0.92 }, bloom: [0.26, 0.66, 1.0], glare: 0,
    wet: true, rain: true,
  },
  haze: {
    sky: { type: 'day', elev: 40, azim: -70, turbidity: 18, rayleigh: 0.7, mie: 0.03, mieG: 0.75 },
    exposure: 0.4, sun: { color: '#ffd9a6', intensity: 6.5 }, envI: 1.3,
    fog: { color: '#cfae84', near: 26, far: 430 },
    clouds: { cover: 0.3, sharp: 0.25, lit: '#e8c9a0', dark: '#a8875f', alpha: 0.9, scale: 0.7 },
    back: ['#c9a882', '#b89670', '#a5835e'],
    grade: { tint: [1.06, 1.0, 0.9], sat: 0.96 }, bloom: [0.3, 0.62, 1.0], glare: 0.1,
  },
  moon: {
    night: true,
    sky: { type: 'night', elev: 46, azim: -60, zenith: '#03060f', horizon: '#141c33', glow: '#22304f' },
    exposure: 0.95, sun: { color: '#9db2ff', intensity: 1.7 }, envI: 1.0,
    fog: { color: '#0b1020', near: 60, far: 900 },
    clouds: { cover: -0.05, sharp: 0.55, lit: '#2c3654', dark: '#070a14', alpha: 0.9, scale: 1.0 },
    back: ['#141a2c', '#0f1423', '#0a0e1a'],
    grade: { tint: [0.94, 1.0, 1.1], sat: 1.06 }, bloom: [0.46, 0.7, 0.95], glare: 0,
  },
  dusk: {
    night: true,
    sky: { type: 'night', elev: 30, azim: 120, zenith: '#0a1230', horizon: '#6a3c4c', glow: '#c2664a' },
    exposure: 0.92, sun: { color: '#c7a6c8', intensity: 1.4 }, envI: 1.05,
    fog: { color: '#2a1c2c', near: 60, far: 820 },
    clouds: { cover: 0.02, sharp: 0.5, lit: '#8a4a52', dark: '#151226', alpha: 0.92, scale: 1.0 },
    back: ['#2c2030', '#221828', '#19121f'],
    grade: { tint: [1.03, 0.98, 1.05], sat: 1.14 }, bloom: [0.46, 0.7, 0.95], glare: 0,
  },
  tempest: {
    night: true, wet: true, rain: true,
    sky: { type: 'night', elev: 40, azim: 150, zenith: '#04060c', horizon: '#161a26', glow: '#262b3a' },
    exposure: 0.95, sun: { color: '#93a6e8', intensity: 1.1 }, envI: 0.95,
    fog: { color: '#0c0f17', near: 40, far: 600 },
    clouds: { cover: 0.3, sharp: 0.5, lit: '#262c3c', dark: '#07080d', alpha: 0.96, scale: 0.9 },
    back: ['#12151e', '#0d1017', '#090b11'],
    grade: { tint: [0.95, 1.0, 1.08], sat: 1.05 }, bloom: [0.5, 0.7, 0.95], glare: 0,
  },
};

// ----------------------------------------------------------------- levels
// [name, tag, biome, mood, seed]. null mood = the biome's own hand-tuned look.
const ROSTER = [
  ['Coral Coast', 'Golden hour · Sea cliffs', 'coast', null, 1207],
  ['Dust Devil Run', 'High noon · Red canyon', 'desert', null, 4471],
  ['Pinewood Pass', 'Misty dawn · Mountain forest', 'forest', null, 9034],
  ['Neon Monsoon', 'Midnight · Rain-slick downtown', 'city', null, 2718],
  ['Saltwind Causeway', 'Grey squall · Sea wall', 'coast', 'storm', 3391],
  ['Ember Mesa', 'Sunset · Burning canyon', 'desert', 'sunset', 6120],
  ['Hollow Oaks', 'Late afternoon · Old forest', 'forest', 'golden', 7754],
  ['Gridlock Alley', 'Blue hour · Dry downtown', 'city', 'dusk', 5083],
  ['Lantern Bay', 'Moonlight · Sea cliffs', 'coast', 'moon', 8842],
  ['Sidewinder', 'Sandstorm · Blind dunes', 'desert', 'haze', 1975],
  ['Thunder Ridge', 'Downpour · Mountain forest', 'forest', 'storm', 4406],
  ['Chrome Canyon', 'Midnight · Monsoon avenues', 'city', null, 6617],
  ['Breaker Point', 'Clear noon · Open cliffs', 'coast', 'noon', 2254],
  ['Ghostlight Flats', 'Moonlight · Empty desert', 'desert', 'moon', 9391],
  ['Blackpine Run', 'Moonlight · Deep forest', 'forest', 'moon', 3068],
  ['Afterburner Avenue', 'Dry night · Fast boulevards', 'city', 'moon', 7432],
  ["Wrecker's Reef", 'Sunset · Narrow headlands', 'coast', 'sunset', 5519],
  ['Scorpion Pass', 'Golden hour · Switchbacks', 'desert', 'golden', 8170],
  ['Widowmaker', 'Thick fog · Mountain pass', 'forest', 'mist', 1643],
  ['Riot Row', 'Blue hour · Hostile streets', 'city', 'dusk', 4925],
  ['Tempest Head', 'Night storm · Sea cliffs', 'coast', 'tempest', 6806],
  ["Devil's Anvil", 'White noon · Endless canyon', 'desert', 'noon', 3577],
  ['Last Light', 'Sunset · Burning pines', 'forest', 'sunset', 9920],
  ['Redline Riot', 'Midnight · The final downtown', 'city', null, 1111],
];

const lerpN = (a, b, t) => a + (b - a) * t;
const BY_BIOME = {}; for (const b of BASE) BY_BIOME[b.biome] = b;
const WEAPON_TIERS = ['chain', 'bat', 'machete', 'katana'];

function makeLevel(row, i) {
  const [name, tag, biome, moodId, seed] = row, n = i + 1, t = i / (ROSTER.length - 1);
  const base = BY_BIOME[biome], mood = moodId ? MOODS[moodId] : null;
  const d = { ...base, name, tag, seed, level: n, id: i < 4 ? base.id : `l${n}-${biome}` };
  if (mood) {
    Object.assign(d, { wet: false, rain: false, night: false }, mood);
    d.backdrop = base.backdrop ? mood.back : null;
    delete d.back;
  }
  // the further in, the longer, twistier and hillier the road
  const tight = lerpN(1, 0.78, t);
  d.length = Math.round((base.length + i * 110) / 100) * 100;
  d.radius = [Math.max(86, base.radius[0] * tight), Math.max(200, base.radius[1] * lerpN(1, 0.85, t))];
  d.straight = [base.straight[0] * lerpN(1, 0.7, t), base.straight[1] * lerpN(1, 0.72, t)];
  d.turn = [base.turn[0], Math.min(1.35, base.turn[1] * lerpN(1, 1.3, t))];
  d.hillAmp = base.hillAmp * lerpN(1, 1.45, t);
  // opposition
  const lo = 50 + 26 * t;
  d.rivals = [lo, lo + 8 + 4 * t];
  d.rivalAccel = 4 * t; d.rivalAggr = 1 + 0.6 * t; d.rivalHealth = Math.round(100 + 40 * t);
  d.traffic = { same: Math.round(lerpN(4, 9, t)), onc: Math.round(lerpN(3, 8, t)), speed: [21 + 3 * t, 29 + 5 * t] };
  d.cops = n < 3 ? 1 : n < 10 ? 2 : 3;
  d.prize = +(1 + i * 0.45).toFixed(2);
  d.qualify = n <= 12 ? 3 : n <= 20 ? 2 : 1;
  // what the pack is carrying: tier rises with the level, and so does the number of armed riders
  d.maxTier = n < 2 ? 0 : n < 5 ? 1 : n < 10 ? 2 : n < 16 ? 3 : 4;
  d.armed = d.maxTier ? Math.min(9, Math.round(lerpN(1.4, 8.4, t))) : 0;
  // fog banks and rain squalls drift along the route
  d.dyn = { fog: mood && (moodId === 'mist' || moodId === 'haze' || moodId === 'storm' || moodId === 'tempest') ? 0.55 : i >= 4 ? 0.25 : 0, period: 900 + (seed % 700) };
  return d;
}
export const TRACKS = ROSTER.map(makeLevel);

// Weapon a rival carries on a level: deterministic, so every device in a multiplayer race agrees.
export function rivalWeapon(def, idx) {
  if (!def.maxTier) return null;
  const h = Math.abs(Math.sin((def.seed + 1) * (idx + 3) * 12.9898) * 43758.5453) % 1;
  const order = [0, 4, 2, 7, 5, 1, 8, 3, 6];       // which riders are armed first
  if (order.indexOf(idx) >= def.armed) return null;
  const tier = Math.max(1, def.maxTier - (h < 0.45 ? 0 : h < 0.8 ? 1 : 2));
  return WEAPON_TIERS[tier - 1];
}

// ---------------------------------------------------------------- weapons
// dmg is against a 100-point rider. lethal: a blow that empties the bar ends that rider's race.
export const WEAPONS = {
  chain: { name: 'Chain', tier: 1, price: 2000, unlock: 2, dmg: 22, reach: 2.5, dur: 0.46, push: 2.4, lethal: false, desc: 'Longest reach. Stings and tangles.' },
  bat: { name: 'Baseball bat', tier: 2, price: 5000, unlock: 6, dmg: 36, reach: 2.05, dur: 0.42, push: 3.6, lethal: false, desc: 'Blunt and heavy. Breaks grip and bones.' },
  machete: { name: 'Machete', tier: 3, price: 12000, unlock: 11, dmg: 56, reach: 1.95, dur: 0.38, push: 2.0, lethal: true, desc: 'A deep cut. Two blows end a race.' },
  katana: { name: 'Katana', tier: 4, price: 25000, unlock: 17, dmg: 84, reach: 2.3, dur: 0.36, push: 2.0, lethal: true, desc: 'Razor steel. Usually one clean hit.' },
  baton: { name: 'Baton', tier: 1, price: 0, unlock: 99, dmg: 16, reach: 1.95, dur: 0.38, push: 2.2, lethal: false, desc: '' },
};
export const SHOP_WEAPONS = ['chain', 'bat', 'machete', 'katana'];
export const FIST = { dmg: 4, reach: 1.6, dur: 0.34, push: 1.9 };
export const KICK = { dmg: 6, reach: 1.8, dur: 0.44, push: 5.8 };

// ------------------------------------------------------------------ perks
// One reward for the first time each level is cleared, on top of a cash bonus.
export const PERKS = [
  { cash: 1000, text: 'Starter purse' },
  { weapon: 'chain', text: 'Chain on sale in the shop' },
  { hp: 10, text: 'Padded leathers · +10 health' },
  { nitro: 0.2, text: 'Bigger nitro bottle · +20%' },
  { grip: 0.03, text: 'Race tyres · sharper steering' },
  { weapon: 'bat', text: 'Baseball bat on sale in the shop' },
  { armor: 0.1, text: 'Body armour · −10% damage taken' },
  { prize: 0.1, text: 'Sponsor deal · +10% prize money' },
  { hp: 10, text: 'Reinforced leathers · +10 health' },
  { bike: 'wraith', text: 'Wraith 1500 on sale in the garage' },
  { weapon: 'machete', text: 'Machete on sale in the shop' },
  { armor: 0.1, text: 'Kevlar lining · −10% damage taken' },
  { nitro: 0.2, text: 'Twin nitro bottles · +20%' },
  { hp: 15, text: 'Race suit · +15 health' },
  { prize: 0.15, text: 'Title sponsor · +15% prize money' },
  { bike: 'phantom', text: 'Phantom RR on sale in the garage' },
  { weapon: 'katana', text: 'Katana on sale in the shop' },
  { armor: 0.1, text: 'Plate inserts · −10% damage taken' },
  { nitro: 0.2, text: 'Triple nitro bottles · +20%' },
  { hp: 15, text: 'Pro suit · +15 health' },
  { prize: 0.15, text: 'Factory contract · +15% prize money' },
  { grip: 0.04, text: 'Slick tyres · sharper steering' },
  { hp: 20, text: 'Champion suit · +20 health' },
  { cash: 50000, text: 'Champion of the Riot' },
];

// Everything the player has earned from the first `cleared` levels.
export function perksFor(cleared) {
  const p = { hp: 0, nitro: 0, grip: 0, armor: 0, prize: 0, weapons: {}, bikes: {} };
  for (let i = 0; i < Math.min(cleared, PERKS.length); i++) {
    const k = PERKS[i];
    if (k.hp) p.hp += k.hp; if (k.nitro) p.nitro += k.nitro; if (k.grip) p.grip += k.grip; if (k.armor) p.armor += k.armor; if (k.prize) p.prize += k.prize;
    if (k.weapon) p.weapons[k.weapon] = true; if (k.bike) p.bikes[k.bike] = true;
  }
  return p;
}

export const BIKES = [
  { id: 'kestrel', name: 'Kestrel 600', vmax: 61, accel: 13, handling: 1.0, price: 0, color: '#d2281e', desc: 'Light, forgiving, honest.' },
  { id: 'viper', name: 'Viper 900', vmax: 69, accel: 16, handling: 0.96, price: 6000, color: '#1565d8', desc: 'Serious pull out of corners.' },
  { id: 'banshee', name: 'Banshee 1300', vmax: 78, accel: 19.5, handling: 0.92, price: 16000, color: '#101114', desc: 'Too fast for good decisions.' },
  { id: 'wraith', name: 'Wraith 1500', vmax: 84, accel: 22, handling: 0.9, price: 30000, color: '#e9e9ec', desc: 'Built for the long straights.', perk: true },
  { id: 'phantom', name: 'Phantom RR', vmax: 90, accel: 24.5, handling: 0.88, price: 55000, color: '#3a0d6e', desc: 'A factory bike that fell off a truck.', perk: true },
];

export const RIVALS = [
  { name: 'Razor', build: [1.0, 1.0], skin: '#c98a62', number: 12, color: '#f2c200', helmet: '#18181a', skill: 1.0, aggr: 0.75 },
  { name: 'Duchess', build: [0.93, 0.97], skin: '#e0b089', number: 23, color: '#b3122a', helmet: '#f1f1f1', skill: 0.985, aggr: 0.55 },
  { name: 'Mack', build: [1.1, 1.03], skin: '#8d5a3c', number: 34, color: '#2f7d32', helmet: '#d06a00', skill: 0.97, aggr: 0.9 },
  { name: 'Voltage', build: [0.96, 1.02], skin: '#d9a27c', number: 45, color: '#7b2ff7', helmet: '#e8e8ee', skill: 0.955, aggr: 0.4 },
  { name: 'Sable', build: [1.0, 0.99], skin: '#5d3b28', number: 56, color: '#1a1a1e', helmet: '#c21f1f', skill: 0.94, aggr: 0.65 },
  { name: 'Grinder', build: [1.07, 1.0], skin: '#caa07e', number: 67, color: '#d8d8dc', helmet: '#1e63d0', skill: 0.925, aggr: 0.85 },
  { name: 'Ivy', build: [0.92, 0.96], skin: '#b9784f', number: 78, color: '#00a3a3', helmet: '#f6d000', skill: 0.91, aggr: 0.35 },
  { name: 'Bones', build: [0.94, 1.04], skin: '#e6bd9a', number: 89, color: '#e25c14', helmet: '#f4f4f4', skill: 0.895, aggr: 0.7 },
  { name: 'Tank', build: [1.16, 1.02], skin: '#a06a48', number: 91, color: '#5a4630', helmet: '#2a2a2a', skill: 0.88, aggr: 0.95 },
];

export const PRIZES = [3000, 2000, 1300, 800, 600, 450, 300, 200, 100, 50];
