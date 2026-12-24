import * as THREE from 'three';
import {
  AlertTriangle,
  Beaker,
  Droplets,
  Eye,
  Flame,
  FlaskConical,
  Gauge,
  Lightbulb,
  TestTube,
  Wind,
  XCircle,
  Zap,
} from 'lucide';
import './ui/hud.css';
import {
  Easing,
  FirstPersonRig,
  InputController,
  TweenManager,
  type HandSide,
  type PartLabelInput,
} from '../../shared/three-kit';
import { ChemistryBridge } from './core/bridge';
import { cancelActiveAction } from './core/action-cancellation';
import { isPourAngleReady, runContactSequence } from './core/contact-sequence';
import {
  findReagent,
  findSample,
  REAGENT_BOTTLES,
  TOOL_LABELS,
  type SenseId,
  type ToolId,
} from './core/chemistry-data';
import { ChemistrySfx } from './core/sfx';
import { ChemistryStateMachine, type MissionOutcome } from './core/state-machine';
import { LabAnimator } from './scene/animations';
import { ChemistryFxSystem } from './scene/fx-particles';
import { createBottle, createTargetBeaker, type InteractiveBottle } from './scene/glassware';
import { getSocketLocalPosition } from './scene/grip-transform';
import { createLabStage, LAB_TOP_Y } from './scene/lab-stage';
import { createLabTools, type LabToolMesh } from './scene/tools';
import { createChemistryHud } from './ui/hud';

const worldEl = document.getElementById('world')!;
const labelLayer = document.getElementById('label-layer')!;
const hudRoot = document.getElementById('hud-root')!;

const stage = createLabStage(worldEl);
const beaker = createTargetBeaker(new THREE.Vector3(0, LAB_TOP_Y, -0.14));
stage.scene.add(beaker.group);

const toolsRig = createLabTools();
stage.scene.add(
  toolsRig.group,
  toolsRig.tools.litmus.haloMesh,
  toolsRig.tools.ph.haloMesh,
  toolsRig.tools.conductivity.haloMesh
);

const fx = new ChemistryFxSystem(stage.glowLight);
stage.scene.add(fx.group);

const animator = new LabAnimator();
const tweens = new TweenManager();
const labCoatSleeve = new THREE.MeshStandardMaterial({
  color: 0xe8edf5,
  roughness: 0.78,
  metalness: 0.02,
});

/**
 * Tư thế cầm cạnh chai chuẩn giải phẫu (side-grasp đã duyệt qua prototype):
 * - Ngón tay (+Y local) hướng tới trước (-Z) hơi chếch lên
 * - Lòng bàn tay (+Z local) hướng vào trong ôm sát cạnh thân chai
 * - Ngón cái chỉ lên trên dọc vai chai
 */
function getSideGraspQuat(side: HandSide): THREE.Quaternion {
  const yAxis = new THREE.Vector3(0, 0.15, -1).normalize();
  const zAxis = new THREE.Vector3(side === 'right' ? -1 : 1, 0, 0);
  const xAxis = new THREE.Vector3().crossVectors(yAxis, zAxis).normalize();
  const mat = new THREE.Matrix4().makeBasis(xAxis, yAxis, zAxis);
  return new THREE.Quaternion().setFromRotationMatrix(mat);
}

function getBottleGripLocal(side: HandSide): THREE.Vector3 {
  // Contact the bottle wall from the outside so the palm does not land at its center.
  return new THREE.Vector3(side === 'right' ? 0.045 : -0.045, 0.056, 0);
}

function computeInspectPos(side: HandSide): THREE.Vector3 {
  const aspect = Math.max(0.9, window.innerWidth / Math.max(1, window.innerHeight));
  const x = aspect < 1.5 ? 0.16 : 0.2;
  return new THREE.Vector3(side === 'left' ? -x : x, -0.18, -0.45);
}

const rig = new FirstPersonRig(stage.camera, stage.scene, tweens, {
  baseCamPos: new THREE.Vector3(0, 1.25, 0.58),
  baseLookPitch: -0.31,
  upperLength: 0.36,
  foreLength: 0.34,
  lookYawLimit: Math.PI / 4,
  armStyle: { sleeveMaterial: labCoatSleeve, scale: 1.0 },
  inspectPosLocal: {
    left: computeInspectPos('left'),
    right: computeInspectPos('right'),
  },
});

const sm = new ChemistryStateMachine();
const sfx = new ChemistrySfx();
const bridge = new ChemistryBridge();

// Lọ mẫu dùng cho NV1–2 (mét thật 1:1 trên bàn 0.75m)
const sampleBottle = createBottle({
  id: 'unknown_sample',
  kind: 'sample',
  label: 'Lọ mẫu ?',
  formula: 'Chưa rõ nhãn',
  color: '#38bdf8',
  position: new THREE.Vector3(0, LAB_TOP_Y, -0.16),
});
stage.scene.add(sampleBottle.group, sampleBottle.haloMesh);

// 4 lọ thuốc thử cho NV3–5
const reagentPositions = [
  new THREE.Vector3(-0.34, LAB_TOP_Y, -0.06),
  new THREE.Vector3(-0.19, LAB_TOP_Y, -0.16),
  new THREE.Vector3(0.19, LAB_TOP_Y, -0.16),
  new THREE.Vector3(0.34, LAB_TOP_Y, -0.06),
];
const reagentBottleMap = new Map<string, InteractiveBottle>();
const activeBottles: InteractiveBottle[] = [];

let heldBottle: InteractiveBottle | null = null;
let heldBottleSide: HandSide | null = null;
let heldTool: LabToolMesh | null = null;
let isBusy = false;
let actionEpoch = 0;
let pendingAction: (() => void) | null = null;
/** Hoàn thành NV5 theo dt (tự đóng băng khi paused, tự hủy khi actionEpoch đổi). */
let pendingCompletion: {
  outcome: MissionOutcome;
  startColor: THREE.Color;
  endColor: THREE.Color;
  elapsed: number;
  duration: number;
  epoch: number;
} | null = null;

function getSideForBottle(bottle: InteractiveBottle): HandSide {
  const mission = sm.getCurrentMission();
  if (mission.kind === 'identify') return 'right'; // Tay phải luôn cầm lọ mẫu để tay trái cầm dụng cụ test
  return bottle.homePos.x < -0.02 ? 'left' : 'right';
}

function runPendingActionIfAny(): void {
  const next = pendingAction;
  pendingAction = null;
  if (next && !isBusy && !sm.isMissionCompleted()) next();
}

/** Hàng đợi 1-slot chung cho chạm nhãn và chạm trực tiếp vật thể 3D. */
function queueOrRunPartAction(partId: string): void {
  if (sm.isMissionCompleted()) return;
  if (isBusy) {
    pendingAction = () => queueOrRunPartAction(partId);
    return;
  }
  handlePartAction(partId);
}

function forceRestoreAll(): void {
  pendingCompletion = null;
  animator.stopStream(fx);
  for (const b of activeBottles) {
    if (b.group.parent !== stage.scene) stage.scene.attach(b.group);
    b.group.position.copy(b.homePos);
    b.group.quaternion.copy(b.homeQuat);
    b.group.scale.set(1, 1, 1);
    b.setCapOpen(false);
    b.setSelected(false);
  }
  for (const id of ['litmus', 'ph', 'conductivity'] as ToolId[]) {
    const t = toolsRig.tools[id];
    if (t.group.parent !== toolsRig.group) toolsRig.group.attach(t.group);
    t.group.position.copy(t.homePos);
    t.group.quaternion.copy(t.homeQuat);
    t.group.scale.set(1, 1, 1);
    t.setActive(false);
  }
  heldBottle = null;
  heldBottleSide = null;
  heldTool = null;
}

function putDownHeldItems(): void {
  cancelActiveAction({
    invalidate: () => { actionEpoch += 1; },
    clearPending: () => { pendingAction = null; pendingCompletion = null; },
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
  isBusy = true;
  void Promise.all([
    heldBottle ? releaseHeldBottle(epoch) : Promise.resolve(),
    heldTool ? releaseHeldTool(epoch) : Promise.resolve(),
    rig.returnToRest('left'),
    rig.returnToRest('right'),
  ]).finally(() => {
    if (epoch !== actionEpoch) return;
    isBusy = false;
    syncHud();
  });
}

function computeUprightBottleLocalQuat(side: HandSide): THREE.Quaternion {
  const arm = rig.getArm(side);
  arm.hand.gripSocket.updateMatrixWorld(true);
  return arm.hand.gripSocket.getWorldQuaternion(new THREE.Quaternion()).invert();
}

async function releaseHeldBottle(epoch = actionEpoch): Promise<void> {
  const bottle = heldBottle;
  const side = heldBottleSide;
  if (!bottle || !side) return;
  heldBottle = null;
  heldBottleSide = null;
  bottle.setCapOpen(false);

  stage.scene.attach(bottle.group);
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

async function pickBottle(bottle: InteractiveBottle, runAutoTestIfToolHeld = true): Promise<void> {
  const epoch = actionEpoch;
  isBusy = true;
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
    const targetQuat = computeUprightBottleLocalQuat(side);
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
    syncHud();

    // Nếu tay trái đã cầm sẵn dụng cụ (người chơi bấm dụng cụ trước rồi mới bấm lọ mẫu) → chạy test 2 tay
    if (runAutoTestIfToolHeld && heldTool && sm.getCurrentMission().kind === 'identify') {
      await executeTwoHandTest(heldTool.id, epoch);
    }
  } finally {
    if (epoch === actionEpoch) {
      isBusy = false;
      syncHud();
      runPendingActionIfAny();
    }
  }
}

async function pickToolLeft(toolId: ToolId): Promise<void> {
  const epoch = actionEpoch;
  const tool = toolsRig.tools[toolId];
  isBusy = true;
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
    const targetQuat = computeUprightBottleLocalQuat('left');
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

    syncHud();
    if (heldBottle && heldBottle.kind === 'sample') {
      await executeTwoHandTest(toolId, epoch);
    }
  } finally {
    if (epoch === actionEpoch) {
      isBusy = false;
      syncHud();
      runPendingActionIfAny();
    }
  }
}

async function pourSampleIntoBeakerIfNeeded(epoch: number): Promise<boolean> {
  const mission = sm.getCurrentMission();
  if (mission.kind !== 'identify' || sm.hasSampleInBeaker() || !heldBottle) return true;
  const sample = findSample(mission.targetId);
  beaker.group.visible = true;
  beaker.resetLiquid();

  // Tay phải đưa lọ mẫu tới phía trên miệng cốc rồi rót 1 ít mẫu ra cốc
  heldBottle.setCapOpen(true);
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
  if (epoch !== actionEpoch) return false;

  const baseQ = heldBottle.group.quaternion.clone();
  const tiltQ = baseQ.clone().multiply(new THREE.Quaternion().setFromEuler(new THREE.Euler(0, 0, 1.05)));
  await tweens.to(0.22, (t) => {
    if (epoch !== actionEpoch || !heldBottle) return;
    heldBottle.group.quaternion.slerpQuaternions(baseQ, tiltQ, t);
  }, Easing.easeOutCubic);
  if (epoch !== actionEpoch) return false;
  if (!isPourAngleReady(1.05)) return false;

  sfx.playPour();
  animator.startStreamFromBottle(heldBottle, streamBottom, sample.color);
  beaker.setLiquid(0.45, sample.color);
  await tweens.to(0.42, () => {}, Easing.linear);
  if (epoch !== actionEpoch) return false;

  animator.stopStream(fx);
  await tweens.to(0.18, (t) => {
    if (epoch !== actionEpoch || !heldBottle) return;
    heldBottle.group.quaternion.slerpQuaternions(tiltQ, baseQ, t);
  }, Easing.easeOutCubic);
  heldBottle.setCapOpen(false);
  sm.pourSampleToBeaker();
  await rig.liftToInspect('right');
  return epoch === actionEpoch;
}

async function executeTwoHandTest(toolId: ToolId, epoch: number): Promise<void> {
  const mission = sm.getCurrentMission();
  if (mission.kind !== 'identify' || !heldBottle || !heldTool) return;
  // Reassert the held sample as selected before the delayed contact commit.
  sm.select(heldBottle.kind, heldBottle.id);
  const sample = findSample(mission.targetId);

  if (toolId === 'litmus') {
    // Keep the paper hand steady; bring the bottle spout over it without crossing palms.
    let bottleUprightQuat: THREE.Quaternion | null = null;
    let bottleTiltQuat: THREE.Quaternion | null = null;
    const testRes = await runContactSequence(
      async () => {
        if (!heldBottle || !heldTool || epoch !== actionEpoch) return;
        const bottle = heldBottle;
        const arm = rig.getArm(heldBottleSide ?? 'right');
        const paper = new THREE.Vector3();
        const socket = new THREE.Vector3();
        const spout = new THREE.Vector3();
        heldTool.contactAnchor.getWorldPosition(paper);
        arm.hand.gripSocket.getWorldPosition(socket);
        bottle.spoutAnchor.getWorldPosition(spout);

        // Switch the inspecting arm to manual mode without changing its current pose.
        await rig.reachTo('right', socket, 'power', {
          grabQuat: arm.wristOrientTarget.clone(),
          gripOffsetLocal: arm.hand.gripSocket.position.clone(),
          approachOffset: new THREE.Vector3(),
        });
        if (epoch !== actionEpoch || !heldBottle || !heldTool) return;
        heldTool.contactAnchor.getWorldPosition(paper);
        arm.hand.gripSocket.getWorldPosition(socket);
        bottle.spoutAnchor.getWorldPosition(spout);

        const socketGoal = socket.clone().add(
          paper.clone().add(new THREE.Vector3(0, 0.065, 0)).sub(spout)
        );
        const wristStart = arm.wristTarget.clone();
        const wristGoal = wristStart.clone().add(socketGoal.sub(socket));
        await tweens.to(0.34, (t) => {
          if (epoch === actionEpoch) arm.wristTarget.lerpVectors(wristStart, wristGoal, t);
        }, Easing.easeOutCubic);
        if (epoch !== actionEpoch || !heldBottle || !heldTool) return;

        bottleUprightQuat = bottle.group.quaternion.clone();
        const pourTilt = 1.2;
        bottleTiltQuat = bottleUprightQuat.clone().multiply(
          new THREE.Quaternion().setFromEuler(new THREE.Euler(0, 0, pourTilt))
        );
        if (!isPourAngleReady(pourTilt)) return;
        await tweens.to(0.2, (t) => {
          if (epoch === actionEpoch) {
            bottle.group.quaternion.slerpQuaternions(bottleUprightQuat!, bottleTiltQuat!, t);
          }
        }, Easing.easeOutCubic);
        if (epoch !== actionEpoch || !heldBottle || !heldTool) return;

        heldTool.contactAnchor.getWorldPosition(paper);
        bottle.spoutAnchor.getWorldPosition(spout);
        const socketAfterTilt = new THREE.Vector3();
        arm.hand.gripSocket.getWorldPosition(socketAfterTilt);
        const socketGoalAfterTilt = socketAfterTilt.clone().add(
          paper.clone().add(new THREE.Vector3(0, 0.038, 0)).sub(spout)
        );
        const wristStartAfterTilt = arm.wristTarget.clone();
        const wristGoalAfterTilt = wristStartAfterTilt.clone().add(socketGoalAfterTilt.sub(socketAfterTilt));
        await tweens.to(0.12, (t) => {
          if (epoch === actionEpoch) {
            arm.wristTarget.lerpVectors(wristStartAfterTilt, wristGoalAfterTilt, t);
          }
        }, Easing.easeOutCubic);
      },
      async () => {
        if (epoch !== actionEpoch || !heldBottle || !heldTool) return false;
        const arm = rig.getArm(heldBottleSide ?? 'right');
        const spout = new THREE.Vector3();
        const stripPos = new THREE.Vector3();
        heldBottle.spoutAnchor.getWorldPosition(spout);
        heldTool.contactAnchor.getWorldPosition(stripPos);
        const wristStart = arm.wristTarget.clone();
        const wristGoal = wristStart.clone().add(
          stripPos.clone().add(new THREE.Vector3(0, 0.025, 0)).sub(spout)
        );
        await tweens.to(0.14, (t) => {
          if (epoch === actionEpoch) arm.wristTarget.lerpVectors(wristStart, wristGoal, t);
        }, Easing.easeOutCubic);
        if (epoch !== actionEpoch || !heldBottle || !heldTool) return false;
        heldBottle.spoutAnchor.getWorldPosition(spout);
        heldTool.contactAnchor.getWorldPosition(stripPos);
        heldBottle.setCapOpen(true);
        sfx.playDrop();
        fx.startDroplet(spout, stripPos, sample.color);
        await tweens.to(0.32, () => {}, Easing.easeInOutSine);
        return epoch === actionEpoch && Boolean(heldBottle && heldTool);
      },
      () => sm.applyToolToSelected(toolId),
      () => epoch === actionEpoch
    );
    if (epoch !== actionEpoch || !heldBottle || !heldTool) return;
    if (!testRes?.accepted) {
      if (testRes) hud.notify(AlertTriangle, 'Chưa thể thử mẫu', testRes.text);
      return;
    }
    syncHud();

    await tweens.to(0.55, (t) => {
      if (epoch !== actionEpoch) return;
      toolsRig.setLitmusProgress(sample.litmus, t);
    }, Easing.easeInOutSine);
    if (epoch !== actionEpoch) return;

    heldBottle.setCapOpen(false);
    if (bottleUprightQuat && bottleTiltQuat) {
      const tiltedStart = heldBottle.group.quaternion.clone();
      await tweens.to(0.18, (t) => {
        if (epoch === actionEpoch && heldBottle) {
          heldBottle.group.quaternion.slerpQuaternions(tiltedStart, bottleUprightQuat!, t);
        }
      }, Easing.easeOutCubic);
      if (epoch !== actionEpoch) return;
    }
    hud.notify(FlaskConical, TOOL_LABELS.litmus, testRes.text);
    await releaseHeldTool(epoch);
    await rig.liftToInspect('right');
    return;
  }

  // 2) Đầu đo pH & Đo dẫn điện: BẮT BUỘC rót mẫu ra cốc trước rồi mới nhúng đầu dò!
  const testRes = sm.applyToolToSelected(toolId);
  if (!testRes.accepted) return;
  const ok = await pourSampleIntoBeakerIfNeeded(epoch);
  if (!ok || epoch !== actionEpoch) return;

  const dipWorld = new THREE.Vector3(
    beaker.group.position.x - 0.04,
    beaker.group.position.y + 0.14,
    beaker.group.position.z + 0.01
  );
  await rig.reachTo('left', dipWorld, 'power', { grabQuat: getSideGraspQuat('left') });
  if (epoch !== actionEpoch) return;

  if (toolId === 'ph') {
    sfx.playPhBeep();
    toolsRig.setPhResult(sample.ph);
    await tweens.to(0.55, () => {}, Easing.linear);
    if (epoch !== actionEpoch) return;
    hud.notify(Gauge, TOOL_LABELS.ph, testRes.text);
  } else {
    const level = sm.getConductivityLevel();
    sfx.playConductivityBuzz(level);
    toolsRig.setConductivityLevel(level);
    if (level === 'high') fx.triggerElectricSpark(dipWorld);
    await tweens.to(0.6, () => {}, Easing.linear);
    if (epoch !== actionEpoch) return;
    hud.notify(Zap, TOOL_LABELS.conductivity, testRes.text);
  }

  // Rửa đầu dò tự động 300ms + giọt nước + chữ "Đã rửa đầu dò"
  toolsRig.flashProbeRinse(toolId);
  fx.triggerProbeRinse(dipWorld);
  await tweens.to(0.3, () => {}, Easing.linear);
  if (epoch !== actionEpoch) return;
  hud.notify(Droplets, 'Vệ sinh dụng cụ', 'Đã rửa đầu dò');

  await releaseHeldTool(epoch);
  syncHud();
}

async function pourHeldBottle(
  bottle: InteractiveBottle,
  pourRes: ReturnType<ChemistryStateMachine['pourReagent']>
): Promise<void> {
  const epoch = actionEpoch;
  const side = heldBottleSide ?? 'right';
  isBusy = true;
  try {
    const sign = side === 'right' ? 1 : -1;
    bottle.setCapOpen(true);
    const pourWristWorld = new THREE.Vector3(
      beaker.group.position.x + sign * 0.11,
      beaker.group.position.y + 0.22,
      beaker.group.position.z + 0.02
    );
    const streamBottom = new THREE.Vector3(
      beaker.group.position.x,
      beaker.group.position.y + 0.04,
      beaker.group.position.z
    );

    await rig.reachTo(side, pourWristWorld, 'power', { grabQuat: getSideGraspQuat(side) });
    if (epoch !== actionEpoch) return;

    const baseQuat = bottle.group.quaternion.clone();
    const tiltQuat = baseQuat
      .clone()
      .multiply(new THREE.Quaternion().setFromEuler(new THREE.Euler(0, 0, sign * 1.15)));
    await tweens.to(0.24, (t) => {
      if (epoch !== actionEpoch) return;
      bottle.group.quaternion.slerpQuaternions(baseQuat, tiltQuat, t);
    }, Easing.easeOutCubic);
    if (epoch !== actionEpoch) return;
    if (!isPourAngleReady(1.15)) return;

    animator.startStreamFromBottle(bottle, streamBottom, bottle.color);
    const nextFill = Math.min(0.82, pourRes.pouredCount * 0.34);
    beaker.setLiquid(nextFill, pourRes.resultColor ?? bottle.color);
    if (pourRes.fx) {
      fx.trigger(pourRes.fx, beaker.group.position, pourRes.resultColor);
      if (pourRes.fx.includes('bubbles')) sfx.playBubbles();
    }

    await tweens.to(0.55, () => {}, Easing.linear);
    if (epoch !== actionEpoch) return;
    animator.stopStream(fx);
    bottle.setCapOpen(false);

    await releaseHeldBottle(epoch);
    if (epoch !== actionEpoch) return;

    if (pourRes.completed) {
      sfx.playSuccess();
      handleMissionSuccess(pourRes.completed);
    } else if (pourRes.needsHeat) {
      hud.notify(Flame, 'Đã đủ thuốc thử!', 'Chạm đèn cồn để đun nóng.');
      syncHud();
    } else {
      syncHud();
    }
  } finally {
    animator.stopStream(fx);
    if (epoch === actionEpoch) {
      isBusy = false;
      runPendingActionIfAny();
    }
  }
}

async function resetCurrentMissionSmoothly(resetEntireSession = false): Promise<void> {
  cancelActiveAction({
    invalidate: () => { actionEpoch += 1; },
    clearPending: () => { pendingAction = null; pendingCompletion = null; },
    stopVisuals: () => { animator.stopStream(fx); fx.clearAll(); },
    stopAudio: () => sfx.stopAll(),
  });
  const epoch = actionEpoch;
  const resetSession = resetEntireSession || sm.isSessionCompleted();
  isBusy = true;
  await Promise.all([
    heldBottle ? releaseHeldBottle(epoch) : Promise.resolve(),
    heldTool ? releaseHeldTool(epoch) : Promise.resolve(),
    rig.returnToRest('left'),
    rig.returnToRest('right'),
  ]);
  if (epoch !== actionEpoch) return;

  forceRestoreAll();
  toolsRig.resetLitmusFresh();
  if (resetSession) {
    sm.resetSession();
    if (!resetEntireSession) bridge.send({ type: 'reset' });
  } else {
    sm.resetCurrentMission();
  }
  hud.hideSummary();
  setupMissionScene();
  isBusy = false;
  syncHud();
}

const hud = createChemistryHud(
  hudRoot,
  labelLayer,
  {
    onHint: () => {
      sfx.unlock();
      sfx.playGlassTap();
      hud.notify(Lightbulb, 'Gợi ý', sm.useHint());
      syncHud();
    },
    onToggleMute: () => {
      const next = !sfx.isMuted();
      sfx.setMuted(next);
      hud.setMuted(next);
    },
    onReset: () => {
      sfx.unlock();
      void resetCurrentMissionSmoothly();
    },
    onDrop: () => putDownHeldItems(),
    onSense: (sense: SenseId) => {
      if (!heldBottle || isBusy) return;
      sfx.unlock();
      sfx.playGlassTap();
      const res = sm.recordSense(sense);
      if (res.accepted) {
        hud.notify(
          sense === 'observe' ? Eye : Wind,
          sense === 'observe' ? 'Quan sát' : 'Ngửi',
          res.text
        );
        syncHud();
      }
    },
    onLabelTap: (partId: string) => {
      if (sm.isMissionCompleted()) return;
      sfx.unlock();
      queueOrRunPartAction(partId);
    },
    onIdentifyChoice: (candidateId) => {
      if (isBusy) return;
      sfx.unlock();
      const res = sm.submitIdentification(candidateId);
      if (!res.accepted) return;
      if (!res.correct) {
        sfx.playError();
        hud.notify(XCircle, 'Chưa đúng rồi!', 'Hãy xem lại sổ ghi chép.');
        return;
      }
      putDownHeldItems();
      sfx.playSuccess();
      if (res.outcome) handleMissionSuccess(res.outcome);
    },
    onSummaryContinue: () => {
      sfx.unlock();
      sfx.playGlassTap();
      actionEpoch += 1;
      pendingAction = null;
      isBusy = false;
      forceRestoreAll();
      hud.hideSummary();
      if (sm.isSessionCompleted()) {
        sm.resetSession();
        bridge.send({ type: 'reset' });
      } else {
        sm.nextMission();
      }
      setupMissionScene();
      syncHud();
    },
  },
  () => sfx.getContext(),
  () => sfx.isMuted()
);

function refreshLabels(): void {
  const mission = sm.getCurrentMission();
  const items: PartLabelInput[] = [];
  if (mission.kind === 'identify') {
    items.push(
      { partId: sampleBottle.id, text: 'Lọ mẫu ?', isTool: false, anchor: sampleBottle.labelAnchor },
      { partId: 'litmus', text: 'Giấy quỳ tím', isTool: true, anchor: toolsRig.tools.litmus.labelAnchor },
      { partId: 'ph', text: 'Đầu đo pH', isTool: true, anchor: toolsRig.tools.ph.labelAnchor },
      { partId: 'conductivity', text: 'Đo dẫn điện', isTool: true, anchor: toolsRig.tools.conductivity.labelAnchor }
    );
  } else {
    for (const b of activeBottles) {
      items.push({ partId: b.id, text: `${b.label} · ${b.formula}`, isTool: false, anchor: b.labelAnchor });
    }
    items.push({ partId: 'target_beaker', text: 'Cốc phản ứng', isTool: true, anchor: beaker.labelAnchor });
    if (mission.needsHeat) {
      items.push({ partId: 'alcohol_burner', text: 'Đèn cồn', isTool: true, anchor: toolsRig.burner.labelAnchor });
    }
  }
  hud.setLabels(items);
}

function syncHud(): void {
  const mission = sm.getCurrentMission();
  hud.updateMission(
    mission,
    sm.getMissionIndex(),
    sm.getMissionCount(),
    sm.getStepProgress(),
    sm.getTotalScore(),
    sm.getEvidenceLog()
  );
  const selected = sm.getSelected();
  for (const b of activeBottles) {
    b.setSelected(selected?.id === b.id || heldBottle?.id === b.id);
  }
  hud.setSenseBarVisible(mission.kind === 'identify' && Boolean(heldBottle) && !sm.isMissionCompleted());
  hud.showIdentifyChoices(mission, sm.canShowIdentifyChoices());
  beaker.setHighlight(mission.kind === 'reaction' && Boolean(heldBottle));
}

function handleMissionSuccess(outcome: MissionOutcome): void {
  if (sm.isSessionCompleted() && sm.markLessonReported()) {
    bridge.send({
      type: 'lessonComplete',
      gameCode: 'chemistry',
      score: sm.getTotalScore(),
      maxScore: sm.getMaxTotalScore(),
      durationSeconds: sm.getDurationSeconds(),
    });
  }
  syncHud();
  hud.showSummary(outcome, sm.isSessionCompleted(), sm.getTotalScore(), sm.getMaxTotalScore());
}

function clearReagentBottles(): void {
  for (const b of reagentBottleMap.values()) {
    stage.scene.remove(b.group, b.haloMesh);
  }
  reagentBottleMap.clear();
}

function setupMissionScene(): void {
  forceRestoreAll();
  fx.clearAll();
  beaker.resetLiquid();
  toolsRig.resetResults();
  toolsRig.resetLitmusFresh();
  clearReagentBottles();
  activeBottles.length = 0;

  const mission = sm.getCurrentMission();
  if (mission.kind === 'identify') {
    const sample = findSample(mission.targetId);
    const mat = sampleBottle.liquidMesh.material as THREE.MeshStandardMaterial;
    mat.color.set(sample.color);
    mat.emissive.set(sample.color);
    sampleBottle.setVisible(true);
    sampleBottle.group.position.copy(sampleBottle.homePos);
    sampleBottle.group.quaternion.copy(sampleBottle.homeQuat);
    sampleBottle.group.scale.set(1, 1, 1);
    sampleBottle.setSelected(false);
    activeBottles.push(sampleBottle);

    beaker.group.visible = false;
    toolsRig.burner.setVisible(false);
    toolsRig.tools.litmus.setVisible(true);
    toolsRig.tools.ph.setVisible(true);
    toolsRig.tools.conductivity.setVisible(true);
  } else {
    sampleBottle.setVisible(false);
    beaker.group.visible = true;
    toolsRig.tools.litmus.setVisible(false);
    toolsRig.tools.ph.setVisible(false);
    toolsRig.tools.conductivity.setVisible(false);
    toolsRig.burner.setVisible(mission.needsHeat);

    const ids = [...mission.reagents];
    for (const r of REAGENT_BOTTLES) {
      if (ids.length >= 4) break;
      if (!ids.includes(r.id)) ids.push(r.id);
    }
    ids.sort((a, b) => a.localeCompare(b));
    ids.forEach((id, idx) => {
      const def = findReagent(id);
      const b = createBottle({
        id: def.id,
        kind: 'reagent',
        label: def.name,
        formula: def.formula,
        color: def.color,
        position: reagentPositions[idx] ?? new THREE.Vector3((idx - 1.5) * 0.14, LAB_TOP_Y, -0.1),
      });
      reagentBottleMap.set(def.id, b);
      stage.scene.add(b.group, b.haloMesh);
      activeBottles.push(b);
    });
  }
  refreshLabels();
}

function handlePartAction(id: string): void {
  const bottle = activeBottles.find((b) => b.id === id);
  if (bottle) {
    if (heldBottle?.id === bottle.id) {
      // Chạm lại lọ mẫu đang cầm → nhắc/hiển thị Quan sát & Ngửi
      if (sm.getCurrentMission().kind === 'identify') {
        hud.notify(
          TestTube,
          'Đang cầm mẫu',
          'Chọn "Quan sát" hoặc "Ngửi" phía dưới, hoặc chạm dụng cụ để thử.'
        );
        syncHud();
      }
      return;
    }
    void pickBottle(bottle);
    return;
  }

  if (id === 'litmus' || id === 'ph' || id === 'conductivity') {
    if (heldTool?.id === id) return;
    void pickToolLeft(id as ToolId);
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
      syncHud();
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
    burnerPos.y += 0.08;
    isBusy = true;
    void rig.reachTo('right', burnerPos, 'point').then(async () => {
      await rig.returnToRest('right');
      isBusy = false;
      runPendingActionIfAny();
    });
    if (res.completed) {
      const startColor = beaker.targetColor.clone();
      const endColor = new THREE.Color(res.resultColor ?? '#111827');
      beaker.setLiquid(0.75, `#${startColor.getHexString()}`);
      if (res.fx) fx.trigger(res.fx, beaker.group.position, `#${endColor.getHexString()}`);
      sfx.playSuccess();
      pendingCompletion = {
        outcome: res.completed,
        startColor,
        endColor,
        elapsed: 0,
        duration: 0.9,
        epoch: actionEpoch,
      };
    } else {
      hud.notify(Flame, 'Đèn cồn', res.heatOn ? 'Đã bật đèn cồn.' : 'Đã tắt đèn cồn.');
    }
    syncHud();
  }
}

const raycaster = new THREE.Raycaster();
const pointer = new THREE.Vector2();

function getInteractMeshes(): THREE.Object3D[] {
  const list: THREE.Object3D[] = activeBottles
    .filter((b) => b.id !== heldBottle?.id)
    .map((b) => b.hitMesh);
  const mission = sm.getCurrentMission();
  if (mission.kind === 'identify') {
    for (const tid of ['litmus', 'ph', 'conductivity'] as ToolId[]) {
      if (heldTool?.id !== tid) list.push(toolsRig.tools[tid].hitMesh);
    }
  } else {
    list.push(beaker.hitMesh);
    if (mission.needsHeat) list.push(toolsRig.burner.hitMesh);
  }
  return list;
}

function handleTap(clientX: number, clientY: number): void {
  if (sm.isMissionCompleted()) return;
  const rect = stage.renderer.domElement.getBoundingClientRect();
  pointer.x = ((clientX - rect.left) / rect.width) * 2 - 1;
  pointer.y = -((clientY - rect.top) / rect.height) * 2 + 1;

  raycaster.setFromCamera(pointer, stage.camera);
  const hits = raycaster.intersectObjects(getInteractMeshes(), false);

  if (isBusy) {
    // Chạm vùng trống khi đang bận KHÔNG xóa pendingAction đã xếp hợp lệ.
    if (hits.length > 0) {
      const id = (hits[0].object.userData as { id: string }).id;
      pendingAction = () => queueOrRunPartAction(id);
    }
    return;
  }

  if (hits.length === 0) {
    pendingAction = null;
    sm.clearSelection();
    if (heldBottle || heldTool) {
      isBusy = true;
      const epoch = actionEpoch;
      void Promise.all([
        heldBottle ? releaseHeldBottle(epoch) : Promise.resolve(),
        heldTool ? releaseHeldTool(epoch) : Promise.resolve(),
      ]).finally(() => {
        if (epoch === actionEpoch) isBusy = false;
        syncHud();
      });
    } else {
      syncHud();
    }
    return;
  }

  const data = hits[0].object.userData as { id: string };
  queueOrRunPartAction(data.id);
}

new InputController(stage.renderer.domElement, {
  onFirstInteraction: () => sfx.unlock(),
  onTap: (x, y) => handleTap(x, y),
  onLookDelta: (dx, dy) => rig.addLookDelta(dx, dy),
  onLookEnd: () => rig.endLook(),
});

window.addEventListener('resize', () => {
  stage.resize();
  rig.setInspectPosLocal('left', computeInspectPos('left'));
  rig.setInspectPosLocal('right', computeInspectPos('right'));
});

let paused = false;
bridge.attach((cmd) => {
  if (cmd.type === 'pause') {
    paused = true;
    sfx.suspend();
  } else if (cmd.type === 'resume') {
    paused = false;
    sfx.resume();
  } else if (cmd.type === 'setMuted') {
    sfx.setMuted(cmd.muted);
    hud.setMuted(cmd.muted);
  } else if (cmd.type === 'reset') {
    void resetCurrentMissionSmoothly(true);
  }
});

setupMissionScene();
syncHud();
bridge.send({ type: 'ready', version: '1.0.0' });

const hiddenLabelIds = new Set<string>();
let lastMs = performance.now();
let elapsed = 0;
function loop(nowMs: number): void {
  requestAnimationFrame(loop);
  if (paused) {
    lastMs = nowMs;
    return;
  }
  const dt = Math.min(0.05, Math.max(0.001, (nowMs - lastMs) / 1000));
  lastMs = nowMs;
  elapsed += dt;

  if (pendingCompletion) {
    const c = pendingCompletion;
    if (c.epoch !== actionEpoch) {
      pendingCompletion = null;
    } else {
      c.elapsed += dt;
      const t = Math.min(1, c.elapsed / c.duration);
      const color = c.startColor.clone().lerp(c.endColor, t);
      beaker.setLiquid(0.75, `#${color.getHexString()}`);
      if (t >= 1) {
        pendingCompletion = null;
        handleMissionSuccess(c.outcome);
      }
    }
  }

  tweens.update(dt);
  rig.update(dt);
  stage.quality.sampleFrame(dt);
  animator.update(fx);
  beaker.update(dt);
  toolsRig.burner.update(elapsed);
  fx.update(dt, beaker.group.position);

  hiddenLabelIds.clear();
  if (heldBottle) hiddenLabelIds.add(heldBottle.id);
  if (heldTool) hiddenLabelIds.add(heldTool.id);
  hud.partLabels.update(
    stage.camera,
    window.innerWidth,
    window.innerHeight,
    hud.getAvoidRects(),
    hiddenLabelIds
  );

  stage.renderer.render(stage.scene, stage.camera);
}
requestAnimationFrame(loop);
