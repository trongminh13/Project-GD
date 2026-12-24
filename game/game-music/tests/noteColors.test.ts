import { describe, expect, it } from 'vitest';
import levels from '../src/charts/levels.json';
import { compileChart } from '../src/core/chart-schema';
import type { ChartDefinition } from '../src/core/types';
import {
  COLOR_NOTE_RIM,
  NOTE_PALETTE,
  assignNoteColors,
  noteBaseColor,
} from '../src/render/rhythm-canvas-renderer';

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

describe('Màu nốt ngẫu nhiên 3 màu & giữ cố định suốt bài', () => {
  it('mọi nốt lấy màu từ bảng [#3ea8ff, #ff4d6d, #a86bff] và hai nốt liền nhau không trùng', () => {
    const paletteSet = new Set<string>(NOTE_PALETTE);
    let seed = 42;
    const prng = () => {
      seed = (seed * 1664525 + 1013904223) % 4294967296;
      return seed / 4294967296;
    };

    for (const chart of levels as ChartDefinition[]) {
      const compiled = compileChart(chart, 1.0);
      assignNoteColors(compiled, prng);

      for (let i = 0; i < compiled.length; i++) {
        const c = noteBaseColor(compiled[i], i);
        expect(paletteSet.has(c), `${chart.id}[${i}]`).toBe(true);
        if (i > 0) {
          expect(c, `${chart.id}[${i}] trùng nốt trước`).not.toBe(
            noteBaseColor(compiled[i - 1], i - 1)
          );
        }
      }
    }
  });

  it('mỗi nốt giữ nguyên màu cố định trong suốt bài sau khi gán', () => {
    const compiled = compileChart((levels as ChartDefinition[])[0], 1.0);
    assignNoteColors(compiled, () => 0.37);
    const snapshot = compiled.map((n, i) => noteBaseColor(n, i));
    const snapshotAgain = compiled.map((n, i) => noteBaseColor(n, i));
    expect(snapshotAgain).toEqual(snapshot);
  });

  it('viền tối tách rõ cả 3 màu nốt khỏi phím trắng', () => {
    const whiteKey = '#FFFDF4';
    expect(contrastRatio(COLOR_NOTE_RIM, whiteKey)).toBeGreaterThanOrEqual(4.5);
    for (const c of NOTE_PALETTE) {
      expect(contrastRatio(COLOR_NOTE_RIM, c)).toBeGreaterThanOrEqual(3);
    }
  });
});
