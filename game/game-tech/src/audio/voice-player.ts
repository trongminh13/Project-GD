import { getVoiceOverrideUrl } from '../assets/overrides';

/**
 * Pure helper converting an 8-bit time-domain sample buffer (128 = silence)
 * into a smoothed mouth openness value in [0, 1].
 */
export function computeRmsOpenness(samples: Uint8Array): number {
  if (samples.length === 0) return 0;
  let sumSq = 0;
  for (let i = 0; i < samples.length; i++) {
    const norm = (samples[i] - 128) / 128;
    sumSq += norm * norm;
  }
  const rms = Math.sqrt(sumSq / samples.length);
  // Speech RMS usually sits in ~0.02..0.28; scale into [0, 1] with noise gate
  const gated = Math.max(0, rms - 0.015);
  return Math.min(1, gated * 5.2);
}

class VoicePlayerEngine {
  private ctx: AudioContext | null = null;
  private analyser: AnalyserNode | null = null;
  private sampleBuf: Uint8Array<ArrayBuffer> | null = null;
  private activeSource: AudioBufferSourceNode | null = null;
  private bufferCache = new Map<string, AudioBuffer>();
  private muted = false;
  private smoothedOpenness = 0;
  private playing = false;
  private playToken = 0;
  private pendingKey: string | null = null;

  public setMuted(val: boolean): void {
    this.muted = val;
    if (val) this.stop();
  }

  public isPlaying(): boolean {
    return this.playing;
  }

  public unlock(): void {
    const ctx = this.ensureContext();
    if (!ctx) return;
    if (ctx.state === 'suspended') {
      ctx.resume()
        .then(() => {
          if (this.pendingKey) {
            const k = this.pendingKey;
            this.pendingKey = null;
            void this.play(k);
          }
        })
        .catch(() => {});
    } else if (this.pendingKey) {
      const k = this.pendingKey;
      this.pendingKey = null;
      void this.play(k);
    }
  }

  public stop(): void {
    this.playToken++;
    this.pendingKey = null;
    if (this.activeSource) {
      try {
        this.activeSource.onended = null;
        this.activeSource.stop();
        this.activeSource.disconnect();
      } catch {
        // already stopped
      }
      this.activeSource = null;
    }
    this.playing = false;
    this.smoothedOpenness = 0;
  }

  public async play(key: string): Promise<boolean> {
    this.stop();
    if (this.muted) return false;

    const url = getVoiceOverrideUrl(key);
    if (!url) return false;

    const ctx = this.ensureContext();
    if (!ctx || !this.analyser) return false;

    if (ctx.state === 'suspended') {
      // Queue until the user's first touch unlocks AudioContext on iOS WKWebView
      this.pendingKey = key;
      return false;
    }

    const token = this.playToken;
    const buffer = await this.loadBuffer(key, url, ctx);
    if (!buffer || token !== this.playToken || this.muted) return false;

    const src = ctx.createBufferSource();
    src.buffer = buffer;
    src.connect(this.analyser);
    this.analyser.connect(ctx.destination);

    this.activeSource = src;
    this.playing = true;
    src.onended = () => {
      if (this.activeSource === src) {
        this.activeSource = null;
        this.playing = false;
      }
    };
    src.start(0);
    return true;
  }

  public getMouthOpenness(dt: number): number {
    if (!this.playing || !this.analyser || !this.sampleBuf) {
      this.smoothedOpenness = Math.max(0, this.smoothedOpenness - dt * 10);
      return this.smoothedOpenness;
    }
    this.analyser.getByteTimeDomainData(this.sampleBuf);
    const target = computeRmsOpenness(this.sampleBuf);
    const k = 1 - Math.exp(-18 * dt);
    this.smoothedOpenness += (target - this.smoothedOpenness) * k;
    return this.smoothedOpenness;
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
      this.analyser = this.ctx.createAnalyser();
      this.analyser.fftSize = 256;
      this.sampleBuf = new Uint8Array(new ArrayBuffer(this.analyser.frequencyBinCount));
    }
    return this.ctx;
  }

  private async loadBuffer(
    key: string,
    url: string,
    ctx: AudioContext
  ): Promise<AudioBuffer | null> {
    const cached = this.bufferCache.get(key);
    if (cached) return cached;
    try {
      const resp = await fetch(url);
      const ab = await resp.arrayBuffer();
      const decoded = await ctx.decodeAudioData(ab);
      this.bufferCache.set(key, decoded);
      return decoded;
    } catch {
      return null;
    }
  }
}

export const VoicePlayer = new VoicePlayerEngine();
