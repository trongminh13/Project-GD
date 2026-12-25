import type { FirstPersonRig } from '../../../shared/three-kit';
import { cancelActiveAction } from './action-cancellation';
import type { HandController } from './hand-controller';
import type { ChemistrySfx } from './sfx';
import type { ChemistryStateMachine } from './state-machine';
import type { LabAnimator } from '../scene/animations';
import type { ChemistryFxSystem } from '../scene/fx-particles';
import type { LabToolsRig } from '../scene/tools';

export interface MissionResetDeps {
  rig: Pick<FirstPersonRig, 'returnToRest'>;
  toolsRig: Pick<LabToolsRig, 'resetLitmusFresh'>;
  animator: Pick<LabAnimator, 'stopStream'>;
  fx: Pick<ChemistryFxSystem, 'clearAll'>;
  sfx: Pick<ChemistrySfx, 'stopAll'>;
  sm: Pick<ChemistryStateMachine, 'isSessionCompleted' | 'resetSession' | 'resetCurrentMission'>;
  hands: Pick<
    HandController,
    | 'bumpEpoch'
    | 'getEpoch'
    | 'clearPending'
    | 'isEpochValid'
    | 'setBusy'
    | 'getHeldBottle'
    | 'getHeldTool'
    | 'releaseHeldBottle'
    | 'releaseHeldTool'
    | 'forceRestoreAll'
  >;
  clearPendingCompletion: () => void;
  hideSummary: () => void;
  setupMissionScene: () => void;
  syncHud: () => void;
  onSessionAutoReset: () => void;
}

export function createMissionResetter(deps: MissionResetDeps) {
  const { rig, toolsRig, animator, fx, sfx, sm, hands } = deps;

  return async function resetCurrentMissionSmoothly(resetEntireSession = false): Promise<void> {
    cancelActiveAction({
      invalidate: () => { hands.bumpEpoch(); },
      clearPending: () => { hands.clearPending(); deps.clearPendingCompletion(); },
      stopVisuals: () => { animator.stopStream(fx as ChemistryFxSystem); fx.clearAll(); },
      stopAudio: () => sfx.stopAll(),
    });
    const epoch = hands.getEpoch();
    const resetSession = resetEntireSession || sm.isSessionCompleted();
    hands.setBusy(true);
    await Promise.all([
      hands.getHeldBottle() ? hands.releaseHeldBottle(epoch) : Promise.resolve(),
      hands.getHeldTool() ? hands.releaseHeldTool(epoch) : Promise.resolve(),
      rig.returnToRest('left'),
      rig.returnToRest('right'),
    ]);
    if (!hands.isEpochValid(epoch)) return;

    hands.forceRestoreAll();
    toolsRig.resetLitmusFresh();
    if (resetSession) {
      sm.resetSession();
      if (!resetEntireSession) deps.onSessionAutoReset();
    } else {
      sm.resetCurrentMission();
    }
    deps.hideSummary();
    deps.setupMissionScene();
    hands.setBusy(false);
    deps.syncHud();
  };
}
