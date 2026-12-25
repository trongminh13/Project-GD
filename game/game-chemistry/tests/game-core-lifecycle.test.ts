import { describe, expect, it, vi } from 'vitest';
import {
  bindLifecycle,
  type LifecycleDocumentLike,
  type LifecycleWindowLike,
} from '../../shared/game-core/src';

function createFakeTarget() {
  const listeners = new Map<string, Set<(ev: Event) => void>>();
  const addEventListener = vi.fn((type: string, cb: (ev: Event) => void) => {
    let set = listeners.get(type);
    if (!set) {
      set = new Set();
      listeners.set(type, set);
    }
    set.add(cb);
  });
  const removeEventListener = vi.fn((type: string, cb: (ev: Event) => void) => {
    listeners.get(type)?.delete(cb);
  });
  const emit = (type: string, ev: Partial<PageTransitionEvent> = {}) => {
    for (const cb of listeners.get(type) ?? []) {
      cb(ev as unknown as Event);
    }
  };
  return { listeners, addEventListener, removeEventListener, emit };
}

describe('game-core/lifecycle', () => {
  it('registers only visibilitychange, pagehide, and pageshow (no beforeunload)', () => {
    const docTarget = createFakeTarget();
    const winTarget = createFakeTarget();
    const doc: LifecycleDocumentLike = {
      visibilityState: 'visible',
      hidden: false,
      addEventListener: docTarget.addEventListener,
      removeEventListener: docTarget.removeEventListener,
    };
    const win: LifecycleWindowLike = {
      addEventListener: winTarget.addEventListener,
      removeEventListener: winTarget.removeEventListener,
    };

    const binding = bindLifecycle({ doc, win });
    expect(docTarget.addEventListener).toHaveBeenCalledTimes(1);
    expect(docTarget.addEventListener).toHaveBeenCalledWith(
      'visibilitychange',
      expect.any(Function)
    );
    expect(winTarget.addEventListener).toHaveBeenCalledTimes(2);
    expect(winTarget.addEventListener).toHaveBeenCalledWith('pagehide', expect.any(Function));
    expect(winTarget.addEventListener).toHaveBeenCalledWith('pageshow', expect.any(Function));
    expect(winTarget.listeners.has('beforeunload')).toBe(false);

    // Initial pageshow while not paused must not trigger spurious onResume.
    binding.dispose();
  });

  it('handles hide -> show -> hide again cleanly without duplicate transitions', () => {
    const docTarget = createFakeTarget();
    const winTarget = createFakeTarget();
    const doc: LifecycleDocumentLike = {
      visibilityState: 'visible',
      hidden: false,
      addEventListener: docTarget.addEventListener,
      removeEventListener: docTarget.removeEventListener,
    };
    const win: LifecycleWindowLike = {
      addEventListener: winTarget.addEventListener,
      removeEventListener: winTarget.removeEventListener,
    };
    const onPause = vi.fn();
    const onResume = vi.fn();
    const onUnload = vi.fn();

    const binding = bindLifecycle({ doc, win, onPause, onResume, onUnload });

    // Initial pageshow on load should not emit onResume.
    winTarget.emit('pageshow', { persisted: false });
    expect(onResume).not.toHaveBeenCalled();

    // Hide
    doc.visibilityState = 'hidden';
    doc.hidden = true;
    docTarget.emit('visibilitychange');
    expect(binding.isPaused()).toBe(true);
    expect(onPause).toHaveBeenCalledTimes(1);

    // Duplicate hidden event does not call onPause again.
    docTarget.emit('visibilitychange');
    expect(onPause).toHaveBeenCalledTimes(1);

    // Show (signals return only; game decides whether to resume gameplay).
    doc.visibilityState = 'visible';
    doc.hidden = false;
    docTarget.emit('visibilitychange');
    expect(binding.isPaused()).toBe(false);
    expect(onResume).toHaveBeenCalledTimes(1);

    // Hide again
    doc.visibilityState = 'hidden';
    doc.hidden = true;
    docTarget.emit('visibilitychange');
    expect(binding.isPaused()).toBe(true);
    expect(onPause).toHaveBeenCalledTimes(2);
    expect(onResume).toHaveBeenCalledTimes(1);
    expect(onUnload).not.toHaveBeenCalled();
  });

  it('treats pagehide with persisted=true as pause only and restores on pageshow', () => {
    const docTarget = createFakeTarget();
    const winTarget = createFakeTarget();
    const doc: LifecycleDocumentLike = {
      visibilityState: 'visible',
      hidden: false,
      addEventListener: docTarget.addEventListener,
      removeEventListener: docTarget.removeEventListener,
    };
    const win: LifecycleWindowLike = {
      addEventListener: winTarget.addEventListener,
      removeEventListener: winTarget.removeEventListener,
    };
    const onPause = vi.fn();
    const onResume = vi.fn();
    const onUnload = vi.fn();

    const binding = bindLifecycle({ doc, win, onPause, onResume, onUnload });

    winTarget.emit('pagehide', { persisted: true });
    expect(binding.isPaused()).toBe(true);
    expect(onPause).toHaveBeenCalledTimes(1);
    expect(onUnload).not.toHaveBeenCalled();

    // Returning via BFCache fires pageshow with persisted=true.
    winTarget.emit('pageshow', { persisted: true });
    expect(binding.isPaused()).toBe(false);
    expect(onResume).toHaveBeenCalledTimes(1);
    expect(onUnload).not.toHaveBeenCalled();

    // Full unload (persisted=false) pauses and calls onUnload once.
    winTarget.emit('pagehide', { persisted: false });
    expect(binding.isPaused()).toBe(true);
    expect(onPause).toHaveBeenCalledTimes(2);
    expect(onUnload).toHaveBeenCalledTimes(1);

    // Repeated pagehide with persisted=false does not double-unload.
    winTarget.emit('pagehide', { persisted: false });
    expect(onUnload).toHaveBeenCalledTimes(1);
  });

  it('does not double-pause when visibilitychange(hidden) precedes pagehide(persisted=false), and cleans up on dispose()', () => {
    const docTarget = createFakeTarget();
    const winTarget = createFakeTarget();
    const doc: LifecycleDocumentLike = {
      visibilityState: 'visible',
      hidden: false,
      addEventListener: docTarget.addEventListener,
      removeEventListener: docTarget.removeEventListener,
    };
    const win: LifecycleWindowLike = {
      addEventListener: winTarget.addEventListener,
      removeEventListener: winTarget.removeEventListener,
    };
    const onPause = vi.fn();
    const onResume = vi.fn();
    const onUnload = vi.fn();

    const binding = bindLifecycle({ doc, win, onPause, onResume, onUnload });

    doc.visibilityState = 'hidden';
    doc.hidden = true;
    docTarget.emit('visibilitychange');
    expect(onPause).toHaveBeenCalledTimes(1);

    // pagehide(persisted=false) after hidden should still emit onUnload, but NOT duplicate onPause.
    winTarget.emit('pagehide', { persisted: false });
    expect(onPause).toHaveBeenCalledTimes(1);
    expect(onUnload).toHaveBeenCalledTimes(1);

    binding.dispose();
    binding.dispose();
    expect(docTarget.removeEventListener).toHaveBeenCalledTimes(1);
    expect(winTarget.removeEventListener).toHaveBeenCalledTimes(2);
    expect(docTarget.listeners.get('visibilitychange')?.size ?? 0).toBe(0);
    expect(winTarget.listeners.get('pagehide')?.size ?? 0).toBe(0);
    expect(winTarget.listeners.get('pageshow')?.size ?? 0).toBe(0);

    // Events after dispose do nothing.
    doc.visibilityState = 'visible';
    doc.hidden = false;
    docTarget.emit('visibilitychange');
    winTarget.emit('pageshow', { persisted: true });
    expect(onResume).not.toHaveBeenCalled();
  });
});
