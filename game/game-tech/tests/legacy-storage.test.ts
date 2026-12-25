import { afterEach, describe, expect, it, vi } from 'vitest';
import { createStorage } from '../../shared/game-core/src';

function createMemoryBackend(initial: Record<string, string> = {}) {
  const data = new Map<string, string>(Object.entries(initial));
  return {
    data,
    backend: {
      getItem: (key: string) => data.get(key) ?? null,
      setItem: (key: string, value: string) => {
        data.set(key, value);
      },
      removeItem: (key: string) => {
        data.delete(key);
      },
    },
  };
}

describe('game-tech legacy localStorage formats', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
    vi.resetModules();
  });

  it('reads legacy rophim_tech_muted ("1"/"0") with raw key without namespace prefix', async () => {
    const mem = createMemoryBackend({ rophim_tech_muted: '1' });
    vi.stubGlobal('localStorage', mem.backend);
    vi.stubGlobal('window', { localStorage: mem.backend });

    const { Sfx } = await import('../src/audio/sfx');
    expect(Sfx.isMuted()).toBe(true);

    Sfx.setMuted(false);
    expect(mem.data.get('rophim_tech_muted')).toBe('0');
    expect(mem.data.has('tech:rophim_tech_muted')).toBe(false);
    expect(Sfx.isMuted()).toBe(false);
  });

  it('defaults rophim_tech_muted to false when unset or non-"1"', async () => {
    const mem = createMemoryBackend({});
    vi.stubGlobal('localStorage', mem.backend);
    vi.stubGlobal('window', { localStorage: mem.backend });

    const { Sfx } = await import('../src/audio/sfx');
    expect(Sfx.isMuted()).toBe(false);
  });

  it('reads and writes legacy rophim_tech_labels ("0"/"1") with raw key', () => {
    const mem = createMemoryBackend({ rophim_tech_labels: '0' });
    const storage = createStorage('tech', mem.backend);

    // hud.ts logic: visible = storage.get('rophim_tech_labels', { raw: true }) !== '0'
    expect(storage.get('rophim_tech_labels', { raw: true }) !== '0').toBe(false);

    storage.set('rophim_tech_labels', '1', { raw: true });
    expect(mem.data.get('rophim_tech_labels')).toBe('1');
    expect(mem.data.has('tech:rophim_tech_labels')).toBe(false);
    expect(storage.get('rophim_tech_labels', { raw: true }) !== '0').toBe(true);
  });
});
