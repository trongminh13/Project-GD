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

/** Contact the bottle wall from the outside so the palm does not land at its center. */
export function getBottleGripLocal(side: HandSide): THREE.Vector3 {
  return new THREE.Vector3(side === 'right' ? 0.045 : -0.045, 0.056, 0);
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
