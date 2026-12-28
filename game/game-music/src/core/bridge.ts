import {
  createGameBridge,
  type BridgeWindowLike,
  type GameBridge,
} from '../../../shared/game-core/src';
import type { AttemptSummary, HapticLevel } from './types';

export type OutMessage =
  | { type: 'ready'; version: string }
  | { type: 'haptic'; level: HapticLevel }
  | { type: 'attemptComplete'; payload: AttemptSummary }
  | { type: 'lessonComplete'; kit: string; score: number; accuracy: number; maxCombo: number }
  | { type: 'exit' }
  | { type: 'error'; message: string };

export type InCommand =
  | { type: 'pause' }
  | { type: 'resume' }
  | { type: 'setMuted'; muted: boolean }
  | { type: 'selectLevel'; level: number };

export type CommandHandler = (cmd: InCommand) => void;

interface BridgeWindow {
  FlutterBridge?: { postMessage: (msg: string) => void };
  parent?: { postMessage: (msg: unknown, targetOrigin: string) => void };
  MusicRhythmGame?: {
    command: (input: string | InCommand) => void;
  };
  self?: unknown;
  addEventListener?: (type: string, listener: (ev: Event) => void) => void;
  removeEventListener?: (type: string, listener: (ev: Event) => void) => void;
}

export class Bridge {
  private readonly inner: GameBridge<OutMessage, InCommand>;

  constructor(win?: BridgeWindow) {
    this.inner = createGameBridge<OutMessage, InCommand>({
      win: win as BridgeWindowLike | undefined,
      globalKey: 'MusicRhythmGame',
      validate: isValidCommand,
      sendToParent: true,
      transformParentMessage: (msg) => ({ source: 'daiviet-music-rhythm', ...msg }),
      onInvalidJson: (_raw, bridge) => {
        bridge.send({ type: 'error', message: 'Lệnh JSON không hợp lệ.' });
      },
      onInvalidCommand: (_parsed, bridge) => {
        bridge.send({ type: 'error', message: 'Lệnh điều khiển không đúng định dạng.' });
      },
      installErrorListeners: true,
      installUnhandledRejection: false,
      onRuntimeError: (message, bridge) => {
        bridge.send({
          type: 'error',
          message: message && message !== 'Lỗi runtime không xác định'
            ? message
            : 'Lỗi runtime game âm nhạc',
        });
      },
    });
  }

  public attach(handler: CommandHandler): void {
    this.inner.attach(handler);
  }

  public send(msg: OutMessage): void {
    this.inner.send(msg);
  }

  public sendHaptic(level: HapticLevel): void {
    this.send({ type: 'haptic', level });
  }

  public receive(input: string | InCommand): void {
    this.inner.receive(input);
  }

  public dispose(): void {
    this.inner.dispose();
  }
}

export function isValidCommand(val: unknown): val is InCommand {
  if (!val || typeof val !== 'object') return false;
  const obj = val as Record<string, unknown>;
  switch (obj.type) {
    case 'pause':
    case 'resume':
      return true;
    case 'setMuted':
      return typeof obj.muted === 'boolean';
    case 'selectLevel':
      return typeof obj.level === 'number' && obj.level >= 1 && obj.level <= 5;
    default:
      return false;
  }
}
