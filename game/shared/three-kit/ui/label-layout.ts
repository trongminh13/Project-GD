import { rectsIntersect, type Rect } from './bubble-geometry';

export interface LabelLayoutItem {
  id: string;
  ax: number;
  ay: number;
  w: number;
  h: number;
}

export interface LabelPlacement {
  left: number;
  top: number;
  cand: number;
}

const GAP = 14;
const VIEW_MARGIN = 4;
const LABEL_PAD = 3;

function candidatePosition(item: LabelLayoutItem, cand: number): { left: number; top: number } {
  const { ax, ay, w, h } = item;
  switch (cand) {
    case 0: // above center
      return { left: ax - w * 0.5, top: ay - GAP - h };
    case 1: // above-left
      return { left: ax - w * 1.1, top: ay - GAP - h };
    case 2: // above-right
      return { left: ax + w * 0.1, top: ay - GAP - h };
    case 3: // higher above center
      return { left: ax - w * 0.5, top: ay - (GAP + h + 6) - h };
    case 4: // left
      return { left: ax - GAP - w, top: ay - h * 0.5 };
    case 5: // right
      return { left: ax + GAP, top: ay - h * 0.5 };
    case 6: // higher above-right
      return { left: ax + w * 0.1, top: ay - (GAP + h + 6) - h };
    case 7: // higher above-left
      return { left: ax - w * 1.1, top: ay - (GAP + h + 6) - h };
    default: // fallback below center
      return { left: ax - w * 0.5, top: ay + GAP };
  }
}

function overlapArea(a: Rect, b: Rect, pad = 0): number {
  const xO = Math.max(0, Math.min(a.x + a.w + pad, b.x + b.w) - Math.max(a.x - pad, b.x));
  const yO = Math.max(0, Math.min(a.y + a.h + pad, b.y + b.h) - Math.max(a.y - pad, b.y));
  return xO * yO;
}

export function layoutLabels(
  items: LabelLayoutItem[],
  avoid: Rect[],
  viewW: number,
  viewH: number,
  prev: Map<string, number>
): Map<string, LabelPlacement> {
  const sorted = [...items].sort((a, b) => a.ay - b.ay || a.ax - b.ax);
  const placedRects: Rect[] = [];
  const result = new Map<string, LabelPlacement>();

  const isValid = (rect: Rect): boolean => {
    if (
      rect.x < VIEW_MARGIN ||
      rect.y < VIEW_MARGIN ||
      rect.x + rect.w > viewW - VIEW_MARGIN ||
      rect.y + rect.h > viewH - VIEW_MARGIN
    ) {
      return false;
    }
    for (const a of avoid) {
      if (rectsIntersect(rect, a)) return false;
    }
    for (const p of placedRects) {
      if (rectsIntersect(rect, p, LABEL_PAD)) return false;
    }
    return true;
  };

  for (const item of sorted) {
    const prevCand = prev.get(item.id);
    const baseOrder = [0, 1, 2, 3, 4, 5, 6, 7, 8];
    const order =
      prevCand !== undefined && prevCand >= 0 && prevCand <= 8
        ? [prevCand, ...baseOrder.filter((c) => c !== prevCand)]
        : baseOrder;

    let chosen: LabelPlacement | null = null;
    for (const cand of order) {
      const pos = candidatePosition(item, cand);
      const rect: Rect = { x: pos.left, y: pos.top, w: item.w, h: item.h };
      if (isValid(rect)) {
        chosen = { left: pos.left, top: pos.top, cand };
        placedRects.push(rect);
        break;
      }
    }

    if (!chosen) {
      // Pick the candidate with minimal HUD/label/bounds overlap instead of blindly covering HUD
      let best: { left: number; top: number; cand: number; penalty: number } | null = null;
      for (const cand of order) {
        const pos = candidatePosition(item, cand);
        const clampedLeft = Math.max(
          VIEW_MARGIN,
          Math.min(Math.max(VIEW_MARGIN, viewW - VIEW_MARGIN - item.w), pos.left)
        );
        const clampedTop = Math.max(
          VIEW_MARGIN,
          Math.min(Math.max(VIEW_MARGIN, viewH - VIEW_MARGIN - item.h), pos.top)
        );
        const r: Rect = { x: clampedLeft, y: clampedTop, w: item.w, h: item.h };
        let penalty =
          Math.abs(clampedLeft - pos.left) * item.h +
          Math.abs(clampedTop - pos.top) * item.w;
        for (const a of avoid) penalty += overlapArea(r, a) * 4;
        for (const p of placedRects) penalty += overlapArea(r, p, LABEL_PAD) * 2;
        if (!best || penalty < best.penalty) {
          best = { left: clampedLeft, top: clampedTop, cand, penalty };
        }
      }
      const b = best!;
      chosen = { left: b.left, top: b.top, cand: b.cand };
      placedRects.push({ x: b.left, y: b.top, w: item.w, h: item.h });
    }

    result.set(item.id, chosen);
  }

  return result;
}
