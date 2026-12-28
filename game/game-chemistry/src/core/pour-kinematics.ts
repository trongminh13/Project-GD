import * as THREE from 'three';
import { Easing, type Arm, type TweenManager } from '../../../shared/three-kit';
import type { InteractiveBottle } from '../scene/glassware';

export type PourArmLike = Pick<
  Arm,
  'shoulderAnchor' | 'root' | 'upperLength' | 'foreLength' | 'wristTarget' | 'wristOrientTarget' | 'solve'
>;

export interface TiltAlignOptions {
  arm: PourArmLike;
  tweens: Pick<TweenManager, 'to'>;
  getBottle: () => Pick<InteractiveBottle, 'spoutAnchor'> | null;
  startWristQuat: THREE.Quaternion;
  endWristQuat: THREE.Quaternion;
  targetMouthPos: THREE.Vector3;
  duration: number;
  isEpochValid: () => boolean;
}

const _shoulder = new THREE.Vector3();
const _offset = new THREE.Vector3();

/** Đồng bộ ma trận tay/cổ tay ngay lập tức để đọc `spoutAnchor` không bị trễ 1 frame. */
export function syncArm(arm: PourArmLike): void {
  arm.solve(0);
  arm.root.updateMatrixWorld(true);
}

/**
 * Kẹp `candidate` vào trong mặt cầu tầm với tối đa của tay (`upperLength + foreLength - margin`)
 * để tránh cộng dồn làm trôi `wristTarget` khi mục tiêu ở ngoài tầm.
 */
export function clampWristToReach(
  arm: Pick<PourArmLike, 'shoulderAnchor' | 'upperLength' | 'foreLength'>,
  candidate: THREE.Vector3,
  margin = 0.02
): THREE.Vector3 {
  arm.shoulderAnchor.getWorldPosition(_shoulder);
  const maxReach = Math.max(0.05, arm.upperLength + arm.foreLength - margin);
  _offset.subVectors(candidate, _shoulder);
  if (_offset.lengthSq() > maxReach * maxReach) {
    _offset.setLength(maxReach);
    return candidate.copy(_shoulder).add(_offset);
  }
  return candidate;
}

/**
 * Xoay đồng thời cổ tay (và chai gắn trong `gripSocket`) từ `startWristQuat` sang `endWristQuat`,
 * đồng thời trượt `spoutAnchor` mượt về đúng `targetMouthPos` trong phạm vi tầm với.
 */
export async function tiltWristAndAlignSpout(opts: TiltAlignOptions): Promise<void> {
  const { arm, tweens, getBottle, startWristQuat, endWristQuat, targetMouthPos, duration, isEpochValid } = opts;
  if (!isEpochValid()) return;
  const initialBottle = getBottle();
  if (!initialBottle) return;

  syncArm(arm);
  const startMouthPos = new THREE.Vector3();
  initialBottle.spoutAnchor.getWorldPosition(startMouthPos);
  const curSpout = new THREE.Vector3();
  const desiredMouth = new THREE.Vector3();
  const candidate = new THREE.Vector3();

  await tweens.to(
    duration,
    (t) => {
      const current = getBottle();
      if (!isEpochValid() || !current) return;
      arm.wristOrientTarget.slerpQuaternions(startWristQuat, endWristQuat, t);
      syncArm(arm);
      current.spoutAnchor.getWorldPosition(curSpout);
      desiredMouth.lerpVectors(startMouthPos, targetMouthPos, t);
      candidate.copy(arm.wristTarget).add(desiredMouth).sub(curSpout);
      clampWristToReach(arm, candidate);
      arm.wristTarget.copy(candidate);
      syncArm(arm);
    },
    Easing.easeOutCubic
  );
}

/** Trả cổ tay từ góc nghiêng về tư thế thẳng đứng trước khi nhả hoặc thu tay. */
export async function returnWristUpright(
  arm: PourArmLike,
  tweens: Pick<TweenManager, 'to'>,
  fromQuat: THREE.Quaternion,
  toQuat: THREE.Quaternion,
  duration: number,
  isEpochValid: () => boolean
): Promise<void> {
  await tweens.to(
    duration,
    (t) => {
      if (!isEpochValid()) return;
      arm.wristOrientTarget.slerpQuaternions(fromQuat, toQuat, t);
      syncArm(arm);
    },
    Easing.easeOutCubic
  );
}
