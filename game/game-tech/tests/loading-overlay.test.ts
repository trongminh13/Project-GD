import { describe, expect, it, vi } from 'vitest';
import {
  attachLoadingView,
  createLoadingController,
  normalizeErrorMessage,
  sendBridgeEvent,
  type LoadingBridgeWindow,
} from '../src/ui/loading-overlay';

const fakeWin = (extra: Partial<LoadingBridgeWindow> = {}): Window => {
  const win = { ...extra } as LoadingBridgeWindow;
  win.parent = win;
  return win as Window;
};

describe('loading-overlay controller', () => {
  it('starts in loading phase and clamps progress to 0..100', () => {
    const c = createLoadingController('Đang khởi tạo...', fakeWin());
    expect(c.phase).toBe('loading');
    expect(c.progress).toBe(0);
    expect(c.message).toBe('Đang khởi tạo...');

    c.setProgress(-20, 'Thấp');
    expect(c.progress).toBe(0);
    c.setProgress(45.6, 'Nạp mô hình');
    expect(c.progress).toBe(46);
    expect(c.message).toBe('Nạp mô hình');
    c.setProgress(180, 'Xong');
    expect(c.progress).toBe(100);
  });

  it('enters error with normalized message and never hides an error state', () => {
    const c = createLoadingController('Đang khởi tạo...', fakeWin());
    c.showError(new Error('  WebGL   không  khả dụng  '));
    expect(c.phase).toBe('error');
    expect(c.errorMessage).toBe('WebGL không khả dụng');
    c.setProgress(100, 'Sẵn sàng!');
    expect(c.progress).toBe(0);
    c.hide();
    expect(c.phase).toBe('error');
  });

  it('uses a friendly fallback when the error is empty or non-string', () => {
    expect(normalizeErrorMessage(null)).toBe(
      'Không thể khởi tạo trò chơi. Vui lòng thử lại.'
    );
    expect(normalizeErrorMessage('x'.repeat(500)).length).toBe(240);
  });

  it('hides after success and stops progress updates', () => {
    const listener = vi.fn();
    const c = createLoadingController('Đang khởi tạo...', fakeWin());
    const unsub = c.subscribe(listener);
    expect(listener).toHaveBeenCalledTimes(1);
    c.setProgress(100, 'Sẵn sàng!');
    c.hide();
    expect(c.phase).toBe('hidden');
    c.setProgress(20, 'Không đổi');
    expect(c.progress).toBe(100);
    unsub();
    c.showError('Lỗi sau khi ẩn');
    expect(listener).toHaveBeenCalledTimes(3);
  });

  it('starts in error when an early inline guard recorded a failure', () => {
    const win = fakeWin({ __loadingFailure: 'Không tải được bundle' } as Partial<LoadingBridgeWindow>);
    const c = createLoadingController('Đang khởi tạo...', win);
    expect(c.phase).toBe('error');
    expect(c.errorMessage).toBe('Không tải được bundle');
  });
});

describe('loading-overlay bridge and DOM adapter', () => {
  it('prefers FlutterBridge and only falls back to parent when embedded', () => {
    const flutterPost = vi.fn();
    const parentPost = vi.fn();
    const embedded = {
      FlutterBridge: { postMessage: flutterPost },
      parent: { postMessage: parentPost },
    } as unknown as Window;
    sendBridgeEvent({ type: 'exit' }, embedded);
    expect(JSON.parse(flutterPost.mock.calls[0][0])).toEqual({ type: 'exit' });
    expect(parentPost).not.toHaveBeenCalled();

    const iframeOnly = { parent: { postMessage: parentPost } } as unknown as Window;
    (iframeOnly as LoadingBridgeWindow).parent = { postMessage: parentPost };
    iframeOnly.parent = iframeOnly;
    sendBridgeEvent({ type: 'exit' }, iframeOnly);
    expect(parentPost).not.toHaveBeenCalled();

    const realParent = { postMessage: parentPost };
    const child = { parent: realParent } as unknown as Window;
    sendBridgeEvent({ type: 'exit' }, child);
    expect(parentPost).toHaveBeenCalledWith({ type: 'exit' }, '*');
  });

  it('renders state classes and wires retry/exit buttons', () => {
    const classes = new Set<string>();
    const listeners = new Map<string, () => void>();
    const makeEl = () => ({
      style: { width: '' },
      textContent: '',
      classList: {
        toggle: (name: string, on: boolean) => (on ? classes.add(name) : classes.delete(name)),
      },
      setAttribute: vi.fn(),
      addEventListener: (type: string, fn: () => void) => listeners.set(type, fn),
      removeEventListener: vi.fn(),
    });
    const fill = makeEl();
    const sub = makeEl();
    const errorText = makeEl();
    const retry = makeEl();
    const exit = makeEl();
    const root = {
      classList: {
        toggle: (name: string, on: boolean) => (on ? classes.add(name) : classes.delete(name)),
      },
      setAttribute: vi.fn(),
      querySelector: (selector: string) =>
        ({
          '[data-loading-fill]': fill,
          '[data-loading-sub]': sub,
          '[data-error-message]': errorText,
          '[data-retry]': retry,
          '[data-exit]': exit,
        })[selector] ?? null,
    } as unknown as HTMLElement;

    const onRetry = vi.fn();
    const onExit = vi.fn();
    const c = createLoadingController('Khởi tạo...', fakeWin());
    attachLoadingView(c, root, { retry: onRetry, exit: onExit }, fakeWin());
    expect(classes.has('has-error')).toBe(false);

    c.setProgress(65, 'Dựng phòng học...');
    expect(fill.style.width).toBe('65%');
    expect(sub.textContent).toBe('Dựng phòng học...');

    c.showError('Lỗi WebGL');
    expect(classes.has('has-error')).toBe(true);
    expect(errorText.textContent).toBe('Lỗi WebGL');
    listeners.get('click')!;
    (retry.addEventListener as ReturnType<typeof vi.fn>).mock.calls.length;

    const clickHandlers = new Map<string, () => void>();
    for (const [name, el] of [['retry', retry], ['exit', exit]] as const) {
      el.addEventListener = ((type: string, fn: () => void) => {
        clickHandlers.set(name, fn);
      }) as typeof el.addEventListener;
    }
    attachLoadingView(c, root, { retry: onRetry, exit: onExit }, fakeWin());
    clickHandlers.get('retry')!();
    clickHandlers.get('exit')!();
    expect(onRetry).toHaveBeenCalledTimes(1);
    expect(onExit).toHaveBeenCalledTimes(1);

    c.hide();
    expect(c.phase).toBe('error');
    expect(classes.has('hidden')).toBe(false);
  });
});
