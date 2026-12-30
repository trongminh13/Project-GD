import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { createIntroSequence, createLogoIntro, createOrientationGate } from '../../shared/game-core/src/intro-sequence';

class FakeClassList {
  private s = new Set<string>();
  add(...n: string[]) { n.forEach((x) => this.s.add(x)); }
  remove(...n: string[]) { n.forEach((x) => this.s.delete(x)); }
  contains(n: string) { return this.s.has(n); }
  toggle(n: string, force?: boolean) {
    const on = force ?? !this.s.has(n);
    if (on) this.s.add(n); else this.s.delete(n);
    return on;
  }
  replace(a: string, b: string) { if (this.s.has(a)) { this.s.delete(a); this.s.add(b); return true; } return false; }
}

function fakeEl() {
  return {
    classList: new FakeClassList(),
    addEventListener: vi.fn(),
    removeEventListener: vi.fn(),
    appendChild: vi.fn(),
    remove: vi.fn(),
    textContent: '',
    type: '',
    className: '',
  } as unknown as HTMLElement;
}

describe('intro-sequence (shared)', () => {
  beforeEach(() => {
    vi.useFakeTimers();
    const win: any = globalThis;
    win.window = globalThis;
    win.document = { createElement: () => fakeEl() };
    win.matchMedia = (q: string) => ({ matches: false, media: q, addEventListener: vi.fn(), removeEventListener: vi.fn() });
    win.sessionStorage = { getItem: () => null, setItem: () => {} };
    win.addEventListener = vi.fn();
    win.removeEventListener = vi.fn();
  });

  afterEach(() => {
    vi.useRealTimers();
    // cleanup globals we added
    const g: any = globalThis;
    delete g.document;
    delete g.matchMedia;
    delete g.sessionStorage;
    // keep window as globalThis in node? restore by deleting only if we created it
  });

  it('marks entry played once and respects session key', async () => {
    const rotateEl = fakeEl();
    const logoEl = fakeEl();
    const store = new Map<string, string>();
    const storage = { getItem: (k: string) => store.get(k) ?? null, setItem: (k: string, v: string) => { store.set(k, v); } };
    const seq = createIntroSequence({
      gate: createOrientationGate({ rotateEl }),
      logo: createLogoIntro({ logoEl, inMs: 100, holdMs: 100, outMs: 100, settleMs: 0, allowSkip: false }),
      oncePerSessionKey: 'k',
      storage,
    });

    const p = seq.playEntryOnce();
    await vi.advanceTimersByTimeAsync(400);
    await expect(p).resolves.toBe(true);
    expect(seq.hasPlayedEntry()).toBe(true);
    expect(store.get('k')).toBe('1');
    await expect(seq.playEntryOnce()).resolves.toBe(false);
  });

  it('returns false when orientation gate is active', async () => {
    (globalThis as any).matchMedia = (q: string) => ({ matches: q.includes('portrait'), media: q, addEventListener: vi.fn(), removeEventListener: vi.fn() });
    const rotateEl = fakeEl();
    const logoEl = fakeEl();
    const seq = createIntroSequence({
      gate: createOrientationGate({ rotateEl }),
      logo: createLogoIntro({ logoEl, inMs: 10, holdMs: 10, outMs: 10, settleMs: 0, allowSkip: false }),
      storage: { getItem: () => null, setItem: () => {} },
    });
    await expect(seq.playEntryOnce()).resolves.toBe(false);
  });

  it('cancel resolves play as false', async () => {
    const rotateEl = fakeEl();
    const logoEl = fakeEl();
    const seq = createIntroSequence({
      gate: createOrientationGate({ rotateEl }),
      logo: createLogoIntro({ logoEl, inMs: 500, holdMs: 500, outMs: 500, settleMs: 0, allowSkip: false }),
      storage: { getItem: () => null, setItem: () => {} },
    });
    const p = seq.playEntryOnce();
    await vi.advanceTimersByTimeAsync(10);
    seq.cancel();
    await expect(p).resolves.toBe(false);
  });

  it('playLaunch ignores canPlay but still respects active gate', async () => {
    const rotateEl = fakeEl();
    const logoEl = fakeEl();
    const seq = createIntroSequence({
      gate: createOrientationGate({ rotateEl }),
      logo: createLogoIntro({ logoEl, inMs: 50, holdMs: 50, outMs: 50, settleMs: 0, allowSkip: false }),
      canPlay: () => false, // entry/menu rule
      storage: { getItem: () => null, setItem: () => {} },
    });

    const p = seq.playLaunch();
    await vi.advanceTimersByTimeAsync(300);
    await expect(p).resolves.toBe(true);

    // gate active blocks launch
    (globalThis as any).matchMedia = (q: string) => ({ matches: q.includes('portrait'), media: q, addEventListener: vi.fn(), removeEventListener: vi.fn() });
    const seq2 = createIntroSequence({
      gate: createOrientationGate({ rotateEl: fakeEl() }),
      logo: createLogoIntro({ logoEl: fakeEl(), inMs: 10, holdMs: 10, outMs: 10, settleMs: 0, allowSkip: false }),
      canPlay: () => true,
      storage: { getItem: () => null, setItem: () => {} },
    });
    await expect(seq2.playLaunch()).resolves.toBe(false);
  });
});
