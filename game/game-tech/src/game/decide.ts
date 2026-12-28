export interface TapState {
  right?: string;
  left?: string;
  busy: boolean;
  queued?: string;
}

export type TapDecision =
  | { action: 'none' }
  | { action: 'queue'; assemblyId: string }
  | { action: 'grabRight'; assemblyId: string }
  | { action: 'grabLeftThenCombine'; assemblyId: string };

export function decideTap(state: TapState, tappedAssemblyId: string): TapDecision {
  if (!tappedAssemblyId) return { action: 'none' };
  if (state.busy) {
    if (tappedAssemblyId === state.right || tappedAssemblyId === state.left) {
      return { action: 'none' };
    }
    return { action: 'queue', assemblyId: tappedAssemblyId };
  }
  if (tappedAssemblyId === state.right || tappedAssemblyId === state.left) {
    return { action: 'none' };
  }
  if (!state.right) {
    return { action: 'grabRight', assemblyId: tappedAssemblyId };
  }
  return { action: 'grabLeftThenCombine', assemblyId: tappedAssemblyId };
}
