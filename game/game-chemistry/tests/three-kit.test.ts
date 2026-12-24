import * as THREE from 'three';
import { describe, expect, it } from 'vitest';
import {
  Easing,
  QualityManager,
  solveTwoBoneIK,
  TweenManager,
} from '../../shared/three-kit';

describe('shared/three-kit', () => {
  it('solves two-bone IK within arm reach', () => {
    const shoulder = new THREE.Vector3(0, 0, 0);
    const target = new THREE.Vector3(0, 0, -0.5);
    const pole = new THREE.Vector3(0.3, -0.2, 0);
    const res = solveTwoBoneIK(shoulder, target, 0.36, 0.34, pole);

    expect(res.reached).toBe(true);
    expect(res.end.distanceTo(target)).toBeLessThan(1e-4);
    expect(res.elbow.distanceTo(shoulder)).toBeCloseTo(0.36, 4);
    expect(res.elbow.distanceTo(res.end)).toBeCloseTo(0.34, 4);
  });

  it('advances TweenManager smoothly to completion', async () => {
    const tweens = new TweenManager();
    let latest = 0;
    const done = tweens.to(
      0.5,
      (t) => {
        latest = t;
      },
      Easing.easeOutCubic
    );

    tweens.update(0.25);
    expect(latest).toBeGreaterThan(0.5);
    expect(latest).toBeLessThan(1);

    tweens.update(0.3);
    await done;
    expect(latest).toBe(1);
  });

  it('exposes QualityManager tiers with transmissionGlass gated on high', () => {
    const qm = new QualityManager();
    qm.setQuality('low');
    expect(qm.config.transmissionGlass).toBe(false);
    qm.setQuality('high');
    expect(qm.config.transmissionGlass).toBe(true);
  });
});
