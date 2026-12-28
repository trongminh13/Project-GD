import { NOTE_LOOKAHEAD_MS, SLOW_HIT_LATE_MS } from '../core/judge';

export interface HighwayConfig {
  width: number;
  height: number;
  horizonY: number;
  hitY: number;
  topHalfWidth: number;
  bottomHalfWidth: number;
  exponent: number;
  curveOffset: number;
}

export interface ProjectedPoint {
  x: number;
  y: number;
  scale: number;
}

export const PIANO_KEY_LABELS = ['Đô', 'Rê', 'Mi', 'Fa', 'Sol', 'La'] as const;
export const PIANO_BLACK_KEY_INDICES = [1, 2, 4, 5] as const;
/** Tọa độ progress của mép dưới bàn phím: đúng lúc nốt trễ SLOW_HIT_LATE_MS (500ms). */
export const KEYBOARD_BOTTOM_PROGRESS = 1 + SLOW_HIT_LATE_MS / NOTE_LOOKAHEAD_MS;

export function pitchToKeyIndex(pitch: string): number {
  const letter = (pitch[0] ?? 'C').toUpperCase();
  switch (letter) {
    case 'C':
      return 0;
    case 'D':
      return 1;
    case 'E':
      return 2;
    case 'F':
      return 3;
    case 'G':
      return 4;
    case 'A':
    case 'B':
      return 5;
    default:
      return 0;
  }
}

export function keyToNormalizedRange(
  keyIndex: number,
  keyCount = PIANO_KEY_LABELS.length
): [number, number] {
  const clamped = Math.max(0, Math.min(keyCount - 1, keyIndex));
  const step = 2 / keyCount;
  const x0 = -1 + clamped * step;
  const pad = step * 0.06;
  return [x0 + pad, x0 + step - pad];
}

export const HIGHWAY_EXPONENT = 1.85;

export function buildHighwayConfig(
  width: number,
  height: number,
  lanes: 1 | 2,
  curveOffset = 6
): HighwayConfig {
  const safeW = Math.max(240, width);
  const safeH = Math.max(200, height);
  const horizonY = safeH * 0.24;
  // Chọn vạch gõ sao cho mép dưới bàn phím khớp đúng project(KEYBOARD_BOTTOM_PROGRESS).y
  // => nốt ở chế độ chậm 0.5x trượt tới mép dưới đúng lúc +500ms mới tính trượt.
  const bottomFactor = Math.pow(KEYBOARD_BOTTOM_PROGRESS, HIGHWAY_EXPONENT) - 1;
  const bottomMargin = 6;
  const hitY = horizonY + (safeH - bottomMargin - horizonY) / (1 + bottomFactor);
  const maxBottomHalf = lanes === 1 ? 210 : 280;
  const bottomHalfWidth = Math.min(maxBottomHalf, safeW * (lanes === 1 ? 0.28 : 0.31));
  const topHalfWidth = Math.max(28, bottomHalfWidth * 0.26);

  return {
    width: safeW,
    height: safeH,
    horizonY,
    hitY,
    topHalfWidth,
    bottomHalfWidth,
    exponent: HIGHWAY_EXPONENT,
    curveOffset,
  };
}

/** Chiều cao bàn phím 6 phím, khớp đúng mép dưới tại KEYBOARD_BOTTOM_PROGRESS. */
export function keyboardHeight(cfg: HighwayConfig, canvasHeight: number): number {
  return Math.max(46, canvasHeight - cfg.hitY - 6);
}

/**
 * Quy đổi tọa độ chuẩn hóa trên mặt đường 2.5D sang tọa độ pixel trên Canvas 2D:
 * - `laneNormalizedX`: -1 (mép trái highway) .. 0 (trục giữa) .. +1 (mép phải highway)
 * - `progress`: 0 = chân trời trên, 1 = vạch gõ dưới (có thể > 1 khi nốt trôi qua vạch)
 */
export function project(
  laneNormalizedX: number,
  progress: number,
  cfg: HighwayConfig
): ProjectedPoint {
  const clamped = Math.max(0, progress);
  const depth = Math.pow(clamped, cfg.exponent);
  const yBase = cfg.horizonY + (cfg.hitY - cfg.horizonY) * depth;
  const curveDrop =
    cfg.curveOffset *
    (1 - laneNormalizedX * laneNormalizedX) *
    (1 - Math.min(1, clamped));
  const halfW =
    cfg.topHalfWidth + (cfg.bottomHalfWidth - cfg.topHalfWidth) * depth;
  const x = cfg.width * 0.5 + laneNormalizedX * halfW;
  const scale = halfW / cfg.bottomHalfWidth;
  return { x, y: yBase + curveDrop, scale };
}

export function timeToProgress(
  targetTimeMs: number,
  visualTimeMs: number,
  lookaheadMs: number
): number {
  if (lookaheadMs <= 0) return 1;
  return 1 - (targetTimeMs - visualTimeMs) / lookaheadMs;
}

export function hitTestSide(
  clientX: number,
  rectLeft: number,
  rectWidth: number
): 'left' | 'right' {
  const centerX = rectLeft + rectWidth * 0.5;
  return clientX < centerX ? 'left' : 'right';
}
