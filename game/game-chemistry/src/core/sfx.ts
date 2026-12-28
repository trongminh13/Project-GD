import { createStorage, type GameStorage } from '../../../shared/game-core/src';

/**
 * Web Audio API tổng hợp âm thanh thí nghiệm nhẹ nhàng — không cần asset ngoài.
 * Tự mở khóa an toàn sau cú chạm đầu tiên của người dùng trên WebView.
 */
export class ChemistrySfx {
  private ctx: AudioContext | null = null;
  private storage: GameStorage;
  private muted: boolean;
  private activeOscillators = new Set<OscillatorNode>();

  constructor(storage?: GameStorage) {
    this.storage = storage ?? createStorage('chemistry');
    this.muted = this.storage.getBoolean('muted', false);
  }

  public unlock(): void {
    if (typeof window === 'undefined') return;
    if (!this.ctx) {
      const AudioCtor =
        window.AudioContext ??
        (window as unknown as { webkitAudioContext?: typeof AudioContext })
          .webkitAudioContext;
      if (AudioCtor) {
        try {
          this.ctx = new AudioCtor();
        } catch {
          return;
        }
      }
    }
    if (this.ctx && this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
  }

  public suspend(): void {
    if (this.ctx && this.ctx.state === 'running') {
      this.ctx.suspend().catch(() => {});
    }
  }

  public resume(): void {
    if (this.ctx && this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
  }

  public stopAll(): void {
    for (const oscillator of this.activeOscillators) {
      try {
        oscillator.stop();
      } catch {
        // The oscillator may already have stopped on its scheduled end.
      }
    }
    this.activeOscillators.clear();
  }

  public getContext(): AudioContext | null {
    return this.ctx;
  }

  public isMuted(): boolean {
    return this.muted;
  }

  public setMuted(muted: boolean): void {
    this.muted = muted;
    this.storage.setBoolean('muted', muted);
  }

  public playGlassTap(): void {
    this.tone(1180, 1520, 0.08, 0.06, 'sine');
  }

  public playPour(): void {
    if (this.muted || !this.ctx || this.ctx.state !== 'running') return;
    const now = this.ctx.currentTime;
    const osc = this.ctx.createOscillator();
    const gain = this.ctx.createGain();
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(280, now);
    osc.frequency.linearRampToValueAtTime(520, now + 0.25);
    gain.gain.setValueAtTime(0.001, now);
    gain.gain.linearRampToValueAtTime(0.06, now + 0.04);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.34);
    osc.connect(gain).connect(this.ctx.destination);
    osc.start(now);
    osc.stop(now + 0.36);
  }

  public playBubbles(): void {
    if (this.muted || !this.ctx || this.ctx.state !== 'running') return;
    for (let i = 0; i < 4; i++) {
      this.tone(420 + i * 160, 740 + i * 140, 0.07, 0.035, 'sine', i * 0.07);
    }
  }

  public playBurner(on: boolean): void {
    this.tone(on ? 200 : 320, on ? 420 : 140, 0.14, 0.05, 'sawtooth');
  }

  public playSuccess(): void {
    this.tone(523.25, 523.25, 0.14, 0.07, 'triangle', 0);
    this.tone(659.25, 659.25, 0.14, 0.07, 'triangle', 0.1);
    this.tone(783.99, 783.99, 0.28, 0.08, 'triangle', 0.2);
  }

  public playError(): void {
    this.tone(240, 175, 0.18, 0.055, 'sawtooth');
  }

  public playDrop(): void {
    this.tone(920, 460, 0.09, 0.055, 'sine', 0);
    this.tone(1040, 520, 0.08, 0.045, 'sine', 0.16);
  }

  public playPhBeep(): void {
    this.tone(1280, 1280, 0.07, 0.05, 'square', 0);
    this.tone(1560, 1560, 0.11, 0.05, 'square', 0.1);
  }

  public playConductivityBuzz(level: 'high' | 'low' | 'none'): void {
    if (level === 'none') return;
    if (level === 'high') {
      this.tone(620, 780, 0.22, 0.055, 'triangle', 0);
      this.tone(880, 1120, 0.18, 0.05, 'sine', 0.12);
    } else {
      this.tone(360, 420, 0.18, 0.03, 'sine', 0);
    }
  }

  private tone(
    freqStart: number,
    freqEnd: number,
    duration: number,
    peak: number,
    type: OscillatorType,
    delay = 0
  ): void {
    if (this.muted || !this.ctx || this.ctx.state !== 'running') return;
    const t0 = this.ctx.currentTime + delay;
    const osc = this.ctx.createOscillator();
    const gain = this.ctx.createGain();
    osc.type = type;
    osc.frequency.setValueAtTime(freqStart, t0);
    osc.frequency.exponentialRampToValueAtTime(Math.max(40, freqEnd), t0 + duration);
    gain.gain.setValueAtTime(0.001, t0);
    gain.gain.linearRampToValueAtTime(peak, t0 + 0.015);
    gain.gain.exponentialRampToValueAtTime(0.001, t0 + duration);
    osc.connect(gain).connect(this.ctx.destination);
    this.activeOscillators.add(osc);
    osc.addEventListener('ended', () => this.activeOscillators.delete(osc), { once: true });
    osc.start(t0);
    osc.stop(t0 + duration + 0.02);
  }
}
