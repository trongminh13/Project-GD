/** Ba màu nền toast, không lặp liên tiếp giữa 2 thông báo kề nhau.
 * Giữ đồng nhất với --color-toast-1/2/3 trong src/ui/tokens.css. */
export const TOAST_COLORS = ['#c4294a', '#1c66c4', '#7436c2'] as const;

export type RandomFn = () => number;

/** Chọn màu khác `prev`; `rnd()` trả về giá trị trong [0, 1). */
export function pickToastColor(prev?: string, rnd: RandomFn = Math.random): string {
  const pool: readonly string[] =
    prev && (TOAST_COLORS as readonly string[]).includes(prev)
      ? TOAST_COLORS.filter((c) => c !== prev)
      : TOAST_COLORS;
  const idx = Math.min(pool.length - 1, Math.max(0, Math.floor(rnd() * pool.length)));
  return pool[idx];
}

/** Tứ giác góc lệch ngẫu nhiên 0–7px (giống ô tuỳ chỉnh ở trang chủ game piano). */
export function toastPolygon(rnd: RandomFn = Math.random): string {
  const px = (): string => `${Math.round(rnd() * 7)}px`;
  const q = (): string => `calc(100% - ${px()})`;
  return `polygon(${px()} ${px()},${q()} ${px()},${q()} ${q()},${px()} ${q()})`;
}
