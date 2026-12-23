import { describe, expect, it } from 'vitest';
import { computeLayerGains } from '../src/audio/combo-layer-mixer';

describe('ComboLayerMixer', () => {
  it('mở dần lớp bass ở combo>=3 và harmony ở combo>=7', () => {
    const low = computeLayerGains(1, 0);
    expect(low.drums).toBe(1);
    expect(low.bass).toBeLessThan(0.3);
    expect(low.harmony).toBe(0);

    const mid = computeLayerGains(4, 0);
    expect(mid.bass).toBeGreaterThan(0.4);
    expect(mid.harmony).toBe(0);

    const high = computeLayerGains(8, 0);
    expect(high.bass).toBeGreaterThan(0.8);
    expect(high.harmony).toBeGreaterThan(0.4);
  });

  it('giảm bass & hòa âm khi trượt liên tiếp >= 2 nhưng giữ trống dẫn nhịp', () => {
    const dropped = computeLayerGains(0, 2);
    expect(dropped.drums).toBeGreaterThan(0.7);
    expect(dropped.bass).toBeLessThan(0.2);
    expect(dropped.harmony).toBe(0);
  });
});
