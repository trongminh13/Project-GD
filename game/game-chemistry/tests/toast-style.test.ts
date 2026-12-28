import { describe, expect, it } from 'vitest';
import { pickToastColor, toastPolygon, TOAST_COLORS } from '../src/ui/toast-style';

describe('Toast style (màu & tứ giác)', () => {
  it('chọn đúng 3 màu và không lặp màu thông báo ngay trước đó', () => {
    expect([...TOAST_COLORS]).toEqual(['#c4294a', '#1c66c4', '#7436c2']);
    for (const prev of [undefined, ...TOAST_COLORS]) {
      for (const r of [0, 0.25, 0.49, 0.5, 0.75, 0.999]) {
        const color = pickToastColor(prev, () => r);
        expect(TOAST_COLORS).toContain(color);
        expect(color).not.toBe(prev);
      }
    }
  });

  it('có thể xoay vòng qua cả 3 màu khi đổi màu liên tiếp', () => {
    let r = 0;
    const seq: string[] = [];
    for (let i = 0; i < 12; i++) {
      seq.push(pickToastColor(seq[seq.length - 1], () => ((r = (r + 0.37) % 1))));
    }
    expect(new Set(seq)).toEqual(new Set(TOAST_COLORS));
    for (let i = 1; i < seq.length; i++) expect(seq[i]).not.toBe(seq[i - 1]);
  });

  it('tứ giác có 4 góc trong khoảng 0–7px', () => {
    expect(toastPolygon(() => 0)).toBe(
      'polygon(0px 0px,calc(100% - 0px) 0px,calc(100% - 0px) calc(100% - 0px),0px calc(100% - 0px))'
    );
    expect(toastPolygon(() => 1)).toBe(
      'polygon(7px 7px,calc(100% - 7px) 7px,calc(100% - 7px) calc(100% - 7px),7px calc(100% - 7px))'
    );
    const mid = toastPolygon(() => 0.5);
    expect(mid).toContain('4px 4px');
    expect(mid).toContain('calc(100% - 4px)');
  });
});
