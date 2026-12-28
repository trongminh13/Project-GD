import { describe, expect, it } from 'vitest';
import {
  computeTail,
  layoutTeacherBubble,
  rectsIntersect,
  type Rect,
} from '../src/ui/bubble-geometry';

describe('bubbleGeometry', () => {
  const viewW = 844;
  const viewH = 390;
  const headX = 422;
  const headY = 110;
  const headR = 20;
  const rx = 143;
  const ry = 45;
  const avoid: Rect[] = [
    { x: 12, y: 8, w: 190, h: 54 },
    { x: 620, y: 8, w: 212, h: 118 },
    { x: 12, y: 325, w: 370, h: 57 },
    { x: 700, y: 325, w: 132, h: 57 },
  ];

  it('places the bubble cleanly inside 844x390 without overlapping avoid rects or head', () => {
    const res = layoutTeacherBubble({
      headX,
      headY,
      headR,
      rx,
      ry,
      viewW,
      viewH,
      avoid,
    });

    const bubbleRect: Rect = {
      x: res.cx - rx,
      y: res.cy - ry,
      w: rx * 2,
      h: ry * 2,
    };
    const headRect: Rect = {
      x: headX - headR - 4,
      y: headY - headR - 4,
      w: (headR + 4) * 2,
      h: (headR + 4) * 2,
    };

    expect(bubbleRect.x).toBeGreaterThanOrEqual(6);
    expect(bubbleRect.y).toBeGreaterThanOrEqual(6);
    expect(bubbleRect.x + bubbleRect.w).toBeLessThanOrEqual(viewW - 6);
    expect(bubbleRect.y + bubbleRect.h).toBeLessThanOrEqual(viewH - 6);
    expect(rectsIntersect(bubbleRect, headRect)).toBe(false);
    for (const a of avoid) {
      expect(rectsIntersect(bubbleRect, a)).toBe(false);
    }
  });

  it('computes tail tip at headR + 6 from head center and anchor points on ellipse', () => {
    const res = layoutTeacherBubble({
      headX,
      headY,
      headR,
      rx,
      ry,
      viewW,
      viewH,
      avoid,
    });

    const tail = computeTail(res.cx, res.cy, rx, ry, headX, headY, headR);
    const tipDist = Math.hypot(tail.tipX - headX, tail.tipY - headY);
    expect(tipDist).toBeCloseTo(headR + 6, 1);

    const onEllipse1 =
      Math.pow((tail.b1.x - res.cx) / rx, 2) + Math.pow((tail.b1.y - res.cy) / ry, 2);
    const onEllipse2 =
      Math.pow((tail.b2.x - res.cx) / rx, 2) + Math.pow((tail.b2.y - res.cy) / ry, 2);
    expect(onEllipse1).toBeCloseTo(1, 2);
    expect(onEllipse2).toBeCloseTo(1, 2);
  });

  it('preserves valid previous placement (hysteresis)', () => {
    const res = layoutTeacherBubble({
      headX,
      headY,
      headR,
      rx: 75,
      ry: 34,
      viewW,
      viewH,
      avoid,
      prev: 'right',
    });

    expect(res.placement).toBe('right');
  });
});
