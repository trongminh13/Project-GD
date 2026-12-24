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
});
