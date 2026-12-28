import * as THREE from 'three';

export interface InspectSpinnerOptions {
  yawSpeed?: number;
  pitchSpeed?: number;
  pitchLimit?: number;
}

/**
 * Shared 3D held-object inspection spinner:
 * - Free 360° yaw rotation around world/local Y
 * - Clamped pitch rotation to prevent disorienting flips
 * - Clean reset back to the captured base quaternion before pouring/combining/releasing
 */
export class InspectSpinner {
  private readonly yawSpeed: number;
  private readonly pitchSpeed: number;
  private readonly pitchLimit: number;
  private readonly baseQuat = new THREE.Quaternion();
  private readonly spinQuat = new THREE.Quaternion();
  private readonly euler = new THREE.Euler(0, 0, 0, 'YXZ');
  private yaw = 0;
  private pitch = 0;
  private active = false;

  constructor(options: InspectSpinnerOptions = {}) {
    this.yawSpeed = options.yawSpeed ?? 0.012;
    this.pitchSpeed = options.pitchSpeed ?? 0.009;
    this.pitchLimit = options.pitchLimit ?? 1.15;
  }

  public capture(target: THREE.Object3D): void {
    this.baseQuat.copy(target.quaternion);
    this.yaw = 0;
    this.pitch = 0;
    this.active = true;
  }

  public drag(dx: number, dy: number, target: THREE.Object3D): void {
    if (!this.active) return;
    this.yaw += dx * this.yawSpeed;
    this.pitch = THREE.MathUtils.clamp(
      this.pitch + dy * this.pitchSpeed,
      -this.pitchLimit,
      this.pitchLimit
    );
    this.euler.set(this.pitch, this.yaw, 0, 'YXZ');
    this.spinQuat.setFromEuler(this.euler);
    target.quaternion.copy(this.spinQuat).multiply(this.baseQuat);
  }

  public isRotated(): boolean {
    return this.yaw !== 0 || this.pitch !== 0;
  }

  public reset(target?: THREE.Object3D | null): void {
    if (this.active && target && this.isRotated()) {
      target.quaternion.copy(this.baseQuat);
    }
    this.yaw = 0;
    this.pitch = 0;
  }

  public clear(): void {
    this.yaw = 0;
    this.pitch = 0;
    this.active = false;
  }
}
