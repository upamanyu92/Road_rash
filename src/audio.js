// All sound is synthesised with WebAudio — engine, wind, impacts, siren, music.
import { clamp } from './util.js';

export class AudioSys {
  constructor() { this.ctx = null; this.muted = false; this.musicOn = true; this.step = 0; this.nextNote = 0; }

  // Must be called from a user gesture.
  init() {
    if (this.ctx) { if (this.ctx.state === 'suspended') this.ctx.resume().catch(() => {}); return; }
    try {
      const AC = window.AudioContext || window.webkitAudioContext;
      const c = this.ctx = new AC();
      const comp = c.createDynamicsCompressor(); comp.threshold.value = -14; comp.ratio.value = 5;
      this.master = c.createGain(); this.master.gain.value = this.muted ? 0 : 0.8;
      this.master.connect(comp); comp.connect(c.destination);
      // shared noise buffer
      const len = c.sampleRate * 2, buf = this.noiseBuf = c.createBuffer(1, len, c.sampleRate), d = buf.getChannelData(0);
      for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;
      const loop = (filterType, freq, q) => {
        const s = c.createBufferSource(); s.buffer = buf; s.loop = true;
        const f = c.createBiquadFilter(); f.type = filterType; f.frequency.value = freq; f.Q.value = q;
        const g = c.createGain(); g.gain.value = 0; s.connect(f); f.connect(g); g.connect(this.master); s.start();
        return { f, g };
      };
      // engine: two detuned saws + sub square through a low-pass, with a rasp LFO
      const eg = this.engGain = c.createGain(); eg.gain.value = 0;
      const lp = this.engLP = c.createBiquadFilter(); lp.type = 'lowpass'; lp.frequency.value = 600; lp.Q.value = 3;
      const mk = (type, gain) => { const o = c.createOscillator(); o.type = type; const g = c.createGain(); g.gain.value = gain; o.connect(g); g.connect(lp); o.start(); return o; };
      this.e1 = mk('sawtooth', 0.5); this.e2 = mk('sawtooth', 0.3); this.e3 = mk('square', 0.22);
      const shaper = c.createWaveShaper(), curve = new Float32Array(256);
      for (let i = 0; i < 256; i++) { const x = i / 128 - 1; curve[i] = Math.tanh(x * 2.6); }
      shaper.curve = curve; lp.connect(shaper); shaper.connect(eg); eg.connect(this.master);
      this.wind = loop('bandpass', 500, 0.6); this.skid = loop('bandpass', 1800, 2.5); this.scrape = loop('highpass', 2600, 1);
      this.rainN = loop('highpass', 3200, 0.4); this.crowd = loop('bandpass', 1050, 0.45);
      // siren
      this.sirenO = c.createOscillator(); this.sirenO.type = 'square'; this.sirenG = c.createGain(); this.sirenG.gain.value = 0;
      const sf = c.createBiquadFilter(); sf.type = 'bandpass'; sf.frequency.value = 1100; sf.Q.value = 0.8;
      this.sirenO.connect(sf); sf.connect(this.sirenG); this.sirenG.connect(this.master); this.sirenO.start();
      this.musicG = c.createGain(); this.musicG.gain.value = 0.0; this.musicG.connect(this.master);
    } catch (e) { this.ctx = null; }
  }

  setMuted(m) { this.muted = m; if (this.ctx) this.master.gain.setTargetAtTime(m ? 0 : 0.8, this.ctx.currentTime, 0.05); }

  // Called every frame while racing.
  drive(rpm, throttle, speedFrac, skid, scrape, sirenDist, raining, dt, crowd = 0) {
    const c = this.ctx; if (!c) return;
    const t = c.currentTime, f = 42 + rpm * 150;
    this.e1.frequency.setTargetAtTime(f, t, 0.03); this.e2.frequency.setTargetAtTime(f * 1.503, t, 0.03); this.e3.frequency.setTargetAtTime(f * 0.5, t, 0.03);
    this.engLP.frequency.setTargetAtTime(380 + rpm * 2400 + throttle * 900, t, 0.05);
    this.engGain.gain.setTargetAtTime(0.1 + throttle * 0.12 + rpm * 0.06, t, 0.05);
    this.wind.f.frequency.setTargetAtTime(350 + speedFrac * 1300, t, 0.1); this.wind.g.gain.setTargetAtTime(speedFrac * speedFrac * 0.5, t, 0.1);
    this.skid.g.gain.setTargetAtTime(skid * 0.25, t, 0.04); this.scrape.g.gain.setTargetAtTime(scrape * 0.3, t, 0.03);
    this.rainN.g.gain.setTargetAtTime(raining ? 0.07 + speedFrac * 0.05 : 0, t, 0.3);
    // spectators: a roar that swells and ebbs as you pass the fences
    this.crowd.g.gain.setTargetAtTime(crowd * (0.13 + 0.05 * Math.sin(t * 2.3) + 0.03 * Math.sin(t * 7.1)), t, 0.25);
    this.crowd.f.frequency.setTargetAtTime(950 + 250 * Math.sin(t * 0.9), t, 0.3);
    const sv = sirenDist < 0 ? 0 : clamp(1 - sirenDist / 160, 0, 1);
    this.sirenG.gain.setTargetAtTime(sv * sv * 0.12, t, 0.1);
    this.sirenO.frequency.setTargetAtTime(660 + 300 * (Math.sin(t * 5.2) > 0 ? 1 : 0.25), t, 0.06);
    this._music(dt);
  }

  idle() {
    const c = this.ctx; if (!c) return; const t = c.currentTime;
    for (const g of [this.engGain, this.wind.g, this.skid.g, this.scrape.g, this.sirenG, this.rainN.g, this.crowd.g]) g.gain.setTargetAtTime(0, t, 0.15);
  }

  setMusic(level) { if (this.ctx) this.musicG.gain.setTargetAtTime(this.musicOn ? level : 0, this.ctx.currentTime, 0.4); }

  _env(node, t, a, peak, d) { node.gain.setValueAtTime(0.0001, t); node.gain.exponentialRampToValueAtTime(peak, t + a); node.gain.exponentialRampToValueAtTime(0.0001, t + a + d); }

  _tone(type, f0, f1, dur, peak, dest, when = 0) {
    const c = this.ctx; if (!c) return; const t = c.currentTime + when;
    const o = c.createOscillator(); o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(Math.max(20, f1), t + dur);
    const g = c.createGain(); this._env(g, t, 0.005, peak, dur); o.connect(g); g.connect(dest || this.master); o.start(t); o.stop(t + dur + 0.05);
  }

  _noise(type, f0, f1, dur, peak, q = 1, dest, when = 0) {
    const c = this.ctx; if (!c) return; const t = c.currentTime + when;
    const s = c.createBufferSource(); s.buffer = this.noiseBuf; s.loop = true;
    const f = c.createBiquadFilter(); f.type = type; f.Q.value = q; f.frequency.setValueAtTime(f0, t); f.frequency.exponentialRampToValueAtTime(Math.max(30, f1), t + dur);
    const g = c.createGain(); this._env(g, t, 0.004, peak, dur); s.connect(f); f.connect(g); g.connect(dest || this.master);
    s.start(t, Math.random()); s.stop(t + dur + 0.05);
  }

  punch(heavy) { this._tone('sine', heavy ? 170 : 210, 55, 0.14, 0.7); this._noise('lowpass', 2200, 300, 0.09, heavy ? 0.7 : 0.45); if (heavy) this._tone('square', 900, 300, 0.05, 0.12); }
  whoosh() { this._noise('bandpass', 500, 1900, 0.16, 0.18, 1.5); }
  passBy() { this._noise('bandpass', 1400, 320, 0.4, 0.3, 1.2); }
  horn() { this._tone('sawtooth', 415, 410, 0.5, 0.14); this._tone('sawtooth', 494, 490, 0.5, 0.12); }
  crash() {
    this._noise('lowpass', 5000, 200, 0.9, 0.9); this._tone('sine', 120, 35, 0.4, 0.9);
    for (let i = 0; i < 5; i++) this._tone('square', 500 + Math.random() * 2600, 200 + Math.random() * 900, 0.2 + Math.random() * 0.3, 0.07, null, Math.random() * 0.25);
  }
  thud() { this._tone('sine', 110, 40, 0.18, 0.6); this._noise('lowpass', 900, 150, 0.12, 0.4); }
  nitro() { this._noise('bandpass', 300, 3200, 0.7, 0.35, 2); this._tone('sawtooth', 110, 420, 0.6, 0.12); }
  beep(hi) { this._tone('square', hi ? 1040 : 520, hi ? 1040 : 520, hi ? 0.5 : 0.18, 0.16); }
  click() { this._tone('square', 1500, 900, 0.04, 0.08); }
  deny() { this._tone('square', 220, 160, 0.12, 0.1); }
  // steel on leather: a bright ring over a short hiss
  slash() { this._noise('highpass', 5200, 2600, 0.12, 0.34); this._tone('triangle', 2900, 1500, 0.2, 0.16); this._tone('sine', 150, 60, 0.12, 0.5); }
  cash() { [660, 880, 1320].forEach((f, i) => this._tone('triangle', f, f, 0.12, 0.2, null, i * 0.07)); }
  fanfare(win) { (win ? [392, 523, 659, 784, 1046] : [392, 349, 311, 262]).forEach((f, i) => this._tone('sawtooth', f, f, 0.3, 0.14, null, i * 0.15)); }
  thunder() { this._noise('lowpass', 900, 60, 2.6, 0.9, 0.7, null, 0.25); this._noise('lowpass', 2400, 200, 0.5, 0.5, 0.7, null, 0.2); }

  // Small synthwave loop: bass ostinato, kick, hats and a pluck arpeggio.
  _music(dt) {
    const c = this.ctx; if (!c || !this.musicOn) return;
    const spb = 60 / 126 / 4;
    if (this.nextNote < c.currentTime) this.nextNote = c.currentTime + 0.05;
    while (this.nextNote < c.currentTime + 0.15) {
      const s = this.step++ % 64, bar = (s / 16) | 0, when = this.nextNote - c.currentTime;
      const root = [55, 43.65, 65.41, 49][bar], d = this.musicG;
      if (s % 2 === 0) this._tone('sawtooth', root * (s % 8 === 6 ? 2 : 1), root * (s % 8 === 6 ? 2 : 1), spb * 1.7, 0.2, d, when);
      if (s % 4 === 0) this._tone('sine', 150, 42, 0.16, 0.6, d, when);
      if (s % 4 === 2) this._noise('highpass', 7000, 7000, 0.04, 0.12, 1, d, when);
      if (s % 8 === 4) this._noise('bandpass', 1800, 900, 0.12, 0.22, 1, d, when);
      const arp = [1, 1.5, 2, 3, 2.4, 2, 1.5, 3][s % 8];
      if (s % 2 === 1 || s % 16 > 11) this._tone('triangle', root * 4 * arp, root * 4 * arp, spb * 1.2, 0.07, d, when);
      this.nextNote += spb;
    }
  }
}
