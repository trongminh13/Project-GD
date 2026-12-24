import { describe, expect, it } from 'vitest';
import { rectsIntersect, type Rect } from '../src/ui/bubble-geometry';
import { layoutLabels, type LabelLayoutItem } from '../src/ui/label-layout';

describe('layoutLabels', () => {
  const viewW = 844;
  const viewH = 390;
  const avoid: Rect[] = [
    { x: 12, y: 8, w: 190, h: 54 },
    { x: 620, y: 8, w: 212, h: 118 },
    { x: 12, y: 325, w: 370, h: 57 },
    { x: 700, y: 325, w: 132, h: 57 },
  ];

  it('lays out 12 dense labels without pairwise overlap, viewport overflow, or avoid collisions', () => {
    const items: LabelLayoutItem[] = Array.from({ length: 12 }, (_, i) => {
      const col = i % 4;
      const row = Math.floor(i / 4);
      return {
        id: `part_${i}`,
        ax: 265 + col * 110 + (row % 2) * 20,
        ay: 235 + row * 30,
        w: 70,
        h: 22,
      };
    });

    const placed = layoutLabels(items, avoid, viewW, viewH, new Map());
    expect(placed.size).toBe(12);

    const rects: Rect[] = [];
    for (const item of items) {
      const p = placed.get(item.id)!;
      const r: Rect = { x: p.left, y: p.top, w: item.w, h: item.h };
      expect(r.x).toBeGreaterThanOrEqual(4);
      expect(r.y).toBeGreaterThanOrEqual(4);
      expect(r.x + r.w).toBeLessThanOrEqual(viewW - 4);
      expect(r.y + r.h).toBeLessThanOrEqual(viewH - 4);
      for (const a of avoid) {
        expect(rectsIntersect(r, a)).toBe(false);
      }
      for (const existing of rects) {
        expect(rectsIntersect(r, existing)).toBe(false);
      }
      rects.push(r);
    }
  });

  it('retains valid previous candidate index when hysteresis map is provided', () => {
    const items: LabelLayoutItem[] = [
      { id: 'part_a', ax: 420, ay: 260, w: 70, h: 22 },
    ];
    const prev = new Map([['part_a', 2]]);
    const placed = layoutLabels(items, avoid, viewW, viewH, prev);
    expect(placed.get('part_a')!.cand).toBe(2);
  });
});
