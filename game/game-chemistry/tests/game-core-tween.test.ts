import { describe, expect, it, vi } from 'vitest';
import { Easing, TweenManager } from '../../shared/game-core/src';

describe('game-core/tween', () => {
  it('evaluates Easing functions accurately at boundaries', () => {
    for (const fn of Object.values(Easing)) {
      expect(fn(0)).toBeCloseTo(0, 5);
      expect(fn(1)).toBeCloseTo(1, 5);
    }
    expect(Easing.linear(0.4)).toBeCloseTo(0.4, 5);
    expect(Easing.easeOutBack(0.5)).toBeGreaterThan(0.5);
  });

  it('completes immediately when duration <= 0', async () => {
    const tweens = new TweenManager();
    const onUpdate = vi.fn();
    await tweens.to(0, onUpdate);
    expect(onUpdate).toHaveBeenCalledWith(1, 1);

    const onUpdateNeg = vi.fn();
    await tweens.to(-1, onUpdateNeg);
    expect(onUpdateNeg).toHaveBeenCalledWith(1, 1);
  });

  it('progresses active tweens and resolves on completion', async () => {
    const tweens = new TweenManager();
    const samples: Array<[number, number]> = [];
    const done = tweens.to(1, (eased, raw) => samples.push([eased, raw]), Easing.linear);

    tweens.update(0.25);
    expect(samples).toEqual([[0.25, 0.25]]);

    tweens.update(0.5);
    expect(samples).toEqual([
      [0.25, 0.25],
      [0.75, 0.75],
    ]);

    tweens.update(0.5);
    await done;
    expect(samples[samples.length - 1]).toEqual([1, 1]);

    // Further updates do not invoke completed tween.
    tweens.update(0.5);
    expect(samples).toHaveLength(3);
  });

  it('resolves delay() and cancels active tweens cleanly on clear()', async () => {
    const tweens = new TweenManager();
    const delayDone = tweens.delay(0.5);
    tweens.update(0.6);
    await delayDone;

    const onUpdate = vi.fn();
    const cancelledDone = tweens.to(2, onUpdate, Easing.linear);
    tweens.update(0.2);
    expect(onUpdate).toHaveBeenCalledTimes(1);

    tweens.clear();
    await cancelledDone;
    tweens.update(2);
    expect(onUpdate).toHaveBeenCalledTimes(1);
  });
});
