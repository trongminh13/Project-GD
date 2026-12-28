import { describe, expect, it, vi } from 'vitest';
import {
  createGameBridge,
  type BridgeWindowLike,
  type GlobalCommandHandle,
  type LessonCompleteBase,
} from '../../shared/game-core/src';

type TestOut =
  | { type: 'ready'; version: string }
  | { type: 'error'; message: string }
  | LessonCompleteBase;

type TestIn =
  | { type: 'pause' }
  | { type: 'resume' }
  | { type: 'setMuted'; muted: boolean };

function isTestIn(val: unknown): val is TestIn {
  if (!val || typeof val !== 'object') return false;
  const obj = val as Record<string, unknown>;
  switch (obj.type) {
    case 'pause':
    case 'resume':
      return true;
    case 'setMuted':
      return typeof obj.muted === 'boolean';
    default:
      return false;
  }
}

describe('game-core/bridge', () => {
  it('sends JSON to FlutterBridge, conditional extraChannels, and parent.postMessage without relying on global window', () => {
    const flutterPost = vi.fn();
    const gameResultPost = vi.fn();
    const parentPost = vi.fn();
    const win: BridgeWindowLike = {
      FlutterBridge: { postMessage: flutterPost },
      GameResult: { postMessage: gameResultPost },
      parent: { postMessage: parentPost },
    };

    const bridge = createGameBridge<TestOut, TestIn>({
      win,
      globalKey: 'RophimGame',
      validate: isTestIn,
      extraChannels: [{ name: 'GameResult', when: (msg) => msg.type === 'lessonComplete' }],
      transformParentMessage: (msg) => ({ source: 'test-game', ...msg }),
    });

    const ready: TestOut = { type: 'ready', version: '1.0.0' };
    bridge.send(ready);
    expect(flutterPost).toHaveBeenLastCalledWith(JSON.stringify(ready));
    expect(gameResultPost).not.toHaveBeenCalled();
    expect(parentPost).toHaveBeenLastCalledWith({ source: 'test-game', ...ready }, '*');

    const done: TestOut = {
      type: 'lessonComplete',
      gameCode: 'chemistry',
      score: 100,
      maxScore: 100,
      durationSeconds: 30,
      schemaVersion: 1,
    };
    bridge.send(done);
    expect(gameResultPost).toHaveBeenCalledTimes(1);
    expect(gameResultPost).toHaveBeenCalledWith(JSON.stringify(done));
    expect(parentPost).toHaveBeenLastCalledWith({ source: 'test-game', ...done }, '*');
  });

  it('skips parent.postMessage when parent === win or sendToParent is false, and swallows delivery errors', () => {
    const onDeliveryError = vi.fn();
    const onMissingFlutterChannel = vi.fn();
    const parentPost = vi.fn();
    const selfWin: BridgeWindowLike = {
      postMessage: parentPost,
    };
    selfWin.parent = selfWin as unknown as BridgeWindowLike['parent'];

    const bridgeSelf = createGameBridge<TestOut, TestIn>({
      win: selfWin,
      globalKey: 'RophimGame',
      validate: isTestIn,
      onMissingFlutterChannel,
      onDeliveryError,
    });
    bridgeSelf.send({ type: 'ready', version: '1.0.0' });
    expect(onMissingFlutterChannel).toHaveBeenCalledTimes(1);
    expect(parentPost).not.toHaveBeenCalled();

    const errWin: BridgeWindowLike = {
      FlutterBridge: {
        postMessage: vi.fn(() => {
          throw new Error('flutter closed');
        }),
      },
      parent: {
        postMessage: vi.fn(() => {
          throw new Error('iframe blocked');
        }),
      },
    };
    const bridgeErr = createGameBridge<TestOut, TestIn>({
      win: errWin,
      globalKey: 'RophimGame',
      validate: isTestIn,
      onDeliveryError,
    });
    expect(() => bridgeErr.send({ type: 'ready', version: '1.0.0' })).not.toThrow();
    expect(onDeliveryError).toHaveBeenCalledTimes(2);
    expect(onDeliveryError.mock.calls[0][0]).toBe('FlutterBridge');
    expect(onDeliveryError.mock.calls[1][0]).toBe('parent');

    const mutedParentPost = vi.fn();
    const bridgeNoParent = createGameBridge<TestOut, TestIn>({
      win: { parent: { postMessage: mutedParentPost } },
      globalKey: 'RophimGame',
      validate: isTestIn,
      sendToParent: false,
    });
    bridgeNoParent.send({ type: 'ready', version: '1.0.0' });
    expect(mutedParentPost).not.toHaveBeenCalled();
  });

  it('preserves existing global handle properties and dispatches valid commands while reporting invalid inputs', () => {
    const onInvalidJson = vi.fn();
    const onInvalidCommand = vi.fn();
    const handler = vi.fn();
    const debugObj = { inspect: true };
    const win: BridgeWindowLike = {
      RophimGame: { debug: debugObj },
    };

    const bridge = createGameBridge<TestOut, TestIn>({
      win,
      globalKey: 'RophimGame',
      validate: isTestIn,
      onInvalidJson,
      onInvalidCommand,
    });
    bridge.attach(handler);

    const handle = win.RophimGame as GlobalCommandHandle<TestIn>;
    expect(handle.debug).toBe(debugObj);

    handle.command(JSON.stringify({ type: 'setMuted', muted: true }));
    handle.command({ type: 'pause' });
    expect(handler).toHaveBeenNthCalledWith(1, { type: 'setMuted', muted: true });
    expect(handler).toHaveBeenNthCalledWith(2, { type: 'pause' });

    handle.command('{bad-json');
    handle.command({ type: 'setMuted', muted: 'nope' } as unknown as TestIn);
    expect(onInvalidJson).toHaveBeenCalledTimes(1);
    expect(onInvalidJson.mock.calls[0][0]).toBe('{bad-json');
    expect(onInvalidCommand).toHaveBeenCalledTimes(1);
    expect(handler).toHaveBeenCalledTimes(2);
  });

  it('installs error and unhandledrejection listeners once, forwards messages, and cleans up on dispose()', () => {
    const listeners = new Map<string, (ev: Event) => void>();
    const addEventListener = vi.fn((type: string, cb: (ev: Event) => void) => {
      listeners.set(type, cb);
    });
    const removeEventListener = vi.fn((type: string, cb: (ev: Event) => void) => {
      if (listeners.get(type) === cb) listeners.delete(type);
    });
    const flutterPost = vi.fn();
    const handler = vi.fn();

    const bridge = createGameBridge<TestOut, TestIn>({
      win: {
        FlutterBridge: { postMessage: flutterPost },
        addEventListener,
        removeEventListener,
      },
      globalKey: 'MusicRhythmGame',
      validate: isTestIn,
      installErrorListeners: true,
      installUnhandledRejection: true,
      onRuntimeError: (message, b) => b.send({ type: 'error', message }),
    });

    const dispose = bridge.attach(handler);
    bridge.attach(handler);
    expect(addEventListener).toHaveBeenCalledTimes(2);

    listeners.get('error')?.({ message: 'runtime boom' } as unknown as Event);
    expect(flutterPost).toHaveBeenLastCalledWith(
      JSON.stringify({ type: 'error', message: 'runtime boom' })
    );

    listeners.get('error')?.({ message: '' } as unknown as Event);
    expect(flutterPost).toHaveBeenLastCalledWith(
      JSON.stringify({ type: 'error', message: 'Lỗi runtime không xác định' })
    );

    listeners.get('unhandledrejection')?.({ reason: new Error('async fail') } as unknown as Event);
    expect(flutterPost).toHaveBeenLastCalledWith(
      JSON.stringify({ type: 'error', message: 'async fail' })
    );

    listeners.get('unhandledrejection')?.({ reason: null } as unknown as Event);
    expect(flutterPost).toHaveBeenLastCalledWith(
      JSON.stringify({ type: 'error', message: 'Promise rejection' })
    );

    dispose();
    expect(removeEventListener).toHaveBeenCalledTimes(2);
    expect(listeners.size).toBe(0);

    // Calling command after dispose is a safe no-op.
    bridge.receive({ type: 'pause' });
    expect(handler).not.toHaveBeenCalled();

    // Re-calling dispose is idempotent.
    dispose();
    expect(removeEventListener).toHaveBeenCalledTimes(2);
  });
});
