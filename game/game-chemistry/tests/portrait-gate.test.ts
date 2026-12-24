import { describe, expect, it } from 'vitest';
import { PORTRAIT_GATE_QUERY } from '../src/core/portrait-gate';

describe('Cổng xoay ngang cảm ứng (portrait-gate)', () => {
  it('chỉ chặn khi màn hình dọc VÀ thiết bị cảm ứng (pointer: coarse)', () => {
    expect(PORTRAIT_GATE_QUERY).toBe(
      '(orientation: portrait) and (pointer: coarse)'
    );
  });
});
