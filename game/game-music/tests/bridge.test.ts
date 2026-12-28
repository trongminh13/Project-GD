import { describe, expect, it, vi } from 'vitest';
import { Bridge, isValidCommand, type InCommand } from '../src/core/bridge';

describe('Bridge', () => {
  it('gửi song song cả FlutterBridge.postMessage và parent.postMessage', () => {
    const flutterPost = vi.fn();
    const parentPost = vi.fn();
    const fakeWin = {
      FlutterBridge: { postMessage: flutterPost },
      parent: { postMessage: parentPost },
    };
    const bridge = new Bridge(fakeWin);
    bridge.sendHaptic('medium');

    expect(flutterPost).toHaveBeenCalledWith(JSON.stringify({ type: 'haptic', level: 'medium' }));
    expect(parentPost).toHaveBeenCalledWith(
      { source: 'daiviet-music-rhythm', type: 'haptic', level: 'medium' },
      '*'
    );
  });

  it('xác thực lệnh từ Flutter chính xác', () => {
    expect(isValidCommand({ type: 'pause' })).toBe(true);
    expect(isValidCommand({ type: 'resume' })).toBe(true);
    expect(isValidCommand({ type: 'setMuted', muted: true })).toBe(true);
    expect(isValidCommand({ type: 'setMuted', muted: 'yes' })).toBe(false);
    expect(isValidCommand({ type: 'selectLevel', level: 1 })).toBe(true);
    expect(isValidCommand({ type: 'selectLevel', level: 3 })).toBe(true);
    expect(isValidCommand({ type: 'selectLevel', level: 5 })).toBe(true);
    expect(isValidCommand({ type: 'selectLevel', level: 0 })).toBe(false);
    expect(isValidCommand({ type: 'selectLevel', level: 6 })).toBe(false);
    expect(isValidCommand({ type: 'selectLevel', level: 99 })).toBe(false);
    expect(isValidCommand({ type: 'selectLevel', level: '1' })).toBe(false);
    expect(isValidCommand({ type: 'unknown' })).toBe(false);
    expect(isValidCommand(null)).toBe(false);
  });

  it('gắn MusicRhythmGame.command và chuyển tiếp lỗi JSON/lệnh sai về FlutterBridge và parent', () => {
    const flutterPost = vi.fn();
    const parentPost = vi.fn();
    const handler = vi.fn();
    const fakeWin: {
      FlutterBridge: { postMessage: (msg: string) => void };
      parent: { postMessage: (msg: unknown, targetOrigin: string) => void };
      MusicRhythmGame?: { command: (input: string | InCommand) => void };
    } = {
      FlutterBridge: { postMessage: flutterPost },
      parent: { postMessage: parentPost },
    };
    const bridge = new Bridge(fakeWin);
    bridge.attach(handler);

    fakeWin.MusicRhythmGame?.command(JSON.stringify({ type: 'selectLevel', level: 5 }));
    expect(handler).toHaveBeenCalledWith({ type: 'selectLevel', level: 5 });

    fakeWin.MusicRhythmGame?.command('{invalid-json');
    expect(flutterPost).toHaveBeenLastCalledWith(
      JSON.stringify({ type: 'error', message: 'Lệnh JSON không hợp lệ.' })
    );
    expect(parentPost).toHaveBeenLastCalledWith(
      { source: 'daiviet-music-rhythm', type: 'error', message: 'Lệnh JSON không hợp lệ.' },
      '*'
    );

    fakeWin.MusicRhythmGame?.command(JSON.stringify({ type: 'selectLevel', level: 6 }));
    expect(flutterPost).toHaveBeenLastCalledWith(
      JSON.stringify({ type: 'error', message: 'Lệnh điều khiển không đúng định dạng.' })
    );
    expect(handler).toHaveBeenCalledTimes(1);
  });

  it('bỏ qua lỗi postMessage và không gửi parent khi parent === chính window', () => {
    const flutterPost = vi.fn(() => {
      throw new Error('bridge error');
    });
    const parentPost = vi.fn();
    const fakeWin: {
      FlutterBridge: { postMessage: (msg: string) => void };
      parent?: { postMessage: (msg: unknown, targetOrigin: string) => void };
      postMessage: (msg: unknown, targetOrigin: string) => void;
    } = {
      FlutterBridge: { postMessage: flutterPost },
      postMessage: parentPost,
    };
    fakeWin.parent = fakeWin;

    const bridge = new Bridge(fakeWin);
    expect(() => bridge.send({ type: 'ready', version: '1.0.0' })).not.toThrow();
    expect(flutterPost).toHaveBeenCalledTimes(1);
    expect(parentPost).not.toHaveBeenCalled();
  });

  it('chỉ gắn listener error một lần và chuyển tiếp message (chưa gắn unhandledrejection)', () => {
    const listeners = new Map<string, (ev: Event) => void>();
    const addEventListener = vi.fn((type: string, cb: (ev: Event) => void) => {
      listeners.set(type, cb);
    });
    const removeEventListener = vi.fn();
    const flutterPost = vi.fn();
    const bridge = new Bridge({
      FlutterBridge: { postMessage: flutterPost },
      addEventListener,
      removeEventListener,
    });

    bridge.attach(vi.fn());
    bridge.attach(vi.fn());

    expect(addEventListener).toHaveBeenCalledTimes(1);
    expect(addEventListener).toHaveBeenCalledWith('error', expect.any(Function));

    const onError = listeners.get('error');
    onError?.({ message: 'boom' } as unknown as Event);
    expect(flutterPost).toHaveBeenLastCalledWith(JSON.stringify({ type: 'error', message: 'boom' }));

    onError?.({ message: '' } as unknown as Event);
    expect(flutterPost).toHaveBeenLastCalledWith(
      JSON.stringify({ type: 'error', message: 'Lỗi runtime game âm nhạc' })
    );

    bridge.dispose();
    expect(removeEventListener).toHaveBeenCalledWith('error', expect.any(Function));
  });
});
