/**
 * Shared page lifecycle helper for WebView and Web iframe games.
 * Pure TypeScript / DOM (0% Three.js), compatible with TypeScript 5.8+.
 *
 * Uses only `visibilitychange`, `pagehide`, and `pageshow`:
 * - Intentionally omits `beforeunload` (unreliable on mobile and can block BFCache).
 * - `pagehide` with `persisted = true` only pauses (does NOT unload).
 * - `onUnload` runs only when `pagehide` fires with `persisted = false`.
 * - `onResume` only signals that the page became visible/active again; each game
 *   decides whether to stay paused or resume gameplay (e.g. rhythm games must NOT
 *   auto-resume notes on return).
 */

export interface LifecycleDocumentLike {
  hidden?: boolean;
  visibilityState?: string;
  addEventListener: (type: string, listener: (ev: Event) => void) => void;
  removeEventListener: (type: string, listener: (ev: Event) => void) => void;
}

export interface LifecycleWindowLike {
  addEventListener: (type: string, listener: (ev: Event) => void) => void;
  removeEventListener: (type: string, listener: (ev: Event) => void) => void;
}

export interface LifecycleOptions {
  doc?: LifecycleDocumentLike;
  win?: LifecycleWindowLike;
  onPause?: () => void;
  onResume?: () => void;
  onUnload?: () => void;
}

export interface LifecycleBinding {
  isPaused(): boolean;
  dispose(): void;
}

function isDocumentHidden(doc: LifecycleDocumentLike | undefined): boolean {
  if (!doc) return false;
  if (doc.visibilityState !== undefined) {
    return doc.visibilityState === 'hidden';
  }
  return Boolean(doc.hidden);
}

export function bindLifecycle(options: LifecycleOptions): LifecycleBinding {
  const doc =
    options.doc ??
    (typeof document !== 'undefined'
      ? (document as unknown as LifecycleDocumentLike)
      : undefined);
  const win =
    options.win ??
    (typeof window !== 'undefined'
      ? (window as unknown as LifecycleWindowLike)
      : undefined);

  let paused = isDocumentHidden(doc);
  let unloaded = false;
  let disposed = false;

  const pauseOnce = (): void => {
    if (paused) return;
    paused = true;
    options.onPause?.();
  };

  const resumeOnce = (): void => {
    if (!paused) return;
    paused = false;
    unloaded = false;
    options.onResume?.();
  };

  const onVisibilityChange = (): void => {
    if (disposed) return;
    if (isDocumentHidden(doc)) {
      pauseOnce();
    } else {
      resumeOnce();
    }
  };

  const onPageHide = (ev: Event): void => {
    if (disposed) return;
    pauseOnce();
    const persisted = Boolean((ev as Partial<PageTransitionEvent>).persisted);
    if (!persisted && !unloaded) {
      unloaded = true;
      options.onUnload?.();
    }
  };

  const onPageShow = (): void => {
    if (disposed) return;
    if (!isDocumentHidden(doc)) {
      resumeOnce();
    }
  };

  doc?.addEventListener('visibilitychange', onVisibilityChange);
  win?.addEventListener('pagehide', onPageHide);
  win?.addEventListener('pageshow', onPageShow);

  return {
    isPaused(): boolean {
      return paused;
    },
    dispose(): void {
      if (disposed) return;
      disposed = true;
      doc?.removeEventListener('visibilitychange', onVisibilityChange);
      win?.removeEventListener('pagehide', onPageHide);
      win?.removeEventListener('pageshow', onPageShow);
    },
  };
}
