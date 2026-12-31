import * as THREE from 'three';
import { AlertTriangle, Beaker, Flame, TestTube } from 'lucide';
import {
  Easing,
  type FirstPersonRig,
  type TweenManager,
} from '../../../shared/three-kit';
import type { ToolId } from './chemistry-data';
import { isPourAngleReady } from './contact-sequence';
import type { HandController } from './hand-controller';
import type { PendingCompletionController } from './pending-completion';
import type { ChemistrySfx } from './sfx';
import type { ChemistryStateMachine, MissionOutcome } from './state-machine';
import type { LabAnimator } from '../scene/animations';
import type { ChemistryFxSystem } from '../scene/fx-particles';
import type { InteractiveBottle, TargetBeaker } from '../scene/glassware';
import {
  computeWorldPourWristQuat,
  DEFAULT_POUR_TILT_RAD,
  getSideGraspQuat,
} from '../scene/hand-poses';
import { returnWristUpright, tiltWristAndAlignSpout } from './pour-kinematics';
import type { MissionScene } from '../scene/mission-scene';
import type { LabToolsRig } from '../scene/tools';
import type { ChemistryHud } from '../ui/hud';

export interface LabActionsDeps {
  camera: THREE.Camera;
  domElement: HTMLElement;
  rig: FirstPersonRig;
  tweens: TweenManager;
  beaker: TargetBeaker;
  toolsRig: LabToolsRig;
  animator: LabAnimator;
  fx: ChemistryFxSystem;
  sfx: ChemistrySfx;
  sm: ChemistryStateMachine;
  hud: Pick<ChemistryHud, 'notify'>;
  missionScene: Pick<MissionScene, 'activeBottles' | 'getInteractMeshes'>;
  hands: HandController;
  pendingCompletion: Pick<PendingCompletionController, 'schedule'>;
  syncHud: () => void;
  onMissionSuccess: (outcome: MissionOutcome) => void;
}

export interface LabActions {
  queueOrRunPartAction: (partId: string) => void;
  handlePartAction: (id: string) => void;
  handleTap: (clientX: number, clientY: number) => void;
}

export function createLabActions(deps: LabActionsDeps): LabActions {
  const {
    camera,
    domElement,
    rig,
    tweens,
    beaker,
    toolsRig,
    animator,
    fx,
    sfx,
    sm,
    hud,
    missionScene,
    hands,
  } = deps;

  const raycaster = new THREE.Raycaster();
  const pointer = new THREE.Vector2();

  async function pourHeldBottle(
    bottle: InteractiveBottle,
    pourRes: ReturnType<ChemistryStateMachine['pourReagent']>
  ): Promise<void> {
    hands.resetHeldItemRotation();
    const epoch = hands.getEpoch();
    const side = hands.getHeldBottleSide() ?? 'right';
    hands.setBusy(true);
    try {
      const sign = side === 'right' ? 1 : -1;
      const arm = rig.getArm(side);
      const baseWristQuat = getSideGraspQuat(side);
      const tiltWristQuat = computeWorldPourWristQuat(baseWristQuat, side, DEFAULT_POUR_TILT_RAD);
      bottle.setCapOpen(true);
      const pourApproachWorld = new THREE.Vector3(
        beaker.group.position.x + sign * 0.11,
        beaker.group.position.y + 0.21,
        beaker.group.position.z + 0.02
      );
      const targetMouthPos = new THREE.Vector3(
        beaker.group.position.x,
        beaker.group.position.y + 0.21,
        beaker.group.position.z
      );
      const streamBottom = new THREE.Vector3(
        beaker.group.position.x,
        beaker.group.position.y + 0.04,
        beaker.group.position.z
      );

      await rig.reachTo(side, pourApproachWorld, 'power', {
        grabQuat: baseWristQuat,
        approachOffset: new THREE.Vector3(),
        keepPose: true,
      });
      if (!hands.isEpochValid(epoch)) return;
      if (!isPourAngleReady(DEFAULT_POUR_TILT_RAD)) return;

      await tiltWristAndAlignSpout({
        arm,
        tweens,
        getBottle: () => bottle,
        startWristQuat: baseWristQuat,
        endWristQuat: tiltWristQuat,
        targetMouthPos,
        duration: 0.28,
        isEpochValid: () => hands.isEpochValid(epoch),
      });
      if (!hands.isEpochValid(epoch)) return;

      animator.startStreamFromBottle(bottle, streamBottom, bottle.color);
      const nextFill = Math.min(0.82, pourRes.pouredCount * 0.34);
      beaker.setLiquid(nextFill, pourRes.resultColor ?? bottle.color);
      if (pourRes.fx) {
        fx.trigger(pourRes.fx, beaker.group.position, pourRes.resultColor);
        if (pourRes.fx.includes('bubbles')) sfx.playBubbles();
      }

      await tweens.to(0.55, () => {}, Easing.linear);
      if (!hands.isEpochValid(epoch)) return;
      animator.stopStream(fx);
      bottle.setCapOpen(false);

      await returnWristUpright(
        arm,
        tweens,
        tiltWristQuat,
        baseWristQuat,
        0.18,
        () => hands.isEpochValid(epoch)
      );
      if (!hands.isEpochValid(epoch)) return;

      await hands.releaseHeldBottle(epoch);
      if (!hands.isEpochValid(epoch)) return;

      if (pourRes.completed) {
        sfx.playSuccess();
        deps.onMissionSuccess(pourRes.completed);
      } else if (pourRes.needsHeat) {
        hud.notify(Flame, 'Đã đủ thuốc thử!', 'Chạm đèn cồn để đun nóng.');
        deps.syncHud();
      } else {
        deps.syncHud();
      }
    } finally {
      animator.stopStream(fx);
      if (hands.isEpochValid(epoch)) {
        hands.setBusy(false);
        hands.runPendingActionIfAny();
      }
    }
  }

  /** Hàng đợi 1-slot chung cho chạm nhãn và chạm trực tiếp vật thể 3D. */
  function queueOrRunPartAction(partId: string): void {
    if (sm.isMissionCompleted()) return;
    if (hands.isBusy()) {
      hands.setPendingAction(() => queueOrRunPartAction(partId));
      return;
    }
    handlePartAction(partId);
  }

  function handlePartAction(id: string): void {
    const heldBottle = hands.getHeldBottle();
    const bottle = missionScene.activeBottles.find((b) => b.id === id);
    if (bottle) {
      if (heldBottle?.id === bottle.id) {
        // Chạm lại lọ mẫu đang cầm → nhắc/hiển thị Quan sát & Ngửi
        if (sm.getCurrentMission().kind === 'identify') {
          hud.notify(
            TestTube,
            'Đang cầm mẫu',
            'Chọn "Quan sát" hoặc "Ngửi" phía dưới, hoặc chạm dụng cụ để thử.'
          );
          deps.syncHud();
        }
        return;
      }
      void hands.pickBottle(bottle);
      return;
    }

    if (id === 'litmus' || id === 'ph' || id === 'conductivity') {
      if (hands.getHeldTool()?.id === id) return;
      void hands.pickToolLeft(id as ToolId);
      return;
    }

    if (id === 'target_beaker') {
      if (!heldBottle || heldBottle.kind !== 'reagent') {
        hud.notify(
          Beaker,
          'Cần chọn hóa chất',
          'Chạm một lọ hóa chất để nhấc lên trước rồi chạm cốc để rót.'
        );
        return;
      }
      const held = heldBottle;
      sfx.playPour();
      const pourRes = sm.pourReagent(held.id);
      if (!pourRes.accepted) {
        sfx.playError();
        hud.notify(
          AlertTriangle,
          'Chưa thể rót',
          pourRes.reason === 'already_added'
            ? 'Chất này đã rót vào cốc rồi.'
            : 'Thuốc thử chưa phù hợp với mục tiêu hiện tại.'
        );
        deps.syncHud();
        return;
      }
      void pourHeldBottle(held, pourRes);
      return;
    }

    if (id === 'alcohol_burner') {
      const res = sm.toggleHeat();
      sfx.playBurner(res.heatOn);
      toolsRig.burner.setOn(res.heatOn);
      const burnerPos = new THREE.Vector3();
      toolsRig.burner.group.getWorldPosition(burnerPos);
      burnerPos.y += 0.065;
      burnerPos.z += 0.025;
      hands.setBusy(true);
      const epoch = hands.getEpoch();
      void rig
        .reachTo('right', burnerPos, 'point', {
          grabEuler: new THREE.Euler(Math.PI * 0.32, 0, Math.PI + 0.25),
          gripOffsetLocal: new THREE.Vector3(0, 0.08, -0.02),
          approachOffset: new THREE.Vector3(0.02, 0.05, 0.04),
        })
        .then(async () => {
        if (!hands.isEpochValid(epoch)) return;
        await rig.returnToRest('right');
        if (!hands.isEpochValid(epoch)) return;
        hands.setBusy(false);
        hands.runPendingActionIfAny();
      });
      if (res.completed) {
        const startColor = beaker.targetColor.clone();
        const endColor = new THREE.Color(res.resultColor ?? '#111827');
        beaker.setLiquid(0.75, `#${startColor.getHexString()}`);
        if (res.fx) fx.trigger(res.fx, beaker.group.position, `#${endColor.getHexString()}`);
        sfx.playSuccess();
        deps.pendingCompletion.schedule({
          outcome: res.completed,
          startColor,
          endColor,
          elapsed: 0,
          duration: 0.9,
          epoch: hands.getEpoch(),
        });
      } else {
        hud.notify(Flame, 'Đèn cồn', res.heatOn ? 'Đã bật đèn cồn.' : 'Đã tắt đèn cồn.');
      }
      deps.syncHud();
    }
  }

  function handleTap(clientX: number, clientY: number): void {
    if (sm.isMissionCompleted()) return;
    const rect = domElement.getBoundingClientRect();
    pointer.x = ((clientX - rect.left) / rect.width) * 2 - 1;
    pointer.y = -((clientY - rect.top) / rect.height) * 2 + 1;

    raycaster.setFromCamera(pointer, camera);
    const meshes = missionScene.getInteractMeshes(
      sm.getCurrentMission(),
      hands.getHeldBottle()?.id ?? null,
      hands.getHeldTool()?.id ?? null
    );
    const hits = raycaster.intersectObjects(meshes, false);

    if (hands.isBusy()) {
      // Chạm vùng trống khi đang bận KHÔNG xóa pendingAction đã xếp hợp lệ.
      if (hits.length > 0) {
        const id = (hits[0].object.userData as { id: string }).id;
        hands.setPendingAction(() => queueOrRunPartAction(id));
      }
      return;
    }

    if (hits.length === 0) {
      hands.clearPending();
      sm.clearSelection();
      if (hands.getHeldBottle() || hands.getHeldTool()) {
        hands.setBusy(true);
        const epoch = hands.getEpoch();
        void Promise.all([
          hands.getHeldBottle() ? hands.releaseHeldBottle(epoch) : Promise.resolve(),
          hands.getHeldTool() ? hands.releaseHeldTool(epoch) : Promise.resolve(),
        ]).finally(() => {
          if (hands.isEpochValid(epoch)) hands.setBusy(false);
          deps.syncHud();
        });
      } else {
        deps.syncHud();
      }
      return;
    }

    const data = hits[0].object.userData as { id: string };
    queueOrRunPartAction(data.id);
  }

  return { queueOrRunPartAction, handlePartAction, handleTap };
}
