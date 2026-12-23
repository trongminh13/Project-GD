import type { AttemptSummary, ChartDefinition, JudgeResult, Judgment, PlayMode, RuntimeNote } from './types';

export const PERFECT_WINDOW_MS = 80;
export const GOOD_WINDOW_MS = 150;
/** Phần trăm giữ nốt trắng tối thiểu để được tính là hoàn thành nốt dài */
export const HOLD_MIN_COMPLETION_RATIO = 0.7;

export function classifyDeltaMs(deltaMs: number): Judgment {
  const abs = Math.abs(deltaMs);
  if (abs <= PERFECT_WINDOW_MS) return 'perfect';
  if (abs <= GOOD_WINDOW_MS) return 'good';
  return 'miss';
}

export class RhythmJudge {
  public notes: RuntimeNote[];
  public combo = 0;
  public maxCombo = 0;
  public perfectCount = 0;
  public goodCount = 0;
  public missCount = 0;
  public score = 0;
  public readonly offsetsMs: number[] = [];
  public consecutiveMisses = 0;

  constructor(notes: RuntimeNote[]) {
    this.notes = notes;
  }

  public get totalNotes(): number {
    return this.notes.length;
  }

  public get maxScore(): number {
    return this.notes.length * 100;
  }

  public get accuracy(): number {
    if (this.notes.length === 0) return 0;
    const weighted = this.perfectCount * 1.0 + this.goodCount * 0.7;
    return Math.round((weighted / this.notes.length) * 1000) / 10;
  }

  public get avgOffsetMs(): number {
    if (this.offsetsMs.length === 0) return 0;
    const sum = this.offsetsMs.reduce((acc, v) => acc + v, 0);
    return Math.round((sum / this.offsetsMs.length) * 10) / 10;
  }

  public get stars(): 1 | 2 | 3 {
    const acc = this.accuracy;
    if (acc >= 85) return 3;
    if (acc >= 60) return 2;
    return 1;
  }

  public get badgeTitle(): string {
    if (this.stars === 3 && this.missCount === 0) return 'Nhịp điệu Vàng';
    if (this.stars === 3) return 'Nghệ sĩ Nhí Xuất sắc';
    if (this.stars === 2) return 'Cảm nhịp Tốt';
    return 'Cố gắng Luyện tập';
  }

  /**
   * Xử lý chạm xuống (pointerdown) tại thời điểm `songTimeMs` ở làn `lane`.
   * Không bao giờ dừng bài chơi (no-fail cho trẻ nhỏ).
   */
  public handlePointerDown(lane: number, songTimeMs: number, pointerId = 0): JudgeResult | null {
    let bestNote: RuntimeNote | null = null;
    let bestAbs = Number.POSITIVE_INFINITY;
    let bestDelta = 0;

    for (const note of this.notes) {
      if (note.state !== 'pending' || note.lane !== lane) continue;
      const delta = songTimeMs - note.timeMs;
      const abs = Math.abs(delta);
      if (abs <= GOOD_WINDOW_MS && abs < bestAbs) {
        bestAbs = abs;
        bestDelta = delta;
        bestNote = note;
      }
    }

    if (!bestNote) {
      return null;
    }

    const judgment = classifyDeltaMs(bestDelta);
    bestNote.offsetMs = Math.round(bestDelta);
    bestNote.headJudgment = judgment;
    this.offsetsMs.push(bestNote.offsetMs);

    if (bestNote.isHold) {
      bestNote.state = 'holding';
      bestNote.activePointerId = pointerId;
      bestNote.holdStartedMs = songTimeMs;
      bestNote.holdProgress = 0;
      this.registerPartialHoldFeedback(judgment);
      return {
        judgment,
        noteIndex: bestNote.index,
        deltaMs: bestNote.offsetMs,
        isHoldStart: true,
        pitch: bestNote.pitch,
        lane: bestNote.lane,
      };
    }

    bestNote.state = 'hit';
    this.applyJudgment(judgment);
    return {
      judgment,
      noteIndex: bestNote.index,
      deltaMs: bestNote.offsetMs,
      isHoldStart: false,
      pitch: bestNote.pitch,
      lane: bestNote.lane,
    };
  }

  /** Cập nhật tiến độ các nốt dài đang giữ. Trả về danh sách nốt vừa hoàn thành. */
  public updateHolds(songTimeMs: number): JudgeResult[] {
    const completed: JudgeResult[] = [];
    for (const note of this.notes) {
      if (note.state !== 'holding') continue;
      const endMs = note.timeMs + note.durationMs;
      const startMs = Math.max(note.timeMs, note.holdStartedMs ?? note.timeMs);
      const totalHold = Math.max(1, endMs - note.timeMs);
      note.holdProgress = Math.max(0, Math.min(1, (songTimeMs - note.timeMs) / totalHold));

      if (songTimeMs >= endMs) {
        const ratio = Math.max(0, (endMs - startMs) / totalHold);
        const finalJudgment: Judgment =
          note.headJudgment === 'perfect' && ratio >= 0.85 ? 'perfect' : 'good';
        note.state = 'hit';
        note.holdProgress = 1;
        note.activePointerId = undefined;
        this.applyJudgment(finalJudgment);
        completed.push({
          judgment: finalJudgment,
          noteIndex: note.index,
          deltaMs: note.offsetMs ?? 0,
          isHoldStart: false,
          pitch: note.pitch,
          lane: note.lane,
        });
      }
    }
    return completed;
  }

  /** Xử lý nhấc tay (pointerup / pointercancel) cho nốt dài. */
  public handlePointerUp(lane: number, songTimeMs: number, pointerId?: number): JudgeResult | null {
    const holding = this.notes.find(
      (n) =>
        n.state === 'holding' &&
        n.lane === lane &&
        (pointerId === undefined || n.activePointerId === pointerId)
    );
    if (!holding) return null;

    const totalHold = Math.max(1, holding.durationMs);
    const heldMs = Math.max(0, songTimeMs - Math.max(holding.timeMs, holding.holdStartedMs ?? holding.timeMs));
    const ratio = heldMs / totalHold;
    holding.activePointerId = undefined;

    if (ratio >= HOLD_MIN_COMPLETION_RATIO) {
      const judgment: Judgment =
        holding.headJudgment === 'perfect' && ratio >= 0.88 ? 'perfect' : 'good';
      holding.state = 'hit';
      holding.holdProgress = Math.min(1, ratio);
      this.applyJudgment(judgment);
      return {
        judgment,
        noteIndex: holding.index,
        deltaMs: holding.offsetMs ?? 0,
        isHoldStart: false,
        pitch: holding.pitch,
        lane: holding.lane,
      };
    }

    // Thả quá sớm -> mất combo, nhưng không dừng bài
    holding.state = 'missed';
    this.applyJudgment('miss');
    return {
      judgment: 'miss',
      noteIndex: holding.index,
      deltaMs: holding.offsetMs ?? 0,
      isHoldStart: false,
      pitch: holding.pitch,
      lane: holding.lane,
    };
  }

  /** Tự động đánh dấu trượt cho các nốt đã rơi quá cửa sổ GOOD mà không được chạm. */
  public collectAutoMisses(songTimeMs: number): JudgeResult[] {
    const missed: JudgeResult[] = [];
    for (const note of this.notes) {
      if (note.state !== 'pending') continue;
      if (songTimeMs - note.timeMs > GOOD_WINDOW_MS) {
        note.state = 'missed';
        this.applyJudgment('miss');
        missed.push({
          judgment: 'miss',
          noteIndex: note.index,
          deltaMs: GOOD_WINDOW_MS,
          isHoldStart: false,
          pitch: note.pitch,
          lane: note.lane,
        });
      }
    }
    return missed;
  }

  public isFinished(songTimeMs: number): boolean {
    const allResolved = this.notes.every((n) => n.state === 'hit' || n.state === 'missed');
    if (!allResolved) return false;
    const lastEnd = this.notes.reduce(
      (max, n) => Math.max(max, n.timeMs + n.durationMs),
      0
    );
    return songTimeMs >= lastEnd + 350;
  }

  public buildSummary(
    chart: ChartDefinition,
    mode: PlayMode,
    durationSeconds: number,
    calibrationOffsetMs: number
  ): AttemptSummary {
    return {
      levelId: chart.id,
      level: chart.level,
      title: chart.title,
      mode,
      accuracy: this.accuracy,
      score: this.score,
      maxScore: this.maxScore,
      maxCombo: this.maxCombo,
      perfectCount: this.perfectCount,
      goodCount: this.goodCount,
      missCount: this.missCount,
      totalNotes: this.totalNotes,
      avgOffsetMs: this.avgOffsetMs,
      offsetsMs: [...this.offsetsMs],
      stars: this.stars,
      badgeTitle: this.badgeTitle,
      durationSeconds: Math.max(1, Math.round(durationSeconds)),
      calibrationOffsetMs: Math.round(calibrationOffsetMs),
    };
  }

  private registerPartialHoldFeedback(_judgment: Judgment): void {
    // Khi bắt đầu giữ nốt dài, giữ nguyên mạch không ngắt combo; chấm chính thức khi giữ xong/nhấc tay.
    this.consecutiveMisses = 0;
  }

  private applyJudgment(judgment: Judgment): void {
    if (judgment === 'perfect') {
      this.perfectCount += 1;
      this.combo += 1;
      this.consecutiveMisses = 0;
      this.score += 100;
    } else if (judgment === 'good') {
      this.goodCount += 1;
      this.combo += 1;
      this.consecutiveMisses = 0;
      this.score += 70;
    } else {
      this.missCount += 1;
      this.combo = 0;
      this.consecutiveMisses += 1;
    }
    if (this.combo > this.maxCombo) {
      this.maxCombo = this.combo;
    }
  }
}
