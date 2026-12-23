import { pitchToFrequency } from '../core/chart-schema';
import { computeLayerGains } from './combo-layer-mixer';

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

  /** Gọi đồng bộ ngay trong cú chạm mở bài: tạo và resume AudioContext trước mọi await. */
  public prepareForGesture(): AudioContext {
    const ctx = this.ensureContext();
    if (ctx.state === 'suspended') {
      void ctx.resume().catch((err) =>
        console.warn('Không thể resume AudioContext trong cú chạm:', err)
      );
    }
    return ctx;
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

  /** Dừng mọi âm đang ngân và đóng băng AudioContext cùng đồng hồ bài. */
  public async suspend(): Promise<void> {
    if (!this.ctx || this.ctx.state !== 'running') return;
    try {
      await this.ctx.suspend();
    } catch (err) {
      console.warn('Không thể tạm dừng AudioContext:', err);
    }
  }

  /** Mở lại AudioContext sau khi tạm dừng; thời gian bài vẫn giữ nguyên tại mốc đã dừng. */
  public async resume(): Promise<void> {
    if (!this.ctx || this.ctx.state !== 'suspended') return;
    try {
      await this.ctx.resume();
    } catch (err) {
      console.warn('Không thể mở lại AudioContext:', err);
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

  /** Tiếng nốt nhạc giai điệu (piano 4 họa âm tự tổng hợp) khi học sinh chạm đúng hoặc nghe mẫu */
  public playMelodyNote(pitch: string, durationMs = 450, softness = 1.0): void {
    if (this.muted) return;
    const ctx = this.ensureContext();
    if (!this.melodyGain) return;

    const t = ctx.currentTime;
    const durSec = Math.max(0.18, Math.min(2.2, durationMs / 1000));
    const freq = pitchToFrequency(pitch);
    const partials: ReadonlyArray<readonly [number, number]> = [
      [1, 1],
      [2, 0.35],
      [3, 0.12],
      [4, 0.05],
    ];

    for (const [m, amp] of partials) {
      const osc = ctx.createOscillator();
      const env = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(freq * m * (1 + 0.0004 * m * m), t);

      const peak = 0.36 * softness * amp;
      const tail = (durSec + 0.55) / Math.sqrt(m);
      env.gain.setValueAtTime(0, t);
      env.gain.linearRampToValueAtTime(peak, t + 0.008);
      env.gain.exponentialRampToValueAtTime(0.0001, t + tail);

      osc.connect(env);
      env.connect(this.melodyGain);
      osc.start(t);
      osc.stop(t + tail + 0.05);
    }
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
