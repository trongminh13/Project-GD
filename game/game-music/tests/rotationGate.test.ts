import { describe, expect, it } from 'vitest';
import mainSource from '../src/main.ts?raw';
import { AudioClock } from '../src/audio/audio-clock';
import { SynthEngine } from '../src/audio/synth-engine';
import { compileChart } from '../src/core/chart-schema';
import { RhythmJudge } from '../src/core/judge';
import {
  advanceGateWait,
  isPortraitGateActive,
  PORTRAIT_GATE_QUERY,
  shouldPauseForPortrait,
} from '../src/core/orientation';
import type { ChartDefinition } from '../src/core/types';

/** Giả lập AudioContext: currentTime chỉ chạy khi ctx không bị suspend. */
class FakeAudioContext {
  public state: AudioContextState = 'running';
  public currentTime = 0;
  public advance(ms: number): void {
    if (this.state === 'running') this.currentTime += ms / 1000;
  }
  public async suspend(): Promise<void> {
    this.state = 'suspended';
  }
  public async resume(): Promise<void> {
    this.state = 'running';
  }
}

/** Giả lập Web Audio tối thiểu để kiểm chứng SynthEngine tạo/resume ctx đồng bộ. */
class FakeGainNode {
  public gain = { value: 0, setTargetAtTime: () => undefined };
  public connect(): void {
    // no-op
  }
}

class FakeWebAudioContext {
  public static instances = 0;
  public state: AudioContextState = 'suspended';
  public currentTime = 0;
  public sampleRate = 8000;
  public destination = {};
  public resumeCalls = 0;

  constructor() {
    FakeWebAudioContext.instances++;
  }

  public createGain(): FakeGainNode {
    return new FakeGainNode();
  }

  public createBuffer(_channels: number, length: number): { getChannelData: () => Float32Array } {
    return { getChannelData: () => new Float32Array(length) };
  }

  public async resume(): Promise<void> {
    this.resumeCalls++;
    this.state = 'running';
  }

  public async suspend(): Promise<void> {
    this.state = 'suspended';
  }
}

const sampleChart: ChartDefinition = {
  id: 'orientation_test',
  level: 1,
  title: 'Test',
  subtitle: '',
  songOrigin: '',
  bpm: 60,
  timeSignature: [2, 4],
  lanes: 1,
  countInBeats: 4,
  notes: [
    { beat: 0, lane: 0, duration: 1, pitch: 'C4' },
    { beat: 2, lane: 0, duration: 1, pitch: 'D4' },
  ],
};

const holdChart: ChartDefinition = {
  ...sampleChart,
  id: 'hold_pause_test',
  notes: [
    { beat: 0, lane: 0, duration: 4, pitch: 'C4' }, // 0ms -> 4000ms
    { beat: 6, lane: 0, duration: 1, pitch: 'D4' }, // 6000ms
  ],
};

describe('Cổng xoay màn hình (orientation: portrait) and (pointer: coarse)', () => {
  it('dùng đúng media query và chỉ chặn thiết bị cảm ứng cầm dọc', () => {
    expect(PORTRAIT_GATE_QUERY).toBe('(orientation: portrait) and (pointer: coarse)');
    expect(isPortraitGateActive(true, true)).toBe(true);
    expect(isPortraitGateActive(true, false)).toBe(false); // cửa sổ máy tính hẹp dọc
    expect(isPortraitGateActive(false, true)).toBe(false); // điện thoại cầm ngang
    expect(isPortraitGateActive(false, false)).toBe(false);
  });

  it('chỉ tạm dừng khi đang đếm nhịp/đang chơi và cổng xoay đang chặn', () => {
    expect(shouldPauseForPortrait(true, true, 'playing')).toBe(true);
    expect(shouldPauseForPortrait(true, true, 'countin')).toBe(true);
    expect(shouldPauseForPortrait(true, false, 'playing')).toBe(false);
    expect(shouldPauseForPortrait(false, true, 'playing')).toBe(false);
    expect(shouldPauseForPortrait(true, true, 'menu')).toBe(false);
    expect(shouldPauseForPortrait(true, true, 'paused')).toBe(false);
    expect(shouldPauseForPortrait(true, true, 'summary')).toBe(false);
    expect(shouldPauseForPortrait(true, true, 'launching')).toBe(false);
  });

  it('đồng hồ hiệu ứng đứng chờ khi đang dọc nên chưa bắt đầu đếm nhịp', () => {
    let remaining = 1600;
    let last = 0;
    // Cầm dọc suốt 5 giây: không trừ một chút nào
    for (let now = 100; now <= 5000; now += 100) {
      const step = advanceGateWait(remaining, now, last, true);
      remaining = step.remainingMs;
      last = step.lastMs;
      expect(step.done).toBe(false);
    }
    expect(remaining).toBe(1600);

    // Xoay ngang: chỉ sau đủ 1600ms ngang (5100 -> 6600) thì mới xong hiệu ứng
    for (let now = 5100; now <= 6600; now += 100) {
      const step = advanceGateWait(remaining, now, last, false);
      remaining = step.remainingMs;
      last = step.lastMs;
      expect(step.done).toBe(now >= 6600);
    }
    expect(remaining).toBeLessThanOrEqual(0);

    // Máy tính hẹp dọc (pointer: fine) không bị chặn: đủ 1600ms là xong
    let fine = advanceGateWait(1600, 1000, 0, false);
    expect(fine.done).toBe(false);
    fine = advanceGateWait(fine.remainingMs, 1600, fine.lastMs, false);
    expect(fine.done).toBe(true);
  });

  it('tạm dừng: đồng hồ bài đóng băng cùng AudioContext; tiếp tục không auto-miss do thời gian dừng', async () => {
    const ctx = new FakeAudioContext();
    const clock = new AudioClock(ctx as unknown as AudioContext);
    const judge = new RhythmJudge(compileChart(sampleChart, 1.0), 1.0);
    const countInMs = sampleChart.countInBeats * 1000; // 60 BPM, 4 phách = 4000ms

    clock.start(-countInMs);
    ctx.advance(countInMs); // hết đếm nhịp, songMs = 0
    expect(clock.getVisualTimeMs()).toBeCloseTo(0, 3);
    expect(judge.collectAutoMisses(clock.getVisualTimeMs())).toHaveLength(0);
    expect(judge.handlePointerDown(0, clock.getVisualTimeMs(), 1)?.judgment).toBe('perfect');

    ctx.advance(1000); // songMs = 1000, nốt thứ 2 ở 2000ms
    expect(clock.getVisualTimeMs()).toBeCloseTo(1000, 3);
    expect(judge.collectAutoMisses(clock.getVisualTimeMs())).toHaveLength(0);

    // Xoay dọc giữa bài: đồng hồ bài + AudioContext dừng cùng nhau
    clock.pause();
    await ctx.suspend();
    ctx.advance(10000); // 10 giây bị dọc (currentTime không chạy khi suspended)
    expect(clock.getVisualTimeMs()).toBeCloseTo(1000, 3);
    expect(judge.collectAutoMisses(clock.getVisualTimeMs())).toHaveLength(0);

    // Tiếp tục: lùi lại đúng 1 chu kỳ đếm nhịp rồi mở cả hai cùng lúc
    const resumeAt = Math.max(0, clock.rawElapsedMs());
    clock.seekTo(resumeAt - countInMs);
    await ctx.resume();
    clock.resume();
    expect(clock.getVisualTimeMs()).toBeCloseTo(-3000, 3);

    // Đếm nhịp lại 3000ms + chạy tiếp 2260ms => songMs = 2260 (vẫn trong cửa sổ +260 của nốt 2000ms)
    ctx.advance(3000 + 2260);
    expect(clock.getVisualTimeMs()).toBeCloseTo(2260, 3);
    expect(judge.collectAutoMisses(clock.getVisualTimeMs())).toHaveLength(0);

    // Quá +260ms mới tính trượt thật (không phải do thời gian tạm dừng)
    ctx.advance(1);
    const misses = judge.collectAutoMisses(clock.getVisualTimeMs());
    expect(misses).toHaveLength(1);
    expect(misses[0].noteIndex).toBe(1);
    expect(judge.missCount).toBe(1);
  });

  it('tạo/resume AudioContext đồng bộ trong cú chạm mở bài, trước mọi await', () => {
    const globalWindow = globalThis as unknown as { window?: unknown };
    const previous = globalWindow.window;
    FakeWebAudioContext.instances = 0;
    globalWindow.window = { AudioContext: FakeWebAudioContext };
    try {
      const synth = new SynthEngine();
      const ctx = synth.prepareForGesture();
      expect(FakeWebAudioContext.instances).toBe(1);
      expect(ctx).toBeInstanceOf(FakeWebAudioContext);
      const fake = ctx as unknown as FakeWebAudioContext;
      expect(fake.resumeCalls).toBe(1);
      expect(fake.state).toBe('running');
      // Gọi lại lần nữa không tạo ctx mới, không resume thừa
      expect(synth.prepareForGesture()).toBe(ctx);
      expect(FakeWebAudioContext.instances).toBe(1);
      expect(fake.resumeCalls).toBe(1);
    } finally {
      globalWindow.window = previous;
    }

    const body = mainSource.slice(mainSource.indexOf('private async startGame('));
    const gestureIdx = body.indexOf('this.synth.prepareForGesture()');
    const awaitIdx = body.indexOf('await ');
    expect(gestureIdx).toBeGreaterThan(-1);
    expect(awaitIdx).toBeGreaterThan(gestureIdx);
    // (1) chỉ hiện màn xoay khi đang dọc cảm ứng; (4) retry bỏ logo
    expect(body).toContain('if (this.isPortraitGateActive())');
    expect(body).toContain('if (!skipLogo)');
    expect(mainSource).toContain('void this.startGame(this.playMode, true);');
  });

  it('tạm dừng khi đang giữ nốt: chốt đạt ngay một lần, tiếp tục không cộng điểm hai lần hay tính miss', async () => {
    const ctx = new FakeAudioContext();
    const clock = new AudioClock(ctx as unknown as AudioContext);
    const judge = new RhythmJudge(compileChart(holdChart, 1.0), 1.0);
    const countInMs = holdChart.countInBeats * 1000; // 4000ms

    clock.start(-countInMs);
    ctx.advance(countInMs); // songMs = 0
    const start = judge.handlePointerDown(0, clock.getVisualTimeMs(), 7);
    expect(start?.isHoldStart).toBe(true);
    expect(start?.judgment).toBe('perfect');
    expect(judge.notes[0].state).toBe('holding');
    expect(judge.notes[0].activePointerId).toBe(7);
    expect(judge.score).toBe(0); // chưa chấm lúc bắt đầu giữ

    ctx.advance(1000); // songMs = 1000, nốt giữ 4000ms mới đạt 25%
    const songAtPause = clock.getVisualTimeMs();
    clock.pause();
    void ctx.suspend();

    // Tạm dừng: nốt đang giữ chuyển thẳng sang 'hit', chỉ chấm 1 lần
    const completed = judge.completeHeldNotesOnPause(songAtPause);
    expect(completed).toHaveLength(1);
    expect(completed[0].judgment).toBe('good');
    expect(judge.notes[0].state).toBe('hit');
    expect(judge.notes[0].activePointerId).toBeUndefined();
    expect(judge.notes[0].holdProgress).toBeCloseTo(0.25, 3);
    expect(judge.score).toBe(70);
    expect(judge.goodCount).toBe(1);
    expect(judge.perfectCount).toBe(0);
    expect(judge.missCount).toBe(0);
    expect(judge.notes[1].state).toBe('pending'); // nốt chưa tới không bị chấm

    // Gọi lặp lúc tạm dừng: không cộng điểm lần 2
    expect(judge.completeHeldNotesOnPause(songAtPause)).toHaveLength(0);
    expect(judge.score).toBe(70);
    expect(judge.goodCount).toBe(1);

    ctx.advance(10000); // 10 giây dọc, AudioContext bị đóng băng
    const resumeAt = Math.max(0, clock.rawElapsedMs());
    clock.seekTo(resumeAt - countInMs);
    void ctx.resume();
    clock.resume();
    expect(clock.getVisualTimeMs()).toBeCloseTo(-3000, 3);

    // Tiếp tục, không có ngón tay chạm tới nốt đã chốt: songMs tiến tới 5500
    ctx.advance(3000 + 5500);
    expect(judge.updateHolds(clock.getVisualTimeMs())).toHaveLength(0);
    expect(judge.collectAutoMisses(clock.getVisualTimeMs())).toHaveLength(0);
    expect(judge.handlePointerUp(0, clock.getVisualTimeMs(), 7)).toBeNull();
    expect(judge.notes[0].state).toBe('hit');
    expect(judge.score).toBe(70);
    expect(judge.goodCount).toBe(1);
    expect(judge.perfectCount).toBe(0);
    expect(judge.missCount).toBe(0);

    // Nốt pending thật sự trượt quá +260ms mới tính miss (không phải nốt đã chốt)
    ctx.advance(761);
    const misses = judge.collectAutoMisses(clock.getVisualTimeMs());
    expect(misses).toHaveLength(1);
    expect(misses[0].noteIndex).toBe(1);
    expect(judge.missCount).toBe(1);
    expect(judge.notes[0].state).toBe('hit');
    expect(judge.score).toBe(70);
  });

  it('tạm dừng khi đã giữ đủ lâu: chốt perfect (100 điểm) đúng một lần', () => {
    const ctx = new FakeAudioContext();
    const clock = new AudioClock(ctx as unknown as AudioContext);
    const judge = new RhythmJudge(compileChart(holdChart, 1.0), 1.0);
    const countInMs = holdChart.countInBeats * 1000;

    clock.start(-countInMs);
    ctx.advance(countInMs);
    expect(judge.handlePointerDown(0, clock.getVisualTimeMs(), 3)?.judgment).toBe('perfect');
    ctx.advance(3500); // ratio = 3500/4000 = 0.875 >= 0.85
    clock.pause();

    const completed = judge.completeHeldNotesOnPause(clock.getVisualTimeMs());
    expect(completed).toHaveLength(1);
    expect(completed[0].judgment).toBe('perfect');
    expect(judge.notes[0].state).toBe('hit');
    expect(judge.notes[0].activePointerId).toBeUndefined();
    expect(judge.score).toBe(100);
    expect(judge.perfectCount).toBe(1);
    expect(judge.goodCount).toBe(0);
    expect(judge.missCount).toBe(0);

    clock.seekTo(Math.max(0, clock.rawElapsedMs()) - countInMs);
    clock.resume();
    expect(judge.updateHolds(5500)).toHaveLength(0);
    expect(judge.collectAutoMisses(5500)).toHaveLength(0);
    expect(judge.notes[0].state).toBe('hit');
    expect(judge.score).toBe(100);
    expect(judge.perfectCount).toBe(1);
    expect(judge.missCount).toBe(0);
  });
});
