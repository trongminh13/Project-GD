import * as THREE from 'three';
import { Eye, Lightbulb, Wind, XCircle } from 'lucide';
import './ui/hud.css';
import './ui/loading-overlay.css';
import '../../shared/game-core/src/intro-menu.css';
import '../../shared/game-core/src/intro-sequence.css';
import {
  bindLifecycle,
  createIntroMenu,
  createIntroSequence,
  createLogoIntro,
  createOrientationGate,
  type IntroMenuHandle,
} from '../../shared/game-core/src';
import {
  FirstPersonRig,
  getDefaultHandVoxelStep,
  InputController,
  LabHandAdapter,
  TweenManager,
} from '../../shared/three-kit';
import { ChemistryBridge } from './core/bridge';
import { createDefaultMissions, type SenseId } from './core/chemistry-data';
import { createHandController } from './core/hand-controller';
import { createLabActions } from './core/lab-actions';
import { createMissionResetter } from './core/mission-reset';
import { createPendingCompletionController } from './core/pending-completion';
import { ChemistrySfx } from './core/sfx';
import { ChemistryStateMachine, type MissionOutcome } from './core/state-machine';
import { createTwoHandActions, type TwoHandActions } from './core/two-hand-actions';
import { LabAnimator } from './scene/animations';
import { ChemistryFxSystem } from './scene/fx-particles';
import { createTargetBeaker } from './scene/glassware';
import { computeInspectPos } from './scene/hand-poses';
import { createLabStage, LAB_TOP_Y } from './scene/lab-stage';
import { createMissionScene } from './scene/mission-scene';
import { createLabTools } from './scene/tools';
import { createChemistryHud, type ChemistryHud } from './ui/hud';
import {
  attachLoadingView,
  createLoadingController,
  normalizeErrorMessage,
  sendBridgeEvent,
} from './ui/loading-overlay';

const loading = createLoadingController('Đang chuẩn bị phòng thí nghiệm…');
const loadingEl = document.getElementById('loading');
if (loadingEl) attachLoadingView(loading, loadingEl);

const orientationGate = createOrientationGate({ rotateEl: document.getElementById('rotate') as HTMLElement });
const introSequence = createIntroSequence({
  gate: orientationGate,
  logo: createLogoIntro({
    logoEl: document.getElementById('logo') as HTMLElement,
    inMs: 500,
    holdMs: 500,
    outMs: 350,
    settleMs: 150,
    skipLabel: 'Bỏ qua',
  }),
  oncePerSessionKey: 'gm_chemistry_intro_seen',
});
void introSequence.playEntryOnce();

try {
loading.setProgress(15, 'Khởi tạo phòng thí nghiệm...');

const worldEl = document.getElementById('world')!;
const labelLayer = document.getElementById('label-layer')!;
const hudRoot = document.getElementById('hud-root')!;

const stage = createLabStage(worldEl);
loading.setProgress(35, 'Dựng bàn thí nghiệm...');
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
loading.setProgress(55, 'Chuẩn bị dụng cụ & hiệu ứng...');
const labCoatSleeve = new THREE.MeshStandardMaterial({
  color: 0xf1f4fb,
  roughness: 0.85,
  metalness: 0.02,
});

const handVoxelStep = getDefaultHandVoxelStep();

const rig = new FirstPersonRig(stage.camera, stage.scene, tweens, {
  baseCamPos: new THREE.Vector3(0, 1.25, 0.58),
  baseLookPitch: -0.38,
  upperLength: 0.36,
  foreLength: 0.34,
  lookYawLimit: Math.PI / 4,
  armStyle: {
    sleeveMaterial: labCoatSleeve,
    scale: 1.0,
    handVariant: 'organic',
    handFactory: (side) =>
      new LabHandAdapter(side, {
        gloves: true,
        voxelStep: handVoxelStep,
        sleeveColor: 0xf1f4fb,
        includeSleeve: false,
      }),
    handSleeveColor: 0xf1f4fb,
  },
  inspectPosLocal: {
    left: computeInspectPos('left', window.innerWidth, window.innerHeight),
    right: computeInspectPos('right', window.innerWidth, window.innerHeight),
  },
});

const sm = new ChemistryStateMachine();
const sfx = new ChemistrySfx();
loading.setProgress(75, 'Kết nối giao diện...');
const bridge = new ChemistryBridge();

let hud!: ChemistryHud;
let twoHandActions!: TwoHandActions;

const missionScene = createMissionScene({
  scene: stage.scene,
  beaker,
  toolsRig,
  clearFx: () => fx.clearAll(),
  beforeSetup: () => hands.forceRestoreAll(),
  onLabelsChanged: (items) => hud.setLabels(items),
});

const hands = createHandController({
  scene: stage.scene,
  rig,
  tweens,
  toolsRig,
  animator,
  fx,
  sfx,
  sm,
  restorePropsToHome: () => missionScene.restorePropsToHome(),
  syncHud: () => syncHud(),
  clearPendingCompletion: () => pendingCompletion.clear(),
  isPaused: () => isEffectivelyPaused(),
  runTwoHandTest: (toolId, epoch) => twoHandActions.executeTwoHandTest(toolId, epoch),
});

const pendingCompletion = createPendingCompletionController({
  beaker,
  isEpochValid: (epoch) => hands.isEpochValid(epoch),
});

const resetCurrentMissionSmoothly = createMissionResetter({
  rig,
  toolsRig,
  animator,
  fx,
  sfx,
  sm,
  hands,
  clearPendingCompletion: () => pendingCompletion.clear(),
  hideSummary: () => hud.hideSummary(),
  setupMissionScene: () => missionScene.setupMissionScene(sm.getCurrentMission()),
  syncHud: () => syncHud(),
  onSessionAutoReset: () => bridge.send({ type: 'reset' }),
});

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
  const heldBottle = hands.getHeldBottle();
  for (const b of missionScene.activeBottles) {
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

let introMenu: IntroMenuHandle | null = null;
hud = createChemistryHud(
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
      introMenu?.setToggleState('sound', !next);
    },
    onOpenMenu: () => {
      if (!introMenu) return;
      introMenu.setSelectedItem(sm.getCurrentMission().id);
      introMenu.setToggleState('sound', !sfx.isMuted());
      introMenu.setToggleState('labels', hud.partLabels.isVisible());
      introMenu.show();
    },
    onReset: () => {
      sfx.unlock();
      void resetCurrentMissionSmoothly();
    },
    onDrop: () => hands.putDownHeldItems(),
    onSense: (sense: SenseId) => {
      if (!hands.getHeldBottle() || hands.isBusy()) return;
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
      labActions.queueOrRunPartAction(partId);
    },
    onIdentifyChoice: (candidateId) => {
      if (hands.isBusy()) return false;
      sfx.unlock();
      const res = sm.submitIdentification(candidateId);
      if (!res.accepted) return false;
      if (!res.correct) {
        sfx.playError();
        hud.notify(XCircle, 'Chưa đúng rồi!', 'Hãy xem lại sổ ghi chép.');
        return false;
      }
      hands.putDownHeldItems();
      sfx.playSuccess();
      if (res.outcome) handleMissionSuccess(res.outcome);
      return true;
    },
    onSummaryContinue: () => {
      sfx.unlock();
      sfx.playGlassTap();
      hands.bumpEpoch();
      hands.clearPending();
      hands.setBusy(false);
      hands.forceRestoreAll();
      hud.hideSummary();
      if (sm.isSessionCompleted()) {
        sm.resetSession();
        bridge.send({ type: 'reset' });
      } else {
        sm.nextMission();
      }
      missionScene.setupMissionScene(sm.getCurrentMission());
      syncHud();
    },
  },
  () => sfx.getContext(),
  () => sfx.isMuted()
);
hud.setMuted(sfx.isMuted());

twoHandActions = createTwoHandActions({
  rig,
  tweens,
  beaker,
  toolsRig,
  animator,
  fx,
  sfx,
  sm,
  hud,
  getHeldBottle: () => hands.getHeldBottle(),
  getHeldBottleSide: () => hands.getHeldBottleSide(),
  getHeldTool: () => hands.getHeldTool(),
  isEpochValid: (epoch) => hands.isEpochValid(epoch),
  releaseHeldTool: (epoch) => hands.releaseHeldTool(epoch),
  resetHeldItemRotation: () => hands.resetHeldItemRotation(),
  syncHud,
});

const labActions = createLabActions({
  camera: stage.camera,
  domElement: stage.renderer.domElement,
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
  pendingCompletion,
  syncHud,
  onMissionSuccess: handleMissionSuccess,
});

const input = new InputController(stage.renderer.domElement, {
  onFirstInteraction: () => sfx.unlock(),
  onTap: (x, y) => labActions.handleTap(x, y),
  onLookDelta: (dx, dy) => {
    if (!hands.dragHeldItem(dx, dy)) {
      rig.addLookDelta(dx, dy);
    }
  },
  onLookEnd: () => rig.endLook(),
});

const onResize = (): void => {
  stage.resize();
  rig.setInspectPosLocal('left', computeInspectPos('left', window.innerWidth, window.innerHeight));
  rig.setInspectPosLocal('right', computeInspectPos('right', window.innerWidth, window.innerHeight));
};
window.addEventListener('resize', onResize);

let pausedByHost = false;
let pausedByLifecycle = false;
let disposed = false;
let needsAudioUnlock = false;
let rafId: number | null = null;
const hiddenLabelIds = new Set<string>();
let lastMs = performance.now();
let elapsed = 0;

const onPointerAudioUnlock = (): void => {
  if (!needsAudioUnlock) return;
  needsAudioUnlock = false;
  sfx.unlock();
};
stage.renderer.domElement.addEventListener('pointerdown', onPointerAudioUnlock, { passive: true });

function isEffectivelyPaused(): boolean {
  return pausedByHost || pausedByLifecycle || disposed;
}

function syncPauseState(): void {
  if (isEffectivelyPaused()) {
    if (rafId !== null) {
      cancelAnimationFrame(rafId);
      rafId = null;
    }
    sfx.suspend();
    return;
  }
  lastMs = performance.now();
  sfx.resume();
  if (sfx.getContext()?.state !== 'running') {
    needsAudioUnlock = true;
  }
  if (rafId === null) {
    rafId = requestAnimationFrame(loop);
  }
}

bridge.attach((cmd) => {
  if (cmd.type === 'pause') {
    pausedByHost = true;
    syncPauseState();
  } else if (cmd.type === 'resume') {
    pausedByHost = false;
    syncPauseState();
  } else if (cmd.type === 'setMuted') {
    sfx.setMuted(cmd.muted);
    hud.setMuted(cmd.muted);
  } else if (cmd.type === 'reset') {
    void resetCurrentMissionSmoothly(true);
  }
});

const lifecycle = bindLifecycle({
  onPause: () => {
    pausedByLifecycle = true;
    syncPauseState();
  },
  onResume: () => {
    pausedByLifecycle = false;
    syncPauseState();
  },
  onUnload: () => {
    if (disposed) return;
    disposed = true;
    if (rafId !== null) {
      cancelAnimationFrame(rafId);
      rafId = null;
    }
    sfx.stopAll();
    sfx.suspend();
    pendingCompletion.clear();
    fx.clearAll();
    toolsRig.resetResults();
    missionScene.clearReagentBottles();
    rig.dispose();
    labCoatSleeve.dispose();
    stage.dispose();
    stage.renderer.domElement.removeEventListener('pointerdown', onPointerAudioUnlock);
    window.removeEventListener('resize', onResize);
    input.dispose();
    bridge.dispose();
    lifecycle.dispose();
  },
});

missionScene.setupMissionScene(sm.getCurrentMission());
syncHud();
loading.setProgress(90, 'Hoàn thiện khung hình...');
stage.renderer.render(stage.scene, stage.camera);

const defaultMissions = createDefaultMissions();
introMenu = createIntroMenu(document.body, {
  id: 'chemistry-intro-menu',
  title: 'Phòng thí nghiệm Hóa học 3D',
  tagline: 'Chọn một nhiệm vụ thí nghiệm để quan sát, thử nghiệm và kết luận.',
  listTitle: 'Chọn nhiệm vụ (1–5)',
  optionsTitle: 'Tùy chỉnh nhanh',
  startLabel: '▶ Bắt đầu thí nghiệm',
  backLabel: 'Thoát',
  theme: 'royal',
  iconSvg:
    '<svg width="30" height="30" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 3h6"></path><path d="M10 3v6l-5 8a2 2 0 0 0 1.7 3h10.6a2 2 0 0 0 1.7-3l-5-8V3"></path><path d="M7 15h10"></path></svg>',
  items: defaultMissions.map((m, idx) => ({
    id: m.id,
    title: `${idx + 1}. ${m.title}`,
    subtitle: m.goal,
  })),
  selectedItemId: sm.getCurrentMission().id,
  toggles: [
    {
      id: 'sound',
      label: 'Âm thanh phòng lab',
      subtitle: 'Hiệu ứng rót, gõ thủy tinh và phản ứng',
      pressed: !sfx.isMuted(),
      onToggle: (on) => {
        sfx.setMuted(!on);
        hud.setMuted(!on);
      },
    },
    {
      id: 'labels',
      label: 'Nhãn dụng cụ',
      subtitle: 'Hiện tên lọ hóa chất và thiết bị',
      pressed: hud.partLabels.isVisible(),
      onToggle: (on) => hud.partLabels.setVisible(on),
    },
  ],
  onStart: (selectedId) => {
    sfx.unlock();
    introMenu?.hide();
    const targetIdx = defaultMissions.findIndex((m) => m.id === selectedId);
    if (targetIdx >= 0 && targetIdx !== sm.getMissionIndex()) {
      hands.bumpEpoch();
      hands.clearPending();
      hands.setBusy(false);
      hands.forceRestoreAll();
      hud.hideSummary();
      sm.goToMission(targetIdx);
      missionScene.setupMissionScene(sm.getCurrentMission());
      syncHud();
    }
  },
  onBack: () => sendBridgeEvent({ type: 'exit' }),
});

loading.setProgress(100, 'Sẵn sàng!');
loading.hide();
bridge.send({ type: 'ready', version: '1.0.0' });

let lastLabelsBusy = false;

function loop(nowMs: number): void {
  rafId = null;
  if (isEffectivelyPaused()) {
    lastMs = nowMs;
    return;
  }
  const dt = Math.min(0.05, Math.max(0.001, (nowMs - lastMs) / 1000));
  lastMs = nowMs;
  elapsed += dt;

  pendingCompletion.tick(dt, handleMissionSuccess);

  tweens.update(dt);
  rig.update(dt);
  stage.quality.sampleFrame(dt);
  animator.update(fx);
  beaker.update(dt);
  toolsRig.burner.update(elapsed);
  fx.update(dt, beaker.group.position);

  const labelsBusy = hands.isBusy();
  if (labelsBusy !== lastLabelsBusy) {
    lastLabelsBusy = labelsBusy;
    hud.setLabelsDimmed(labelsBusy);
  }
  hiddenLabelIds.clear();
  const heldBottle = hands.getHeldBottle();
  const heldTool = hands.getHeldTool();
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
  if (!isEffectivelyPaused()) {
    rafId = requestAnimationFrame(loop);
  }
}
if (!isEffectivelyPaused()) {
  rafId = requestAnimationFrame(loop);
}
} catch (err) {
  const message = normalizeErrorMessage(err);
  loading.showError(message);
  sendBridgeEvent({ type: 'error', message });
}
