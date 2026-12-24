export type Judgment = 'perfect' | 'good' | 'miss';

export type PlayMode = 'normal' | 'slow' | 'preview';

export type MascotMood = 'idle' | 'clap' | 'happy' | 'jump' | 'sad' | 'celebrate';

export type HapticLevel = 'light' | 'medium' | 'success';

export interface ChartNote {
  /** Phách bắt đầu (tính từ 0 sau countInBeats) */
  beat: number;
  /** Chỉ số làn (0 hoặc 1) */
  lane: number;
  /** Độ dài theo phách: 0.5 móc đơn, 1 nốt đen, 2 nốt trắng */
  duration: number;
  /** Tên cao độ chuẩn khoa học, ví dụ C4, D4, E4, G4, A4 */
  pitch: string;
  /** Nhãn lời/tên nốt ngắn để hiển thị trên ô rơi (tùy chọn) */
  label?: string;
}

export interface ChartDefinition {
  id: string;
  level: number;
  title: string;
  subtitle: string;
  songOrigin: string;
  bpm: number;
  timeSignature: [number, number];
  lanes: 1 | 2;
  countInBeats: number;
  notes: ChartNote[];
}

export interface RuntimeNote extends ChartNote {
  index: number;
  /** Thời điểm bắt đầu (ms) tính theo tốc độ hiện tại (đã nhân hệ số slow nếu có) */
  timeMs: number;
  /** Độ dài (ms) tính theo tốc độ hiện tại */
  durationMs: number;
  /** Là nốt kéo dài (trường độ >= 1.5 phách, ví dụ nốt trắng 2 phách) */
  isHold: boolean;
  /** Trạng thái xử lý */
  state: 'pending' | 'holding' | 'hit' | 'missed';
  /** Đánh giá ở thời điểm chạm đầu nốt */
  headJudgment?: Judgment;
  /** Độ lệch ms (dương = muộn, âm = sớm) */
  offsetMs?: number;
  /** Con trỏ đang giữ nốt dài */
  activePointerId?: number;
  /** Thời điểm bắt đầu giữ nốt (ms theo đồng hồ nhạc) */
  holdStartedMs?: number;
  /** Tiến độ giữ nốt [0..1] */
  holdProgress: number;
  /** Màu hiển thị cố định của nốt trong suốt bài (#3ea8ff | #ff4d6d | #a86bff) */
  color?: string;
}

export interface JudgeResult {
  judgment: Judgment;
  noteIndex: number;
  deltaMs: number;
  isHoldStart: boolean;
  pitch: string;
  lane: number;
}

export interface AttemptSummary {
  levelId: string;
  level: number;
  title: string;
  mode: PlayMode;
  accuracy: number;
  score: number;
  maxScore: number;
  maxCombo: number;
  perfectCount: number;
  goodCount: number;
  missCount: number;
  totalNotes: number;
  avgOffsetMs: number;
  offsetsMs: number[];
  stars: 1 | 2 | 3;
  badgeTitle: string;
  durationSeconds: number;
  calibrationOffsetMs: number;
}
