// Game data: routes, bikes, rival roster.
export const GAME_TITLE = 'REDLINE RIOT';

export const TRACKS = [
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

export const BIKES = [
  { id: 'kestrel', name: 'Kestrel 600', vmax: 61, accel: 13, handling: 1.0, price: 0, color: '#d2281e', desc: 'Light, forgiving, honest.' },
  { id: 'viper', name: 'Viper 900', vmax: 69, accel: 16, handling: 0.96, price: 6000, color: '#1565d8', desc: 'Serious pull out of corners.' },
  { id: 'banshee', name: 'Banshee 1300', vmax: 78, accel: 19.5, handling: 0.92, price: 16000, color: '#101114', desc: 'Too fast for good decisions.' },
];

export const RIVALS = [
  { name: 'Razor', number: 12, color: '#f2c200', helmet: '#18181a', skill: 1.0, aggr: 0.75, weapon: 'chain' },
  { name: 'Duchess', number: 23, color: '#b3122a', helmet: '#f1f1f1', skill: 0.985, aggr: 0.55, weapon: null },
  { name: 'Mack', number: 34, color: '#2f7d32', helmet: '#d06a00', skill: 0.97, aggr: 0.9, weapon: 'club' },
  { name: 'Voltage', number: 45, color: '#7b2ff7', helmet: '#e8e8ee', skill: 0.955, aggr: 0.4, weapon: null },
  { name: 'Sable', number: 56, color: '#1a1a1e', helmet: '#c21f1f', skill: 0.94, aggr: 0.65, weapon: 'club' },
  { name: 'Grinder', number: 67, color: '#d8d8dc', helmet: '#1e63d0', skill: 0.925, aggr: 0.85, weapon: null },
  { name: 'Ivy', number: 78, color: '#00a3a3', helmet: '#f6d000', skill: 0.91, aggr: 0.35, weapon: null },
  { name: 'Bones', number: 89, color: '#e25c14', helmet: '#f4f4f4', skill: 0.895, aggr: 0.7, weapon: 'chain' },
  { name: 'Tank', number: 91, color: '#5a4630', helmet: '#2a2a2a', skill: 0.88, aggr: 0.95, weapon: null },
];

export const PRIZES = [3000, 2000, 1300, 800, 600, 450, 300, 200, 100, 50];
