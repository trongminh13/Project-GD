import * as THREE from 'three';
import { describe, expect, it, vi } from 'vitest';

vi.mock('../src/materials/materials', () => ({
  getMaterials: () => ({
    sleeveUniform: new THREE.MeshStandardMaterial({ color: 0xf0f4fa }),
    skinPlayer: new THREE.MeshStandardMaterial({ color: 0xe8b896 }),
  }),
}));

import { TweenManager } from '../src/core/tween';
import { FirstPersonRig } from '../src/player/first-person-rig';

describe('game-tech FirstPersonRig (SDF organic visual inheritance)', () => {
  it('initializes both arms with LabHandAdapter, supports tech poses, and aligns forearm coaxially', () => {
    const camera = new THREE.PerspectiveCamera(50, 16 / 9, 0.05, 50);
    const scene = new THREE.Scene();
    const tweens = new TweenManager();

    const rig = new FirstPersonRig(camera, scene, tweens, {
      armStyle: { handVoxelStep: 0.05 },
    });

    expect(rig.leftArm.hand.mirrorsViaScale).toBe(false);
    expect(rig.rightArm.hand.mirrorsViaScale).toBe(false);
    expect(rig.leftArm.hand.gripSocket.scale.equals(new THREE.Vector3(1, 1, 1))).toBe(true);
    expect(rig.rightArm.hand.gripSocket.scale.equals(new THREE.Vector3(1, 1, 1))).toBe(true);

    for (const pose of ['relaxed', 'open', 'power', 'pinch', 'point'] as const) {
      expect(() => rig.leftArm.hand.setPose(pose, 0.16)).not.toThrow();
      expect(() => rig.rightArm.hand.setPose(pose, 0.16)).not.toThrow();
    }

    rig.update(0.016);

    for (const arm of [rig.leftArm, rig.rightArm]) {
      let forearmBone: THREE.Bone | null = null;
      arm.hand.root.traverse((obj) => {
        if (!forearmBone && (obj as THREE.SkinnedMesh).isSkinnedMesh) {
          forearmBone = (obj as THREE.SkinnedMesh).skeleton.bones[0] ?? null;
        }
      });
      expect(forearmBone).not.toBeNull();
      arm.root.updateMatrixWorld(true);
      const foreBoneObj = arm.root.children[1];
      const sleeveBackDir = foreBoneObj
        .getWorldPosition(new THREE.Vector3())
        .sub(arm.hand.root.getWorldPosition(new THREE.Vector3()))
        .normalize();
      const skinBackDir = new THREE.Vector3(0, 0, 1)
        .applyQuaternion(forearmBone!.getWorldQuaternion(new THREE.Quaternion()))
        .normalize();
      const angleDeg = THREE.MathUtils.radToDeg(sleeveBackDir.angleTo(skinBackDir));
      expect(angleDeg).toBeLessThan(0.1);
    }

    expect(() => {
      rig.leftArm.dispose();
      rig.rightArm.dispose();
    }).not.toThrow();
  });
});
