/** Điều khiển trạng thái loading/error tách khỏi bootstrap và DOM (SRP/DIP/ISP). */
export type LoadingPhase = 'loading' | 'error' | 'hidden';

export interface LoadingSink {
  readonly phase: LoadingPhase;
  readonly progress: number;
  readonly message: string;
  readonly errorMessage: string | null;
  setProgress(pct: number, message: string): void;
  showError(message: string): void;
  hide(): void;
}

export interface LoadingController extends LoadingSink {
  subscribe(listener: (sink: LoadingSink) => void): () => void;
}

export interface LoadingBridgeWindow extends Window {
  __loadingFailure?: string;
  FlutterBridge?: { postMessage: (msg: string) => void };
  parent?: { postMessage: (msg: unknown, targetOrigin: string) => void } | Window;
}

const MAX_ERROR_LENGTH = 240;
const FALLBACK_ERROR = 'Không thể khởi tạo phòng thí nghiệm. Vui lòng thử lại.';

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
  const listeners = new Set<(sink: LoadingSink) => void>();

  const snapshot = (): LoadingSink => ({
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
    showError(msg) {
      phase = 'error';
      errorMessage = normalizeErrorMessage(msg);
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

  const render = (sink: LoadingSink): void => {
    root.classList.toggle('has-error', sink.phase === 'error');
    root.classList.toggle('hidden', sink.phase === 'hidden');
    root.setAttribute('aria-hidden', sink.phase === 'hidden' ? 'true' : 'false');
    if (fill) fill.style.width = `${sink.progress}%`;
    if (sub) sub.textContent = sink.message;
    if (errorText && sink.errorMessage) errorText.textContent = sink.errorMessage;
  };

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
