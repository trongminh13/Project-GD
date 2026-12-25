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
import { getSideGraspQuat } from '../scene/hand-poses';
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
  syncHud: () => void;
}

export interface TwoHandActions {
  pourSampleIntoBeakerIfNeeded: (epoch: number) => Promise<boolean>;
  executeTwoHandTest: (toolId: ToolId, epoch: number) => Promise<void>;
}

export function createTwoHandActions(deps: TwoHandActionDeps): TwoHandActions {
  const { rig, tweens, beaker, toolsRig, animator, fx, sfx, sm, hud } = deps;

  async function pourSampleIntoBeakerIfNeeded(epoch: number): Promise<boolean> {
    const mission = sm.getCurrentMission();
    const bottle = deps.getHeldBottle();
    if (mission.kind !== 'identify' || sm.hasSampleInBeaker() || !bottle) return true;
    const sample = findSample(mission.targetId);
    beaker.group.visible = true;
    beaker.resetLiquid();

    // Tay phải đưa lọ mẫu tới phía trên miệng cốc rồi rót 1 ít mẫu ra cốc
    bottle.setCapOpen(true);
    const pourWorld = new THREE.Vector3(
      beaker.group.position.x + 0.09,
      beaker.group.position.y + 0.2,
      beaker.group.position.z + 0.02
    );
    const streamBottom = new THREE.Vector3(
      beaker.group.position.x,
      beaker.group.position.y + 0.04,
      beaker.group.position.z
    );
    await rig.reachTo('right', pourWorld, 'power', { grabQuat: getSideGraspQuat('right') });
    if (!deps.isEpochValid(epoch)) return false;

    const baseQ = bottle.group.quaternion.clone();
    const tiltQ = baseQ.clone().multiply(new THREE.Quaternion().setFromEuler(new THREE.Euler(0, 0, 1.05)));
    await tweens.to(0.22, (t) => {
      const current = deps.getHeldBottle();
      if (!deps.isEpochValid(epoch) || !current) return;
      current.group.quaternion.slerpQuaternions(baseQ, tiltQ, t);
    }, Easing.easeOutCubic);
    if (!deps.isEpochValid(epoch)) return false;
    if (!isPourAngleReady(1.05)) return false;

    sfx.playPour();
    const pouringBottle = deps.getHeldBottle();
    if (!pouringBottle) return false;
    animator.startStreamFromBottle(pouringBottle, streamBottom, sample.color);
    beaker.setLiquid(0.45, sample.color);
    await tweens.to(0.42, () => {}, Easing.linear);
    if (!deps.isEpochValid(epoch)) return false;

    animator.stopStream(fx);
    await tweens.to(0.18, (t) => {
      const current = deps.getHeldBottle();
      if (!deps.isEpochValid(epoch) || !current) return;
      current.group.quaternion.slerpQuaternions(tiltQ, baseQ, t);
    }, Easing.easeOutCubic);
    deps.getHeldBottle()?.setCapOpen(false);
    sm.pourSampleToBeaker();
    await rig.liftToInspect('right');
    return deps.isEpochValid(epoch);
  }

  async function executeTwoHandTest(toolId: ToolId, epoch: number): Promise<void> {
    const mission = sm.getCurrentMission();
    if (mission.kind !== 'identify' || !deps.getHeldBottle() || !deps.getHeldTool()) return;
    // Reassert the held sample as selected before the delayed contact commit.
    const initialBottle = deps.getHeldBottle()!;
    sm.select(initialBottle.kind, initialBottle.id);
    const sample = findSample(mission.targetId);

    if (toolId === 'litmus') {
      // Keep the paper hand steady; bring the bottle spout over it without crossing palms.
      let bottleUprightQuat: THREE.Quaternion | null = null;
      let bottleTiltQuat: THREE.Quaternion | null = null;
      const testRes = await runContactSequence(
        async () => {
          const bottle = deps.getHeldBottle();
          const tool = deps.getHeldTool();
          if (!bottle || !tool || !deps.isEpochValid(epoch)) return;
          const arm = rig.getArm(deps.getHeldBottleSide() ?? 'right');
          const paper = new THREE.Vector3();
          const socket = new THREE.Vector3();
          const spout = new THREE.Vector3();
          tool.contactAnchor.getWorldPosition(paper);
          arm.hand.gripSocket.getWorldPosition(socket);
          bottle.spoutAnchor.getWorldPosition(spout);

          // Switch the inspecting arm to manual mode without changing its current pose.
          await rig.reachTo('right', socket, 'power', {
            grabQuat: arm.wristOrientTarget.clone(),
            gripOffsetLocal: arm.hand.gripSocket.position.clone(),
            approachOffset: new THREE.Vector3(),
          });
          const liveBottle = deps.getHeldBottle();
          const liveTool = deps.getHeldTool();
          if (!deps.isEpochValid(epoch) || !liveBottle || !liveTool) return;
          liveTool.contactAnchor.getWorldPosition(paper);
          arm.hand.gripSocket.getWorldPosition(socket);
          liveBottle.spoutAnchor.getWorldPosition(spout);

          const socketGoal = socket.clone().add(
            paper.clone().add(new THREE.Vector3(0, 0.065, 0)).sub(spout)
          );
          const wristStart = arm.wristTarget.clone();
          const wristGoal = wristStart.clone().add(socketGoal.sub(socket));
          await tweens.to(0.34, (t) => {
            if (deps.isEpochValid(epoch)) arm.wristTarget.lerpVectors(wristStart, wristGoal, t);
          }, Easing.easeOutCubic);
          const postMoveBottle = deps.getHeldBottle();
          const postMoveTool = deps.getHeldTool();
          if (!deps.isEpochValid(epoch) || !postMoveBottle || !postMoveTool) return;

          bottleUprightQuat = postMoveBottle.group.quaternion.clone();
          const pourTilt = 1.2;
          bottleTiltQuat = bottleUprightQuat.clone().multiply(
            new THREE.Quaternion().setFromEuler(new THREE.Euler(0, 0, pourTilt))
          );
          if (!isPourAngleReady(pourTilt)) return;
          await tweens.to(0.2, (t) => {
            if (deps.isEpochValid(epoch)) {
              postMoveBottle.group.quaternion.slerpQuaternions(bottleUprightQuat!, bottleTiltQuat!, t);
            }
          }, Easing.easeOutCubic);
          const postTiltBottle = deps.getHeldBottle();
          const postTiltTool = deps.getHeldTool();
          if (!deps.isEpochValid(epoch) || !postTiltBottle || !postTiltTool) return;

          postTiltTool.contactAnchor.getWorldPosition(paper);
          postTiltBottle.spoutAnchor.getWorldPosition(spout);
          const socketAfterTilt = new THREE.Vector3();
          arm.hand.gripSocket.getWorldPosition(socketAfterTilt);
          const socketGoalAfterTilt = socketAfterTilt.clone().add(
            paper.clone().add(new THREE.Vector3(0, 0.038, 0)).sub(spout)
          );
          const wristStartAfterTilt = arm.wristTarget.clone();
          const wristGoalAfterTilt = wristStartAfterTilt.clone().add(socketGoalAfterTilt.sub(socketAfterTilt));
          await tweens.to(0.12, (t) => {
            if (deps.isEpochValid(epoch)) {
              arm.wristTarget.lerpVectors(wristStartAfterTilt, wristGoalAfterTilt, t);
            }
          }, Easing.easeOutCubic);
        },
        async () => {
          const bottle = deps.getHeldBottle();
          const tool = deps.getHeldTool();
          if (!deps.isEpochValid(epoch) || !bottle || !tool) return false;
          const arm = rig.getArm(deps.getHeldBottleSide() ?? 'right');
          const spout = new THREE.Vector3();
          const stripPos = new THREE.Vector3();
          bottle.spoutAnchor.getWorldPosition(spout);
          tool.contactAnchor.getWorldPosition(stripPos);
          const wristStart = arm.wristTarget.clone();
          const wristGoal = wristStart.clone().add(
            stripPos.clone().add(new THREE.Vector3(0, 0.025, 0)).sub(spout)
          );
          await tweens.to(0.14, (t) => {
            if (deps.isEpochValid(epoch)) arm.wristTarget.lerpVectors(wristStart, wristGoal, t);
          }, Easing.easeOutCubic);
          const dropBottle = deps.getHeldBottle();
          const dropTool = deps.getHeldTool();
          if (!deps.isEpochValid(epoch) || !dropBottle || !dropTool) return false;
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
      if (bottleUprightQuat && bottleTiltQuat) {
        const tiltedStart = bottleAfter?.group.quaternion.clone();
        if (tiltedStart) {
          await tweens.to(0.18, (t) => {
            const current = deps.getHeldBottle();
            if (deps.isEpochValid(epoch) && current) {
              current.group.quaternion.slerpQuaternions(tiltedStart, bottleUprightQuat!, t);
            }
          }, Easing.easeOutCubic);
          if (!deps.isEpochValid(epoch)) return;
        }
      }
      hud.notify(FlaskConical, TOOL_LABELS.litmus, testRes.text);
      await deps.releaseHeldTool(epoch);
      await rig.liftToInspect('right');
      return;
    }

    // 2) Đầu đo pH & Đo dẫn điện: BẮT BUỘC rót mẫu ra cốc trước rồi mới nhúng đầu dò!
    const testRes = sm.applyToolToSelected(toolId);
    if (!testRes.accepted) return;
    const ok = await pourSampleIntoBeakerIfNeeded(epoch);
    if (!ok || !deps.isEpochValid(epoch)) return;

    const dipWorld = new THREE.Vector3(
      beaker.group.position.x - 0.04,
      beaker.group.position.y + 0.14,
      beaker.group.position.z + 0.01
    );
    await rig.reachTo('left', dipWorld, 'power', { grabQuat: getSideGraspQuat('left') });
    if (!deps.isEpochValid(epoch)) return;

    if (toolId === 'ph') {
      sfx.playPhBeep();
      toolsRig.setPhResult(sample.ph);
      await tweens.to(0.55, () => {}, Easing.linear);
      if (!deps.isEpochValid(epoch)) return;
      hud.notify(Gauge, TOOL_LABELS.ph, testRes.text);
    } else {
      const level = sm.getConductivityLevel();
      sfx.playConductivityBuzz(level);
      toolsRig.setConductivityLevel(level);
      if (level === 'high') fx.triggerElectricSpark(dipWorld);
      await tweens.to(0.6, () => {}, Easing.linear);
      if (!deps.isEpochValid(epoch)) return;
      hud.notify(Zap, TOOL_LABELS.conductivity, testRes.text);
    }

    // Rửa đầu dò tự động 300ms + giọt nước + chữ "Đã rửa đầu dò"
    toolsRig.flashProbeRinse(toolId);
    fx.triggerProbeRinse(dipWorld);
    await tweens.to(0.3, () => {}, Easing.linear);
    if (!deps.isEpochValid(epoch)) return;
    hud.notify(Droplets, 'Vệ sinh dụng cụ', 'Đã rửa đầu dò');

    await deps.releaseHeldTool(epoch);
    deps.syncHud();
  }

  return { pourSampleIntoBeakerIfNeeded, executeTwoHandTest };
}
