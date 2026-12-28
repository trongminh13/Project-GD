import { describe, expect, it, vi } from 'vitest';
import { ChemistryBridge, isValidCommand } from '../src/core/bridge';

describe('ChemistryBridge', () => {
  it('validates inbound commands strictly', () => {
    expect(isValidCommand({ type: 'pause' })).toBe(true);
    expect(isValidCommand({ type: 'resume' })).toBe(true);
    expect(isValidCommand({ type: 'reset' })).toBe(true);
    expect(isValidCommand({ type: 'setMuted', muted: true })).toBe(true);
    expect(isValidCommand({ type: 'setMuted', muted: 'yes' })).toBe(false);
    expect(isValidCommand({ type: 'unknown' })).toBe(false);
    expect(isValidCommand(null)).toBe(false);
  });

  it('sends lessonComplete to both FlutterBridge and GameResult channels', () => {
    const flutterPost = vi.fn();
    const gameResultPost = vi.fn();
    const bridge = new ChemistryBridge({
      FlutterBridge: { postMessage: flutterPost },
      GameResult: { postMessage: gameResultPost },
    });

    const payload = {
      type: 'lessonComplete' as const,
      gameCode: 'chemistry' as const,
      score: 480,
      maxScore: 580,
      durationSeconds: 42,
    };
    bridge.send(payload);

    expect(flutterPost).toHaveBeenCalledTimes(1);
    expect(gameResultPost).toHaveBeenCalledTimes(1);
    expect(JSON.parse(flutterPost.mock.calls[0][0])).toEqual(payload);
    expect(JSON.parse(gameResultPost.mock.calls[0][0])).toEqual(payload);
  });

  it('attaches window.RophimGame.command and dispatches JSON string commands', () => {
    const handler = vi.fn();
    const win: { RophimGame?: { command: (input: string | any) => void } } = {};
    const bridge = new ChemistryBridge(win);
    bridge.attach(handler);

    win.RophimGame?.command(JSON.stringify({ type: 'setMuted', muted: false }));
    expect(handler).toHaveBeenCalledWith({ type: 'setMuted', muted: false });
  });

  it('emits error events on invalid JSON string and non-matching command payloads', () => {
    const flutterPost = vi.fn();
    const handler = vi.fn();
    const win: {
      FlutterBridge: { postMessage: (msg: string) => void };
      RophimGame?: { command: (input: string | any) => void };
    } = {
      FlutterBridge: { postMessage: flutterPost },
    };
    const bridge = new ChemistryBridge(win);
    bridge.attach(handler);

    expect(() => win.RophimGame?.command('{invalid-json')).not.toThrow();
    expect(flutterPost).toHaveBeenLastCalledWith(
      JSON.stringify({ type: 'error', message: 'Lệnh JSON không hợp lệ.' })
    );
    expect(() => win.RophimGame?.command({ type: 'unknown' })).not.toThrow();
    expect(flutterPost).toHaveBeenLastCalledWith(
      JSON.stringify({ type: 'error', message: 'Lệnh điều khiển không đúng định dạng.' })
    );
    expect(handler).not.toHaveBeenCalled();
  });

  it('sends GameResult only for lessonComplete and swallows channel delivery errors', () => {
    const flutterPost = vi.fn(() => {
      throw new Error('bridge closed');
    });
    const gameResultPost = vi.fn(() => {
      throw new Error('legacy bridge closed');
    });
    const bridge = new ChemistryBridge({
      FlutterBridge: { postMessage: flutterPost },
      GameResult: { postMessage: gameResultPost },
    });

    expect(() => bridge.send({ type: 'ready', version: '1.0.0' })).not.toThrow();
    expect(flutterPost).toHaveBeenCalledTimes(1);
    expect(gameResultPost).not.toHaveBeenCalled();

    expect(() =>
      bridge.send({
        type: 'lessonComplete',
        gameCode: 'chemistry',
        score: 100,
        maxScore: 100,
        durationSeconds: 10,
      })
    ).not.toThrow();
    expect(flutterPost).toHaveBeenCalledTimes(2);
    expect(gameResultPost).toHaveBeenCalledTimes(1);
  });

  it('delivers parent.postMessage without depending on global window', () => {
    const parentPost = vi.fn();
    const bridge = new ChemistryBridge({
      parent: { postMessage: parentPost },
    });

    bridge.send({ type: 'ready', version: '1.0.0' });
    expect(parentPost).toHaveBeenCalledTimes(1);
    expect(parentPost).toHaveBeenCalledWith({ type: 'ready', version: '1.0.0' }, '*');
  });

  it('installs error and unhandledrejection listeners once and cleans them up on dispose()', () => {
    const listeners = new Map<string, (ev: Event) => void>();
    const addEventListener = vi.fn((type: string, cb: (ev: Event) => void) => {
      listeners.set(type, cb);
    });
    const removeEventListener = vi.fn((type: string, cb: (ev: Event) => void) => {
      if (listeners.get(type) === cb) listeners.delete(type);
    });
    const flutterPost = vi.fn();
    const bridge = new ChemistryBridge({
      FlutterBridge: { postMessage: flutterPost },
      addEventListener,
      removeEventListener,
    });

    bridge.attach(vi.fn());
    bridge.attach(vi.fn());
    expect(addEventListener).toHaveBeenCalledTimes(2);

    listeners.get('error')?.({ message: 'runtime fail' } as unknown as Event);
    expect(flutterPost).toHaveBeenLastCalledWith(
      JSON.stringify({ type: 'error', message: 'runtime fail' })
    );

    listeners.get('unhandledrejection')?.({ reason: new Error('reject fail') } as unknown as Event);
    expect(flutterPost).toHaveBeenLastCalledWith(
      JSON.stringify({ type: 'error', message: 'reject fail' })
    );

    bridge.dispose();
    expect(removeEventListener).toHaveBeenCalledTimes(2);
    expect(listeners.size).toBe(0);
  });
});
