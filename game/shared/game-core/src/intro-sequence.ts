export interface OrientationGateOptions {
  rotateEl: HTMLElement;
  portraitQuery?: string;
  landscapeQuery?: string;
}

export interface OrientationGate {
  isActive(): boolean;
  show(): void;
  hide(): void;
  matchesLandscape(): boolean;
  onChange(cb: (active: boolean) => void): () => void;
  lockLandscape(): Promise<void>;
  unlock(): void;
  dispose(): void;
}

export interface LogoIntroOptions {
  logoEl: HTMLElement;
  inMs?: number;
  holdMs?: number;
  outMs?: number;
  settleMs?: number;
  skipLabel?: string;
  allowSkip?: boolean;
  reducedMotion?: () => boolean;
}

export interface LogoIntro {
  play(runToken: object): Promise<boolean>;
  cancel(): void;
  dispose(): void;
}

export interface IntroSequenceOptions {
  gate: OrientationGate;
  logo: LogoIntro;
  oncePerSessionKey?: string;
  storage?: Pick<Storage, 'getItem' | 'setItem'> | null;
  canPlay?: () => boolean;
}

export interface IntroSequence {
  playEntryOnce(): Promise<boolean>;
  playLaunch(): Promise<boolean>;
  cancel(): void;
  hasPlayedEntry(): boolean;
  dispose(): void;
}

const DEFAULT_PORTRAIT_QUERY = '(orientation: portrait) and (max-aspect-ratio: 1/1)';
const DEFAULT_LANDSCAPE_QUERY = '(min-aspect-ratio: 1/1)';

function safeMatch(query: string): boolean {
  if (typeof window === 'undefined' || typeof window.matchMedia !== 'function') return false;
  return window.matchMedia(query).matches;
}

function wait(ms: number): Promise<void> {
  return new Promise((resolve) => window.setTimeout(resolve, ms));
}

export function createOrientationGate(options: OrientationGateOptions): OrientationGate {
  const portraitQuery = options.portraitQuery ?? DEFAULT_PORTRAIT_QUERY;
  const landscapeQuery = options.landscapeQuery ?? DEFAULT_LANDSCAPE_QUERY;
  const listeners = new Set<(active: boolean) => void>();
  let disposed = false;

  const notify = (): void => {
    const active = safeMatch(portraitQuery);
    for (const cb of listeners) cb(active);
  };

  const mql = typeof window !== 'undefined' && typeof window.matchMedia === 'function'
    ? window.matchMedia(portraitQuery)
    : null;
  const onMql = () => notify();
  mql?.addEventListener?.('change', onMql);

  return {
    isActive: () => safeMatch(portraitQuery),
    show: () => { options.rotateEl.classList.add('on'); },
    hide: () => { options.rotateEl.classList.remove('on'); },
    matchesLandscape: () => safeMatch(landscapeQuery),
    onChange(cb) {
      listeners.add(cb);
      return () => listeners.delete(cb);
    },
    async lockLandscape() {
      if (disposed) return;
      const orientation = (screen as Screen & { orientation?: { lock?: (o: string) => Promise<void> } }).orientation;
      if (!orientation?.lock) return;
      try {
        await orientation.lock('landscape');
      } catch {
        // Best-effort: unsupported browsers/devices.
      }
    },
    unlock() {
      const orientation = (screen as Screen & { orientation?: { unlock?: () => void } }).orientation;
      try {
        orientation?.unlock?.();
      } catch {
        // Best-effort.
      }
    },
    dispose() {
      disposed = true;
      listeners.clear();
      mql?.removeEventListener?.('change', onMql);
    },
  };
}

export function createLogoIntro(options: LogoIntroOptions): LogoIntro {
  const inMs = options.inMs ?? 500;
  const holdMs = options.holdMs ?? 500;
  const outMs = options.outMs ?? 350;
  const settleMs = options.settleMs ?? 150;
  const allowSkip = options.allowSkip ?? true;
  const isReduced = options.reducedMotion ?? (() => safeMatch('(prefers-reduced-motion: reduce)'));
  let activeToken: object | null = null;
  let skipResolve: (() => void) | null = null;

  const logoEl = options.logoEl;
  let skipBtn: HTMLButtonElement | null = null;

  const cleanupSkip = (): void => {
    if (skipBtn) {
      skipBtn.removeEventListener('click', onSkip);
      skipBtn.remove();
      skipBtn = null;
    }
    logoEl.removeEventListener('click', onSkip);
    window.removeEventListener('keydown', onKey);
    skipResolve = null;
  };

  const finish = (): void => {
    logoEl.classList.remove('on', 'in', 'out');
    cleanupSkip();
  };

  const onSkip = (e?: Event): void => {
    e?.preventDefault?.();
    skipResolve?.();
  };

  const onKey = (e: KeyboardEvent): void => {
    if (e.key === 'Escape' || e.key === 'Enter' || e.key === ' ') onSkip(e);
  };

  const waitOrSkip = (ms: number, token: object): Promise<boolean> => {
    if (activeToken !== token) return Promise.resolve(false);
    if (isReduced() || ms <= 0) return Promise.resolve(activeToken === token);
    return new Promise<boolean>((resolve) => {
      let done = false;
      const timer = window.setTimeout(() => {
        if (done) return;
        done = true;
        skipResolve = null;
        resolve(activeToken === token);
      }, ms);
      skipResolve = () => {
        if (done) return;
        done = true;
        window.clearTimeout(timer);
        skipResolve = null;
        resolve(activeToken === token);
      };
    });
  };

  return {
    async play(runToken: object): Promise<boolean> {
      activeToken = runToken;
      logoEl.classList.add('on');

      if (allowSkip) {
        skipBtn = document.createElement('button');
        skipBtn.type = 'button';
        skipBtn.className = 'gm-logo-skip';
        skipBtn.textContent = options.skipLabel ?? 'Bỏ qua';
        skipBtn.addEventListener('click', onSkip);
        logoEl.appendChild(skipBtn);
        logoEl.addEventListener('click', onSkip);
        window.addEventListener('keydown', onKey);
      }

      if (isReduced()) {
        finish();
        return activeToken === runToken;
      }

      await waitOrSkip(60, runToken);
      if (activeToken !== runToken) { finish(); return false; }
      logoEl.classList.add('in');
      if (!await waitOrSkip(inMs + holdMs, runToken)) { finish(); return false; }
      logoEl.classList.replace('in', 'out');
      if (!await waitOrSkip(outMs, runToken)) { finish(); return false; }
      finish();
      if (settleMs > 0) await wait(settleMs);
      return activeToken === runToken;
    },
    cancel() {
      activeToken = null;
      skipResolve?.();
      finish();
    },
    dispose() {
      activeToken = null;
      skipResolve?.();
      finish();
    },
  };
}

export function createIntroSequence(options: IntroSequenceOptions): IntroSequence {
  let playedEntry = false;
  let runToken: object | null = null;
  const storage = options.storage ?? (typeof window !== 'undefined' ? window.sessionStorage : null);
  const key = options.oncePerSessionKey;

  const hasStored = (): boolean => {
    if (!key || !storage) return false;
    try { return storage.getItem(key) === '1'; } catch { return false; }
  };
  const markStored = (): void => {
    if (!key || !storage) return;
    try { storage.setItem(key, '1'); } catch { /* ignore */ }
  };

  const gateBlocks = (): boolean => options.gate.isActive();
  const canPlayEntry = (): boolean => (options.canPlay ? options.canPlay() : true) && !gateBlocks();
  const canPlayLaunch = (): boolean => !gateBlocks();

  const play = async (markEntry: boolean): Promise<boolean> => {
    if (markEntry ? !canPlayEntry() : !canPlayLaunch()) return false;
    const token = {};
    runToken = token;
    const ok = await options.logo.play(token);
    if (ok && runToken === token) {
      if (markEntry) { playedEntry = true; markStored(); }
      return true;
    }
    return false;
  };

  return {
    async playEntryOnce() {
      if (playedEntry || hasStored()) { playedEntry = true; return false; }
      return play(true);
    },
    async playLaunch() {
      return play(false);
    },
    cancel() {
      runToken = null;
      options.logo.cancel();
    },
    hasPlayedEntry() {
      return playedEntry || hasStored();
    },
    dispose() {
      runToken = null;
      options.logo.dispose();
      options.gate.dispose();
    },
  };
}
