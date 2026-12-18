export type QualityTier = 'low' | 'medium' | 'high';
export type QualitySetting = QualityTier | 'auto';

export interface QualityConfig {
  tier: QualityTier;
  maxPixelRatio: number;
  shadowMapSize: number;
  teacherShadows: boolean;
  transmissionGlass: boolean;
}

const CONFIGS: Record<QualityTier, QualityConfig> = {
  low: {
    tier: 'low',
    maxPixelRatio: 1,
    shadowMapSize: 512,
    teacherShadows: false,
    transmissionGlass: false,
  },
  medium: {
    tier: 'medium',
    maxPixelRatio: 1.5,
    shadowMapSize: 1024,
    teacherShadows: false,
    transmissionGlass: false,
  },
  high: {
    tier: 'high',
    maxPixelRatio: 2,
    shadowMapSize: 2048,
    teacherShadows: true,
    transmissionGlass: true,
  },
};

export function detectInitialTier(
  dpr = typeof window !== 'undefined' ? window.devicePixelRatio || 1 : 1,
  ua = typeof navigator !== 'undefined' ? navigator.userAgent : ''
): QualityTier {
  const isIOS = /iPhone|iPad|iPod/i.test(ua);
  const isAndroid = /Android/i.test(ua);
  if (isIOS) {
    return dpr >= 2 ? 'high' : 'medium';
  }
  if (isAndroid) {
    return dpr >= 2.5 ? 'medium' : 'medium';
  }
  return dpr >= 1.5 ? 'high' : 'high';
}

export class QualityManager {
  private initialTier: QualityTier;
  private currentTier: QualityTier;
  private setting: QualitySetting = 'auto';
  private frameCount = 0;
  private accumTime = 0;
  private lowStreaks = 0;
  private highStreaks = 0;
  private lastFps = 60;
  private onChange?: (cfg: QualityConfig) => void;

  constructor(onChange?: (cfg: QualityConfig) => void) {
    this.initialTier = detectInitialTier();
    this.currentTier = this.initialTier;
    this.onChange = onChange;
  }

  public get config(): QualityConfig {
    return CONFIGS[this.currentTier];
  }

  public get fps(): number {
    return this.lastFps;
  }

  public get tier(): QualityTier {
    return this.currentTier;
  }

  public setOnChange(cb: (cfg: QualityConfig) => void): void {
    this.onChange = cb;
  }

  public setQuality(level: QualitySetting): void {
    this.setting = level;
    if (level !== 'auto') {
      this.applyTier(level);
    } else {
      this.applyTier(this.initialTier);
    }
  }

  public sampleFrame(dt: number): void {
    this.frameCount++;
    this.accumTime += dt;
    if (this.accumTime < 2.0) return;

    const avgFps = this.frameCount / this.accumTime;
    this.lastFps = Math.round(avgFps);
    this.frameCount = 0;
    this.accumTime = 0;

    if (this.setting !== 'auto') return;

    if (avgFps < 45) {
      this.lowStreaks++;
      this.highStreaks = 0;
      if (this.lowStreaks >= 2) {
        this.lowStreaks = 0;
        if (this.currentTier === 'high') this.applyTier('medium');
        else if (this.currentTier === 'medium') this.applyTier('low');
      }
    } else if (avgFps > 58) {
      this.highStreaks++;
      this.lowStreaks = 0;
      if (this.highStreaks >= 5) {
        this.highStreaks = 0;
        if (this.currentTier === 'low') {
          this.applyTier(this.initialTier === 'low' ? 'low' : 'medium');
        } else if (this.currentTier === 'medium' && this.initialTier === 'high') {
          this.applyTier('high');
        }
      }
    } else {
      this.lowStreaks = 0;
      this.highStreaks = 0;
    }
  }

  private applyTier(next: QualityTier): void {
    if (next === this.currentTier) return;
    this.currentTier = next;
    this.onChange?.(CONFIGS[next]);
  }
}
