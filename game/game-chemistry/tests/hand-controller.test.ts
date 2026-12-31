import * as THREE from 'three';
import { describe, expect, it, vi } from 'vitest';
import type { FirstPersonRig } from '../../shared/three-kit';
import { createHandController } from '../src/core/hand-controller';
import { createMissionResetter } from '../src/core/mission-reset';
import { createPendingCompletionController } from '../src/core/pending-completion';
import { ChemistryStateMachine, type MissionOutcome } from '../src/core/state-machine';
import type { LabAnimator } from '../src/scene/animations';
import type { ChemistryFxSystem } from '../src/scene/fx-particles';
import type { InteractiveBottle } from '../src/scene/glassware';
import type { LabToolMesh, LabToolsRig } from '../src/scene/tools';

function deferred<T = void>() {
  let resolve!: (value: T | PromiseLike<T>) => void;
  const promise = new Promise<T>((r) => {
    resolve = r;
  });
  return { promise, resolve };
}

function makeMockBottle(id = 'unknown_sample'): InteractiveBottle {
  const group = new THREE.Group();
  return {
    id,
    kind: 'sample',
    label: 'Lọ mẫu ?',
    formula: '?',
    color: '#38bdf8',
    group,
    hitMesh: new THREE.Mesh(),
    liquidMesh: new THREE.Mesh(),
    haloMesh: new THREE.Mesh(),
    spoutAnchor: new THREE.Object3D(),
    labelAnchor: new THREE.Object3D(),
    gripLocal: new THREE.Vector3(),
    homePos: new THREE.Vector3(0, 0.75, -0.16),
    homeQuat: new THREE.Quaternion(),
    setCapOpen: vi.fn(),
    setLiquidColor: vi.fn(),
    setSelected: vi.fn(),
    setVisible: vi.fn(),
  };
}

function makeMockTool(id: 'litmus' | 'ph' | 'conductivity'): LabToolMesh {
  return {
    id,
    group: new THREE.Group(),
    hitMesh: new THREE.Mesh(),
    haloMesh: new THREE.Mesh(),
    haloMat: new THREE.MeshBasicMaterial(),
    labelAnchor: new THREE.Object3D(),
    contactAnchor: new THREE.Object3D(),
    gripLocal: new THREE.Vector3(),
    homePos: new THREE.Vector3(),
    homeQuat: new THREE.Quaternion(),
    setActive: vi.fn(),
    setVisible: vi.fn(),
  };
}

function createHarness(opts?: { paused?: () => boolean; reachImpl?: () => Promise<void> }) {
  const scene = new THREE.Scene();
  const gripSocket = new THREE.Object3D();
  const pinchSocket = new THREE.Object3D();
  scene.add(gripSocket, pinchSocket);

  const rig = {
    getArm: () => ({ hand: { gripSocket, pinchSocket, setPose: vi.fn() } }),
    reachTo: vi.fn(opts?.reachImpl ?? (async () => {})),
    liftToInspect: vi.fn(async () => {}),
    returnToRest: vi.fn(async () => {}),
  } as unknown as FirstPersonRig;

  const tweens = {
    to: vi.fn(async (_dur: number, onUpdate: (t: number) => void) => {
      onUpdate(1);
    }),
  };

  const toolsGroup = new THREE.Group();
  scene.add(toolsGroup);
  const toolsRig = {
    group: toolsGroup,
    tools: {
      litmus: makeMockTool('litmus'),
      ph: makeMockTool('ph'),
      conductivity: makeMockTool('conductivity'),
    },
    burner: {
      group: new THREE.Group(),
      hitMesh: new THREE.Mesh(),
      labelAnchor: new THREE.Object3D(),
      setOn: vi.fn(),
      setVisible: vi.fn(),
      update: vi.fn(),
    },
    setLitmusResult: vi.fn(),
    resetLitmusFresh: vi.fn(),
  } as unknown as LabToolsRig;

  const animator = { stopStream: vi.fn() } as unknown as LabAnimator;
  const fx = { clearAll: vi.fn() } as unknown as ChemistryFxSystem;
  const sfx = {
    playGlassTap: vi.fn(),
    stopAll: vi.fn(),
  };
  const sm = new ChemistryStateMachine(undefined, 1000);
  const beaker = { setLiquid: vi.fn() };
  const restorePropsToHome = vi.fn();
  const syncHud = vi.fn();
  const setupMissionScene = vi.fn();
  const hideSummary = vi.fn();
  const onSessionAutoReset = vi.fn();
  const runTwoHandTest = vi.fn(async () => {});

  let pendingCompletion!: ReturnType<typeof createPendingCompletionController>;

  const hands = createHandController({
    scene,
    rig,
    tweens: tweens as unknown as Parameters<typeof createHandController>[0]['tweens'],
    toolsRig,
    animator,
    fx,
    sfx: sfx as unknown as Parameters<typeof createHandController>[0]['sfx'],
    sm,
    restorePropsToHome,
    syncHud,
    clearPendingCompletion: () => pendingCompletion.clear(),
    isPaused: opts?.paused,
    runTwoHandTest,
  });

  pendingCompletion = createPendingCompletionController({
    beaker,
    isEpochValid: (epoch) => hands.isEpochValid(epoch),
  });

  const resetMission = createMissionResetter({
    rig,
    toolsRig,
    animator,
    fx,
    sfx: sfx as unknown as Parameters<typeof createMissionResetter>[0]['sfx'],
    sm,
    hands,
    clearPendingCompletion: () => pendingCompletion.clear(),
    hideSummary,
    setupMissionScene,
    syncHud,
    onSessionAutoReset,
  });

  return {
    hands,
    pendingCompletion,
    resetMission,
    rig,
    tweens,
    toolsRig,
    animator,
    fx,
    sfx,
    sm,
    beaker,
    restorePropsToHome,
    syncHud,
    setupMissionScene,
    hideSummary,
  };
}

describe('hand-controller, pending-completion, and mission-reset', () => {
  it('queues one pending action and runs it only when idle', () => {
    const h = createHarness();
    const fn = vi.fn();

    h.hands.setBusy(true);
    h.hands.setPendingAction(fn);
    h.hands.runPendingActionIfAny();
    expect(fn).not.toHaveBeenCalled();

    h.hands.setBusy(false);
    h.hands.setPendingAction(fn);
    h.hands.runPendingActionIfAny();
    expect(fn).toHaveBeenCalledTimes(1);

    h.hands.runPendingActionIfAny();
    expect(fn).toHaveBeenCalledTimes(1);
  });

  it('cancels in-flight pickBottle and pendingCompletion when epoch bumps', async () => {
    const reach = deferred();
    const h = createHarness({ reachImpl: () => reach.promise });
    const bottle = makeMockBottle();

    const outcome: MissionOutcome = {
      missionId: 'm5',
      title: 'Test',
      equation: 'A -> B',
      equations: ['A -> B'],
      phenomenon: 'Đổi màu',
      scoreEarned: 100,
      correct: true,
    };
    const onComplete = vi.fn();
    h.pendingCompletion.schedule({
      outcome,
      startColor: new THREE.Color('#000000'),
      endColor: new THREE.Color('#ffffff'),
      elapsed: 0,
      duration: 0.5,
      epoch: h.hands.getEpoch(),
    });

    const pickPromise = h.hands.pickBottle(bottle);
    expect(h.hands.isBusy()).toBe(true);

    h.hands.bumpEpoch();
    reach.resolve();
    await pickPromise;

    expect(h.hands.getHeldBottle()).toBeNull();
    expect(h.rig.liftToInspect).not.toHaveBeenCalled();

    h.pendingCompletion.tick(1, onComplete);
    expect(onComplete).not.toHaveBeenCalled();
    expect(h.pendingCompletion.hasPending()).toBe(false);
  });

  it('cancels active action and clears pending state on "Đặt xuống" (putDownHeldItems) mid-action', async () => {
    const reach = deferred();
    const h = createHarness({ reachImpl: () => reach.promise });
    const bottle = makeMockBottle();
    const queued = vi.fn();

    const pickPromise = h.hands.pickBottle(bottle);
    h.hands.setPendingAction(queued);
    h.pendingCompletion.schedule({
      outcome: {
        missionId: 'm5',
        title: 'Test',
        equation: '',
        equations: [],
        phenomenon: '',
        scoreEarned: 100,
        correct: true,
      },
      startColor: new THREE.Color('#000000'),
      endColor: new THREE.Color('#ffffff'),
      elapsed: 0,
      duration: 0.5,
      epoch: h.hands.getEpoch(),
    });

    const beforeEpoch = h.hands.getEpoch();
    h.hands.putDownHeldItems();
    expect(h.hands.getEpoch()).toBe(beforeEpoch + 1);
    expect(h.animator.stopStream).toHaveBeenCalled();
    expect(h.fx.clearAll).toHaveBeenCalled();
    expect(h.sfx.stopAll).toHaveBeenCalled();
    expect(h.pendingCompletion.hasPending()).toBe(false);

    reach.resolve();
    await pickPromise;
    await Promise.resolve();
    expect(queued).not.toHaveBeenCalled();
    expect(h.hands.getHeldBottle()).toBeNull();
  });

  it('cancels active action and resets mission on "Làm lại" mid-action', async () => {
    const reach = deferred();
    const h = createHarness({ reachImpl: () => reach.promise });
    const bottle = makeMockBottle();
    const queued = vi.fn();

    const pickPromise = h.hands.pickBottle(bottle);
    h.hands.setPendingAction(queued);
    const beforeEpoch = h.hands.getEpoch();

    await h.resetMission();
    reach.resolve();
    await pickPromise;

    expect(h.hands.getEpoch()).toBe(beforeEpoch + 1);
    expect(h.restorePropsToHome).toHaveBeenCalledTimes(1);
    expect(h.toolsRig.resetLitmusFresh).toHaveBeenCalled();
    expect(h.hideSummary).toHaveBeenCalledTimes(1);
    expect(h.setupMissionScene).toHaveBeenCalledTimes(1);
    expect(h.hands.isBusy()).toBe(false);
    expect(queued).not.toHaveBeenCalled();
  });

  it('blocks pickBottle, pickToolLeft, and pending execution while paused', async () => {
    let paused = true;
    const h = createHarness({ paused: () => paused });
    const bottle = makeMockBottle();
    const queued = vi.fn();

    h.hands.setPendingAction(queued);
    h.hands.runPendingActionIfAny();
    await h.hands.pickBottle(bottle);
    await h.hands.pickToolLeft('ph');

    expect(queued).not.toHaveBeenCalled();
    expect(h.rig.reachTo).not.toHaveBeenCalled();
    expect(h.hands.getHeldBottle()).toBeNull();
    expect(h.hands.getHeldTool()).toBeNull();

    paused = false;
    h.hands.runPendingActionIfAny();
    expect(queued).toHaveBeenCalledTimes(1);
  });

  it('rotates single held item via dragHeldItem and resets before release', async () => {
    const h = createHarness();
    const bottle = makeMockBottle();

    expect(h.hands.dragHeldItem(40, 20)).toBe(false);

    await h.hands.pickBottle(bottle);
    const baseQuat = bottle.group.quaternion.clone();

    expect(h.hands.dragHeldItem(80, -30)).toBe(true);
    expect(bottle.group.quaternion.angleTo(baseQuat)).toBeGreaterThan(0.01);

    // Holding a second item (tool) disables single-item spin
    await h.hands.pickToolLeft('ph');
    expect(h.hands.dragHeldItem(50, 20)).toBe(false);

    await h.hands.releaseHeldTool();
    // Bottle remains inspectable once tool is put back
    expect(h.hands.dragHeldItem(40, 10)).toBe(true);

    h.hands.resetHeldItemRotation();
    expect(bottle.group.quaternion.angleTo(baseQuat)).toBeLessThan(1e-6);
  });
});
