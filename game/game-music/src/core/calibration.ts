export const CALIBRATION_STORAGE_KEY = 'daiviet_music_rhythm_calibration_ms';
export const CALIBRATION_TAPS_REQUIRED = 8;
export const CALIBRATION_MIN_MS = -300;
export const CALIBRATION_MAX_MS = 450;

/**
 * Tính độ lệch âm thanh trung bình từ mảng các độ lệch (ms) thu được khi gõ 8 nhịp.
 * Tự động loại bỏ outlier cực đoan (> 350ms so với median) và giới hạn trong [-300, 450] ms.
 */
export function computeCalibrationOffsetMs(rawOffsetsMs: number[]): number {
  if (rawOffsetsMs.length === 0) return 0;

  const sorted = [...rawOffsetsMs].sort((a, b) => a - b);
  const mid = Math.floor(sorted.length / 2);
  const median =
    sorted.length % 2 === 1 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;

  const filtered = sorted.filter((v) => Math.abs(v - median) <= 220);
  const base = filtered.length >= 3 ? filtered : sorted;
  const mean = base.reduce((acc, v) => acc + v, 0) / base.length;
  const clamped = Math.max(CALIBRATION_MIN_MS, Math.min(CALIBRATION_MAX_MS, mean));
  return Math.round(clamped);
}

export function loadSavedCalibrationMs(): number {
  try {
    const raw = localStorage.getItem(CALIBRATION_STORAGE_KEY);
    if (!raw) return 0;
    const val = Number(raw);
    if (!Number.isFinite(val)) return 0;
    return Math.max(CALIBRATION_MIN_MS, Math.min(CALIBRATION_MAX_MS, Math.round(val)));
  } catch {
    return 0;
  }
}

export function saveCalibrationMs(offsetMs: number): number {
  const clamped = Math.max(
    CALIBRATION_MIN_MS,
    Math.min(CALIBRATION_MAX_MS, Math.round(offsetMs))
  );
  try {
    localStorage.setItem(CALIBRATION_STORAGE_KEY, String(clamped));
  } catch {
    // Bỏ qua nếu trình duyệt chặn localStorage
  }
  return clamped;
}
