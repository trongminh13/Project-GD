import { describe, expect, it } from 'vitest';
import levels from '../src/charts/levels.json';
import { compileChart, pitchToFrequency, validateChart } from '../src/core/chart-schema';
import { getJudgeWindows } from '../src/core/judge';
import type { ChartDefinition } from '../src/core/types';

describe('chartSchema — 5 màn SGK Âm nhạc', () => {
  it('cả 5 màn đều hợp lệ và không có nốt đè nhau trên cùng 1 làn', () => {
    expect(levels).toHaveLength(5);
    for (const lvl of levels) {
      const res = validateChart(lvl);
      expect(res.valid, `${lvl.id}: ${res.errors.join(', ')}`).toBe(true);
    }
  });

  it('Màn 1 là nốt đen 60 BPM, Màn 4 là nhịp 3/4, Màn 5 có 2 làn', () => {
    const typed = levels as ChartDefinition[];
    expect(typed[0].bpm).toBe(60);
    expect(typed[0].notes.every((n) => n.duration === 1)).toBe(true);
    expect(typed[1].notes.some((n) => n.duration === 2)).toBe(true);
    expect(typed[2].notes.some((n) => n.duration === 0.5)).toBe(true);
    expect(typed[3].timeSignature).toEqual([3, 4]);
    expect(typed[4].lanes).toBe(2);
  });

  it('chế độ chậm 0.5x kéo dài gấp đôi thời gian nhưng giữ nguyên cao độ', () => {
    const chart = (levels as ChartDefinition[])[0];
    const normal = compileChart(chart, 1.0);
    const slow = compileChart(chart, 0.5);
    expect(slow[1].timeMs).toBeCloseTo(normal[1].timeMs * 2);
    expect(slow[1].pitch).toBe(normal[1].pitch);
  });

  it('chế độ chậm 0.5x: mọi chart có 2 nốt cùng làn cách nhau >= 650ms', () => {
    const { earlyMs, lateMs } = getJudgeWindows(0.5);
    const minAllowed = earlyMs + lateMs;
    expect(minAllowed).toBe(650);

    for (const chart of levels as ChartDefinition[]) {
      const compiled = compileChart(chart, 0.5);
      const byLane = new Map<number, typeof compiled>();
      for (const n of compiled) {
        const list = byLane.get(n.lane) ?? [];
        list.push(n);
        byLane.set(n.lane, list);
      }
      for (const [lane, list] of byLane) {
        list.sort((a, b) => a.timeMs - b.timeMs);
        for (let i = 1; i < list.length; i++) {
          const gap = list[i].timeMs - list[i - 1].timeMs;
          expect(
            gap,
            `${chart.id} làn ${lane}: nốt ${i - 1} -> ${i} cách ${gap}ms < ${minAllowed}ms`
          ).toBeGreaterThanOrEqual(minAllowed);
        }
      }
    }
  });

  it('tính đúng tần số nốt nhạc A4 = 440Hz và C4 ≈ 261.63Hz', () => {
    expect(pitchToFrequency('A4')).toBeCloseTo(440, 2);
    expect(pitchToFrequency('C4')).toBeCloseTo(261.63, 1);
  });

  it('từ chối chart có nốt chồng lấn trên cùng làn', () => {
    const bad: ChartDefinition = {
      id: 'bad',
      level: 1,
      title: 'Bad',
      subtitle: '',
      songOrigin: '',
      bpm: 60,
      timeSignature: [2, 4],
      lanes: 1,
      countInBeats: 4,
      notes: [
        { beat: 0, lane: 0, duration: 2, pitch: 'C4' },
        { beat: 1, lane: 0, duration: 1, pitch: 'D4' },
      ],
    };
    const res = validateChart(bad);
    expect(res.valid).toBe(false);
    expect(res.errors[0]).toContain('chồng lấn');
  });
});
