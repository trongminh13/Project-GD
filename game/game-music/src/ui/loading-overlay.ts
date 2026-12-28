/** Điều khiển trạng thái loading/error tách khỏi bootstrap và DOM (SRP/DIP/ISP). */
export type LoadingPhase = 'loading' | 'error' | 'hidden';

export interface LoadingState {
  readonly phase: LoadingPhase;
  readonly progress: number;
  readonly message: string;
  readonly errorMessage: string | null;
}

export interface LoadingSink extends LoadingState {
  setProgress(pct: number, message: string): void;
  showError(err: unknown): void;
  hide(): void;
}

export interface LoadingController extends LoadingSink {
  subscribe(listener: (state: LoadingState) => void): () => void;
}

export type LoadingBridgeWindow = Window & {
  __loadingFailure?: string;
  __clearLoadingGuard?: () => void;
  FlutterBridge?: { postMessage: (msg: string) => void };
};

const MAX_ERROR_LENGTH = 240;
const FALLBACK_ERROR = 'Không thể khởi tạo trò chơi âm nhạc. Vui lòng thử lại.';

export function normalizeErrorMessage(err: unknown): string {
  const raw =
    err instanceof Error
      ? err.message
      : typeof err === 'string'
        ? err
        : '';
  const clean = raw.trim().replace(/\s+/g, ' ').slice(0, MAX_ERROR_LENGTH);
  return clean || FALLBACK_ERROR;
}

export function readEarlyFailure(win: Window = window): string | null {
  const value = (win as LoadingBridgeWindow).__loadingFailure;
  return typeof value === 'string' && value.trim()
    ? normalizeErrorMessage(value)
    : null;
}

export function createLoadingController(
  initialMessage: string,
  win: Window = window
): LoadingController {
  const early = readEarlyFailure(win);
  let phase: LoadingPhase = early ? 'error' : 'loading';
  let progress = 0;
  let message = initialMessage;
  let errorMessage: string | null = early;
  const listeners = new Set<(state: LoadingState) => void>();

  const snapshot = (): LoadingState => ({
    phase,
    progress,
    message,
    errorMessage,
  });
  const notify = (): void => {
    for (const listener of listeners) listener(snapshot());
  };

  return {
    get phase() {
      return phase;
    },
    get progress() {
      return progress;
    },
    get message() {
      return message;
    },
    get errorMessage() {
      return errorMessage;
    },
    setProgress(pct, msg) {
      if (phase !== 'loading') return;
      progress = Math.max(0, Math.min(100, Math.round(pct)));
      message = msg;
      notify();
    },
    showError(err) {
      phase = 'error';
      errorMessage = normalizeErrorMessage(err);
      notify();
    },
    hide() {
      if (phase === 'error') return;
      phase = 'hidden';
      notify();
    },
    subscribe(listener) {
      listeners.add(listener);
      listener(snapshot());
      return () => {
        listeners.delete(listener);
      };
    },
  };
}

/** Ưu tiên kênh FlutterBridge; nếu nhúng iframe thì gửi qua parent. */
export function sendBridgeEvent(
  event: Record<string, unknown>,
  win: Window = window
): void {
  const w = win as LoadingBridgeWindow;
  if (w.FlutterBridge?.postMessage) {
    w.FlutterBridge.postMessage(JSON.stringify(event));
    return;
  }
  if (w.parent && w.parent !== w) {
    w.parent.postMessage(event, '*');
  }
}

export interface LoadingViewOptions {
  retry?: () => void;
  exit?: () => void;
}

export function attachLoadingView(
  controller: LoadingController,
  root: HTMLElement,
  options: LoadingViewOptions = {},
  win: Window = window
): () => void {
  const fill = root.querySelector<HTMLElement>('[data-loading-fill]');
  const sub = root.querySelector<HTMLElement>('[data-loading-sub]');
  const errorText = root.querySelector<HTMLElement>('[data-error-message]');
  const retryBtn = root.querySelector<HTMLButtonElement>('[data-retry]');
  const exitBtn = root.querySelector<HTMLButtonElement>('[data-exit]');

  const render = (state: LoadingState): void => {
    root.classList.toggle('has-error', state.phase === 'error');
    root.classList.toggle('hidden', state.phase === 'hidden');
    root.setAttribute('aria-hidden', state.phase === 'hidden' ? 'true' : 'false');
    if (fill) fill.style.transform = `scaleX(${state.progress / 100})`;
    if (sub) sub.textContent = state.message;
    if (errorText && state.errorMessage) errorText.textContent = state.errorMessage;
  };

  // Khi bundle đã chạy, adapter tiếp quản nút từ inline guard để tránh gọi trùng
  const clearGuard = (win as LoadingBridgeWindow).__clearLoadingGuard;
  if (typeof clearGuard === 'function') clearGuard();

  const onRetry = (): void => (options.retry ?? (() => win.location.reload()))();
  const onExit = (): void =>
    (options.exit ?? (() => sendBridgeEvent({ type: 'exit' }, win)))();
  retryBtn?.addEventListener('click', onRetry);
  exitBtn?.addEventListener('click', onExit);
  const unsubscribe = controller.subscribe(render);

  return () => {
    unsubscribe();
    retryBtn?.removeEventListener('click', onRetry);
    exitBtn?.removeEventListener('click', onExit);
  };
}
