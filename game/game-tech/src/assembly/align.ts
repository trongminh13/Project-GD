import * as THREE from 'three';

const _posA = new THREE.Vector3();
const _normA = new THREE.Vector3();
const _upA = new THREE.Vector3();
const _zTarget = new THREE.Vector3();
const _xTarget = new THREE.Vector3();
const _yTarget = new THREE.Vector3();

const _posB = new THREE.Vector3();
const _normB = new THREE.Vector3();
const _upB = new THREE.Vector3();
const _zSource = new THREE.Vector3();
const _xSource = new THREE.Vector3();
const _ySource = new THREE.Vector3();

const _matTarget = new THREE.Matrix4();
const _matSource = new THREE.Matrix4();
const _matSourceInv = new THREE.Matrix4();
const _worldToRootA = new THREE.Matrix4();

function orthonormalBasis(
  zInput: THREE.Vector3,
  upInput: THREE.Vector3,
  outX: THREE.Vector3,
  outY: THREE.Vector3,
  outZ: THREE.Vector3
): void {
  outZ.copy(zInput);
  if (outZ.lengthSq() < 1e-8) outZ.set(0, 0, 1);
  outZ.normalize();

  outY.copy(upInput).addScaledVector(outZ, -upInput.dot(outZ));
  if (outY.lengthSq() < 1e-8) {
    const fallback = Math.abs(outZ.y) < 0.9 ? new THREE.Vector3(0, 1, 0) : new THREE.Vector3(1, 0, 0);
    outY.copy(fallback).addScaledVector(outZ, -fallback.dot(outZ));
  }
  outY.normalize();

  outX.crossVectors(outY, outZ).normalize();
  outY.crossVectors(outZ, outX).normalize();
}

/**
 * Computes the local transform matrix for `rootB` inside `rootA`'s local space
 * so that `portB` meets `portA` face-to-face (portB.normal == -portA.normal,
 * portB.up == portA.up, portB.pos == portA.pos).
 *
 * Port local frame convention: +Z = normal, +Y = up.
 */
export function computeAlignedRoot(
  rootA: THREE.Object3D,
  portA: THREE.Object3D,
  rootB: THREE.Object3D,
  portB: THREE.Object3D
): THREE.Matrix4 {
  rootA.updateMatrixWorld(true);
  rootB.updateMatrixWorld(true);

  _worldToRootA.copy(rootA.matrixWorld).invert();

  // Express portA frame in rootA's local space
  const portAInA = new THREE.Matrix4().multiplyMatrices(_worldToRootA, portA.matrixWorld);
  _posA.setFromMatrixPosition(portAInA);
  _normA.setFromMatrixColumn(portAInA, 2).normalize();
  _upA.setFromMatrixColumn(portAInA, 1).normalize();

  // Target frame in rootA's local space: z = -normalA, y = upA
  _zTarget.copy(_normA).negate();
  orthonormalBasis(_zTarget, _upA, _xTarget, _yTarget, _zTarget);
  _matTarget.makeBasis(_xTarget, _yTarget, _zTarget);
  _matTarget.setPosition(_posA);

  // Express portB frame in rootB's local space
  const rootBInv = new THREE.Matrix4().copy(rootB.matrixWorld).invert();
  const portBInB = new THREE.Matrix4().multiplyMatrices(rootBInv, portB.matrixWorld);
  _posB.setFromMatrixPosition(portBInB);
  _normB.setFromMatrixColumn(portBInB, 2).normalize();
  _upB.setFromMatrixColumn(portBInB, 1).normalize();

  orthonormalBasis(_normB, _upB, _xSource, _ySource, _zSource);
  _matSource.makeBasis(_xSource, _ySource, _zSource);
  _matSource.setPosition(_posB);

  _matSourceInv.copy(_matSource).invert();
  return new THREE.Matrix4().multiplyMatrices(_matTarget, _matSourceInv);
}
