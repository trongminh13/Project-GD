import { describe, expect, it } from 'vitest';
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

describe('game-music legacy localStorage format', () => {
  it('reads legacy game_music_piano_prefs JSON using raw key without namespace prefix', () => {
    const mem = createMemoryBackend({
      game_music_piano_prefs: JSON.stringify({ waitMode: true, noteLabelMode: 'beat' }),
    });
    const storage = createStorage('music', mem.backend);

    const parsed = storage.getJson<{ waitMode?: boolean; noteLabelMode?: string } | null>(
      'game_music_piano_prefs',
      null,
      { raw: true }
    );
    expect(parsed).toEqual({ waitMode: true, noteLabelMode: 'beat' });

    storage.setJson(
      'game_music_piano_prefs',
      { waitMode: false, noteLabelMode: 'none' },
      { raw: true }
    );
    expect(mem.data.get('game_music_piano_prefs')).toBe(
      JSON.stringify({ waitMode: false, noteLabelMode: 'none' })
    );
    expect(mem.data.has('music:game_music_piano_prefs')).toBe(false);
  });

  it('returns fallback null when legacy game_music_piano_prefs JSON is corrupted', () => {
    const mem = createMemoryBackend({
      game_music_piano_prefs: '{not-valid-json',
    });
    const storage = createStorage('music', mem.backend);

    const parsed = storage.getJson<{ waitMode?: boolean; noteLabelMode?: string } | null>(
      'game_music_piano_prefs',
      null,
      { raw: true }
    );
    expect(parsed).toBeNull();
  });
});
