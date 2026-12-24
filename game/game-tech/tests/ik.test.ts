import * as THREE from 'three';
import { describe, expect, it } from 'vitest';
import { getGrabEuler, INSPECT_EULER } from '../src/player/first-person-rig';
import { solveTwoBoneIK } from '../src/player/ik';

describe('solveTwoBoneIK', () => {
  it('reaches a target within arm span accurately', () => {
    const S = new THREE.Vector3(0.2, 1.0, 0.5);
    const T = new THREE.Vector3(0.15, 0.82, 0.12);
    const a = 0.36;
    const b = 0.34;
    const pole = new THREE.Vector3(0.5, 0.75, 0.55);

    const res = solveTwoBoneIK(S, T, a, b, pole);

    expect(res.reached).toBe(true);
    expect(res.elbow.distanceTo(S)).toBeCloseTo(a, 4);
    expect(res.end.distanceTo(res.elbow)).toBeCloseTo(b, 4);
    expect(res.end.distanceTo(T)).toBeLessThan(1e-3);
  });

  it('clamps to full extension toward target when out of reach', () => {
    const S = new THREE.Vector3(0, 1.0, 0.5);
    const T = new THREE.Vector3(0, 0.7, -1.5);
    const a = 0.35;
    const b = 0.32;
    const pole = new THREE.Vector3(0.3, 0.7, 0.5);

    const res = solveTwoBoneIK(S, T, a, b, pole);

    expect(res.reached).toBe(false);
    const dirToTarget = T.clone().sub(S).normalize();
    const dirToEnd = res.end.clone().sub(S).normalize();
    expect(dirToEnd.dot(dirToTarget)).toBeCloseTo(1, 4);
    expect(res.end.distanceTo(S)).toBeCloseTo(a + b, 3);
  });
});

describe('getGrabEuler', () => {
  it('keeps palm (+Z) facing downward toward the desk for both hands', () => {
    for (const side of ['left', 'right'] as const) {
      const q = new THREE.Quaternion().setFromEuler(getGrabEuler(side));
      const palmNormal = new THREE.Vector3(0, 0, 1).applyQuaternion(q);
      const fingerDir = new THREE.Vector3(0, 1, 0).applyQuaternion(q);
      expect(palmNormal.y).toBeLessThan(-0.85);
      expect(fingerDir.z).toBeLessThan(-0.85);
    }
  });

  it('supinates naturally from grab to inspect without twisting thumb downward', () => {
    for (const side of ['left', 'right'] as const) {
      const qGrab = new THREE.Quaternion().setFromEuler(getGrabEuler(side));
      const qInsp = new THREE.Quaternion().setFromEuler(INSPECT_EULER[side]);
      const qMid = new THREE.Quaternion().slerpQuaternions(qGrab, qInsp, 0.5);

      const thumbLocalX = side === 'left' ? -1 : 1;
      const thumbMid = new THREE.Vector3(thumbLocalX, 0, 0).applyQuaternion(qMid);
      const palmMid = new THREE.Vector3(0, 0, 1).applyQuaternion(qMid);

      // Thumb passes OVER the top (+Y), never twisting downward (-Y)
      expect(thumbMid.y).toBeGreaterThan(0.5);
      // Palm rotates inward toward the center (+X for left hand, -X for right hand)
      expect(side === 'left' ? palmMid.x : -palmMid.x).toBeGreaterThan(0.5);
    }
  });
});
