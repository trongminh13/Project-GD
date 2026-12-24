import { getSfxOverrideUrl } from '../assets/overrides';

export type SfxKind = 'pop' | 'snap' | 'buzz' | 'chime' | 'whoosh' | 'ratchet';

const STORAGE_KEY = 'rophim_tech_muted';

class SfxEngine {
  private ctx: AudioContext | null = null;
  private muted = false;
  private overrideBuffers = new Map<SfxKind, AudioBuffer>();

  constructor() {
    try {
      this.muted = localStorage.getItem(STORAGE_KEY) === '1';
    } catch {
      this.muted = false;
    }
  }

  public isMuted(): boolean {
    return this.muted;
  }

  public getAudioContext(): AudioContext | null {
    return this.ctx;
  }

  public setMuted(val: boolean): void {
    this.muted = val;
    try {
      localStorage.setItem(STORAGE_KEY, val ? '1' : '0');
    } catch {
      // ignore storage failure in private webviews
    }
  }

  public unlock(): void {
    const ctx = this.ensureContext();
    if (!ctx) return;
    if (ctx.state === 'suspended') {
      ctx.resume().catch(() => {});
    }
    this.preloadOverrides();
  }

  public play(kind: SfxKind): void {
    if (this.muted) return;
    const ctx = this.ensureContext();
    if (!ctx) return;
    if (ctx.state === 'suspended') {
      ctx.resume().catch(() => {});
    }

    const custom = this.overrideBuffers.get(kind);
    if (custom) {
      const src = ctx.createBufferSource();
      src.buffer = custom;
      src.connect(ctx.destination);
      src.start();
      return;
    }

    switch (kind) {
      case 'pop':
        this.playPop(ctx);
        break;
      case 'snap':
        this.playSnap(ctx);
        break;
      case 'buzz':
        this.playBuzz(ctx);
        break;
      case 'chime':
        this.playChime(ctx);
        break;
      case 'whoosh':
        this.playWhoosh(ctx);
        break;
      case 'ratchet':
        this.playRatchet(ctx);
        break;
    }
  }

  private ensureContext(): AudioContext | null {
    if (typeof window === 'undefined') return null;
    if (!this.ctx) {
      const AC =
        window.AudioContext ||
        (window as unknown as { webkitAudioContext?: typeof AudioContext })
          .webkitAudioContext;
      if (!AC) return null;
      this.ctx = new AC();
    }
    return this.ctx;
  }

  private preloadOverrides(): void {
    const kinds: SfxKind[] = ['pop', 'snap', 'buzz', 'chime', 'whoosh', 'ratchet'];
    for (const k of kinds) {
      if (this.overrideBuffers.has(k)) continue;
      const url = getSfxOverrideUrl(k);
      if (!url || !this.ctx) continue;
      fetch(url)
        .then((r) => r.arrayBuffer())
        .then((buf) => this.ctx!.decodeAudioData(buf))
        .then((decoded) => this.overrideBuffers.set(k, decoded))
        .catch(() => {});
    }
  }

  private playPop(ctx: AudioContext): void {
    const now = ctx.currentTime;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(580, now);
    osc.frequency.exponentialRampToValueAtTime(920, now + 0.075);
    gain.gain.setValueAtTime(0.001, now);
    gain.gain.linearRampToValueAtTime(0.16, now + 0.01);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.085);
    osc.connect(gain).connect(ctx.destination);
    osc.start(now);
    osc.stop(now + 0.09);
  }

  private playSnap(ctx: AudioContext): void {
    const now = ctx.currentTime;
    // Short filtered noise burst
    const len = Math.floor(ctx.sampleRate * 0.035);
    const buf = ctx.createBuffer(1, len, ctx.sampleRate);
    const data = buf.getChannelData(0);
    for (let i = 0; i < len; i++) {
      data[i] = (Math.random() * 2 - 1) * (1 - i / len);
    }
    const noise = ctx.createBufferSource();
    noise.buffer = buf;
    const bp = ctx.createBiquadFilter();
    bp.type = 'bandpass';
    bp.frequency.value = 3000;
    bp.Q.value = 1.8;
    const nGain = ctx.createGain();
    nGain.gain.setValueAtTime(0.24, now);
    nGain.gain.exponentialRampToValueAtTime(0.001, now + 0.035);
    noise.connect(bp).connect(nGain).connect(ctx.destination);
    noise.start(now);

    // Metallic/plastic partials
    for (const freq of [1200, 1820]) {
      const osc = ctx.createOscillator();
      const g = ctx.createGain();
      osc.type = 'triangle';
      osc.frequency.setValueAtTime(freq, now);
      g.gain.setValueAtTime(0.12, now);
      g.gain.exponentialRampToValueAtTime(0.001, now + 0.14);
      osc.connect(g).connect(ctx.destination);
      osc.start(now);
      osc.stop(now + 0.15);
    }
  }

  private playBuzz(ctx: AudioContext): void {
    const now = ctx.currentTime;
    const osc = ctx.createOscillator();
    const lp = ctx.createBiquadFilter();
    const gain = ctx.createGain();
    osc.type = 'square';
    osc.frequency.setValueAtTime(145, now);
    osc.frequency.linearRampToValueAtTime(118, now + 0.24);
    lp.type = 'lowpass';
    lp.frequency.value = 580;
    gain.gain.setValueAtTime(0.001, now);
    gain.gain.linearRampToValueAtTime(0.09, now + 0.02);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.26);
    osc.connect(lp).connect(gain).connect(ctx.destination);
    osc.start(now);
    osc.stop(now + 0.27);
  }

  private playChime(ctx: AudioContext): void {
    const now = ctx.currentTime;
    const notes = [1046.5, 1318.5, 1568.0, 2093.0]; // C6-E6-G6-C7
    notes.forEach((freq, idx) => {
      const t = now + idx * 0.085;
      const osc = ctx.createOscillator();
      const g = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(freq, t);
      g.gain.setValueAtTime(0.001, t);
      g.gain.linearRampToValueAtTime(0.14, t + 0.015);
      g.gain.exponentialRampToValueAtTime(0.001, t + 0.42);
      osc.connect(g).connect(ctx.destination);
      osc.start(t);
      osc.stop(t + 0.45);
    });
  }

  private playWhoosh(ctx: AudioContext): void {
    const now = ctx.currentTime;
    const len = Math.floor(ctx.sampleRate * 0.16);
    const buf = ctx.createBuffer(1, len, ctx.sampleRate);
    const data = buf.getChannelData(0);
    for (let i = 0; i < len; i++) {
      data[i] = Math.random() * 2 - 1;
    }
    const noise = ctx.createBufferSource();
    noise.buffer = buf;
    const bp = ctx.createBiquadFilter();
    bp.type = 'bandpass';
    bp.frequency.setValueAtTime(400, now);
    bp.frequency.exponentialRampToValueAtTime(1400, now + 0.15);
    bp.Q.value = 1.2;
    const g = ctx.createGain();
    g.gain.setValueAtTime(0.001, now);
    g.gain.linearRampToValueAtTime(0.05, now + 0.06);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.16);
    noise.connect(bp).connect(g).connect(ctx.destination);
    noise.start(now);
  }

  private playRatchet(ctx: AudioContext): void {
    const now = ctx.currentTime;
    for (let i = 0; i < 6; i++) {
      const t = now + i * 0.075;
      const osc = ctx.createOscillator();
      const g = ctx.createGain();
      osc.type = 'triangle';
      osc.frequency.setValueAtTime(1600 + (i % 2) * 250, t);
      g.gain.setValueAtTime(0.11, t);
      g.gain.exponentialRampToValueAtTime(0.001, t + 0.035);
      osc.connect(g).connect(ctx.destination);
      osc.start(t);
      osc.stop(t + 0.04);
    }
  }
}

export const Sfx = new SfxEngine();
