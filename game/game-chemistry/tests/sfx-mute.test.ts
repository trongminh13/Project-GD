import { afterEach, describe, expect, it, vi } from 'vitest';
import { createStorage, type StorageBackend } from '../../shared/game-core/src';
import { ChemistrySfx } from '../src/core/sfx';

type FakeState = 'suspended' | 'running';

interface FakeOscillator {
  type: OscillatorType;
  frequency: {
    setValueAtTime: ReturnType<typeof vi.fn>;
    linearRampToValueAtTime: ReturnType<typeof vi.fn>;
    exponentialRampToValueAtTime: ReturnType<typeof vi.fn>;
  };
  connect: ReturnType<typeof vi.fn>;
  addEventListener: ReturnType<typeof vi.fn>;
  start: ReturnType<typeof vi.fn>;
  stop: ReturnType<typeof vi.fn>;
}

function createFakeAudioContext(initialState: FakeState = 'running') {
  const oscillators: FakeOscillator[] = [];
  const ctx = {
    state: initialState as AudioContextState,
    currentTime: 0,
    destination: {},
    resume: vi.fn(async () => {
      ctx.state = 'running';
    }),
    suspend: vi.fn(async () => {
      ctx.state = 'suspended';
    }),
    createOscillator: vi.fn(() => {
      const osc: FakeOscillator = {
        type: 'sine',
        frequency: {
          setValueAtTime: vi.fn(),
          linearRampToValueAtTime: vi.fn(),
          exponentialRampToValueAtTime: vi.fn(),
        },
        connect: vi.fn((node: unknown) => node),
        addEventListener: vi.fn(),
        start: vi.fn(),
        stop: vi.fn(),
      };
      oscillators.push(osc);
      return osc;
    }),
    createGain: vi.fn(() => ({
      gain: {
        setValueAtTime: vi.fn(),
        linearRampToValueAtTime: vi.fn(),
        exponentialRampToValueAtTime: vi.fn(),
      },
      connect: vi.fn((node: unknown) => node),
    })),
  };
  return { ctx, oscillators };
}

describe('ChemistrySfx', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('persists muted state under chemistry:muted via shared storage', () => {
    const data = new Map<string, string>();
    const backend: StorageBackend = {
      getItem: (k) => (data.has(k) ? (data.get(k) ?? null) : null),
      setItem: (k, v) => {
        data.set(k, v);
      },
      removeItem: (k) => {
        data.delete(k);
      },
    };
    const first = new ChemistrySfx(createStorage('chemistry', backend));
    expect(first.isMuted()).toBe(false);

    first.setMuted(true);
    expect(first.isMuted()).toBe(true);
    expect(data.get('chemistry:muted')).toBe('1');

    const second = new ChemistrySfx(createStorage('chemistry', backend));
    expect(second.isMuted()).toBe(true);

    second.setMuted(false);
    expect(data.get('chemistry:muted')).toBe('0');
  });

  it('falls back safely when storage backend throws', () => {
    const broken: StorageBackend = {
      getItem: () => {
        throw new Error('SecurityError');
      },
      setItem: () => {
        throw new Error('QuotaExceededError');
      },
      removeItem: () => {
        throw new Error('SecurityError');
      },
    };
    const sfx = new ChemistrySfx(createStorage('chemistry', broken));
    expect(sfx.isMuted()).toBe(false);
    expect(() => sfx.setMuted(true)).not.toThrow();
    expect(sfx.isMuted()).toBe(true);
  });

  it('handles unlock, suspend, resume, and stopAll safely without window or AudioContext', () => {
    const sfx = new ChemistrySfx();
    expect(() => sfx.unlock()).not.toThrow();
    expect(sfx.getContext()).toBeNull();
    expect(() => sfx.suspend()).not.toThrow();
    expect(() => sfx.resume()).not.toThrow();
    expect(() => sfx.stopAll()).not.toThrow();

    vi.stubGlobal('window', {});
    expect(() => sfx.unlock()).not.toThrow();
    expect(sfx.getContext()).toBeNull();
  });

  it('creates AudioContext once on unlock and handles suspend/resume state transitions', () => {
    const { ctx } = createFakeAudioContext('suspended');
    const AudioCtor = vi.fn(function FakeAudioCtor() {
      return ctx;
    });
    vi.stubGlobal('window', { AudioContext: AudioCtor });

    const sfx = new ChemistrySfx();
    sfx.unlock();
    expect(AudioCtor).toHaveBeenCalledTimes(1);
    expect(sfx.getContext()).toBe(ctx);
    expect(ctx.resume).toHaveBeenCalledTimes(1);

    // Calling unlock again reuses the same AudioContext.
    sfx.unlock();
    expect(AudioCtor).toHaveBeenCalledTimes(1);

    // While running, suspend() triggers ctx.suspend(); resume() is a no-op.
    ctx.state = 'running';
    sfx.resume();
    expect(ctx.resume).toHaveBeenCalledTimes(1);
    sfx.suspend();
    expect(ctx.suspend).toHaveBeenCalledTimes(1);

    // While suspended, suspend() is a no-op; resume() triggers ctx.resume().
    ctx.state = 'suspended';
    sfx.suspend();
    expect(ctx.suspend).toHaveBeenCalledTimes(1);
    sfx.resume();
    expect(ctx.resume).toHaveBeenCalledTimes(2);
  });

  it('stops active oscillators safely on stopAll and skips playback when muted', () => {
    const { ctx, oscillators } = createFakeAudioContext('running');
    const AudioCtor = vi.fn(function FakeAudioCtor() {
      return ctx;
    });
    vi.stubGlobal('window', { AudioContext: AudioCtor });

    const sfx = new ChemistrySfx();
    sfx.unlock();

    sfx.setMuted(true);
    sfx.playGlassTap();
    expect(oscillators).toHaveLength(0);

    sfx.setMuted(false);
    sfx.playGlassTap();
    expect(oscillators).toHaveLength(1);
    expect(oscillators[0].start).toHaveBeenCalledTimes(1);

    // Simulate oscillator that already ended and throws on stop().
    oscillators[0].stop.mockImplementationOnce(() => {
      throw new Error('already stopped');
    });
    expect(() => sfx.stopAll()).not.toThrow();
    expect(oscillators[0].stop).toHaveBeenCalledTimes(2);

    // Second stopAll should not stop the cleared oscillator again.
    sfx.stopAll();
    expect(oscillators[0].stop).toHaveBeenCalledTimes(2);
  });
});
