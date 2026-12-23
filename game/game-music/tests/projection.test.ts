import { describe, expect, it } from 'vitest';
import { NOTE_LOOKAHEAD_MS, SLOW_HIT_LATE_MS } from '../src/core/judge';
import {
  KEYBOARD_BOTTOM_PROGRESS,
  PIANO_KEY_LABELS,
  buildHighwayConfig,
  hitTestSide,
  keyboardHeight,
  keyToNormalizedRange,
  pitchToKeyIndex,
  project,
  timeToProgress,
} from '../src/render/projection';

describe('Highway 2.5D projection helper', () => {
  it('đơn điệu tăng y khi progress tăng và lao nhanh hơn gần vạch gõ', () => {
    const cfg = buildHighwayConfig(844, 390, 2, 0);
    const p0 = project(0, 0, cfg);
    const p25 = project(0, 0.25, cfg);
    const p50 = project(0, 0.5, cfg);
    const p75 = project(0, 0.75, cfg);
    const p1 = project(0, 1, cfg);

    expect(p0.y).toBeCloseTo(cfg.horizonY, 4);
    expect(p1.y).toBeCloseTo(cfg.hitY, 4);
    expect(p25.y).toBeGreaterThan(p0.y);
    expect(p50.y).toBeGreaterThan(p25.y);
    expect(p75.y).toBeGreaterThan(p50.y);
    expect(p1.y).toBeGreaterThan(p75.y);

    // Phi tuyến: quãng đường 25% cuối gần vạch gõ lớn hơn nhiều 25% đầu ở chân trời
    expect(p1.y - p75.y).toBeGreaterThan((p25.y - p0.y) * 3);
  });

  it('thu hẹp bề rộng làn ở chân trời (progress=0) và mở rộng tại vạch gõ (progress=1)', () => {
    const cfg = buildHighwayConfig(900, 420, 2, 0);
    const topL = project(-1, 0, cfg);
    const topR = project(1, 0, cfg);
    const botL = project(-1, 1, cfg);
    const botR = project(1, 1, cfg);

    const topWidth = topR.x - topL.x;
    const botWidth = botR.x - botL.x;

    expect(topWidth).toBeCloseTo(cfg.topHalfWidth * 2, 4);
    expect(botWidth).toBeCloseTo(cfg.bottomHalfWidth * 2, 4);
    expect(botWidth).toBeGreaterThan(topWidth * 2.5);
  });

  it('áp dụng curveOffset nhẹ ở chân trời nhưng bằng 0 tại vạch gõ', () => {
    const cfg = buildHighwayConfig(844, 390, 1, 10);
    const centerHorizon = project(0, 0, cfg);
    const edgeHorizon = project(1, 0, cfg);
    const centerHit = project(0, 1, cfg);
    const edgeHit = project(1, 1, cfg);

    expect(centerHorizon.y - edgeHorizon.y).toBeCloseTo(10, 4);
    expect(centerHit.y).toBeCloseTo(edgeHit.y, 4);
  });

  it('timeToProgress và hitTestSide trả kết quả chính xác', () => {
    expect(timeToProgress(2000, 0, 2000)).toBeCloseTo(0, 6);
    expect(timeToProgress(1000, 0, 2000)).toBeCloseTo(0.5, 6);
    expect(timeToProgress(0, 0, 2000)).toBeCloseTo(1, 6);

    expect(hitTestSide(100, 0, 800)).toBe('left');
    expect(hitTestSide(399, 0, 800)).toBe('left');
    expect(hitTestSide(400, 0, 800)).toBe('right');
    expect(hitTestSide(750, 0, 800)).toBe('right');
  });

  it('mép dưới bàn phím khớp đúng lúc nốt chậm 0.5x trễ 500ms', () => {
    const height = 700;
    const cfg = buildHighwayConfig(844, height, 2, 6);
    // Nốt có mốc timeMs = 0, sau +500ms visualTimeMs = 500 -> progress ở mép dưới
    const bottomProgress = timeToProgress(
      0,
      SLOW_HIT_LATE_MS,
      NOTE_LOOKAHEAD_MS
    );
    expect(bottomProgress).toBeCloseTo(KEYBOARD_BOTTOM_PROGRESS, 6);

    const bottomY = project(0, bottomProgress, cfg).y;
    expect(bottomY).toBeCloseTo(cfg.hitY + keyboardHeight(cfg, height), 6);
    expect(bottomY).toBeCloseTo(height - 6, 6);
    expect(keyboardHeight(cfg, height)).toBeGreaterThan(90);
  });

  it('ánh xạ cao độ lên 6 phím Piano (Đô–La) và khoảng chuẩn hóa không chồng lấn', () => {
    expect(PIANO_KEY_LABELS).toHaveLength(6);
    expect(pitchToKeyIndex('C4')).toBe(0);
    expect(pitchToKeyIndex('D4')).toBe(1);
    expect(pitchToKeyIndex('E4')).toBe(2);
    expect(pitchToKeyIndex('F4')).toBe(3);
    expect(pitchToKeyIndex('G4')).toBe(4);
    expect(pitchToKeyIndex('A4')).toBe(5);
    expect(pitchToKeyIndex('Z4')).toBe(0);

    const r0 = keyToNormalizedRange(0);
    const r5 = keyToNormalizedRange(5);
    expect(r0[0]).toBeGreaterThanOrEqual(-1);
    expect(r0[1]).toBeGreaterThan(r0[0]);
    expect(r5[1]).toBeLessThanOrEqual(1);
    expect(r0[1]).toBeLessThan(r5[0]);
  });
});
