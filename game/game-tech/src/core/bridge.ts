import {
  createGameBridge,
  type BridgeWindowLike,
  type GameBridge,
} from '../../../shared/game-core/src';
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
  parent?: { postMessage: (msg: unknown, targetOrigin: string) => void };
  RophimGame?: {
    command: (input: string | InCommand) => void;
    debug?: unknown;
  };
  addEventListener?: (type: string, listener: (ev: Event) => void) => void;
  removeEventListener?: (type: string, listener: (ev: Event) => void) => void;
}

export class Bridge {
  private readonly inner: GameBridge<OutMessage, InCommand>;

  constructor(win?: BridgeWindow) {
    this.inner = createGameBridge<OutMessage, InCommand>({
      win: win as BridgeWindowLike | undefined,
      globalKey: 'RophimGame',
      validate: isValidCommand,
      sendToParent: false,
      onInvalidJson: (_raw, bridge) => {
        bridge.send({ type: 'error', message: 'Lệnh JSON không hợp lệ từ Flutter.' });
      },
      onInvalidCommand: (_parsed, bridge) => {
        bridge.send({ type: 'error', message: 'Lệnh điều khiển không đúng định dạng.' });
      },
      onDeliveryError: (channel, err) => {
        console.debug(`[${channel} postMessage error]`, err);
      },
      onMissingFlutterChannel: (msg) => {
        console.debug('[FlutterBridge]', msg);
      },
      installErrorListeners: true,
      installUnhandledRejection: true,
      onRuntimeError: (message, bridge) => {
        bridge.send({ type: 'error', message });
      },
    });
  }

  public attach(handler: CommandHandler): void {
    this.inner.attach(handler);
  }

  public send(msg: OutMessage): void {
    this.inner.send(msg);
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
