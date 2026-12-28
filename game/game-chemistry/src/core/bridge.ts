import {
  createGameBridge,
  type BridgeWindowLike,
  type GameBridge,
  type LessonCompleteBase,
} from '../../../shared/game-core/src';

export type ChemistryOutMessage =
  | { type: 'ready'; version: string }
  | (LessonCompleteBase & {
      gameCode: 'chemistry';
      maxScore: number;
      durationSeconds: number;
    })
  | { type: 'reset' }
  | { type: 'error'; message: string };

export type ChemistryInCommand =
  | { type: 'reset' }
  | { type: 'pause' }
  | { type: 'resume' }
  | { type: 'setMuted'; muted: boolean };

export type CommandHandler = (cmd: ChemistryInCommand) => void;

interface BridgeChannel {
  postMessage: (msg: string) => void;
}

export interface BridgeWindow extends BridgeWindowLike {
  FlutterBridge?: BridgeChannel;
  GameResult?: BridgeChannel;
  parent?: { postMessage: (msg: unknown, targetOrigin: string) => void };
  RophimGame?: {
    command: (input: string | ChemistryInCommand) => void;
    [key: string]: unknown;
  };
}

export function isValidCommand(val: unknown): val is ChemistryInCommand {
  if (!val || typeof val !== 'object') return false;
  const obj = val as Record<string, unknown>;
  switch (obj.type) {
    case 'reset':
    case 'pause':
    case 'resume':
      return true;
    case 'setMuted':
      return typeof obj.muted === 'boolean';
    default:
      return false;
  }
}

export class ChemistryBridge {
  private inner: GameBridge<ChemistryOutMessage, ChemistryInCommand>;

  constructor(win?: BridgeWindow) {
    this.inner = createGameBridge<ChemistryOutMessage, ChemistryInCommand>({
      win,
      globalKey: 'RophimGame',
      validate: isValidCommand,
      extraChannels: [
        { name: 'GameResult', when: (msg) => msg.type === 'lessonComplete' },
      ],
      sendToParent: true,
      installErrorListeners: true,
      installUnhandledRejection: true,
      onInvalidJson: (_raw, bridge) => {
        bridge.send({ type: 'error', message: 'Lệnh JSON không hợp lệ.' });
      },
      onInvalidCommand: (_parsed, bridge) => {
        bridge.send({ type: 'error', message: 'Lệnh điều khiển không đúng định dạng.' });
      },
      onRuntimeError: (message, bridge) => {
        bridge.send({ type: 'error', message });
      },
    });
  }

  public attach(handler: CommandHandler): void {
    this.inner.attach(handler);
  }

  public receive(input: string | ChemistryInCommand): void {
    this.inner.receive(input);
  }

  public send(msg: ChemistryOutMessage): void {
    this.inner.send(msg);
  }

  public dispose(): void {
    this.inner.dispose();
  }
}
