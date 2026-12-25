import { describe, expect, it, vi } from 'vitest';
import { Bridge, type InCommand } from '../src/core/bridge';

describe('Bridge', () => {
  it('posts serialized JSON to FlutterBridge.postMessage and does not forward to parent iframe', () => {
    const postMessage = vi.fn();
    const parentPost = vi.fn();
    const fakeWin = {
      FlutterBridge: { postMessage },
      parent: { postMessage: parentPost },
    };
    const bridge = new Bridge(fakeWin);

    bridge.send({ type: 'ready', version: '1.0.0' });
    expect(postMessage).toHaveBeenCalledTimes(1);
    expect(JSON.parse(postMessage.mock.calls[0][0])).toEqual({
      type: 'ready',
      version: '1.0.0',
    });
    expect(parentPost).not.toHaveBeenCalled();
  });

  it('does not send parent.postMessage when parent === window', () => {
    const postMessage = vi.fn();
    const parentPost = vi.fn();
    const fakeWin: {
      FlutterBridge: { postMessage: typeof postMessage };
      parent?: { postMessage: typeof parentPost };
      postMessage: typeof parentPost;
    } = {
      FlutterBridge: { postMessage },
      postMessage: parentPost,
    };
    fakeWin.parent = fakeWin;

    const bridge = new Bridge(fakeWin);
    bridge.send({ type: 'ready', version: '1.0.0' });
    expect(postMessage).toHaveBeenCalledTimes(1);
    expect(parentPost).not.toHaveBeenCalled();
  });

  it('accepts valid string and object commands via RophimGame.command and preserves debug', () => {
    const received: InCommand[] = [];
    const postMessage = vi.fn();
    const debugHandle = { ping: true };
    const fakeWin: {
      FlutterBridge: { postMessage: typeof postMessage };
      RophimGame?: { command: (i: string | InCommand) => void; debug?: unknown };
    } = {
      FlutterBridge: { postMessage },
      RophimGame: { command: () => {}, debug: debugHandle },
    };

    const bridge = new Bridge(fakeWin);
    bridge.attach((cmd) => received.push(cmd));

    expect(fakeWin.RophimGame?.debug).toBe(debugHandle);
    fakeWin.RophimGame!.command('{"type":"setKit","kit":"mechanic"}');
    fakeWin.RophimGame!.command({ type: 'teacherSay', text: 'Xin chào' });
    fakeWin.RophimGame!.command({ type: 'setLabels', visible: false });

    expect(received).toEqual([
      { type: 'setKit', kit: 'mechanic' },
      { type: 'teacherSay', text: 'Xin chào' },
      { type: 'setLabels', visible: false },
    ]);
  });

  it('emits error message on malformed JSON or invalid command', () => {
    const postMessage = vi.fn();
    const fakeWin = { FlutterBridge: { postMessage } };
    const bridge = new Bridge(fakeWin);
    bridge.attach(() => {});

    bridge.receive('{bad json');
    bridge.receive('{"type":"unknownCmd"}');

    expect(postMessage).toHaveBeenCalledTimes(2);
    expect(JSON.parse(postMessage.mock.calls[0][0]).type).toBe('error');
    expect(JSON.parse(postMessage.mock.calls[1][0]).type).toBe('error');
  });

  it('installs error and unhandledrejection listeners once and removes them on dispose()', () => {
    const listeners = new Map<string, (ev: Event) => void>();
    const addEventListener = vi.fn((type: string, cb: (ev: Event) => void) => {
      listeners.set(type, cb);
    });
    const removeEventListener = vi.fn();
    const postMessage = vi.fn();

    const bridge = new Bridge({
      FlutterBridge: { postMessage },
      addEventListener,
      removeEventListener,
    });

    bridge.attach(vi.fn());
    bridge.attach(vi.fn());

    expect(addEventListener).toHaveBeenCalledTimes(2);
    listeners.get('error')?.({ message: 'runtime boom' } as unknown as Event);
    listeners.get('unhandledrejection')?.({ reason: { message: 'reject boom' } } as unknown as Event);

    expect(JSON.parse(postMessage.mock.calls[0][0])).toEqual({
      type: 'error',
      message: 'runtime boom',
    });
    expect(JSON.parse(postMessage.mock.calls[1][0])).toEqual({
      type: 'error',
      message: 'reject boom',
    });

    bridge.dispose();
    expect(removeEventListener).toHaveBeenCalledWith('error', expect.any(Function));
    expect(removeEventListener).toHaveBeenCalledWith('unhandledrejection', expect.any(Function));
  });
});
