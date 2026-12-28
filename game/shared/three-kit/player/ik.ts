import * as THREE from 'three';

export interface IKResult {
  elbow: THREE.Vector3;
  end: THREE.Vector3;
  reached: boolean;
}

const _dir = new THREE.Vector3();
const _toPole = new THREE.Vector3();
const _perp = new THREE.Vector3();
const _fallbackUp = new THREE.Vector3(0, 1, 0);
const _fallbackSide = new THREE.Vector3(1, 0, 0);

/**
 * Analytic 2-bone IK solver in world space.
 * Upper bone length `a`, forearm length `b`.
 */
export function solveTwoBoneIK(
  shoulder: THREE.Vector3,
  target: THREE.Vector3,
  a: number,
  b: number,
  poleWorld: THREE.Vector3
): IKResult {
  _dir.subVectors(target, shoulder);
  const rawDist = _dir.length();
  const minDist = Math.max(1e-4, Math.abs(a - b) + 1e-4);
  const maxDist = Math.max(minDist + 1e-4, a + b - 1e-4);

  const reached = rawDist <= maxDist && rawDist >= minDist;
  const d = THREE.MathUtils.clamp(rawDist, minDist, maxDist);

  if (rawDist < 1e-5) {
    _dir.set(0, 0, -1);
  } else {
    _dir.multiplyScalar(1 / rawDist);
  }

  _toPole.subVectors(poleWorld, shoulder);
  _perp.copy(_toPole).addScaledVector(_dir, -_toPole.dot(_dir));
  if (_perp.lengthSq() < 1e-8) {
    _perp.crossVectors(_dir, Math.abs(_dir.y) < 0.9 ? _fallbackUp : _fallbackSide);
  }
  _perp.normalize();

  const cosAlpha = THREE.MathUtils.clamp(
    (a * a + d * d - b * b) / (2 * a * d),
    -1,
    1
  );
  const sinAlpha = Math.sqrt(Math.max(0, 1 - cosAlpha * cosAlpha));

  const elbow = shoulder
    .clone()
    .addScaledVector(_dir, a * cosAlpha)
    .addScaledVector(_perp, a * sinAlpha);

  const end = reached
    ? target.clone()
    : shoulder.clone().addScaledVector(_dir, d);

  return { elbow, end, reached };
}

const _yAxis = new THREE.Vector3();
const _xAxis = new THREE.Vector3();
const _zAxis = new THREE.Vector3();
const _mat = new THREE.Matrix4();

/**
 * Orients `obj` so its local +Y points along (to - from)
 * and its local +Z leans toward `poleDir`.
 */
export function orientBone(
  obj: THREE.Object3D,
  from: THREE.Vector3,
  to: THREE.Vector3,
  poleDir: THREE.Vector3
): void {
  _yAxis.subVectors(to, from);
  if (_yAxis.lengthSq() < 1e-9) {
    _yAxis.set(0, 1, 0);
  } else {
    _yAxis.normalize();
  }

  _zAxis.copy(poleDir).addScaledVector(_yAxis, -poleDir.dot(_yAxis));
  if (_zAxis.lengthSq() < 1e-8) {
    _zAxis.crossVectors(_yAxis, Math.abs(_yAxis.x) < 0.9 ? _fallbackSide : _fallbackUp);
  }
  _zAxis.normalize();

  _xAxis.crossVectors(_yAxis, _zAxis).normalize();
  _zAxis.crossVectors(_xAxis, _yAxis).normalize();

  _mat.makeBasis(_xAxis, _yAxis, _zAxis);
  obj.quaternion.setFromRotationMatrix(_mat);
}
