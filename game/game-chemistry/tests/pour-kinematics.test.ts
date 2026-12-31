import * as THREE from 'three';
import { describe, expect, it, vi } from 'vitest';
import {
  clampWristToReach,
  returnWristUpright,
  tiltWristAndAlignSpout,
  type PourArmLike,
} from '../src/core/pour-kinematics';
import { computeWorldPourWristQuat, getSideGraspQuat } from '../src/scene/hand-poses';

function makeMockArm(upperLength = 0.36, foreLength = 0.34) {
  const root = new THREE.Group();
  const shoulderAnchor = new THREE.Object3D();
  shoulderAnchor.position.set(0.22, 0.99, 0.54);
  root.add(shoulderAnchor);

  const wristNode = new THREE.Group();
  root.add(wristNode);

  const spoutAnchor = new THREE.Object3D();
  spoutAnchor.position.set(0, 0.12, 0);
  wristNode.add(spoutAnchor);

  const arm: PourArmLike = {
    side: 'right',
    poleOffset: new THREE.Vector3(0.34, -0.25, 0.08),
    shoulderAnchor,
    root,
    upperLength,
    foreLength,
    wristTarget: new THREE.Vector3(0.22, 0.96, 0.1),
    wristOrientTarget: getSideGraspQuat('right'),
    solve: vi.fn(() => {
      wristNode.position.copy(arm.wristTarget);
      wristNode.quaternion.copy(arm.wristOrientTarget);
      return true;
    }),
  };
  root.updateMatrixWorld(true);
  return { arm, wristNode, spoutAnchor };
}

describe('pour-kinematics helpers', () => {
  it('clamps wrist target inside maximum arm reach sphere', () => {
    const { arm } = makeMockArm(0.36, 0.34);
    const far = new THREE.Vector3(0.22, 0.99, -1.5);
    clampWristToReach(arm, far);
    const shoulder = arm.shoulderAnchor.getWorldPosition(new THREE.Vector3());
    expect(far.distanceTo(shoulder)).toBeCloseTo(0.36 + 0.34 - 0.02, 5);
  });

  it('tilts wrist and aligns spoutAnchor directly onto targetMouthPos within reach', async () => {
    const { arm, spoutAnchor } = makeMockArm();
    const startQ = getSideGraspQuat('right');
    const endQ = computeWorldPourWristQuat(startQ, 'right', 1.6);
    const targetMouth = new THREE.Vector3(0.05, 0.96, 0.15);

    const tweens = {
      to: vi.fn(async (_dur: number, onUpdate: (t: number) => void) => {
        onUpdate(0);
        onUpdate(0.5);
        onUpdate(1);
      }),
    };

    await tiltWristAndAlignSpout({
      arm,
      tweens,
      getBottle: () => ({ spoutAnchor }),
      startWristQuat: startQ,
      endWristQuat: endQ,
      targetMouthPos: targetMouth,
      duration: 0.25,
      isEpochValid: () => true,
    });

    const finalSpout = spoutAnchor.getWorldPosition(new THREE.Vector3());
    expect(finalSpout.distanceTo(targetMouth)).toBeLessThan(0.001);
    expect(arm.wristOrientTarget.angleTo(endQ)).toBeLessThan(0.001);
    expect(arm.poleOffset!.y).toBeGreaterThan(-0.2);

    await returnWristUpright(arm, tweens, endQ, startQ, 0.18, () => true);
    expect(arm.poleOffset!.x).toBeCloseTo(0.34, 5);
    expect(arm.poleOffset!.y).toBeCloseTo(-0.25, 5);
    expect(arm.poleOffset!.z).toBeCloseTo(0.08, 5);
  });

  it('does not accumulate poleOffset when tiltWristAndAlignSpout runs twice without returnWristUpright', async () => {
    const { arm, spoutAnchor } = makeMockArm();
    const startQ = getSideGraspQuat('right');
    const endQ = computeWorldPourWristQuat(startQ, 'right', 1.18);
    const targetMouth = new THREE.Vector3(0.05, 0.96, 0.15);

    const tweens = {
      to: vi.fn(async (_dur: number, onUpdate: (t: number) => void) => {
        onUpdate(0);
        onUpdate(1);
      }),
    };

    const opts = {
      arm,
      tweens,
      getBottle: () => ({ spoutAnchor }),
      startWristQuat: startQ,
      endWristQuat: endQ,
      targetMouthPos: targetMouth,
      duration: 0.25,
      isEpochValid: () => true,
    };

    await tiltWristAndAlignSpout(opts);
    await tiltWristAndAlignSpout(opts);

    expect(arm.poleOffset!.x).toBeCloseTo(0.4, 5);
    expect(arm.poleOffset!.y).toBeCloseTo(-0.06, 5);
    expect(arm.poleOffset!.z).toBeCloseTo(0.08, 5);
  });

  it('skips wrist updates when epoch becomes invalid during tilt or return', async () => {
    const { arm, spoutAnchor } = makeMockArm();
    const startPos = arm.wristTarget.clone();
    const startQ = getSideGraspQuat('right');
    const endQ = computeWorldPourWristQuat(startQ, 'right', 1.6);

    const tweens = {
      to: vi.fn(async (_dur: number, onUpdate: (t: number) => void) => {
        onUpdate(1);
      }),
    };

    await tiltWristAndAlignSpout({
      arm,
      tweens,
      getBottle: () => ({ spoutAnchor }),
      startWristQuat: startQ,
      endWristQuat: endQ,
      targetMouthPos: new THREE.Vector3(0, 0.96, 0.1),
      duration: 0.25,
      isEpochValid: () => false,
    });
    expect(arm.wristTarget.equals(startPos)).toBe(true);
    expect(arm.wristOrientTarget.equals(startQ)).toBe(true);

    arm.wristOrientTarget.copy(endQ);
    await returnWristUpright(arm, tweens, endQ, startQ, 0.18, () => false);
    expect(arm.wristOrientTarget.equals(endQ)).toBe(true);

    await returnWristUpright(arm, tweens, endQ, startQ, 0.18, () => true);
    expect(arm.wristOrientTarget.angleTo(startQ)).toBeLessThan(0.001);
  });
});
