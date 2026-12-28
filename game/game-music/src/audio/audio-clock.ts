/**
 * Đồng hồ chính của game Âm nhạc — lấy trực tiếp từ `AudioContext.currentTime`,
 * không dựa vào `requestAnimationFrame` delta để tránh lệch hình/tiếng dần theo thời gian.
 */
export class AudioClock {
  private ctx: AudioContext;
  private startCtxTimeSec = 0;
  private pausedElapsedMs = 0;
  private running = false;
  private calibrationOffsetMs = 0;

  constructor(ctx: AudioContext) {
    this.ctx = ctx;
  }

  public setCalibrationOffsetMs(offsetMs: number): void {
    this.calibrationOffsetMs = offsetMs;
  }

  public getCalibrationOffsetMs(): number {
    return this.calibrationOffsetMs;
  }

  public get isRunning(): boolean {
    return this.running;
  }

  public start(initialOffsetMs = 0): void {
    this.pausedElapsedMs = initialOffsetMs;
    this.startCtxTimeSec = this.ctx.currentTime;
    this.running = true;
  }

  public pause(): void {
    if (!this.running) return;
    this.pausedElapsedMs = this.rawElapsedMs();
    this.running = false;
  }

  public resume(): void {
    if (this.running) return;
    this.startCtxTimeSec = this.ctx.currentTime;
    this.running = true;
  }

  public seekTo(ms: number): void {
    this.pausedElapsedMs = ms;
    if (this.running) {
      this.startCtxTimeSec = this.ctx.currentTime;
    }
  }

  /** Thời gian thô (chưa trừ bù độ trễ Bluetooth/tai nghe) */
  public rawElapsedMs(): number {
    if (!this.running) return this.pausedElapsedMs;
    return this.pausedElapsedMs + (this.ctx.currentTime - this.startCtxTimeSec) * 1000;
  }

  /** Thời gian bài nhạc dùng để chấm điểm (đã bù calibrationOffsetMs) */
  public getJudgedTimeMs(): number {
    return this.rawElapsedMs() - this.calibrationOffsetMs;
  }

  /** Thời gian audio dùng để vẽ ô rơi (khớp đúng vạch với thời điểm người nghe thấy nốt) */
  public getVisualTimeMs(): number {
    return this.getJudgedTimeMs();
  }
}
