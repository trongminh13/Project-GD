import * as THREE from 'three';
import { describe, expect, it } from 'vitest';
import {
  Arm,
  LAB_HAND_BOUNDS,
  LAB_HAND_CHAINS,
  LAB_TO_THREEKIT_QUAT,
  LabHandAdapter,
} from '../../shared/three-kit';
import { getPinchInspectQuat, getSideGraspQuat } from '../src/scene/hand-poses';

describe('LabHandAdapter (SDF organic lab hand)', () => {
  it('keeps all finger tips and forearm inside polygonize bounds at runtime voxel steps', () => {
    for (const h of [0.024, 0.036]) {
      for (const chain of LAB_HAND_CHAINS) {
        for (let j = 0; j < chain.joints.length; j++) {
          const p = chain.joints[j];
          const r = chain.radii[j];
          expect(p.x - r).toBeGreaterThan(LAB_HAND_BOUNDS.min.x + h);
          expect(p.x + r).toBeLessThan(LAB_HAND_BOUNDS.max.x - h);
          expect(p.y - r).toBeGreaterThan(LAB_HAND_BOUNDS.min.y + h);
          expect(p.y + r).toBeLessThan(LAB_HAND_BOUNDS.max.y - h);
          expect(p.z - r).toBeGreaterThan(LAB_HAND_BOUNDS.min.z + h);
          expect(p.z + r).toBeLessThan(LAB_HAND_BOUNDS.max.z - h);
        }
      }
      // Forearm back capsule PALM_C = (0.01, -0.02, 1.25), radius 0.34
      expect(1.25 + 0.34).toBeLessThan(LAB_HAND_BOUNDS.max.z - h);
    }
  });

  it('maps lab-hand local basis to three-kit basis with determinant +1', () => {
    const rot = new THREE.Matrix4().makeRotationFromQuaternion(LAB_TO_THREEKIT_QUAT);
    expect(rot.determinant()).toBeCloseTo(1, 5);

    const fingers = new THREE.Vector3(0, 0, -1).applyQuaternion(LAB_TO_THREEKIT_QUAT);
    const palm = new THREE.Vector3(0, -1, 0).applyQuaternion(LAB_TO_THREEKIT_QUAT);
    const rightThumb = new THREE.Vector3(-1, 0, 0).applyQuaternion(LAB_TO_THREEKIT_QUAT);

    expect(fingers.distanceTo(new THREE.Vector3(0, 1, 0))).toBeLessThan(1e-5);
    expect(palm.distanceTo(new THREE.Vector3(0, 0, 1))).toBeLessThan(1e-5);
    expect(rightThumb.distanceTo(new THREE.Vector3(1, 0, 0))).toBeLessThan(1e-5);
  });

  it('keeps scale (1,1,1) and mirrorsViaScale=false for both hands', () => {
    const left = new LabHandAdapter('left', { gloves: true, voxelStep: 0.05 });
    const right = new LabHandAdapter('right', { gloves: true, voxelStep: 0.05 });

    expect(left.mirrorsViaScale).toBe(false);
    expect(right.mirrorsViaScale).toBe(false);
    expect(left.root.scale.equals(new THREE.Vector3(1, 1, 1))).toBe(true);
    expect(right.root.scale.equals(new THREE.Vector3(1, 1, 1))).toBe(true);
    expect(left.gripSocket.scale.equals(new THREE.Vector3(1, 1, 1))).toBe(true);
    expect(right.gripSocket.scale.equals(new THREE.Vector3(1, 1, 1))).toBe(true);

    left.dispose();
    right.dispose();
  });

  it('places gripSocket at (0, 0.078, 0.049) on power pose and pinchSocket symmetrically', () => {
    const left = new LabHandAdapter('left', { gloves: true, voxelStep: 0.05 });
    const right = new LabHandAdapter('right', { gloves: true, voxelStep: 0.05 });

    right.setPose('power', 0);
    expect(right.gripSocket.position.x).toBeCloseTo(0, 4);
    expect(right.gripSocket.position.y).toBeCloseTo(0.078, 4);
    expect(right.gripSocket.position.z).toBeCloseTo(0.049, 4);

    left.setPose('tripod', 0);
    right.setPose('tripod', 0);
    expect(left.pinchSocket.position.x).toBeCloseTo(-right.pinchSocket.position.x, 4);
    expect(left.pinchSocket.position.y).toBeCloseTo(right.pinchSocket.position.y, 4);
    expect(left.pinchSocket.position.z).toBeCloseTo(right.pinchSocket.position.z, 4);

    left.dispose();
    right.dispose();
  });

  it('supports includeSleeve=false and Arm.dispose() cleanly with handFactory', () => {
    const arm = new Arm('right', {
      upperLength: 0.36,
      foreLength: 0.34,
      handVariant: 'organic',
      handFactory: (side) =>
        new LabHandAdapter(side, { gloves: true, voxelStep: 0.05, includeSleeve: false }),
    });
    expect(arm.hand.mirrorsViaScale).toBe(false);
    expect(() => arm.dispose()).not.toThrow();
  });

  it('updates smoothly and disposes without errors', () => {
    const hand = new LabHandAdapter('right', { gloves: true, voxelStep: 0.05 });
    hand.setPose('open');
    hand.update(0.016);
    hand.setGloves(false);
    hand.setGloves(true);
    hand.setBreathingScale(0.5);
    hand.update(0.016);
    expect(() => hand.dispose()).not.toThrow();
  });

  it('aligns SDF skin forearm bone coaxially with Arm.foreBone across bent wrist poses', () => {
    const rigOrigin = new THREE.Vector3(0, 1.25, 0.58);
    const sides = ['left', 'right'] as const;

    for (const side of sides) {
      const sx = side === 'right' ? 1 : -1;
      const arm = new Arm(side, {
        upperLength: 0.36,
        foreLength: 0.34,
        handVariant: 'organic',
        handFactory: (s) =>
          new LabHandAdapter(s, { gloves: true, voxelStep: 0.05, includeSleeve: false }),
      });
      arm.shoulderAnchor.position.set(rigOrigin.x + 0.22 * sx, rigOrigin.y - 0.26, rigOrigin.z - 0.04);
      arm.shoulderAnchor.updateMatrixWorld(true);

      const poses = [
        {
          name: 'rest',
          wrist: rigOrigin.clone().add(new THREE.Vector3(0.24 * sx, -0.39, -0.39)),
          quat: new THREE.Quaternion().setFromEuler(
            new THREE.Euler(Math.PI * 0.46, 0, Math.PI + 0.14 * sx)
          ),
        },
        {
          name: 'sideGrasp-inspect',
          wrist: rigOrigin.clone().add(new THREE.Vector3(0.2 * sx, -0.18, -0.45)),
          quat: getSideGraspQuat(side),
        },
        {
          name: 'pinch-inspect',
          wrist: rigOrigin.clone().add(new THREE.Vector3(0.2 * sx, -0.18, -0.45)),
          quat: getPinchInspectQuat(side),
        },
      ];

      let forearmBone: THREE.Bone | null = null;
      arm.hand.root.traverse((obj) => {
        if (!forearmBone && (obj as THREE.SkinnedMesh).isSkinnedMesh) {
          forearmBone = (obj as THREE.SkinnedMesh).skeleton.bones[0] ?? null;
        }
      });
      expect(forearmBone).not.toBeNull();

      for (const pose of poses) {
        arm.wristTarget.copy(pose.wrist);
        arm.wristOrientTarget.copy(pose.quat);
        arm.solve(0.016);
        arm.root.updateMatrixWorld(true);

        const foreBoneObj = arm.root.children[1];
        const elbowWorld = foreBoneObj.getWorldPosition(new THREE.Vector3());
        const wristWorld = arm.hand.root.getWorldPosition(new THREE.Vector3());
        const sleeveBackDir = elbowWorld.clone().sub(wristWorld).normalize();

        const forearmQuatWorld = forearmBone!.getWorldQuaternion(new THREE.Quaternion());
        const skinBackDir = new THREE.Vector3(0, 0, 1).applyQuaternion(forearmQuatWorld).normalize();
        const angleDeg = THREE.MathUtils.radToDeg(sleeveBackDir.angleTo(skinBackDir));
        expect(angleDeg, `${side} ${pose.name} forearm angle`).toBeLessThan(0.1);

        // Verify a skin forearm point inside the sleeve (z_lab = 1.10 -> 110mm behind wrist) lies on foreBone axis
        const sampleSkinWorld = new THREE.Vector3(0, 0, 1.1).applyMatrix4(forearmBone!.matrixWorld);
        const rel = sampleSkinWorld.clone().sub(wristWorld);
        const proj = rel.dot(sleeveBackDir);
        const radialOffsetMm = rel.addScaledVector(sleeveBackDir, -proj).length() * 1000;
        expect(radialOffsetMm, `${side} ${pose.name} radial offset mm`).toBeLessThan(0.5);
      }

      arm.dispose();
    }
  });
});
