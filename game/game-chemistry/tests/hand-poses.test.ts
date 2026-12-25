import * as THREE from 'three';
import { describe, expect, it } from 'vitest';
import {
  computeInspectPos,
  getBottleGripLocal,
  getSideGraspQuat,
} from '../src/scene/hand-poses';

describe('hand-poses helpers', () => {
  it('places bottle grip contact on the outside wall symmetrically', () => {
    const left = getBottleGripLocal('left');
    const right = getBottleGripLocal('right');
    expect(left.x).toBeCloseTo(-0.045, 5);
    expect(right.x).toBeCloseTo(0.045, 5);
    expect(left.y).toBeCloseTo(right.y, 5);
    expect(left.z).toBeCloseTo(0, 5);
    expect(right.z).toBeCloseTo(0, 5);
  });

  it('produces normalized side-grasp quaternions with inward-facing palm (+Z)', () => {
    const leftQ = getSideGraspQuat('left');
    const rightQ = getSideGraspQuat('right');
    expect(leftQ.length()).toBeCloseTo(1, 5);
    expect(rightQ.length()).toBeCloseTo(1, 5);

    const leftPalm = new THREE.Vector3(0, 0, 1).applyQuaternion(leftQ);
    const rightPalm = new THREE.Vector3(0, 0, 1).applyQuaternion(rightQ);
    expect(leftPalm.x).toBeCloseTo(1, 5);
    expect(rightPalm.x).toBeCloseTo(-1, 5);
  });

  it('computes inspect position symmetrically for narrow and wide viewports', () => {
    const narrowLeft = computeInspectPos('left', 1024, 768);
    const narrowRight = computeInspectPos('right', 1024, 768);
    expect(narrowLeft.x).toBeCloseTo(-0.16, 5);
    expect(narrowRight.x).toBeCloseTo(0.16, 5);
    expect(narrowLeft.y).toBeCloseTo(-0.18, 5);
    expect(narrowLeft.z).toBeCloseTo(-0.45, 5);

    const wideLeft = computeInspectPos('left', 844, 390);
    const wideRight = computeInspectPos('right', 844, 390);
    expect(wideLeft.x).toBeCloseTo(-0.2, 5);
    expect(wideRight.x).toBeCloseTo(0.2, 5);
  });
});
