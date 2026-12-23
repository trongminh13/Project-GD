import * as THREE from 'three';
import { Easing, TweenManager } from '../core/tween';
import { Arm } from './arm';
import type { HandSide } from './hand';
import type { HandPoseName } from './hand-poses';

const BASE_CAM_POS = new THREE.Vector3(0, 1.25, 0.58);
const BASE_LOOK_YAW = 0;
const BASE_LOOK_PITCH = -0.31; // Looking down at desk & teacher

// Rest wrist positions relative to camera rig (clear of desk items & bottom toolbar)
const REST_POS_LOCAL: Record<HandSide, THREE.Vector3> = {
  left: new THREE.Vector3(-0.24, -0.39, -0.39),
  right: new THREE.Vector3(0.24, -0.39, -0.39),
};

// Palm-down resting orientation (+Y fingers forward -Z, +Z palm down -Y, thumb inward)
const REST_EULER: Record<HandSide, THREE.Euler> = {
  left: new THREE.Euler(Math.PI * 0.46, 0, Math.PI - 0.14),
  right: new THREE.Euler(Math.PI * 0.46, 0, Math.PI + 0.14),
};

// Palm-down grab orientation (+Y fingers forward/down, +Z palm down onto the item)
export function getGrabEuler(side: HandSide): THREE.Euler {
  return new THREE.Euler(
    Math.PI * 0.42,
    0,
    Math.PI + (side === 'right' ? 0.16 : -0.16)
  );
}

// Inspect pose right in front of the camera (lowered slightly so teacher remains visible)
const INSPECT_POS_LOCAL: Record<HandSide, THREE.Vector3> = {
  left: new THREE.Vector3(-0.16, -0.17, -0.44),
  right: new THREE.Vector3(0.16, -0.17, -0.44),
};

const INSPECT_TOGETHER_LOCAL: Record<HandSide, THREE.Vector3> = {
  left: new THREE.Vector3(-0.06, -0.17, -0.44),
  right: new THREE.Vector3(0.06, -0.17, -0.44),
};

export const INSPECT_EULER: Record<HandSide, THREE.Euler> = {
  // Natural supinated inspect pose: palms face inward toward each other & camera
  left: new THREE.Euler(-0.32, 0.42, -0.22),
  right: new THREE.Euler(-0.32, -0.42, 0.22),
};

export class FirstPersonRig {
  public readonly camera: THREE.PerspectiveCamera;
  public readonly rigRoot = new THREE.Group();
  public readonly armsRoot = new THREE.Group();
  public readonly leftArm: Arm;
  public readonly rightArm: Arm;

  private tweens: TweenManager;
  private lookYaw = BASE_LOOK_YAW;
  private lookPitch = BASE_LOOK_PITCH;
  private looking = false;
  private lean = 0; // 0..0.18m forward lean when reaching far items
  private breathTime = 0;
  private handBusy: Record<HandSide, boolean> = { left: false, right: false };
  private handMode: Record<HandSide, 'rest' | 'inspect' | 'manual'> = {
    left: 'rest',
    right: 'rest',
  };
  private handLocalTarget: Record<HandSide, THREE.Vector3> = {
    left: REST_POS_LOCAL.left.clone(),
    right: REST_POS_LOCAL.right.clone(),
  };
  private handLocalQuat: Record<HandSide, THREE.Quaternion> = {
    left: new THREE.Quaternion().setFromEuler(REST_EULER.left),
    right: new THREE.Quaternion().setFromEuler(REST_EULER.right),
  };

  private _tmpVec = new THREE.Vector3();
  private _tmpQuat = new THREE.Quaternion();

  constructor(camera: THREE.PerspectiveCamera, scene: THREE.Scene, tweens: TweenManager) {
    this.camera = camera;
    this.tweens = tweens;

    this.rigRoot.position.copy(BASE_CAM_POS);
    this.rigRoot.add(camera);
    camera.position.set(0, 0, 0);
    camera.rotation.order = 'YXZ';
    camera.rotation.set(this.lookPitch, this.lookYaw, 0);

    this.leftArm = new Arm('left', { upperLength: 0.36, foreLength: 0.34 });
    this.rightArm = new Arm('right', { upperLength: 0.36, foreLength: 0.34 });

    // Shoulders anchored beneath & to the sides of the camera
    this.leftArm.shoulderAnchor.position.set(-0.22, -0.26, -0.04);
    this.rightArm.shoulderAnchor.position.set(0.22, -0.26, -0.04);
    this.rigRoot.add(this.leftArm.shoulderAnchor, this.rightArm.shoulderAnchor);

    this.armsRoot.add(this.leftArm.root, this.rightArm.root);
    scene.add(this.rigRoot);
    scene.add(this.armsRoot);

    this.leftArm.hand.setPose('relaxed', 0);
    this.rightArm.hand.setPose('relaxed', 0);
  }

  public getArm(side: HandSide): Arm {
    return side === 'left' ? this.leftArm : this.rightArm;
  }

  public addLookDelta(dx: number, dy: number): void {
    this.looking = true;
    this.lookYaw = THREE.MathUtils.clamp(
      this.lookYaw - dx * 0.0032,
      -0.44,
      0.44
    );
    this.lookPitch = THREE.MathUtils.clamp(
      this.lookPitch - dy * 0.0024,
      BASE_LOOK_PITCH - 0.22,
      BASE_LOOK_PITCH + 0.22
    );
  }

  public endLook(): void {
    this.looking = false;
  }

  public resetView(): void {
    this.looking = false;
    this.lookYaw = BASE_LOOK_YAW;
    this.lookPitch = BASE_LOOK_PITCH;
  }

  public async reachTo(
    side: HandSide,
    worldTarget: THREE.Vector3,
    gripPose: HandPoseName,
    approachOffset = new THREE.Vector3(0, 0.075, 0.01)
  ): Promise<void> {
    const arm = this.getArm(side);
    this.handBusy[side] = true;
    this.handMode[side] = 'manual';

    // Determine if we need to lean forward to keep target comfortably in arm range
    arm.shoulderAnchor.getWorldPosition(this._tmpVec);
    const dist = this._tmpVec.distanceTo(worldTarget);
    const maxReach = arm.upperLength + arm.foreLength - 0.03;
    const neededLean = THREE.MathUtils.clamp(dist - maxReach + 0.06, 0, 0.2);

    const startPos = arm.wristTarget.clone();
    const startQuat = arm.wristOrientTarget.clone();
    const startLean = this.lean;

    const grabQuat = new THREE.Quaternion().setFromEuler(getGrabEuler(side));
    // Place wrist so the palm's gripSocket lands directly on worldTarget while palm faces down
    const gripOffsetWorld = new THREE.Vector3(
      side === 'right' ? 0.004 : -0.004,
      0.056,
      0.038
    ).applyQuaternion(grabQuat);
    const wristGoal = worldTarget.clone().sub(gripOffsetWorld);
    const approachWorld = wristGoal.clone().add(approachOffset);

    // Phase 1: open hand and move above target
    arm.hand.setPose('open', 0.18);
    await this.tweens.to(
      0.34,
      (t) => {
        arm.wristTarget.lerpVectors(startPos, approachWorld, t);
        arm.wristOrientTarget.slerpQuaternions(startQuat, grabQuat, t);
        this.lean = THREE.MathUtils.lerp(startLean, neededLean, t);
      },
      Easing.easeOutCubic
    );

    // Phase 2: descend to grip point and close fingers
    await this.tweens.to(
      0.16,
      (t) => {
        arm.wristTarget.lerpVectors(approachWorld, wristGoal, t);
      },
      Easing.easeInOutSine
    );

    arm.hand.setPose(gripPose, 0.18);
    await this.tweens.delay(0.16);
    this.handBusy[side] = false;
  }

  public async liftToInspect(side: HandSide): Promise<void> {
    const arm = this.getArm(side);
    this.handBusy[side] = true;
    this.handMode[side] = 'manual';

    const startWorld = arm.wristTarget.clone();
    const startQuat = arm.wristOrientTarget.clone();
    const startLean = this.lean;
    const targetLocal = INSPECT_POS_LOCAL[side];
    const targetQuatLocal = new THREE.Quaternion().setFromEuler(INSPECT_EULER[side]);

    await this.tweens.to(
      0.34,
      (t) => {
        this.lean = THREE.MathUtils.lerp(startLean, 0, t);
        this.rigRoot.updateMatrixWorld(true);
        const destWorld = targetLocal.clone().applyMatrix4(this.rigRoot.matrixWorld);
        const destQuat = this.rigRoot.getWorldQuaternion(this._tmpQuat).multiply(targetQuatLocal);
        arm.wristTarget.lerpVectors(startWorld, destWorld, t);
        arm.wristOrientTarget.slerpQuaternions(startQuat, destQuat, t);
      },
      Easing.easeOutCubic
    );

    this.handMode[side] = 'inspect';
    this.handLocalTarget[side].copy(targetLocal);
    this.handLocalQuat[side].copy(targetQuatLocal);
    this.handBusy[side] = false;
  }

  public async bringTogether(): Promise<void> {
    this.handBusy.left = true;
    this.handBusy.right = true;
    this.handMode.left = 'manual';
    this.handMode.right = 'manual';

    const startL = this.leftArm.wristTarget.clone();
    const startR = this.rightArm.wristTarget.clone();

    await this.tweens.to(
      0.28,
      (t) => {
        this.rigRoot.updateMatrixWorld(true);
        const destL = INSPECT_TOGETHER_LOCAL.left
          .clone()
          .applyMatrix4(this.rigRoot.matrixWorld);
        const destR = INSPECT_TOGETHER_LOCAL.right
          .clone()
          .applyMatrix4(this.rigRoot.matrixWorld);
        this.leftArm.wristTarget.lerpVectors(startL, destL, t);
        this.rightArm.wristTarget.lerpVectors(startR, destR, t);
      },
      Easing.easeInOutSine
    );

    this.handBusy.left = false;
    this.handBusy.right = false;
  }

  public async shakeBothHands(): Promise<void> {
    const baseL = this.leftArm.wristTarget.clone();
    const baseR = this.rightArm.wristTarget.clone();
    await this.tweens.to(0.32, (t) => {
      const offset = Math.sin(t * Math.PI * 5) * (1 - t) * 0.025;
      this.leftArm.wristTarget.set(baseL.x + offset, baseL.y, baseL.z);
      this.rightArm.wristTarget.set(baseR.x - offset, baseR.y, baseR.z);
    }, Easing.linear);
    this.leftArm.wristTarget.copy(baseL);
    this.rightArm.wristTarget.copy(baseR);
  }

  public async returnToRest(side: HandSide, releasePose = true): Promise<void> {
    const arm = this.getArm(side);
    this.handBusy[side] = true;
    this.handMode[side] = 'manual';

    if (releasePose) {
      arm.hand.setPose('relaxed', 0.22);
    }

    const startWorld = arm.wristTarget.clone();
    const startQuat = arm.wristOrientTarget.clone();
    const startLean = this.lean;
    const restLocal = REST_POS_LOCAL[side];
    const restQuatLocal = new THREE.Quaternion().setFromEuler(REST_EULER[side]);

    await this.tweens.to(
      0.34,
      (t) => {
        this.lean = THREE.MathUtils.lerp(startLean, 0, t);
        this.rigRoot.updateMatrixWorld(true);
        const destWorld = restLocal.clone().applyMatrix4(this.rigRoot.matrixWorld);
        const destQuat = this.rigRoot.getWorldQuaternion(this._tmpQuat).multiply(restQuatLocal);
        arm.wristTarget.lerpVectors(startWorld, destWorld, t);
        arm.wristOrientTarget.slerpQuaternions(startQuat, destQuat, t);
      },
      Easing.easeOutCubic
    );

    this.handMode[side] = 'rest';
    this.handLocalTarget[side].copy(restLocal);
    this.handLocalQuat[side].copy(restQuatLocal);
    this.handBusy[side] = false;
  }

  public update(dt: number): void {
    this.breathTime += dt;

    // Gentle spring return when not dragging look
    if (!this.looking) {
      const factor = 1 - Math.exp(-5.5 * dt);
      this.lookYaw = THREE.MathUtils.lerp(this.lookYaw, BASE_LOOK_YAW, factor);
      this.lookPitch = THREE.MathUtils.lerp(this.lookPitch, BASE_LOOK_PITCH, factor);
    }

    const breathY = Math.sin(this.breathTime * 1.9) * 0.0022;
    this.rigRoot.position.set(
      BASE_CAM_POS.x,
      BASE_CAM_POS.y + breathY - this.lean * 0.14,
      BASE_CAM_POS.z - this.lean
    );
    this.camera.rotation.set(
      this.lookPitch - this.lean * 0.26,
      this.lookYaw,
      0
    );
    this.rigRoot.updateMatrixWorld(true);

    // Update non-manual hands so they follow camera breathing / resting smoothly
    for (const side of ['left', 'right'] as const) {
      if (this.handMode[side] !== 'manual' && !this.handBusy[side]) {
        const arm = this.getArm(side);
        const idleOffset =
          this.handMode[side] === 'rest'
            ? Math.sin(this.breathTime * 1.6 + (side === 'left' ? 0 : 1.2)) * 0.004
            : Math.sin(this.breathTime * 2.1) * 0.003;

        arm.wristTarget
          .copy(this.handLocalTarget[side])
          .add(new THREE.Vector3(0, idleOffset, 0))
          .applyMatrix4(this.rigRoot.matrixWorld);

        this.rigRoot.getWorldQuaternion(arm.wristOrientTarget);
        arm.wristOrientTarget.multiply(this.handLocalQuat[side]);
      }
    }

    this.leftArm.solve(dt);
    this.rightArm.solve(dt);
  }
}
