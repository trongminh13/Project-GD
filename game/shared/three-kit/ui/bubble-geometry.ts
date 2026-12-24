export interface Rect {
  x: number;
  y: number;
  w: number;
  h: number;
}

export type BubblePlacement =
  | 'left'
  | 'upper-left'
  | 'right'
  | 'upper-right'
  | 'above';

export interface TailGeometry {
  tipX: number;
  tipY: number;
  b1: { x: number; y: number };
  b2: { x: number; y: number };
  path: string;
}

export interface BubbleLayoutInput {
  headX: number;
  headY: number;
  headR: number;
  rx: number;
  ry: number;
  viewW: number;
  viewH: number;
  avoid: Rect[];
  prev?: BubblePlacement;
}

export interface BubbleLayoutOutput {
  cx: number;
  cy: number;
  placement: BubblePlacement;
}

export function rectsIntersect(a: Rect, b: Rect, pad = 0): boolean {
  return (
    a.x - pad < b.x + b.w &&
    a.x + a.w + pad > b.x &&
    a.y - pad < b.y + b.h &&
    a.y + a.h + pad > b.y
  );
}

function intersectionArea(a: Rect, b: Rect): number {
  const xOverlap = Math.max(0, Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x));
  const yOverlap = Math.max(0, Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y));
  return xOverlap * yOverlap;
}

export function ellipsePoint(
  cx: number,
  cy: number,
  rx: number,
  ry: number,
  theta: number
): { x: number; y: number } {
  return {
    x: cx + rx * Math.cos(theta),
    y: cy + ry * Math.sin(theta),
  };
}

export function computeTail(
  cx: number,
  cy: number,
  rx: number,
  ry: number,
  headX: number,
  headY: number,
  headR: number
): TailGeometry {
  const dx = cx - headX;
  const dy = cy - headY;
  const len = Math.hypot(dx, dy) || 1;
  const ux = dx / len;
  const uy = dy / len;

  const tipX = headX + ux * (headR + 6);
  const tipY = headY + uy * (headR + 6);

  const theta0 = Math.atan2((tipY - cy) / Math.max(1, ry), (tipX - cx) / Math.max(1, rx));
  const b1 = ellipsePoint(cx, cy, rx, ry, theta0 - 0.22);
  const b2 = ellipsePoint(cx, cy, rx, ry, theta0 + 0.22);

  // Unit normal perpendicular to head->bubble axis for manga-style curved tail
  const nx = -uy;
  const ny = ux;
  const m1x = (b1.x + tipX) * 0.5 + nx * 6;
  const m1y = (b1.y + tipY) * 0.5 + ny * 6;
  const m2x = (b2.x + tipX) * 0.5 + nx * 6;
  const m2y = (b2.y + tipY) * 0.5 + ny * 6;

  const path = `M ${b1.x.toFixed(1)} ${b1.y.toFixed(1)} Q ${m1x.toFixed(1)} ${m1y.toFixed(1)} ${tipX.toFixed(1)} ${tipY.toFixed(1)} Q ${m2x.toFixed(1)} ${m2y.toFixed(1)} ${b2.x.toFixed(1)} ${b2.y.toFixed(1)} Z`;

  return { tipX, tipY, b1, b2, path };
}

function candidateCenter(
  placement: BubblePlacement,
  headX: number,
  headY: number,
  headR: number,
  rx: number,
  ry: number
): { cx: number; cy: number } {
  switch (placement) {
    case 'left':
      return { cx: headX - headR - 18 - rx, cy: headY };
    case 'upper-left':
      return {
        cx: headX - headR - 18 - rx,
        cy: headY - headR * 0.6 - ry * 0.3,
      };
    case 'right':
      return { cx: headX + headR + 18 + rx, cy: headY };
    case 'upper-right':
      return {
        cx: headX + headR + 18 + rx,
        cy: headY - headR * 0.6 - ry * 0.3,
      };
    case 'above':
      return { cx: headX, cy: headY - headR - 20 - ry };
  }
}

export function layoutTeacherBubble(input: BubbleLayoutInput): BubbleLayoutOutput {
  const { headX, headY, headR, rx, ry, viewW, viewH, avoid, prev } = input;
  const margin = 6;
  const headRect: Rect = {
    x: headX - headR - 4,
    y: headY - headR - 4,
    w: (headR + 4) * 2,
    h: (headR + 4) * 2,
  };

  const baseOrder: BubblePlacement[] = [
    'left',
    'upper-left',
    'right',
    'upper-right',
    'above',
  ];
  const ordered = prev
    ? [prev, ...baseOrder.filter((p) => p !== prev)]
    : baseOrder;

  const isInside = (r: Rect): boolean =>
    r.x >= margin &&
    r.y >= margin &&
    r.x + r.w <= viewW - margin &&
    r.y + r.h <= viewH - margin;

  let bestFallback: { cx: number; cy: number; placement: BubblePlacement; penalty: number } | null =
    null;

  for (const placement of ordered) {
    const { cx, cy } = candidateCenter(placement, headX, headY, headR, rx, ry);
    const rect: Rect = { x: cx - rx, y: cy - ry, w: rx * 2, h: ry * 2 };

    const valid =
      isInside(rect) &&
      !rectsIntersect(rect, headRect) &&
      !avoid.some((a) => rectsIntersect(rect, a));

    if (valid) {
      return { cx, cy, placement };
    }

    // Score fallback by overlap area + out-of-bounds area
    let penalty = intersectionArea(rect, headRect) * 2;
    for (const a of avoid) {
      penalty += intersectionArea(rect, a);
    }
    const overLeft = Math.max(0, margin - rect.x);
    const overRight = Math.max(0, rect.x + rect.w - (viewW - margin));
    const overTop = Math.max(0, margin - rect.y);
    const overBottom = Math.max(0, rect.y + rect.h - (viewH - margin));
    penalty += (overLeft + overRight) * rect.h + (overTop + overBottom) * rect.w;

    if (!bestFallback || penalty < bestFallback.penalty) {
      bestFallback = { cx, cy, placement, penalty };
    }
  }

  const fb = bestFallback!;
  const minCx = Math.min(viewW / 2, margin + rx);
  const maxCx = Math.max(minCx, viewW - margin - rx);
  const minCy = Math.min(viewH / 2, margin + ry);
  const maxCy = Math.max(minCy, viewH - margin - ry);

  return {
    cx: Math.max(minCx, Math.min(maxCx, fb.cx)),
    cy: Math.max(minCy, Math.min(maxCy, fb.cy)),
    placement: fb.placement,
  };
}
