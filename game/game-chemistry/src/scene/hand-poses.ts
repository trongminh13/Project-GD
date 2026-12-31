import * as THREE from 'three';
import type { FirstPersonRig, HandSide } from '../../../shared/three-kit';

/**
 * Tư thế cầm cạnh chai chuẩn giải phẫu (side-grasp đã duyệt qua prototype):
 * - Ngón tay (+Y local) hướng tới trước (-Z) hơi chếch lên
 * - Lòng bàn tay (+Z local) hướng vào trong ôm sát cạnh thân chai
 * - Ngón cái chỉ lên trên dọc vai chai
 */
export function getSideGraspQuat(side: HandSide): THREE.Quaternion {
  const yAxis = new THREE.Vector3(0, 0.15, -1).normalize();
  const zAxis = new THREE.Vector3(side === 'right' ? -1 : 1, 0, 0);
  const xAxis = new THREE.Vector3().crossVectors(yAxis, zAxis).normalize();
  const mat = new THREE.Matrix4().makeBasis(xAxis, yAxis, zAxis);
  return new THREE.Quaternion().setFromRotationMatrix(mat);
}

export const DEFAULT_POUR_TILT_RAD = 1.18;

/**
 * Xây dựng basis cổ tay theo trực giác thế giới:
 * - `yHint`: hướng ngón tay (+Y local)
 * - `zHint`: hướng lòng bàn tay (+Z local)
 * - Cả `Hand` (`scale.x = -1`) lẫn `LabHandAdapter` (lật hình học `m = -1`) đều có ngón cái trái ở `-X` local, nên hướng ngón cái thế giới là `(-1, 0, 0) * q = zOrtho x yAxis`.
 */
function buildHandBasisQuat(yHint: THREE.Vector3, zHint: THREE.Vector3): THREE.Quaternion {
  const yAxis = yHint.clone().normalize();
  const zOrtho = zHint.clone().addScaledVector(yAxis, -zHint.dot(yAxis)).normalize();
  const xAxis = new THREE.Vector3().crossVectors(yAxis, zOrtho).normalize();
  const mat = new THREE.Matrix4().makeBasis(xAxis, yAxis, zOrtho);
  return new THREE.Quaternion().setFromRotationMatrix(mat);
}

/**
 * Tư thế vươn tay nhón giấy quỳ từ trên xuống đĩa:
 * - Tay trái: ngón chỉ tới trước–xuống bàn, lòng tay úp xuống đĩa, ngón cái hướng vào trong (+X).
 */
export function getPinchPickQuat(side: HandSide): THREE.Quaternion {
  const sx = side === 'left' ? 1 : -1;
  return buildHandBasisQuat(
    new THREE.Vector3(0.28 * sx, -0.45, -0.85),
    new THREE.Vector3(0.35 * sx, -0.9, 0.2)
  );
}

/**
 * Tư thế nâng giấy quỳ lên trước mắt để quan sát và đón giọt từ tay kia:
 * - Tay trái: ngón chỉ tới trước–giữa, lòng tay hướng vào trong (+X), ngón cái ở phía trên (+Y).
 */
export function getPinchInspectQuat(side: HandSide): THREE.Quaternion {
  const sx = side === 'left' ? 1 : -1;
  return buildHandBasisQuat(
    new THREE.Vector3(0.32 * sx, 0.12, -0.94),
    new THREE.Vector3(0.92 * sx, -0.28, 0.25)
  );
}

/**
 * Xoay đồng thời cổ tay (và chai đang cầm) quanh trục +Z thế giới để đổ vào giữa bàn:
 * - Tay phải: +tiltRad (nghiêng từ phải sang trái hướng xuống).
 * - Tay trái: -tiltRad (nghiêng từ trái sang phải hướng xuống).
 */
export function computeWorldPourWristQuat(
  baseWristQuat: THREE.Quaternion,
  side: HandSide,
  tiltRad = DEFAULT_POUR_TILT_RAD
): THREE.Quaternion {
  const sign = side === 'right' ? 1 : -1;
  const worldTilt = new THREE.Quaternion().setFromAxisAngle(
    new THREE.Vector3(0, 0, 1),
    sign * tiltRad
  );
  return worldTilt.multiply(baseWristQuat.clone());
}

/**
 * Tính quaternion cục bộ cho dải giấy quỳ trong `pinchSocket` sao cho:
 * - Mặt giấy (+Y của strip) ngửa lên trên để nhìn rõ đổi màu.
 * - Đầu đổi màu (+Z / contactAnchor) hướng vào trong–tới trước để đón giọt.
 */
export function computeLitmusLocalQuat(socketWorldQuat: THREE.Quaternion): THREE.Quaternion {
  const targetTipDir = new THREE.Vector3(0.88, -0.1, -0.46).normalize();
  const targetUp = new THREE.Vector3(0, 1, 0);
  const stripX = new THREE.Vector3().crossVectors(targetUp, targetTipDir).normalize();
  const stripY = new THREE.Vector3().crossVectors(targetTipDir, stripX).normalize();
  const stripWorldQuat = new THREE.Quaternion().setFromRotationMatrix(
    new THREE.Matrix4().makeBasis(stripX, stripY, targetTipDir)
  );
  return socketWorldQuat.clone().invert().multiply(stripWorldQuat);
}

/** Organic lab-hand gripSocket already centers the r=36mm cylinder; keep Y height along bottle body. */
export function getBottleGripLocal(_side: HandSide): THREE.Vector3 {
  return new THREE.Vector3(0, 0.056, 0);
}

/** Vị trí đưa vật lên kiểm tra, điều chỉnh độ rộng theo tỷ lệ màn hình. */
export function computeInspectPos(side: HandSide, width: number, height: number): THREE.Vector3 {
  const aspect = Math.max(0.9, width / Math.max(1, height));
  const x = aspect < 1.5 ? 0.16 : 0.2;
  return new THREE.Vector3(side === 'left' ? -x : x, -0.18, -0.45);
}

/** Tính quaternion cục bộ giữ vật thẳng đứng trong gripSocket của tay tương ứng. */
export function computeUprightBottleLocalQuat(
  rig: Pick<FirstPersonRig, 'getArm'>,
  side: HandSide
): THREE.Quaternion {
  const arm = rig.getArm(side);
  arm.hand.gripSocket.updateMatrixWorld(true);
  return arm.hand.gripSocket.getWorldQuaternion(new THREE.Quaternion()).invert();
}
