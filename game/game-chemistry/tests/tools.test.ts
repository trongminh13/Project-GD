import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { createLabTools } from '../src/scene/tools';

describe('createLabTools rinse timer cleanup', () => {
  beforeEach(() => {
    vi.useFakeTimers();
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it('cancels pending rinse timer and restores base halo color on resetResults()', () => {
    const rig = createLabTools();
    const phHalo = rig.tools.ph.haloMat;

    rig.flashProbeRinse('ph');
    expect(phHalo.color.getHex()).toBe(0x67e8f9);
    expect(phHalo.opacity).toBeCloseTo(0.9, 5);

    rig.resetResults();
    expect(phHalo.color.getHex()).toBe(0x38bdf8);
    expect(phHalo.opacity).toBe(0);

    // Calling flash again and ensuring the old timer does not prematurely clear the new one
    rig.flashProbeRinse('ph');
    vi.advanceTimersByTime(150);
    rig.resetResults();
    vi.advanceTimersByTime(400);
    expect(phHalo.color.getHex()).toBe(0x38bdf8);
    expect(phHalo.opacity).toBe(0);
  });

  it('restores base halo color even when flashProbeRinse is triggered twice rapidly', () => {
    const rig = createLabTools();
    const phHalo = rig.tools.ph.haloMat;

    rig.flashProbeRinse('ph');
    vi.advanceTimersByTime(100);
    rig.flashProbeRinse('ph');
    expect(phHalo.color.getHex()).toBe(0x67e8f9);

    vi.advanceTimersByTime(400);
    expect(phHalo.color.getHex()).toBe(0x38bdf8);
    expect(phHalo.opacity).toBe(0);
  });

  it('keeps litmus pickGroup scale at (1,1,1) and updates lab-props tools safely', () => {
    const rig = createLabTools();
    const litmus = rig.tools.litmus;

    expect(litmus.pickGroup).toBeDefined();
    expect(litmus.pickGroup!.scale.x).toBeCloseTo(1, 5);
    expect(litmus.pickGroup!.scale.y).toBeCloseTo(1, 5);
    expect(litmus.pickGroup!.scale.z).toBeCloseTo(1, 5);
    expect(litmus.contactAnchor.position.z).toBeGreaterThan(0);

    expect(() => {
      rig.setLitmusProgress('đỏ', 0.5);
      rig.setLitmusResult('xanh');
      rig.resetLitmusFresh();
      rig.setPhResult(2.9);
      rig.setPhResult(12.4);
      rig.setPhResult(null);
      rig.setConductivityLevel('high');
      rig.setConductivityLevel('low');
      rig.setConductivityLevel('none');
      rig.setConductivityResult(true);
      rig.setConductivityResult(null);
      rig.burner.setOn(true);
      rig.burner.update(1.2);
      rig.burner.setOn(false);
      rig.resetResults();
    }).not.toThrow();
  });
});
