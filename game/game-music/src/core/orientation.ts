/**
 * Cổng xoay màn hình: nhắc xoay ngang trên thiết bị cảm ứng cầm dọc
 * (đồng bộ với CSS của game-music và cổng xoay của game-chemistry).
 */
export const PORTRAIT_GATE_QUERY = '(orientation: portrait) and (pointer: coarse)';

export type GatePlayState =
  | 'menu'
  | 'launching'
  | 'countin'
  | 'playing'
  | 'paused'
  | 'calibrating'
  | 'summary';

export function isPortraitGateActive(portrait: boolean, coarsePointer = true): boolean {
  return portrait && coarsePointer;
}

/** Chỉ tạm dừng bài đang đếm nhịp / đang chơi khi thiết bị cảm ứng chuyển sang dọc. */
export function shouldPauseForPortrait(
  portrait: boolean,
  coarsePointer: boolean,
  state: GatePlayState
): boolean {
  return (
    isPortraitGateActive(portrait, coarsePointer) &&
    (state === 'playing' || state === 'countin')
  );
}

export interface GateWaitStep {
  remainingMs: number;
  lastMs: number;
  done: boolean;
}

/**
 * Tiến độ chờ của hiệu ứng mở game: chỉ trừ thời gian khi KHÔNG bị cổng xoay chặn.
 * Đang cầm dọc thì đồng hồ hiệu ứng đứng chờ => chưa bắt đầu đếm nhịp bài.
 */
export function advanceGateWait(
  remainingMs: number,
  nowMs: number,
  lastMs: number,
  blocked: boolean
): GateWaitStep {
  const delta = blocked ? 0 : Math.max(0, nowMs - lastMs);
  const next = remainingMs - delta;
  return { remainingMs: next, lastMs: nowMs, done: next <= 0 };
}
