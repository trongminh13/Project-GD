import { describe, expect, it } from 'vitest';
import levels from '../src/charts/levels.json';
import { compileChart } from '../src/core/chart-schema';
import {
  classifyDeltaMs,
  getJudgeWindows,
  HIT_EARLY_MS,
  HIT_LATE_MS,
  MISS_LATE_MS,
  PERFECT_WINDOW_MS,
  RhythmJudge,
  SLOW_HIT_LATE_MS,
} from '../src/core/judge';
import type { ChartDefinition } from '../src/core/types';

const sampleChart: ChartDefinition = {
  id: 'test_chart',
  level: 2,
  title: 'Test',
  subtitle: '',
  songOrigin: '',
  bpm: 60,
  timeSignature: [2, 4],
  lanes: 2,
  countInBeats: 4,
  notes: [
    { beat: 0, lane: 0, duration: 1, pitch: 'C4' },
    { beat: 1, lane: 0, duration: 2, pitch: 'E4' }, // hold 2000ms
    { beat: 3, lane: 1, duration: 1, pitch: 'G4' },
  ],
};

const denseChart: ChartDefinition = {
  ...sampleChart,
  id: 'dense_chart',
  bpm: 100, // 0.5 phách = 300ms
  notes: [
    { beat: 0, lane: 0, duration: 0.5, pitch: 'C4' },
    { beat: 0.5, lane: 0, duration: 0.5, pitch: 'D4' },
  ],
};

describe('RhythmJudge', () => {
  it('phân loại đúng biên perfect ±100ms, good sớm -150ms / trễ +260ms', () => {
    expect(PERFECT_WINDOW_MS).toBe(100);
    expect(HIT_EARLY_MS).toBe(150);
    expect(HIT_LATE_MS).toBe(260);
    expect(MISS_LATE_MS).toBe(HIT_LATE_MS);
    expect(HIT_LATE_MS).toBeLessThan(357); // khoảng cách nốt nhỏ nhất trong chart hiện có

    expect(classifyDeltaMs(0)).toBe('perfect');
    expect(classifyDeltaMs(100)).toBe('perfect');
    expect(classifyDeltaMs(-100)).toBe('perfect');
    expect(classifyDeltaMs(101)).toBe('good');
    expect(classifyDeltaMs(-150)).toBe('good');
    expect(classifyDeltaMs(260)).toBe('good');
    expect(classifyDeltaMs(-151)).toBe('miss');
    expect(classifyDeltaMs(261)).toBe('miss');
  });

  it('xử lý nốt ngắn, nốt dài giữ >= 70%, đa làn và tính độ lệch trung bình', () => {
    const judge = new RhythmJudge(compileChart(sampleChart, 1.0));

    // Nốt 0: gõ sớm -20ms -> perfect
    const r0 = judge.handlePointerDown(0, -20, 1);
    expect(r0?.judgment).toBe('perfect');
    expect(judge.combo).toBe(1);

    // Nốt 1 (hold 1000ms -> 3000ms): chạm muộn +40ms, giữ tới 2600ms (80%)
    const r1Start = judge.handlePointerDown(0, 1040, 2);
    expect(r1Start?.isHoldStart).toBe(true);
    const r1End = judge.handlePointerUp(0, 2600, 2);
    expect(r1End?.judgment).toBe('good');
    expect(judge.combo).toBe(2);

    // Nốt 2 (làn 1): bỏ lỡ -> miss khi quá MISS_LATE_MS (3000 + 260 = 3260ms)
    expect(judge.collectAutoMisses(3260)).toHaveLength(0);
    const misses = judge.collectAutoMisses(3261);
    expect(misses).toHaveLength(1);
    expect(judge.combo).toBe(0);
    expect(judge.maxCombo).toBe(2);
    expect(judge.missCount).toBe(1);

    // avgOffsetMs = (-20 + 40) / 2 = 10ms
    expect(judge.avgOffsetMs).toBe(10);
    expect(judge.isFinished(3999)).toBe(false);
    expect(judge.isFinished(4400)).toBe(true);
  });

  it('nốt dài thả quá sớm (<70%) bị tính trượt', () => {
    const judge = new RhythmJudge(compileChart(sampleChart, 1.0));
    judge.handlePointerDown(0, 1000, 5);
    const res = judge.handlePointerUp(0, 1500, 5);
    expect(res?.judgment).toBe('miss');
    expect(judge.missCount).toBe(1);
  });

  it('nốt dày 300ms: bấm trễ nốt trước ưu tiên nốt sớm nhất, không ăn nhầm nốt sau', () => {
    const judge = new RhythmJudge(compileChart(denseChart, 1.0));

    // Tại 220ms: nốt 0 trễ +220ms, nốt 1 sớm -80ms -> vẫn tính cho nốt 0
    const res = judge.handlePointerDown(0, 220, 1);
    expect(res?.noteIndex).toBe(0);
    expect(res?.judgment).toBe('good');
    expect(res?.deltaMs).toBe(220);
    expect(judge.notes[0].state).toBe('hit');
    expect(judge.notes[1].state).toBe('pending');

    // Nốt 1 chỉ tự miss sau 300 + 260 = 560ms (không có vùng chết)
    expect(judge.collectAutoMisses(560)).toHaveLength(0);
    const misses = judge.collectAutoMisses(561);
    expect(misses).toHaveLength(1);
    expect(misses[0].noteIndex).toBe(1);
  });

  it('không có vùng chết tại biên HIT_LATE / MISS_LATE', () => {
    const judge = new RhythmJudge(compileChart(denseChart, 1.0));

    expect(judge.collectAutoMisses(HIT_LATE_MS)).toHaveLength(0);
    const res = judge.handlePointerDown(0, HIT_LATE_MS, 1);
    expect(res?.noteIndex).toBe(0);
    expect(res?.judgment).toBe('good');
    expect(judge.notes[0].state).toBe('hit');
    expect(judge.missCount).toBe(0);
  });

  it('bấm sớm vẫn được tính và quá HIT_EARLY thì không khớp', () => {
    const judge = new RhythmJudge(compileChart(denseChart, 1.0));

    expect(judge.handlePointerDown(0, -HIT_EARLY_MS - 1, 1)).toBeNull();
    const res = judge.handlePointerDown(0, -HIT_EARLY_MS, 2);
    expect(res?.noteIndex).toBe(0);
    expect(res?.judgment).toBe('good');
    expect(res?.deltaMs).toBe(-HIT_EARLY_MS);
  });

  it('mức thường giữ 150/260, chế độ chậm 0.5x dùng 150/500 và MISS_LATE = HIT_LATE', () => {
    expect(getJudgeWindows(1.0)).toEqual({
      perfectMs: 100,
      earlyMs: 150,
      lateMs: 260,
      missLateMs: 260,
    });
    expect(getJudgeWindows(0.5)).toEqual({
      perfectMs: 100,
      earlyMs: 150,
      lateMs: 500,
      missLateMs: 500,
    });
    expect(SLOW_HIT_LATE_MS).toBe(500);
    expect(classifyDeltaMs(500, getJudgeWindows(0.5))).toBe('good');
    expect(classifyDeltaMs(501, getJudgeWindows(0.5))).toBe('miss');
    expect(classifyDeltaMs(-150, getJudgeWindows(0.5))).toBe('good');
    expect(classifyDeltaMs(-151, getJudgeWindows(0.5))).toBe('miss');
  });

  it('chế độ chậm: nốt bấm được tới đúng +500ms rồi mới tính trượt (không vùng chết)', () => {
    const judge = new RhythmJudge(compileChart(sampleChart, 0.5), 0.5);

    // Nốt 0 ở 0ms, nốt 1 ở 2000ms (sampleChart 60 BPM x 0.5x)
    expect(judge.collectAutoMisses(0)).toHaveLength(0);
    const hit = judge.handlePointerDown(0, 500, 1);
    expect(hit?.noteIndex).toBe(0);
    expect(hit?.judgment).toBe('good');
    expect(hit?.deltaMs).toBe(500);
    expect(judge.notes[0].state).toBe('hit');

    expect(judge.collectAutoMisses(2500)).toHaveLength(0);
    const misses = judge.collectAutoMisses(2501);
    expect(misses).toHaveLength(1);
    expect(misses[0].noteIndex).toBe(1);
    expect(misses[0].deltaMs).toBe(500);
  });

  it('chế độ chậm: bấm sớm -150ms vẫn tính, -151ms không khớp', () => {
    const judge = new RhythmJudge(compileChart(sampleChart, 0.5), 0.5);

    expect(judge.handlePointerDown(0, -151, 1)).toBeNull();
    const res = judge.handlePointerDown(0, -150, 2);
    expect(res?.noteIndex).toBe(0);
    expect(res?.judgment).toBe('good');
    expect(res?.deltaMs).toBe(-150);
  });

  it('chế độ chậm 0.5x: bấm trễ 500ms rồi giữ đến hết nốt giữ ngắn nhất phải pass', () => {
    let shortest: ReturnType<typeof compileChart>[number] | null = null;
    for (const chart of levels as ChartDefinition[]) {
      for (const n of compileChart(chart, 0.5)) {
        if (n.isHold && (shortest === null || n.durationMs < shortest.durationMs)) {
          shortest = n;
        }
      }
    }
    expect(shortest).not.toBeNull();
    const hold = shortest!;
    const judge = new RhythmJudge(
      [{ ...hold, index: 0, state: 'pending', holdProgress: 0 }],
      0.5
    );

    const tapMs = hold.timeMs + 500;
    const start = judge.handlePointerDown(hold.lane, tapMs, 1);
    expect(start?.isHoldStart).toBe(true);
    expect(start?.judgment).toBe('good');
    expect(judge.notes[0].state).toBe('holding');

    // Với cú bấm trễ, mốc 70% trên phần còn lại luôn >= 70% của toàn nốt
    // nên giữ tới hết (hoặc 70% phần còn lại) vẫn pass theo ngưỡng hiện tại.
    const endMs = hold.timeMs + hold.durationMs;
    expect(tapMs + 0.7 * (endMs - tapMs)).toBeGreaterThanOrEqual(
      hold.timeMs + 0.7 * hold.durationMs
    );

    const completed = judge.updateHolds(endMs);
    expect(completed).toHaveLength(1);
    expect(completed[0].judgment).toBe('good');
    expect(judge.missCount).toBe(0);
    expect(judge.combo).toBe(1);
    expect(judge.notes[0].state).toBe('hit');
  });

  it('chế độ chậm 0.5x: bấm trễ 500ms rồi thả dưới 70% phần đã giữ thì trượt', () => {
    const hold = (levels as ChartDefinition[])
      .flatMap((chart) => compileChart(chart, 0.5))
      .find((n) => n.isHold)!;
    const tapMs = hold.timeMs + 500;
    const endMs = hold.timeMs + hold.durationMs;
    const threshold = tapMs + 0.7 * (endMs - tapMs);

    const judge = new RhythmJudge(
      [{ ...hold, index: 0, state: 'pending', holdProgress: 0 }],
      0.5
    );
    judge.handlePointerDown(hold.lane, tapMs, 1);
    const earlyRelease = judge.handlePointerUp(hold.lane, threshold - 1, 1);
    expect(earlyRelease?.judgment).toBe('miss');
    expect(judge.missCount).toBe(1);
  });
});
