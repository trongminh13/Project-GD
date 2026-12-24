import { describe, expect, it, vi } from 'vitest';
import { Bridge, type InCommand } from '../src/core/bridge';

describe('Bridge', () => {
  it('posts serialized JSON to FlutterBridge.postMessage', () => {
    const postMessage = vi.fn();
    const fakeWin = { FlutterBridge: { postMessage } };
    const bridge = new Bridge(fakeWin);

    bridge.send({ type: 'ready', version: '1.0.0' });
    expect(postMessage).toHaveBeenCalledTimes(1);
    expect(JSON.parse(postMessage.mock.calls[0][0])).toEqual({
      type: 'ready',
      version: '1.0.0',
    });
  });

  it('accepts valid string and object commands via RophimGame.command', () => {
    const received: InCommand[] = [];
    const postMessage = vi.fn();
    const fakeWin: {
      FlutterBridge: { postMessage: typeof postMessage };
      RophimGame?: { command: (i: string | InCommand) => void };
    } = { FlutterBridge: { postMessage } };

    const bridge = new Bridge(fakeWin);
    bridge.attach((cmd) => received.push(cmd));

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
});
