import { pitchToFrequency } from '../core/chartSchema';
import { computeLayerGains } from './ComboLayerMixer';

/**
 * Bộ tổng hợp âm thanh nhạc cụ tự tạo bằng Web Audio API (không cần tải MP3,
 * đảm bảo 100% không vi phạm bản quyền và chạy offline trên mọi thiết bị).
 */
export class SynthEngine {
  private ctx: AudioContext | null = null;
  private masterGain: GainNode | null = null;
  private drumsGain: GainNode | null = null;
  private bassGain: GainNode | null = null;
  private harmonyGain: GainNode | null = null;
  private melodyGain: GainNode | null = null;
  private noiseBuffer: AudioBuffer | null = null;
  private muted = false;

  public ensureContext(): AudioContext {
    if (!this.ctx) {
      const AudioCtx =
        window.AudioContext ||
        (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
      this.ctx = new AudioCtx({ latencyHint: 'interactive' });

      this.masterGain = this.ctx.createGain();
      this.masterGain.gain.value = this.muted ? 0 : 0.9;
      this.masterGain.connect(this.ctx.destination);

      this.drumsGain = this.ctx.createGain();
      this.drumsGain.gain.value = 0.72;
      this.drumsGain.connect(this.masterGain);

      this.bassGain = this.ctx.createGain();
      this.bassGain.gain.value = 0.14;
      this.bassGain.connect(this.masterGain);

      this.harmonyGain = this.ctx.createGain();
      this.harmonyGain.gain.value = 0;
      this.harmonyGain.connect(this.masterGain);

      this.melodyGain = this.ctx.createGain();
      this.melodyGain.gain.value = 0.85;
      this.melodyGain.connect(this.masterGain);

      this.noiseBuffer = this.createNoiseBuffer(this.ctx);
    }
    return this.ctx;
  }

  public async unlock(): Promise<void> {
    const ctx = this.ensureContext();
    if (ctx.state === 'suspended') {
      try {
        await ctx.resume();
      } catch {
        // Safari/iOS sẽ tiếp tục resume ở lần chạm tiếp theo
      }
    }
  }

  public setMuted(muted: boolean): void {
    this.muted = muted;
    if (this.masterGain && this.ctx) {
      this.masterGain.gain.setTargetAtTime(muted ? 0 : 0.9, this.ctx.currentTime, 0.02);
    }
  }

  public isMuted(): boolean {
    return this.muted;
  }

  public getAudioContext(): AudioContext | null {
    return this.ctx;
  }

  public updateComboLayers(combo: number, consecutiveMisses: number): void {
    if (!this.ctx || !this.drumsGain || !this.bassGain || !this.harmonyGain) return;
    const gains = computeLayerGains(combo, consecutiveMisses);
    const t = this.ctx.currentTime;
    this.drumsGain.gain.setTargetAtTime(gains.drums * 0.72, t, 0.08);
    this.bassGain.gain.setTargetAtTime(gains.bass * 0.55, t, 0.12);
    this.harmonyGain.gain.setTargetAtTime(gains.harmony * 0.35, t, 0.15);
  }

  /** Tiếng vỗ tay / đếm nhịp "1, 2, 3, 4" (nhấn mạnh hơn ở phách 1) */
  public playCountInClap(isAccent: boolean): void {
    if (this.muted) return;
    const ctx = this.ensureContext();
    const t = ctx.currentTime;

    // Noise burst giống tiếng vỗ tay nhẹ
    if (this.noiseBuffer && this.drumsGain) {
      const src = ctx.createBufferSource();
      src.buffer = this.noiseBuffer;

      const filter = ctx.createBiquadFilter();
      filter.type = 'bandpass';
      filter.frequency.value = isAccent ? 1850 : 1400;
      filter.Q.value = 1.6;

      const g = ctx.createGain();
      g.gain.setValueAtTime(isAccent ? 0.5 : 0.32, t);
      g.gain.exponentialRampToValueAtTime(0.001, t + 0.09);

      src.connect(filter);
      filter.connect(g);
      g.connect(this.drumsGain);
      src.start(t);
      src.stop(t + 0.1);
    }

    // Thêm tiếng gõ gỗ cao nhẹ để trẻ bắt nhịp rõ hơn
    const osc = ctx.createOscillator();
    const g2 = ctx.createGain();
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(isAccent ? 920 : 640, t);
    g2.gain.setValueAtTime(isAccent ? 0.28 : 0.16, t);
    g2.gain.exponentialRampToValueAtTime(0.001, t + 0.075);
    osc.connect(g2);
    if (this.drumsGain) g2.connect(this.drumsGain);
    osc.start(t);
    osc.stop(t + 0.085);
  }

  /** Trống giữ nhịp mỗi phách + bass ấm & hòa âm rải tùy theo lớp combo */
  public playBeatBacking(beatIndex: number, beatsPerMeasure: number, rootPitch = 'C3'): void {
    if (this.muted) return;
    const ctx = this.ensureContext();
    const t = ctx.currentTime;
    const isStrong = beatIndex % beatsPerMeasure === 0;

    // Kick / woodblock layer
    if (this.drumsGain) {
      const osc = ctx.createOscillator();
      const g = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(isStrong ? 150 : 112, t);
      osc.frequency.exponentialRampToValueAtTime(isStrong ? 48 : 62, t + 0.12);
      g.gain.setValueAtTime(isStrong ? 0.5 : 0.22, t);
      g.gain.exponentialRampToValueAtTime(0.001, t + 0.15);
      osc.connect(g);
      g.connect(this.drumsGain);
      osc.start(t);
      osc.stop(t + 0.16);
    }

    // Bass layer
    if (this.bassGain && (isStrong || beatIndex % 2 === 0)) {
      const freq = pitchToFrequency(rootPitch);
      const osc = ctx.createOscillator();
      const g = ctx.createGain();
      osc.type = 'triangle';
      osc.frequency.setValueAtTime(freq, t);
      g.gain.setValueAtTime(0.001, t);
      g.gain.linearRampToValueAtTime(0.42, t + 0.02);
      g.gain.exponentialRampToValueAtTime(0.001, t + 0.36);
      osc.connect(g);
      g.connect(this.bassGain);
      osc.start(t);
      osc.stop(t + 0.38);
    }

    // Harmony pad/arpeggio layer (chỉ nghe rõ khi combo >= 7)
    if (this.harmonyGain && isStrong) {
      const chordPitches = ['C4', 'E4', 'G4'];
      for (const p of chordPitches) {
        const osc = ctx.createOscillator();
        const g = ctx.createGain();
        osc.type = 'sine';
        osc.frequency.setValueAtTime(pitchToFrequency(p), t);
        g.gain.setValueAtTime(0.001, t);
        g.gain.linearRampToValueAtTime(0.18, t + 0.05);
        g.gain.exponentialRampToValueAtTime(0.001, t + 0.65);
        osc.connect(g);
        g.connect(this.harmonyGain);
        osc.start(t);
        osc.stop(t + 0.7);
      }
    }
  }

  /** Tiếng nốt nhạc giai điệu (piano/marimba ấm) khi học sinh chạm đúng hoặc nghe mẫu */
  public playMelodyNote(pitch: string, durationMs = 450, softness = 1.0): void {
    if (this.muted) return;
    const ctx = this.ensureContext();
    if (!this.melodyGain) return;

    const t = ctx.currentTime;
    const durSec = Math.max(0.18, Math.min(2.2, durationMs / 1000));
    const freq = pitchToFrequency(pitch);

    const osc1 = ctx.createOscillator();
    const osc2 = ctx.createOscillator();
    const filter = ctx.createBiquadFilter();
    const env = ctx.createGain();

    osc1.type = 'triangle';
    osc1.frequency.setValueAtTime(freq, t);
    osc2.type = 'sine';
    osc2.frequency.setValueAtTime(freq * 2, t);

    const overtoneGain = ctx.createGain();
    overtoneGain.gain.value = 0.22;

    filter.type = 'lowpass';
    filter.frequency.setValueAtTime(Math.min(4800, freq * 5.2), t);

    env.gain.setValueAtTime(0.001, t);
    env.gain.linearRampToValueAtTime(0.55 * softness, t + 0.015);
    env.gain.exponentialRampToValueAtTime(0.001, t + durSec);

    osc1.connect(filter);
    osc2.connect(overtoneGain);
    overtoneGain.connect(filter);
    filter.connect(env);
    env.connect(this.melodyGain);

    osc1.start(t);
    osc2.start(t);
    osc1.stop(t + durSec + 0.04);
    osc2.stop(t + durSec + 0.04);
  }

  /** Âm phản hồi nhẹ khi chạm hoàn thành bài */
  public playCompleteFanfare(): void {
    if (this.muted) return;
    const notes = ['C5', 'E5', 'G5', 'C6'];
    notes.forEach((p, idx) => {
      window.setTimeout(() => this.playMelodyNote(p, 420, 0.9), idx * 120);
    });
  }

  private createNoiseBuffer(ctx: AudioContext): AudioBuffer {
    const length = Math.floor(ctx.sampleRate * 0.12);
    const buf = ctx.createBuffer(1, length, ctx.sampleRate);
    const data = buf.getChannelData(0);
    for (let i = 0; i < length; i++) {
      data[i] = Math.random() * 2 - 1;
    }
    return buf;
  }
}
