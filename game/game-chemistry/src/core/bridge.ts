export type ChemistryOutMessage =
  | { type: 'ready'; version: string }
  | {
      type: 'lessonComplete';
      gameCode: 'chemistry';
      score: number;
      maxScore: number;
      durationSeconds: number;
    }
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

export interface BridgeWindow {
  FlutterBridge?: BridgeChannel;
  GameResult?: BridgeChannel;
  parent?: { postMessage: (msg: unknown, targetOrigin: string) => void };
  RophimGame?: {
    command: (input: string | ChemistryInCommand) => void;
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
  private handler?: CommandHandler;
  private win: BridgeWindow;

  constructor(win?: BridgeWindow) {
    this.win =
      win ??
      (typeof window !== 'undefined' ? (window as unknown as BridgeWindow) : {});
  }

  public attach(handler: CommandHandler): void {
    this.handler = handler;
    this.win.RophimGame = {
      command: (input: string | ChemistryInCommand) => this.receive(input),
    };
  }

  public receive(input: string | ChemistryInCommand): void {
    let parsed: unknown = input;
    if (typeof input === 'string') {
      try {
        parsed = JSON.parse(input);
      } catch {
        return;
      }
    }
    if (isValidCommand(parsed)) {
      this.handler?.(parsed);
    }
  }

  public send(msg: ChemistryOutMessage): void {
    const json = JSON.stringify(msg);
    const flutterChannel = this.win.FlutterBridge;
    const gameResultChannel = this.win.GameResult;

    if (flutterChannel && typeof flutterChannel.postMessage === 'function') {
      try {
        flutterChannel.postMessage(json);
      } catch {
        // Ignore bridge delivery error
      }
    }

    if (
      msg.type === 'lessonComplete' &&
      gameResultChannel &&
      typeof gameResultChannel.postMessage === 'function'
    ) {
      try {
        gameResultChannel.postMessage(json);
      } catch {
        // Ignore legacy channel error
      }
    }

    if (
      this.win.parent &&
      typeof window !== 'undefined' &&
      this.win.parent !== (window as unknown as BridgeWindow['parent']) &&
      typeof this.win.parent.postMessage === 'function'
    ) {
      try {
        this.win.parent.postMessage(msg, '*');
      } catch {
        // Ignore cross-origin iframe error
      }
    }
  }
}
