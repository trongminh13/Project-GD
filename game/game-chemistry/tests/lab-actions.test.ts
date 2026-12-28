import * as THREE from 'three';
import { describe, expect, it, vi } from 'vitest';
import type { FirstPersonRig } from '../../shared/three-kit';
import { createLabActions } from '../src/core/lab-actions';
import type { HandController } from '../src/core/hand-controller';
import type { PendingCompletionController } from '../src/core/pending-completion';
import type { ChemistrySfx } from '../src/core/sfx';
import type { ChemistryStateMachine } from '../src/core/state-machine';
import type { LabAnimator } from '../src/scene/animations';
import type { ChemistryFxSystem } from '../src/scene/fx-particles';
import type { TargetBeaker } from '../src/scene/glassware';
import type { LabToolsRig } from '../src/scene/tools';

function deferred<T = void>() {
  let resolve!: (value: T | PromiseLike<T>) => void;
  const promise = new Promise<T>((r) => {
    resolve = r;
  });
  return { promise, resolve };
}

function makeHarness() {
  let epoch = 0;
  const reach = deferred();
  const ret = deferred();

  const rig = {
    reachTo: vi.fn(() => reach.promise),
    returnToRest: vi.fn(() => ret.promise),
  } as unknown as FirstPersonRig;

  const hands = {
    getHeldBottle: vi.fn(() => null),
    getHeldBottleSide: vi.fn(() => null),
    getHeldTool: vi.fn(() => null),
    isBusy: vi.fn(() => false),
    setBusy: vi.fn(),
    getEpoch: vi.fn(() => epoch),
    isEpochValid: vi.fn((e: number) => e === epoch),
    bumpEpoch: vi.fn(() => {
      epoch += 1;
      return epoch;
    }),
    setPendingAction: vi.fn(),
    clearPending: vi.fn(),
    runPendingActionIfAny: vi.fn(),
    forceRestoreAll: vi.fn(),
    putDownHeldItems: vi.fn(),
    releaseHeldBottle: vi.fn(async () => {}),
    releaseHeldTool: vi.fn(async () => {}),
    pickBottle: vi.fn(async () => {}),
    pickToolLeft: vi.fn(async () => {}),
  } as unknown as HandController;

  const burnerGroup = new THREE.Group();
  const toolsRig = {
    burner: {
      group: burnerGroup,
      setOn: vi.fn(),
    },
  } as unknown as LabToolsRig;

  const beaker = {
    group: new THREE.Group(),
    targetColor: new THREE.Color('#0ea5e9'),
    setLiquid: vi.fn(),
  } as unknown as TargetBeaker;

  const sm = {
    isMissionCompleted: vi.fn(() => false),
    getCurrentMission: vi.fn(() => ({ kind: 'reaction', needsHeat: true })),
    toggleHeat: vi.fn(() => ({ heatOn: true, completed: undefined })),
  } as unknown as ChemistryStateMachine;

  const hud = { notify: vi.fn() };
  const sfx = { playBurner: vi.fn(), playSuccess: vi.fn() } as unknown as ChemistrySfx;
  const fx = { trigger: vi.fn() } as unknown as ChemistryFxSystem;
  const animator = { startStreamFromBottle: vi.fn(), stopStream: vi.fn() } as unknown as LabAnimator;
  const pendingCompletion = { schedule: vi.fn() } as unknown as PendingCompletionController;
  const syncHud = vi.fn();

  const actions = createLabActions({
    camera: new THREE.PerspectiveCamera(),
    domElement: { getBoundingClientRect: () => ({ left: 0, top: 0, width: 800, height: 600 }) } as HTMLElement,
    rig,
    tweens: { to: vi.fn(async () => {}) } as unknown as Parameters<typeof createLabActions>[0]['tweens'],
    beaker,
    toolsRig,
    animator,
    fx,
    sfx,
    sm,
    hud,
    missionScene: { activeBottles: [], getInteractMeshes: vi.fn(() => []) },
    hands,
    pendingCompletion,
    syncHud,
    onMissionSuccess: vi.fn(),
  });

  return { actions, rig, hands, reach, ret, bumpEpoch: () => { epoch += 1; } };
}

async function flushMicrotasks(): Promise<void> {
  for (let i = 0; i < 6; i++) {
    await Promise.resolve();
  }
}

describe('lab-actions alcohol_burner epoch guard', () => {
  it('completes normally and releases busy when epoch stays valid', async () => {
    const h = makeHarness();
    h.actions.handlePartAction('alcohol_burner');
    expect(h.hands.setBusy).toHaveBeenCalledWith(true);

    h.reach.resolve();
    await flushMicrotasks();
    h.ret.resolve();
    await flushMicrotasks();

    expect(h.rig.returnToRest).toHaveBeenCalledWith('right');
    expect(h.hands.setBusy).toHaveBeenCalledWith(false);
    expect(h.hands.runPendingActionIfAny).toHaveBeenCalledTimes(1);
  });

  it('does not clear busy or run pending action if epoch bumps during reachTo', async () => {
    const h = makeHarness();
    h.actions.handlePartAction('alcohol_burner');

    h.bumpEpoch();
    h.reach.resolve();
    await flushMicrotasks();
    h.ret.resolve();
    await flushMicrotasks();

    expect(h.rig.returnToRest).not.toHaveBeenCalled();
    expect(h.hands.setBusy).not.toHaveBeenCalledWith(false);
    expect(h.hands.runPendingActionIfAny).not.toHaveBeenCalled();
  });

  it('does not clear busy or run pending action if epoch bumps while returnToRest is pending', async () => {
    const h = makeHarness();
    h.actions.handlePartAction('alcohol_burner');

    h.reach.resolve();
    await flushMicrotasks();
    expect(h.rig.returnToRest).toHaveBeenCalledWith('right');

    h.bumpEpoch();
    h.ret.resolve();
    await flushMicrotasks();

    expect(h.hands.setBusy).not.toHaveBeenCalledWith(false);
    expect(h.hands.runPendingActionIfAny).not.toHaveBeenCalled();
  });
});
