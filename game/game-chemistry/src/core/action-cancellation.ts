export interface ActionCancellationCallbacks {
  invalidate: () => void;
  clearPending: () => void;
  stopVisuals: () => void;
  stopAudio: () => void;
}

/** Shared cancellation order for Drop and Reset controls. */
export function cancelActiveAction(callbacks: ActionCancellationCallbacks): void {
  callbacks.invalidate();
  callbacks.clearPending();
  callbacks.stopVisuals();
  callbacks.stopAudio();
}
