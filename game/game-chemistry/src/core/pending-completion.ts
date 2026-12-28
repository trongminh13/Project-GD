import type * as THREE from 'three';
import type { MissionOutcome } from './state-machine';
import type { TargetBeaker } from '../scene/glassware';

/** Hoàn thành NV5 theo dt (tự đóng băng khi paused, tự hủy khi actionEpoch đổi). */
export interface PendingCompletion {
  outcome: MissionOutcome;
  startColor: THREE.Color;
  endColor: THREE.Color;
  elapsed: number;
  duration: number;
  epoch: number;
}

export interface PendingCompletionDeps {
  beaker: Pick<TargetBeaker, 'setLiquid'>;
  isEpochValid: (epoch: number) => boolean;
}

export interface PendingCompletionController {
  schedule: (completion: PendingCompletion | null) => void;
  clear: () => void;
  tick: (dt: number, onComplete: (outcome: MissionOutcome) => void) => void;
  hasPending: () => boolean;
}

export function createPendingCompletionController(
  deps: PendingCompletionDeps
): PendingCompletionController {
  let pending: PendingCompletion | null = null;

  function schedule(completion: PendingCompletion | null): void {
    pending = completion;
  }

  function clear(): void {
    pending = null;
  }

  function tick(dt: number, onComplete: (outcome: MissionOutcome) => void): void {
    if (!pending) return;
    const c = pending;
    if (!deps.isEpochValid(c.epoch)) {
      pending = null;
      return;
    }
    c.elapsed += dt;
    const t = Math.min(1, c.elapsed / c.duration);
    const color = c.startColor.clone().lerp(c.endColor, t);
    deps.beaker.setLiquid(0.75, `#${color.getHexString()}`);
    if (t >= 1) {
      pending = null;
      onComplete(c.outcome);
    }
  }

  return {
    schedule,
    clear,
    tick,
    hasPending: () => pending !== null,
  };
}
