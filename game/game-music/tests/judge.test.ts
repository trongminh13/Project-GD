import { describe, expect, it } from 'vitest';
import { compileChart } from '../src/core/chartSchema';
import { classifyDeltaMs, RhythmJudge } from '../src/core/judge';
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

describe('RhythmJudge', () => {
  it('phân loại đúng biên ±80ms (perfect) và ±150ms (good)', () => {
    expect(classifyDeltaMs(0)).toBe('perfect');
    expect(classifyDeltaMs(80)).toBe('perfect');
    expect(classifyDeltaMs(-80)).toBe('perfect');
    expect(classifyDeltaMs(81)).toBe('good');
    expect(classifyDeltaMs(-150)).toBe('good');
    expect(classifyDeltaMs(151)).toBe('miss');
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

    // Nốt 2 (làn 1): bỏ lỡ -> miss, mất combo nhưng không dừng bài
    const misses = judge.collectAutoMisses(3200);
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
});
