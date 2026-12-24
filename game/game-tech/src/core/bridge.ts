import type { QualitySetting } from './quality-manager';

export type KitId = 'circuit' | 'mechanic';

export type OutMessage =
  | { type: 'ready'; version: string }
  | { type: 'itemPicked'; id: string; name: string; kit: KitId; hand: 'left' | 'right' }
  | { type: 'itemPlaced'; id: string }
  | { type: 'partsConnected'; a: string; b: string }
  | { type: 'connectFailed'; a: string; b: string; reason: string }
  | { type: 'toolUsed'; tool: string; target: string }
  | { type: 'lessonComplete'; kit: KitId; recipe: string }
  | { type: 'teacherSpeak'; text: string }
  | { type: 'error'; message: string };

export type InCommand =
  | { type: 'setKit'; kit: KitId }
  | { type: 'reset' }
  | { type: 'pause' }
  | { type: 'resume' }
  | { type: 'teacherSay'; text: string }
  | { type: 'setQuality'; level: QualitySetting }
  | { type: 'setMuted'; muted: boolean }
  | { type: 'setLabels'; visible: boolean };

export type CommandHandler = (cmd: InCommand) => void;

interface BridgeWindow {
  FlutterBridge?: { postMessage: (msg: string) => void };
  RophimGame?: {
    command: (input: string | InCommand) => void;
    debug?: unknown;
  };
  addEventListener?: (type: string, listener: (ev: any) => void) => void;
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
    const existing = this.win.RophimGame ?? {};
    this.win.RophimGame = {
      ...existing,
      command: (input: string | InCommand) => this.receive(input),
    };
    this.installGlobalErrorListeners();
  }

  public send(msg: OutMessage): void {
    const json = JSON.stringify(msg);
    const channel = this.win.FlutterBridge;
    if (channel && typeof channel.postMessage === 'function') {
      try {
        channel.postMessage(json);
      } catch (err) {
        console.debug('[FlutterBridge postMessage error]', err);
      }
    } else {
      console.debug('[FlutterBridge]', msg);
    }
  }

  public receive(input: string | InCommand): void {
    let parsed: unknown = input;
    if (typeof input === 'string') {
      try {
        parsed = JSON.parse(input);
      } catch {
        this.send({ type: 'error', message: 'Lệnh JSON không hợp lệ từ Flutter.' });
        return;
      }
    }

    if (!isValidCommand(parsed)) {
      this.send({ type: 'error', message: 'Lệnh điều khiển không đúng định dạng.' });
      return;
    }

    this.handler?.(parsed);
  }

  private installGlobalErrorListeners(): void {
    if (this.errorHandlersInstalled || !this.win.addEventListener) return;
    this.errorHandlersInstalled = true;
    this.win.addEventListener('error', (ev: any) => {
      const message = ev?.message ? String(ev.message) : 'Lỗi runtime không xác định';
      this.send({ type: 'error', message });
    });
    this.win.addEventListener('unhandledrejection', (ev: any) => {
      const reason = ev?.reason?.message ?? ev?.reason ?? 'Promise rejection';
      this.send({ type: 'error', message: String(reason) });
    });
  }
}

export function isValidCommand(val: unknown): val is InCommand {
  if (!val || typeof val !== 'object') return false;
  const obj = val as Record<string, unknown>;
  switch (obj.type) {
    case 'setKit':
      return obj.kit === 'circuit' || obj.kit === 'mechanic';
    case 'reset':
    case 'pause':
    case 'resume':
      return true;
    case 'teacherSay':
      return typeof obj.text === 'string' && obj.text.trim().length > 0;
    case 'setQuality':
      return (
        obj.level === 'low' ||
        obj.level === 'medium' ||
        obj.level === 'high' ||
        obj.level === 'auto'
      );
    case 'setMuted':
      return typeof obj.muted === 'boolean';
    case 'setLabels':
      return typeof obj.visible === 'boolean';
    default:
      return false;
  }
}
