/**
 * Shared zero-dependency bridge for Flutter WebView and Web iframe games.
 * Pure TypeScript / DOM (0% Three.js), compatible with TypeScript 5.8+.
 */

export interface LessonCompleteBase {
  type: 'lessonComplete';
  gameCode: string;
  score: number;
  maxScore?: number;
  durationSeconds?: number;
  schemaVersion?: number;
}

export interface StringMessageChannel {
  postMessage: (msg: string) => void;
}

export interface ParentMessageWindow {
  postMessage: (msg: unknown, targetOrigin: string) => void;
}

export interface GlobalCommandHandle<TIn> {
  command: (input: string | TIn) => void;
  [key: string]: unknown;
}

export interface BridgeWindowLike {
  FlutterBridge?: StringMessageChannel;
  parent?: ParentMessageWindow;
  addEventListener?: (type: string, listener: (ev: Event) => void) => void;
  removeEventListener?: (type: string, listener: (ev: Event) => void) => void;
  [key: string]: unknown;
}

export interface ExtraChannel<TOut> {
  name: string;
  when?: (msg: TOut) => boolean;
}

export interface GameBridge<TOut extends { type: string }, TIn> {
  attach(handler: (cmd: TIn) => void): () => void;
  send(msg: TOut): void;
  receive(input: string | TIn): void;
  dispose(): void;
}

export interface GameBridgeOptions<TOut extends { type: string }, TIn> {
  win?: BridgeWindowLike;
  globalKey: string;
  validate: (val: unknown) => val is TIn;
  extraChannels?: readonly ExtraChannel<TOut>[];
  transformParentMessage?: (msg: TOut) => unknown;
  targetOrigin?: string;
  sendToParent?: boolean;
  onInvalidJson?: (raw: string, bridge: GameBridge<TOut, TIn>) => void;
  onInvalidCommand?: (parsed: unknown, bridge: GameBridge<TOut, TIn>) => void;
  onDeliveryError?: (channel: string, err: unknown, msg: TOut) => void;
  onMissingFlutterChannel?: (msg: TOut) => void;
  installErrorListeners?: boolean;
  installUnhandledRejection?: boolean;
  onRuntimeError?: (message: string, bridge: GameBridge<TOut, TIn>) => void;
}

function isStringChannel(value: unknown): value is StringMessageChannel {
  return (
    typeof value === 'object' &&
    value !== null &&
    'postMessage' in value &&
    typeof (value as { postMessage?: unknown }).postMessage === 'function'
  );
}

function extractRejectionMessage(ev: Event): string {
  const reason = (ev as { reason?: unknown }).reason;
  if (reason && typeof reason === 'object' && 'message' in reason) {
    const msg = (reason as { message?: unknown }).message;
    if (msg !== undefined && msg !== null && String(msg).length > 0) {
      return String(msg);
    }
  }
  if (reason !== undefined && reason !== null && String(reason).length > 0) {
    return String(reason);
  }
  return 'Promise rejection';
}

export function createGameBridge<TOut extends { type: string }, TIn>(
  options: GameBridgeOptions<TOut, TIn>
): GameBridge<TOut, TIn> {
  const win: BridgeWindowLike =
    options.win ??
    (typeof window !== 'undefined' ? (window as unknown as BridgeWindowLike) : {});
  const targetOrigin = options.targetOrigin ?? '*';
  const sendToParent = options.sendToParent ?? true;
  const extraChannels = options.extraChannels ?? [];

  let handler: ((cmd: TIn) => void) | undefined;
  let errorListener: ((ev: Event) => void) | undefined;
  let rejectionListener: ((ev: Event) => void) | undefined;

  const deliverStringChannel = (name: string, channel: unknown, json: string, msg: TOut): void => {
    if (!isStringChannel(channel)) {
      if (name === 'FlutterBridge') {
        options.onMissingFlutterChannel?.(msg);
      }
      return;
    }
    try {
      channel.postMessage(json);
    } catch (err) {
      options.onDeliveryError?.(name, err, msg);
    }
  };

  const removeListeners = (): void => {
    if (!win.removeEventListener) {
      errorListener = undefined;
      rejectionListener = undefined;
      return;
    }
    if (errorListener) {
      win.removeEventListener('error', errorListener);
      errorListener = undefined;
    }
    if (rejectionListener) {
      win.removeEventListener('unhandledrejection', rejectionListener);
      rejectionListener = undefined;
    }
  };

  const bridge: GameBridge<TOut, TIn> = {
    attach(nextHandler: (cmd: TIn) => void): () => void {
      handler = nextHandler;
      const existingRaw = win[options.globalKey];
      const existing =
        existingRaw && typeof existingRaw === 'object'
          ? (existingRaw as Record<string, unknown>)
          : {};
      const handle: GlobalCommandHandle<TIn> = {
        ...existing,
        command: (input: string | TIn) => bridge.receive(input),
      };
      win[options.globalKey] = handle;

      if (win.addEventListener && options.onRuntimeError) {
        if (options.installErrorListeners && !errorListener) {
          errorListener = (ev: Event) => {
            const rawMsg = (ev as Partial<ErrorEvent>).message;
            const message = rawMsg ? String(rawMsg) : 'Lỗi runtime không xác định';
            options.onRuntimeError?.(message, bridge);
          };
          win.addEventListener('error', errorListener);
        }
        if (options.installUnhandledRejection && !rejectionListener) {
          rejectionListener = (ev: Event) => {
            options.onRuntimeError?.(extractRejectionMessage(ev), bridge);
          };
          win.addEventListener('unhandledrejection', rejectionListener);
        }
      }

      return () => bridge.dispose();
    },

    send(msg: TOut): void {
      const json = JSON.stringify(msg);
      deliverStringChannel('FlutterBridge', win.FlutterBridge, json, msg);

      for (const extra of extraChannels) {
        if (extra.when && !extra.when(msg)) continue;
        deliverStringChannel(extra.name, win[extra.name], json, msg);
      }

      const parentWin = win.parent;
      if (
        sendToParent &&
        parentWin &&
        parentWin !== (win as unknown as ParentMessageWindow) &&
        typeof parentWin.postMessage === 'function'
      ) {
        const parentPayload = options.transformParentMessage
          ? options.transformParentMessage(msg)
          : msg;
        try {
          parentWin.postMessage(parentPayload, targetOrigin);
        } catch (err) {
          options.onDeliveryError?.('parent', err, msg);
        }
      }
    },

    receive(input: string | TIn): void {
      let parsed: unknown = input;
      if (typeof input === 'string') {
        try {
          parsed = JSON.parse(input);
        } catch {
          options.onInvalidJson?.(input, bridge);
          return;
        }
      }
      if (!options.validate(parsed)) {
        options.onInvalidCommand?.(parsed, bridge);
        return;
      }
      handler?.(parsed);
    },

    dispose(): void {
      handler = undefined;
      removeListeners();
    },
  };

  return bridge;
}
