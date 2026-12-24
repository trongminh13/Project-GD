import * as THREE from 'three';

/** Places an object's configured contact point at the hand grip socket. */
export function getSocketLocalPosition(
  gripLocal: THREE.Vector3,
  objectLocalQuat: THREE.Quaternion
): THREE.Vector3 {
  return gripLocal.clone().applyQuaternion(objectLocalQuat).negate();
}
