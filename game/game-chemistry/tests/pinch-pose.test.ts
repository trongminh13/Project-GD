import * as THREE from 'three';
import { describe, expect, it } from 'vitest';
import { HAND_POSES, Hand } from '../../shared/three-kit';

function computeTip(
  x: number,
  y: number,
  z: number,
  lengths: [number, number, number],
  rotBase: [number, number, number],
  curls: [number, number, number]
): THREE.Vector3 {
  const root = new THREE.Group();
  const base = new THREE.Object3D();
  base.position.set(x, y, z);
  base.rotation.set(...rotBase);
  root.add(base);

  let parent = base;
  for (let i = 0; i < 3; i++) {
    const joint = new THREE.Object3D();
    if (i > 0) joint.position.set(0, lengths[i - 1], 0);
    joint.rotation.x = curls[i];
    parent.add(joint);
    parent = joint;
  }
  const tip = new THREE.Object3D();
  tip.position.set(0, lengths[2], 0);
  parent.add(tip);
  root.updateMatrixWorld(true);
  return tip.getWorldPosition(new THREE.Vector3());
}

describe('HAND_POSES.pinch & Hand.pinchSocket', () => {
  it('brings thumb tip and index fingertip within 20mm in pinch pose', () => {
    const pinch = HAND_POSES.pinch;
    const thumbTip = computeTip(
      0.036,
      0.032,
      0.009,
      [0.036, 0.028, 0.024],
      [0, pinch.thumb.yaw, pinch.thumb.abduct],
      pinch.thumb.curl
    );
    const indexTip = computeTip(
      0.028,
      0.09,
      0,
      [0.042, 0.026, 0.021],
      [0, 0, pinch.index.spread],
      pinch.index.curl
    );

    const distMm = thumbTip.distanceTo(indexTip) * 1000;
    expect(distMm).toBeLessThanOrEqual(20);

    const rightHand = new Hand('right');
    expect(rightHand.pinchSocket.position.distanceTo(thumbTip) * 1000).toBeLessThanOrEqual(12);
    expect(rightHand.pinchSocket.position.distanceTo(indexTip) * 1000).toBeLessThanOrEqual(12);
    expect(rightHand.pinchSocket.scale.x).toBe(1);

    const leftHand = new Hand('left');
    expect(leftHand.pinchSocket.scale.x).toBe(-1);
  });
});
