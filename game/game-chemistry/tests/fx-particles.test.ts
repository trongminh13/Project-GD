import * as THREE from 'three';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { ChemistryFxSystem } from '../src/scene/fx-particles';

function getPoolPoints(fx: ChemistryFxSystem, index: number): THREE.Points {
  // group children: [streamMesh, litmusDrop, bubbles, steam, precipitate, glow]
  return fx.group.children[index] as THREE.Points;
}

describe('ChemistryFxSystem timer cancellation', () => {
  beforeEach(() => {
    vi.useFakeTimers();
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it('clears droplet tint and hides bubblePool on clearAll()', () => {
    const fx = new ChemistryFxSystem(new THREE.PointLight());
    const bubbles = getPoolPoints(fx, 2);
    const mat = bubbles.material as THREE.PointsMaterial;

    fx.triggerDroplets(new THREE.Vector3(0, 1, 0), new THREE.Vector3(0, 0.9, 0), '#ff0000');
    expect(bubbles.visible).toBe(true);
    expect(mat.color.getHex()).toBe(0xff0000);

    fx.clearAll();
    expect(bubbles.visible).toBe(false);
    expect(mat.color.getHex()).toBe(0xe0f2fe);
  });

  it('prevents stale rinse timeout from hiding a newer bubble effect after clearAll()', () => {
    const fx = new ChemistryFxSystem(new THREE.PointLight());
    const bubbles = getPoolPoints(fx, 2);

    fx.triggerProbeRinse(new THREE.Vector3(0, 0.8, 0));
    fx.clearAll();
    fx.trigger(['bubbles'], new THREE.Vector3(0, 0.8, 0));
    expect(bubbles.visible).toBe(true);

    vi.advanceTimersByTime(600);
    expect(bubbles.visible).toBe(true);
  });

  it('prevents stale electric spark timeout from hiding a newer glow effect after clearAll()', () => {
    const fx = new ChemistryFxSystem(new THREE.PointLight());
    const glow = getPoolPoints(fx, 5);

    fx.triggerElectricSpark(new THREE.Vector3(0, 0.8, 0));
    fx.clearAll();
    fx.trigger(['glow'], new THREE.Vector3(0, 0.8, 0));
    expect(glow.visible).toBe(true);

    vi.advanceTimersByTime(600);
    expect(glow.visible).toBe(true);
  });
});
