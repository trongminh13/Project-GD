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
}

export class Bridge {
  private handler?: CommandHandler;
  private win: BridgeWindow;
  private errorHandlersInstalled = false;

  constructor(win?: BridgeWindow) {
    this.win = win ?? (typeof window !== 'undefined' ? (window as unknown as BridgeWindow) : {});
  }

  public attach(handler: CommandHandler): void {
    this.handler = handler;
    this.win.MusicRhythmGame = {
      command: (input: string | InCommand) => this.receive(input),
    };
    this.installErrorListeners();
  }

  public send(msg: OutMessage): void {
    const json = JSON.stringify(msg);
    const channel = this.win.FlutterBridge;
    if (channel && typeof channel.postMessage === 'function') {
      try {
        channel.postMessage(json);
      } catch {
        // Bỏ qua lỗi postMessage trên môi trường không hỗ trợ
      }
    }

    // Hỗ trợ Flutter Web nhúng qua iframe
    const parentWin = this.win.parent;
    if (
      parentWin &&
      parentWin !== this.win &&
      typeof parentWin.postMessage === 'function'
    ) {
      try {
        parentWin.postMessage({ source: 'daiviet-music-rhythm', ...msg }, '*');
      } catch {
        // Bỏ qua
      }
    }
  }

  public sendHaptic(level: HapticLevel): void {
    this.send({ type: 'haptic', level });
  }

  public receive(input: string | InCommand): void {
    let parsed: unknown = input;
    if (typeof input === 'string') {
      try {
        parsed = JSON.parse(input);
      } catch {
        this.send({ type: 'error', message: 'Lệnh JSON không hợp lệ.' });
        return;
      }
    }
    if (!isValidCommand(parsed)) {
      this.send({ type: 'error', message: 'Lệnh điều khiển không đúng định dạng.' });
      return;
    }
    this.handler?.(parsed);
  }

  private installErrorListeners(): void {
    if (this.errorHandlersInstalled || !this.win.addEventListener) return;
    this.errorHandlersInstalled = true;
    this.win.addEventListener('error', (ev: Event) => {
      const errEv = ev as ErrorEvent;
      this.send({ type: 'error', message: errEv.message || 'Lỗi runtime game âm nhạc' });
    });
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
