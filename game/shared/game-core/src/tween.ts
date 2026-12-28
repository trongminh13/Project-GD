export type EasingFn = (t: number) => number;

export const Easing = {
  linear: (t: number) => t,
  easeOutCubic: (t: number) => 1 - Math.pow(1 - t, 3),
  easeInOutSine: (t: number) => -(Math.cos(Math.PI * t) - 1) / 2,
  easeOutBack: (t: number) => {
    const c1 = 1.70158;
    const c3 = c1 + 1;
    return 1 + c3 * Math.pow(t - 1, 3) + c1 * Math.pow(t - 1, 2);
  },
  easeInOutCubic: (t: number) =>
    t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2,
} as const;

interface ActiveTween {
  elapsed: number;
  duration: number;
  easing: EasingFn;
  onUpdate: (eased: number, raw: number) => void;
  resolve: () => void;
  cancelled: boolean;
}

export class TweenManager {
  private tweens: ActiveTween[] = [];

  public to(
    duration: number,
    onUpdate: (eased: number, raw: number) => void,
    easing: EasingFn = Easing.easeOutCubic
  ): Promise<void> {
    if (duration <= 0) {
      onUpdate(1, 1);
      return Promise.resolve();
    }
    return new Promise<void>((resolve) => {
      this.tweens.push({
        elapsed: 0,
        duration,
        easing,
        onUpdate,
        resolve,
        cancelled: false,
      });
    });
  }

  public delay(seconds: number): Promise<void> {
    return this.to(seconds, () => {});
  }

  public update(dt: number): void {
    if (this.tweens.length === 0) return;
    const stillActive: ActiveTween[] = [];
    for (let i = 0; i < this.tweens.length; i++) {
      const tw = this.tweens[i];
      if (tw.cancelled) continue;
      tw.elapsed += dt;
      const raw = Math.min(1, tw.elapsed / tw.duration);
      const eased = tw.easing(raw);
      tw.onUpdate(eased, raw);
      if (raw >= 1) {
        tw.resolve();
      } else {
        stillActive.push(tw);
      }
    }
    this.tweens = stillActive;
  }

  public clear(): void {
    for (const tw of this.tweens) {
      tw.cancelled = true;
      tw.resolve();
    }
    this.tweens = [];
  }
}
