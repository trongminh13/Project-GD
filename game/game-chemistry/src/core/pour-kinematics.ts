import * as THREE from 'three';
import { Easing, type Arm, type TweenManager } from '../../../shared/three-kit';
import type { InteractiveBottle } from '../scene/glassware';

export type PourArmLike = Pick<
  Arm,
  'shoulderAnchor' | 'root' | 'upperLength' | 'foreLength' | 'wristTarget' | 'wristOrientTarget' | 'solve'
> & {
  side?: 'left' | 'right';
  poleOffset?: THREE.Vector3;
};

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

/** Trả về `poleOffset` nghỉ mặc định khớp với `Arm` trong `shared/three-kit/player/arm.ts`. */
function getRestPoleOffset(side?: 'left' | 'right'): THREE.Vector3 {
  return new THREE.Vector3(side === 'left' ? -0.34 : 0.34, -0.25, 0.08);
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
  const restPole = getRestPoleOffset(arm.side);
  const startPole = arm.poleOffset ? arm.poleOffset.clone() : null;
  const sideSign = arm.side === 'left' ? -1 : 1;
  const raisedPole = new THREE.Vector3(
    restPole.x + 0.06 * sideSign,
    restPole.y + 0.19,
    restPole.z
  );
  const curSpout = new THREE.Vector3();
  const desiredMouth = new THREE.Vector3();
  const candidate = new THREE.Vector3();

  try {
    await tweens.to(
      duration,
      (t) => {
        const current = getBottle();
        if (!isEpochValid() || !current) return;
        arm.wristOrientTarget.slerpQuaternions(startWristQuat, endWristQuat, t);
        if (arm.poleOffset && startPole) {
          arm.poleOffset.lerpVectors(startPole, raisedPole, t);
        }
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
  } finally {
    if ((!isEpochValid() || !getBottle()) && arm.poleOffset) {
      arm.poleOffset.copy(restPole);
    }
  }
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
  const startPole = arm.poleOffset ? arm.poleOffset.clone() : null;
  const restPole = startPole !== null ? getRestPoleOffset(arm.side) : null;
  try {
    await tweens.to(
      duration,
      (t) => {
        if (!isEpochValid()) return;
        arm.wristOrientTarget.slerpQuaternions(fromQuat, toQuat, t);
        if (arm.poleOffset && startPole && restPole) {
          arm.poleOffset.lerpVectors(startPole, restPole, t);
        }
        syncArm(arm);
      },
      Easing.easeOutCubic
    );
  } finally {
    if (arm.poleOffset && restPole) {
      arm.poleOffset.copy(restPole);
    }
  }
}
