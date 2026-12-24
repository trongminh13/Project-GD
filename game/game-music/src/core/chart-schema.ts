import type { ChartDefinition, ChartNote, RuntimeNote } from './types';

export interface ChartValidationResult {
  valid: boolean;
  errors: string[];
}

const VALID_PITCH_RE = /^[A-G](#|b)?[2-7]$/;

export function validateChart(raw: unknown): ChartValidationResult {
  const errors: string[] = [];
  if (!raw || typeof raw !== 'object') {
    return { valid: false, errors: ['Chart phải là một object JSON.'] };
  }
  const c = raw as Partial<ChartDefinition>;
  if (!c.id || typeof c.id !== 'string') errors.push('Thiếu id bài nhạc.');
  if (typeof c.level !== 'number' || c.level < 1) errors.push('level phải >= 1.');
  if (!c.title || typeof c.title !== 'string') errors.push('Thiếu title.');
  if (typeof c.bpm !== 'number' || c.bpm < 30 || c.bpm > 200) {
    errors.push('bpm phải nằm trong khoảng 30..200.');
  }
  if (
    !Array.isArray(c.timeSignature) ||
    c.timeSignature.length !== 2 ||
    c.timeSignature[0] < 2 ||
    c.timeSignature[1] <= 0
  ) {
    errors.push('timeSignature không hợp lệ.');
  }
  if (c.lanes !== 1 && c.lanes !== 2) {
    errors.push('lanes chỉ hỗ trợ 1 hoặc 2.');
  }
  if (typeof c.countInBeats !== 'number' || c.countInBeats < 0) {
    errors.push('countInBeats phải >= 0.');
  }
  if (!Array.isArray(c.notes) || c.notes.length === 0) {
    errors.push('notes phải là mảng không rỗng.');
  } else {
    const laneEndBeat = new Map<number, number>();
    const sorted = [...c.notes].sort((a, b) => a.beat - b.beat || a.lane - b.lane);
    for (let i = 0; i < sorted.length; i++) {
      const n = sorted[i] as Partial<ChartNote>;
      if (typeof n.beat !== 'number' || n.beat < 0) {
        errors.push(`note[${i}]: beat không hợp lệ.`);
        continue;
      }
      if (typeof n.lane !== 'number' || (c.lanes !== undefined && (n.lane < 0 || n.lane >= c.lanes))) {
        errors.push(`note[${i}]: lane vượt phạm vi.`);
      }
      if (typeof n.duration !== 'number' || n.duration <= 0) {
        errors.push(`note[${i}]: duration phải > 0.`);
        continue;
      }
      if (!n.pitch || !VALID_PITCH_RE.test(n.pitch)) {
        errors.push(`note[${i}]: pitch "${String(n.pitch)}" không hợp lệ.`);
      }
      if (typeof n.lane === 'number') {
        const prevEnd = laneEndBeat.get(n.lane);
        if (prevEnd !== undefined && n.beat < prevEnd - 1e-6) {
          errors.push(`note[${i}]: bị chồng lấn trên làn ${n.lane} (beat ${n.beat} < ${prevEnd}).`);
        }
        laneEndBeat.set(n.lane, n.beat + n.duration);
      }
    }
  }

  return { valid: errors.length === 0, errors };
}

/**
 * Biên dịch JSON chart sang danh sách RuntimeNote tính theo mili-giây
 * dựa trên BPM và hệ số tốc độ (1.0 = bình thường, 0.5 = luyện chậm).
 */
export function compileChart(chart: ChartDefinition, speedMultiplier = 1.0): RuntimeNote[] {
  const safeSpeed = speedMultiplier > 0 ? speedMultiplier : 1.0;
  const effectiveBpm = chart.bpm * safeSpeed;
  const msPerBeat = 60_000 / effectiveBpm;

  return [...chart.notes]
    .sort((a, b) => a.beat - b.beat || a.lane - b.lane)
    .map((n, index) => ({
      ...n,
      index,
      timeMs: n.beat * msPerBeat,
      durationMs: n.duration * msPerBeat,
      isHold: n.duration >= 1.5,
      state: 'pending',
      holdProgress: 0,
    }));
}

export function msPerBeatOf(chart: ChartDefinition, speedMultiplier = 1.0): number {
  const safeSpeed = speedMultiplier > 0 ? speedMultiplier : 1.0;
  return 60_000 / (chart.bpm * safeSpeed);
}

export function pitchToFrequency(pitch: string): number {
  const match = /^([A-G])(#|b)?([2-7])$/.exec(pitch);
  if (!match) return 440;
  const [, note, accidental, octStr] = match;
  const semitoneBase: Record<string, number> = {
    C: 0,
    D: 2,
    E: 4,
    F: 5,
    G: 7,
    A: 9,
    B: 11,
  };
  let semi = semitoneBase[note];
  if (accidental === '#') semi += 1;
  if (accidental === 'b') semi -= 1;
  const octave = Number(octStr);
  const midi = (octave + 1) * 12 + semi;
  return 440 * Math.pow(2, (midi - 69) / 12);
}
