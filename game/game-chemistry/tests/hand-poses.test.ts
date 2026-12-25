import * as THREE from 'three';
import { describe, expect, it } from 'vitest';
import {
  computeInspectPos,
  computeLitmusLocalQuat,
  computeWorldPourWristQuat,
  DEFAULT_POUR_TILT_RAD,
  getBottleGripLocal,
  getPinchInspectQuat,
  getPinchPickQuat,
  getSideGraspQuat,
} from '../src/scene/hand-poses';

describe('hand-poses helpers', () => {
  it('places bottle grip contact snugly against the palm symmetrically', () => {
    const left = getBottleGripLocal('left');
    const right = getBottleGripLocal('right');
    expect(left.x).toBeCloseTo(-0.018, 5);
    expect(right.x).toBeCloseTo(0.018, 5);
    expect(left.y).toBeCloseTo(right.y, 5);
    expect(left.z).toBeCloseTo(0, 5);
    expect(right.z).toBeCloseTo(0, 5);

    // Palm inner surface is +0.013m, gripSocket is +0.038m, bottle bottom radius is 0.036m
    const gripSocketZ = 0.038;
    const palmInnerZ = 0.013;
    const bottleRadius = 0.036;
    const palmGapMm = (gripSocketZ + right.x - bottleRadius - palmInnerZ) * 1000;
    expect(palmGapMm).toBeGreaterThanOrEqual(0);
    expect(palmGapMm).toBeLessThanOrEqual(9);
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

  it('produces anatomically valid left-hand pinch pick and inspect bases', () => {
    const pickQ = getPinchPickQuat('left');
    const inspectQ = getPinchInspectQuat('left');
    expect(pickQ.length()).toBeCloseTo(1, 5);
    expect(inspectQ.length()).toBeCloseTo(1, 5);

    // Left hand mirrors local +X, so world thumb direction is (-1, 0, 0) * q
    const pickFingers = new THREE.Vector3(0, 1, 0).applyQuaternion(pickQ);
    const pickPalm = new THREE.Vector3(0, 0, 1).applyQuaternion(pickQ);
    const pickThumb = new THREE.Vector3(-1, 0, 0).applyQuaternion(pickQ);
    expect(pickFingers.y).toBeLessThan(-0.3);
    expect(pickFingers.z).toBeLessThan(-0.7);
    expect(pickPalm.y).toBeLessThan(-0.6);
    expect(pickThumb.x).toBeGreaterThan(0.7);

    const inspectPalm = new THREE.Vector3(0, 0, 1).applyQuaternion(inspectQ);
    const inspectThumb = new THREE.Vector3(-1, 0, 0).applyQuaternion(inspectQ);
    expect(inspectPalm.x).toBeGreaterThan(0.8);
    expect(inspectThumb.y).toBeGreaterThan(0.85);
  });

  it('keeps litmus strip flat facing up and pointing inward at inspect pose', () => {
    const inspectQ = getPinchInspectQuat('left');
    const localQ = computeLitmusLocalQuat(inspectQ);
    const worldQ = inspectQ.clone().multiply(localQ);

    const normal = new THREE.Vector3(0, 1, 0).applyQuaternion(worldQ);
    const tipDir = new THREE.Vector3(0, 0, 1).applyQuaternion(worldQ);
    expect(normal.y).toBeGreaterThan(0.95);
    expect(tipDir.x).toBeGreaterThan(0.8);
    expect(tipDir.z).toBeLessThan(-0.3);
  });

  it('rotates the pouring wrist downward toward center for both hands', () => {
    const rightBase = getSideGraspQuat('right');
    const rightPour = computeWorldPourWristQuat(rightBase, 'right', DEFAULT_POUR_TILT_RAD);
    const rightPalm = new THREE.Vector3(0, 0, 1).applyQuaternion(rightPour);
    const rightBottleUp = new THREE.Vector3(0, 1, 0).applyQuaternion(
      rightPour.clone().multiply(rightBase.clone().invert())
    );
    expect(rightPalm.y).toBeLessThan(-0.9);
    expect(rightBottleUp.x).toBeLessThan(-0.9);
    expect(rightBottleUp.y).toBeLessThanOrEqual(0);

    const leftBase = getSideGraspQuat('left');
    const leftPour = computeWorldPourWristQuat(leftBase, 'left', DEFAULT_POUR_TILT_RAD);
    const leftPalm = new THREE.Vector3(0, 0, 1).applyQuaternion(leftPour);
    const leftBottleUp = new THREE.Vector3(0, 1, 0).applyQuaternion(
      leftPour.clone().multiply(leftBase.clone().invert())
    );
    expect(leftPalm.y).toBeLessThan(-0.9);
    expect(leftBottleUp.x).toBeGreaterThan(0.9);
    expect(leftBottleUp.y).toBeLessThanOrEqual(0);
  });
});
