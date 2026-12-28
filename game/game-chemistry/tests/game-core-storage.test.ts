import { describe, expect, it, vi } from 'vitest';
import { createStorage, type StorageBackend } from '../../shared/game-core/src';

function createMapBackend(): StorageBackend & { data: Map<string, string> } {
  const data = new Map<string, string>();
  return {
    data,
    getItem: vi.fn((k: string) => (data.has(k) ? (data.get(k) ?? null) : null)),
    setItem: vi.fn((k: string, v: string) => {
      data.set(k, v);
    }),
    removeItem: vi.fn((k: string) => {
      data.delete(k);
    }),
  };
}

describe('game-core/storage', () => {
  it('namespaces keys by default and supports raw legacy keys', () => {
    const backend = createMapBackend();
    const chem = createStorage('chemistry', backend);
    const music = createStorage('music', backend);

    expect(chem.set('muted', '1')).toBe(true);
    expect(music.set('muted', '0')).toBe(true);
    expect(backend.data.get('chemistry:muted')).toBe('1');
    expect(backend.data.get('music:muted')).toBe('0');
    expect(chem.get('muted')).toBe('1');
    expect(music.get('muted')).toBe('0');

    expect(chem.set('legacy_labels_key', '0', { raw: true })).toBe(true);
    expect(backend.data.get('legacy_labels_key')).toBe('0');
    expect(chem.get('legacy_labels_key', { raw: true })).toBe('0');

    chem.remove('muted');
    expect(chem.get('muted')).toBeNull();
    expect(music.get('muted')).toBe('0');
  });

  it('handles boolean and JSON values including corrupted payloads safely', () => {
    const backend = createMapBackend();
    const store = createStorage('tech', backend);

    expect(store.getBoolean('labels', true)).toBe(true);
    expect(store.setBoolean('labels', false)).toBe(true);
    expect(store.getBoolean('labels', true)).toBe(false);
    expect(backend.data.get('tech:labels')).toBe('0');

    backend.data.set('tech:flagTrue', 'true');
    backend.data.set('tech:flagFalse', 'false');
    backend.data.set('tech:flagWeird', 'maybe');
    expect(store.getBoolean('flagTrue', false)).toBe(true);
    expect(store.getBoolean('flagFalse', true)).toBe(false);
    expect(store.getBoolean('flagWeird', true)).toBe(true);

    const fallback = { slow: false, labels: 0 };
    expect(store.getJson('prefs', fallback)).toEqual(fallback);
    expect(store.setJson('prefs', { slow: true, labels: 2 })).toBe(true);
    expect(store.getJson('prefs', fallback)).toEqual({ slow: true, labels: 2 });

    backend.data.set('tech:broken', '{not-json');
    expect(store.getJson('broken', fallback)).toEqual(fallback);
  });

  it('falls back to in-memory storage when backend is missing or throws SecurityError/QuotaExceededError', () => {
    // Missing localStorage in Node environment falls back to memory.
    const memStore = createStorage('chem');
    expect(memStore.set('a', '1')).toBe(false);
    expect(memStore.get('a')).toBe('1');
    memStore.remove('a');
    expect(memStore.get('a')).toBeNull();

    // Throwing backend falls back to memory without crashing.
    const brokenBackend: StorageBackend = {
      getItem: vi.fn(() => {
        throw new Error('SecurityError');
      }),
      setItem: vi.fn(() => {
        throw new Error('QuotaExceededError');
      }),
      removeItem: vi.fn(() => {
        throw new Error('SecurityError');
      }),
    };
    const fallbackStore = createStorage('music', brokenBackend);
    expect(fallbackStore.setBoolean('muted', true)).toBe(false);
    expect(fallbackStore.getBoolean('muted', false)).toBe(true);
    expect(() => fallbackStore.remove('muted')).not.toThrow();
    expect(fallbackStore.getBoolean('muted', false)).toBe(false);
  });

  it('returns false without throwing when setJson receives circular data', () => {
    const backend = createMapBackend();
    const store = createStorage('chem', backend);
    const circular: Record<string, unknown> = {};
    circular.self = circular;
    expect(store.setJson('loop', circular)).toBe(false);
  });
});
