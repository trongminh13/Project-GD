import * as THREE from 'three';
import { AlertTriangle, Droplets, FlaskConical, Gauge, Zap } from 'lucide';
import {
  Easing,
  type FirstPersonRig,
  type HandSide,
  type TweenManager,
} from '../../../shared/three-kit';
import { findSample, TOOL_LABELS, type ToolId } from './chemistry-data';
import { isPourAngleReady, runContactSequence } from './contact-sequence';
import type { ChemistrySfx } from './sfx';
import type { ChemistryStateMachine } from './state-machine';
import type { LabAnimator } from '../scene/animations';
import type { ChemistryFxSystem } from '../scene/fx-particles';
import type { InteractiveBottle, TargetBeaker } from '../scene/glassware';
import { getSocketLocalPosition } from '../scene/grip-transform';
import {
  computeWorldPourWristQuat,
  DEFAULT_POUR_TILT_RAD,
  getSideGraspQuat,
} from '../scene/hand-poses';
import { returnWristUpright, syncArm, tiltWristAndAlignSpout } from './pour-kinematics';
import type { LabToolsRig, LabToolMesh } from '../scene/tools';
import type { ChemistryHud } from '../ui/hud';

export interface TwoHandActionDeps {
  rig: FirstPersonRig;
  tweens: TweenManager;
  beaker: TargetBeaker;
  toolsRig: LabToolsRig;
  animator: LabAnimator;
  fx: ChemistryFxSystem;
  sfx: ChemistrySfx;
  sm: ChemistryStateMachine;
  hud: Pick<ChemistryHud, 'notify'>;
  getHeldBottle: () => InteractiveBottle | null;
  getHeldBottleSide: () => HandSide | null;
  getHeldTool: () => LabToolMesh | null;
  isEpochValid: (epoch: number) => boolean;
  releaseHeldTool: (epoch: number) => Promise<void>;
  resetHeldItemRotation: () => void;
  syncHud: () => void;
}

export interface TwoHandActions {
  pourSampleIntoBeakerIfNeeded: (epoch: number) => Promise<boolean>;
  executeTwoHandTest: (toolId: ToolId, epoch: number) => Promise<void>;
}

export function createTwoHandActions(deps: TwoHandActionDeps): TwoHandActions {
  const { rig, tweens, beaker, toolsRig, animator, fx, sfx, sm, hud } = deps;

  async function pourSampleIntoBeakerIfNeeded(epoch: number): Promise<boolean> {
    deps.resetHeldItemRotation();
    const mission = sm.getCurrentMission();
    const bottle = deps.getHeldBottle();
    if (mission.kind !== 'identify' || sm.hasSampleInBeaker() || !bottle) return true;
    const sample = findSample(mission.targetId);
    beaker.group.visible = true;
    beaker.resetLiquid();

    // Tay phải đưa lọ mẫu tới phía trên miệng cốc rồi xoay đồng thời cổ tay + chai rót đúng tâm cốc
    bottle.setCapOpen(true);
    const arm = rig.getArm('right');
    const baseWristQuat = getSideGraspQuat('right');
    const tiltWristQuat = computeWorldPourWristQuat(baseWristQuat, 'right', DEFAULT_POUR_TILT_RAD);
    const pourWorld = new THREE.Vector3(
      beaker.group.position.x + 0.1,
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
    await rig.reachTo('right', pourWorld, 'power', {
      grabQuat: baseWristQuat,
      approachOffset: new THREE.Vector3(),
      keepPose: true,
    });
    if (!deps.isEpochValid(epoch)) return false;
    if (!isPourAngleReady(DEFAULT_POUR_TILT_RAD)) return false;

    await tiltWristAndAlignSpout({
      arm,
      tweens,
      getBottle: () => deps.getHeldBottle(),
      startWristQuat: baseWristQuat,
      endWristQuat: tiltWristQuat,
      targetMouthPos,
      duration: 0.26,
      isEpochValid: () => deps.isEpochValid(epoch),
    });
    if (!deps.isEpochValid(epoch)) return false;

    sfx.playPour();
    const pouringBottle = deps.getHeldBottle();
    if (!pouringBottle) return false;
    animator.startStreamFromBottle(pouringBottle, streamBottom, sample.color);
    beaker.setLiquid(0.45, sample.color);
    await tweens.to(0.42, () => {}, Easing.linear);
    if (!deps.isEpochValid(epoch)) return false;

    animator.stopStream(fx);
    await returnWristUpright(
      arm,
      tweens,
      tiltWristQuat,
      baseWristQuat,
      0.18,
      () => deps.isEpochValid(epoch)
    );
    deps.getHeldBottle()?.setCapOpen(false);
    sm.pourSampleToBeaker();
    await rig.liftToInspect('right');
    return deps.isEpochValid(epoch);
  }

  async function executeTwoHandTest(toolId: ToolId, epoch: number): Promise<void> {
    deps.resetHeldItemRotation();
    const mission = sm.getCurrentMission();
    if (mission.kind !== 'identify' || !deps.getHeldBottle() || !deps.getHeldTool()) return;
    // Reassert the held sample as selected before the delayed contact commit.
    const initialBottle = deps.getHeldBottle()!;
    sm.select(initialBottle.kind, initialBottle.id);
    const sample = findSample(mission.targetId);

    if (toolId === 'litmus') {
      // Invariant: in identify missions, left = tool (litmus strip), right = sample bottle.
      const pourSide = deps.getHeldBottleSide() ?? 'right';
      const arm = rig.getArm(pourSide);
      const basePourWristQuat = getSideGraspQuat(pourSide);
      const tiltWristQuat = computeWorldPourWristQuat(basePourWristQuat, pourSide, DEFAULT_POUR_TILT_RAD);
      let startWristQuat: THREE.Quaternion | null = null;

      const testRes = await runContactSequence(
        async () => {
          const bottle = deps.getHeldBottle();
          const tool = deps.getHeldTool();
          if (!bottle || !tool || !deps.isEpochValid(epoch)) return;
          const paper = new THREE.Vector3();
          const socket = new THREE.Vector3();
          const spout = new THREE.Vector3();
          tool.contactAnchor.getWorldPosition(paper);
          arm.hand.gripSocket.getWorldPosition(socket);
          bottle.spoutAnchor.getWorldPosition(spout);

          startWristQuat = arm.wristOrientTarget.clone();
          // Switch the inspecting arm to manual mode without changing its current pose or opening fingers.
          await rig.reachTo(pourSide, socket, 'power', {
            grabQuat: startWristQuat.clone(),
            gripOffsetLocal: arm.hand.gripSocket.position.clone(),
            approachOffset: new THREE.Vector3(),
            keepPose: true,
          });
          const liveBottle = deps.getHeldBottle();
          const liveTool = deps.getHeldTool();
          if (!deps.isEpochValid(epoch) || !liveBottle || !liveTool) return;
          if (!isPourAngleReady(DEFAULT_POUR_TILT_RAD)) return;

          liveTool.contactAnchor.getWorldPosition(paper);
          const targetMouth = paper.clone().add(new THREE.Vector3(0, 0.032, 0));
          await tiltWristAndAlignSpout({
            arm,
            tweens,
            getBottle: () => deps.getHeldBottle(),
            startWristQuat: startWristQuat!,
            endWristQuat: tiltWristQuat,
            targetMouthPos: targetMouth,
            duration: 0.36,
            isEpochValid: () => deps.isEpochValid(epoch),
          });
        },
        async () => {
          const dropBottle = deps.getHeldBottle();
          const dropTool = deps.getHeldTool();
          if (!deps.isEpochValid(epoch) || !dropBottle || !dropTool) return false;
          syncArm(arm);
          const spout = new THREE.Vector3();
          const stripPos = new THREE.Vector3();
          dropBottle.spoutAnchor.getWorldPosition(spout);
          dropTool.contactAnchor.getWorldPosition(stripPos);
          dropBottle.setCapOpen(true);
          sfx.playDrop();
          fx.startDroplet(spout, stripPos, sample.color);
          await tweens.to(0.32, () => {}, Easing.easeInOutSine);
          return deps.isEpochValid(epoch) && Boolean(deps.getHeldBottle() && deps.getHeldTool());
        },
        () => sm.applyToolToSelected(toolId),
        () => deps.isEpochValid(epoch)
      );
      if (!deps.isEpochValid(epoch) || !deps.getHeldBottle() || !deps.getHeldTool()) return;
      if (!testRes?.accepted) {
        if (testRes) hud.notify(AlertTriangle, 'Chưa thể thử mẫu', testRes.text);
        return;
      }
      deps.syncHud();

      await tweens.to(0.55, (t) => {
        if (!deps.isEpochValid(epoch)) return;
        toolsRig.setLitmusProgress(sample.litmus, t);
      }, Easing.easeInOutSine);
      if (!deps.isEpochValid(epoch)) return;

      const bottleAfter = deps.getHeldBottle();
      bottleAfter?.setCapOpen(false);
      if (startWristQuat) {
        const tiltedNow = arm.wristOrientTarget.clone();
        await returnWristUpright(
          arm,
          tweens,
          tiltedNow,
          basePourWristQuat,
          0.2,
          () => deps.isEpochValid(epoch)
        );
        if (!deps.isEpochValid(epoch)) return;
      }
      hud.notify(FlaskConical, TOOL_LABELS.litmus, testRes.text);
      await deps.releaseHeldTool(epoch);
      await rig.liftToInspect(pourSide);
      return;
    }

    // 2) Đầu đo pH & Đo dẫn điện: BẮT BUỘC rót mẫu ra cốc trước rồi mới nhúng đầu dò!
    const testRes = sm.applyToolToSelected(toolId);
    if (!testRes.accepted) return;
    const ok = await pourSampleIntoBeakerIfNeeded(epoch);
    if (!ok || !deps.isEpochValid(epoch)) return;

    const tool = deps.getHeldTool();
    const isPh = toolId === 'ph';
    // Cả đầu đo pH và đo dẫn điện đều dựng thẳng đứng với cảm biến/điện cực ở đáy (-Y) tại tâm x=0.
    // Giữ nguyên hướng thẳng đứng trong thế giới khi cổ tay trái hạ xuống giữa miệng cốc.
    const dipWorld = new THREE.Vector3(
      beaker.group.position.x,
      beaker.group.position.y + (isPh ? 0.135 : 0.138),
      beaker.group.position.z + 0.018
    );
    const dipWristQuat = getSideGraspQuat('left');
    const savedToolLocalPos = tool ? tool.group.position.clone() : null;
    const savedToolLocalQuat = tool ? tool.group.quaternion.clone() : null;
    const restoreToolPose = (): void => {
      if (tool && savedToolLocalPos && savedToolLocalQuat) {
        tool.group.position.copy(savedToolLocalPos);
        tool.group.quaternion.copy(savedToolLocalQuat);
      }
    };
    if (tool) {
      const dipLocalQuat = dipWristQuat.clone().invert();
      tool.group.quaternion.copy(dipLocalQuat);
      tool.group.position.copy(getSocketLocalPosition(tool.gripLocal, dipLocalQuat));
    }
    await rig.reachTo('left', dipWorld, 'power', {
      grabQuat: dipWristQuat,
      approachOffset: new THREE.Vector3(0, 0.04, 0),
      keepPose: true,
    });
    if (!deps.isEpochValid(epoch)) {
      restoreToolPose();
      return;
    }

    const rinsePos = new THREE.Vector3();
    if (tool) {
      tool.contactAnchor.getWorldPosition(rinsePos);
    } else {
      rinsePos.copy(dipWorld);
    }

    if (isPh) {
      sfx.playPhBeep();
      toolsRig.setPhResult(sample.ph);
      await tweens.to(0.55, () => {}, Easing.linear);
      if (!deps.isEpochValid(epoch)) {
        restoreToolPose();
        return;
      }
      hud.notify(Gauge, TOOL_LABELS.ph, testRes.text);
    } else {
      const level = sm.getConductivityLevel();
      sfx.playConductivityBuzz(level);
      toolsRig.setConductivityLevel(level);
      if (level === 'high') fx.triggerElectricSpark(rinsePos);
      await tweens.to(0.6, () => {}, Easing.linear);
      if (!deps.isEpochValid(epoch)) {
        restoreToolPose();
        return;
      }
      hud.notify(Zap, TOOL_LABELS.conductivity, testRes.text);
    }

    // Rửa đầu dò tự động 300ms + giọt nước ngay tại đầu dò + chữ "Đã rửa đầu dò"
    toolsRig.flashProbeRinse(toolId);
    fx.triggerProbeRinse(rinsePos);
    await tweens.to(0.3, () => {}, Easing.linear);
    if (!deps.isEpochValid(epoch)) {
      restoreToolPose();
      return;
    }
    hud.notify(Droplets, 'Vệ sinh dụng cụ', 'Đã rửa đầu dò');

    restoreToolPose();
    await deps.releaseHeldTool(epoch);
    deps.syncHud();
  }

  return { pourSampleIntoBeakerIfNeeded, executeTwoHandTest };
}
