import { describe, expect, it } from 'vitest';
import levels from '../src/charts/levels.json';
import type { ChartDefinition } from '../src/core/types';
import { COLOR_AMBER, COLOR_JADE, noteBaseColor } from '../src/render/rhythm-canvas-renderer';

function relativeLuminance(hex: string): number {
  const channels = [1, 3, 5]
    .map((i) => parseInt(hex.slice(i, i + 2), 16) / 255)
    .map((v) => (v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)));
  return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2];
}

function contrastRatio(a: string, b: string): number {
  const l1 = relativeLuminance(a);
  const l2 = relativeLuminance(b);
  return (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05);
}

describe('Màu nốt & độ tương phản trên vùng bàn phím phát sáng', () => {
  it('chart 1 làn: nốt đầu ô nhịp màu cam, còn lại màu xanh (mọi nhịp)', () => {
    const charts = (levels as ChartDefinition[]).filter((c) => c.lanes === 1);
    expect(charts).toHaveLength(4);

    for (const chart of charts) {
      const beatsPerBar = chart.timeSignature[0];
      let amber = 0;
      for (const n of chart.notes) {
        const expected = n.beat % beatsPerBar === 0 ? COLOR_AMBER : COLOR_JADE;
        expect(noteBaseColor(n, chart), `${chart.id} beat=${n.beat}`).toBe(expected);
        if (expected === COLOR_AMBER) amber++;
      }
      expect(amber, `${chart.id} số nốt cam`).toBeGreaterThan(0);
      expect(amber).toBeLessThan(chart.notes.length);
    }
  });

  it('chart 2 làn: màu theo làn, không phụ thuộc ô nhịp', () => {
    const charts = (levels as ChartDefinition[]).filter((c) => c.lanes === 2);
    expect(charts).toHaveLength(1);

    for (const chart of charts) {
      for (const n of chart.notes) {
        expect(noteBaseColor(n, chart), `${chart.id} lane=${n.lane} beat=${n.beat}`).toBe(
          n.lane === 1 ? COLOR_AMBER : COLOR_JADE
        );
      }
    }
  });

  it('nốt cam nổi rõ nhờ viền tối khi trượt qua vùng phát sáng vàng/phím trắng', () => {
    const whiteKey = '#FFFDF4';
    const glowOverDarkRoad = '#332F4D'; // nền đường tối + lớp phát sáng rgba(255,239,196,0.16)
    const rim = '#141A3C';

    // Trên nền tối có vàng: bản thân nốt cam đã tách rõ (>= 3:1)
    expect(contrastRatio(COLOR_AMBER, glowOverDarkRoad)).toBeGreaterThanOrEqual(3);
    // Trên phím trắng/vàng sáng: viền tối tách cả nốt cam lẫn nốt xanh (>= 4.5:1)
    expect(contrastRatio(rim, whiteKey)).toBeGreaterThanOrEqual(4.5);
    expect(contrastRatio(rim, COLOR_AMBER)).toBeGreaterThanOrEqual(4.5);
    expect(contrastRatio(rim, COLOR_JADE)).toBeGreaterThanOrEqual(4.5);
  });
});
