import * as THREE from 'three';
import {
  Easing,
  type FirstPersonRig,
  type HandSide,
  type TweenManager,
} from '../../../shared/three-kit';
import { cancelActiveAction } from './action-cancellation';
import { findSample, type ToolId } from './chemistry-data';
import type { ChemistrySfx } from './sfx';
import type { ChemistryStateMachine } from './state-machine';
import type { LabAnimator } from '../scene/animations';
import type { ChemistryFxSystem } from '../scene/fx-particles';
import type { InteractiveBottle } from '../scene/glassware';
import { getSocketLocalPosition } from '../scene/grip-transform';
import {
  computeUprightBottleLocalQuat,
  getBottleGripLocal,
  getSideGraspQuat,
} from '../scene/hand-poses';
import type { LabToolMesh, LabToolsRig } from '../scene/tools';

export interface HandControllerDeps {
  scene: THREE.Scene;
  rig: FirstPersonRig;
  tweens: TweenManager;
  toolsRig: LabToolsRig;
  animator: LabAnimator;
  fx: ChemistryFxSystem;
  sfx: ChemistrySfx;
  sm: ChemistryStateMachine;
  restorePropsToHome: () => void;
  syncHud: () => void;
  clearPendingCompletion: () => void;
  isPaused?: () => boolean;
  runTwoHandTest: (toolId: ToolId, epoch: number) => Promise<void>;
}

export interface HandController {
  getHeldBottle: () => InteractiveBottle | null;
  getHeldBottleSide: () => HandSide | null;
  getHeldTool: () => LabToolMesh | null;
  isBusy: () => boolean;
  setBusy: (busy: boolean) => void;
  getEpoch: () => number;
  isEpochValid: (epoch: number) => boolean;
  bumpEpoch: () => number;
  setPendingAction: (action: (() => void) | null) => void;
  clearPending: () => void;
  runPendingActionIfAny: () => void;
  forceRestoreAll: () => void;
  putDownHeldItems: () => void;
  releaseHeldBottle: (epoch?: number) => Promise<void>;
  releaseHeldTool: (epoch?: number) => Promise<void>;
  pickBottle: (bottle: InteractiveBottle, runAutoTestIfToolHeld?: boolean) => Promise<void>;
  pickToolLeft: (toolId: ToolId) => Promise<void>;
}

export function createHandController(deps: HandControllerDeps): HandController {
  const { scene, rig, tweens, toolsRig, animator, fx, sfx, sm } = deps;

  let heldBottle: InteractiveBottle | null = null;
  let heldBottleSide: HandSide | null = null;
  let heldTool: LabToolMesh | null = null;
  let busy = false;
  let actionEpoch = 0;
  let pendingAction: (() => void) | null = null;

  function getSideForBottle(bottle: InteractiveBottle): HandSide {
    const mission = sm.getCurrentMission();
    if (mission.kind === 'identify') return 'right'; // Tay phải luôn cầm lọ mẫu để tay trái cầm dụng cụ test
    return bottle.homePos.x < -0.02 ? 'left' : 'right';
  }

  const isPaused = deps.isPaused ?? (() => false);

  function runPendingActionIfAny(): void {
    if (isPaused()) return;
    const next = pendingAction;
    pendingAction = null;
    if (next && !busy && !sm.isMissionCompleted()) next();
  }

  function forceRestoreAll(): void {
    deps.clearPendingCompletion();
    animator.stopStream(fx);
    deps.restorePropsToHome();
    heldBottle = null;
    heldBottleSide = null;
    heldTool = null;
  }

  async function releaseHeldBottle(epoch = actionEpoch): Promise<void> {
    const bottle = heldBottle;
    const side = heldBottleSide;
    if (!bottle || !side) return;
    heldBottle = null;
    heldBottleSide = null;
    bottle.setCapOpen(false);

    scene.attach(bottle.group);
    const startPos = bottle.group.position.clone();
    const startQuat = bottle.group.quaternion.clone();
    const startScale = bottle.group.scale.clone();
    const endScale = new THREE.Vector3(1, 1, 1);

    rig.getArm(side).hand.setPose('open', 0.14);
    const moveBack = tweens.to(
      0.3,
      (t) => {
        if (epoch !== actionEpoch) return;
        bottle.group.position.lerpVectors(startPos, bottle.homePos, t);
        bottle.group.quaternion.slerpQuaternions(startQuat, bottle.homeQuat, t);
        bottle.group.scale.lerpVectors(startScale, endScale, t);
      },
      Easing.easeOutCubic
    );
    await Promise.all([moveBack, rig.returnToRest(side)]);
    if (epoch !== actionEpoch) return;
    bottle.group.position.copy(bottle.homePos);
    bottle.group.quaternion.copy(bottle.homeQuat);
    bottle.group.scale.set(1, 1, 1);
  }

  async function releaseHeldTool(epoch = actionEpoch): Promise<void> {
    const tool = heldTool;
    if (!tool) return;
    heldTool = null;

    toolsRig.group.attach(tool.group);
    const startPos = tool.group.position.clone();
    const startQuat = tool.group.quaternion.clone();
    const startScale = tool.group.scale.clone();
    const endScale = new THREE.Vector3(1, 1, 1);

    rig.getArm('left').hand.setPose('open', 0.14);
    const moveBack = tweens.to(
      0.28,
      (t) => {
        if (epoch !== actionEpoch) return;
        tool.group.position.lerpVectors(startPos, tool.homePos, t);
        tool.group.quaternion.slerpQuaternions(startQuat, tool.homeQuat, t);
        tool.group.scale.lerpVectors(startScale, endScale, t);
      },
      Easing.easeOutCubic
    );
    await Promise.all([moveBack, rig.returnToRest('left')]);
    if (epoch !== actionEpoch) return;
    tool.group.position.copy(tool.homePos);
    tool.group.quaternion.copy(tool.homeQuat);
    tool.group.scale.set(1, 1, 1);
    tool.setActive(false);
  }

  function putDownHeldItems(): void {
    cancelActiveAction({
      invalidate: () => { actionEpoch += 1; },
      clearPending: () => { pendingAction = null; deps.clearPendingCompletion(); },
      stopVisuals: () => { animator.stopStream(fx); fx.clearAll(); },
      stopAudio: () => sfx.stopAll(),
    });
    const mission = sm.getCurrentMission();
    if (mission.kind === 'identify' && sm.getTestedTools().includes('litmus')) {
      toolsRig.setLitmusResult(findSample(mission.targetId).litmus);
    } else if (mission.kind === 'identify') {
      toolsRig.resetLitmusFresh();
    }
    const epoch = actionEpoch;
    busy = true;
    void Promise.all([
      heldBottle ? releaseHeldBottle(epoch) : Promise.resolve(),
      heldTool ? releaseHeldTool(epoch) : Promise.resolve(),
      rig.returnToRest('left'),
      rig.returnToRest('right'),
    ]).finally(() => {
      if (epoch !== actionEpoch) return;
      busy = false;
      deps.syncHud();
    });
  }

  async function pickBottle(bottle: InteractiveBottle, runAutoTestIfToolHeld = true): Promise<void> {
    if (isPaused()) return;
    const epoch = actionEpoch;
    busy = true;
    try {
      if (heldBottle && heldBottle.id !== bottle.id) {
        await releaseHeldBottle(epoch);
        if (epoch !== actionEpoch) return;
      }
      if (heldBottle?.id === bottle.id) return;

      const side = getSideForBottle(bottle);
      // Nếu ở NV3–5 mà tay đối diện đang cầm lọ khác thì trả trước (khóa 1 lọ mỗi lúc ở chế độ phản ứng)
      if (heldTool && side === 'left') {
        await releaseHeldTool(epoch);
        if (epoch !== actionEpoch) return;
      }

      const gripLocal = getBottleGripLocal(side);
      bottle.group.updateMatrixWorld(true);
      const gripWorld = gripLocal.clone().applyMatrix4(bottle.group.matrixWorld);
      const arm = rig.getArm(side);
      sfx.playGlassTap();
      await rig.reachTo(side, gripWorld, 'power', {
        grabQuat: getSideGraspQuat(side),
        approachOffset: new THREE.Vector3(side === 'right' ? 0.065 : -0.065, 0.015, 0.02),
      });
      if (epoch !== actionEpoch) return;

      arm.hand.gripSocket.attach(bottle.group);
      heldBottle = bottle;
      heldBottleSide = side;

      // Slide the bottle into the grip while preserving the contact point at the socket.
      const startPos = bottle.group.position.clone();
      const startQuat = bottle.group.quaternion.clone();
      const targetQuat = computeUprightBottleLocalQuat(rig, side);
      const targetLocalPos = getSocketLocalPosition(gripLocal, targetQuat);

      await Promise.all([
        tweens.to(
          0.26,
          (t) => {
            if (epoch !== actionEpoch) return;
            bottle.group.position.lerpVectors(startPos, targetLocalPos, t);
            bottle.group.quaternion.slerpQuaternions(startQuat, targetQuat, t);
          },
          Easing.easeOutCubic
        ),
        rig.liftToInspect(side),
      ]);
      if (epoch !== actionEpoch) return;

      sm.select(bottle.kind, bottle.id);
      deps.syncHud();

      // Nếu tay trái đã cầm sẵn dụng cụ (người chơi bấm dụng cụ trước rồi mới bấm lọ mẫu) → chạy test 2 tay
      if (runAutoTestIfToolHeld && heldTool && sm.getCurrentMission().kind === 'identify') {
        await deps.runTwoHandTest(heldTool.id, epoch);
      }
    } finally {
      if (epoch === actionEpoch) {
        busy = false;
        deps.syncHud();
        runPendingActionIfAny();
      }
    }
  }

  async function pickToolLeft(toolId: ToolId): Promise<void> {
    if (isPaused()) return;
    const epoch = actionEpoch;
    const tool = toolsRig.tools[toolId];
    busy = true;
    try {
      if (heldTool && heldTool.id !== toolId) {
        await releaseHeldTool(epoch);
        if (epoch !== actionEpoch) return;
      }
      if (heldTool?.id === toolId) return;

      const gripLocal = toolId === 'litmus'
        ? new THREE.Vector3(-0.0123, 0.015, -0.0338)
        : tool.gripLocal.clone();
      tool.group.updateMatrixWorld(true);
      const gripWorld = gripLocal.clone().applyMatrix4(tool.group.matrixWorld);
      const arm = rig.getArm('left');
      sfx.playGlassTap();
      await rig.reachTo('left', gripWorld, toolId === 'litmus' ? 'pinch' : 'power', {
        grabQuat: getSideGraspQuat('left'),
        approachOffset: new THREE.Vector3(-0.04, 0.06, 0.02),
      });
      if (epoch !== actionEpoch) return;

      arm.hand.gripSocket.attach(tool.group);
      heldTool = tool;
      tool.setActive(true);

      const startPos = tool.group.position.clone();
      const startQuat = tool.group.quaternion.clone();
      const targetQuat = computeUprightBottleLocalQuat(rig, 'left');
      const targetPos = getSocketLocalPosition(gripLocal, targetQuat);

      await Promise.all([
        tweens.to(
          0.24,
          (t) => {
            if (epoch !== actionEpoch) return;
            tool.group.position.lerpVectors(startPos, targetPos, t);
            tool.group.quaternion.slerpQuaternions(startQuat, targetQuat, t);
          },
          Easing.easeOutCubic
        ),
        toolId === 'litmus' ? Promise.resolve() : rig.liftToInspect('left'),
      ]);
      if (epoch !== actionEpoch) return;

      deps.syncHud();
      if (heldBottle && heldBottle.kind === 'sample') {
        await deps.runTwoHandTest(toolId, epoch);
      }
    } finally {
      if (epoch === actionEpoch) {
        busy = false;
        deps.syncHud();
        runPendingActionIfAny();
      }
    }
  }

  return {
    getHeldBottle: () => heldBottle,
    getHeldBottleSide: () => heldBottleSide,
    getHeldTool: () => heldTool,
    isBusy: () => busy,
    setBusy: (next) => { busy = next; },
    getEpoch: () => actionEpoch,
    isEpochValid: (epoch) => epoch === actionEpoch,
    bumpEpoch: () => { actionEpoch += 1; return actionEpoch; },
    setPendingAction: (action) => { pendingAction = action; },
    clearPending: () => { pendingAction = null; },
    runPendingActionIfAny,
    forceRestoreAll,
    putDownHeldItems,
    releaseHeldBottle,
    releaseHeldTool,
    pickBottle,
    pickToolLeft,
  };
}
