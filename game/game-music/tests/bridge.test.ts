import { describe, expect, it, vi } from 'vitest';
import { Bridge, isValidCommand } from '../src/core/Bridge';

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
    expect(isValidCommand({ type: 'selectLevel', level: 3 })).toBe(true);
    expect(isValidCommand({ type: 'selectLevel', level: 99 })).toBe(false);
    expect(isValidCommand({ type: 'unknown' })).toBe(false);
  });
});
