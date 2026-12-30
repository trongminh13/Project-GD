/**
 * lab-hand.ts — Bàn tay SDF + Surface Nets liền mạch (từ prototype lab-hands.ts).
 * Đơn vị nội bộ: 1 ≈ 10 cm. `LabHandAdapter` chuyển đổi sang chuẩn mét thật của `three-kit`
 * bằng `scale = 0.1` và phép xoay thuần `Euler(90°, 0°, 180°, 'XYZ')` (`det = +1`).
 * Tay trái lật hình học thật (`m = -1`), KHÔNG dùng `scale.x = -1`.
 */
import * as THREE from 'three';
import type { HandSide } from './hand';
import type { HandPoseName } from './hand-poses';
import {
  boneOf,
  buildLabHandGeometry,
  CHAINS,
  createLabSkinMaterial,
  GLOVE_Z,
  LAB_HAND_BOUNDS,
  LAB_HAND_CHAINS,
  THUMB,
  V,
  WRIST_BLEND_CENTER,
  WRIST_BLEND_HALF,
} from './lab-hand-mesh';
import {
  fk,
  gripCenter,
  gripPose,
  jointQuats,
  LAB_POSES,
  mapPoseName,
  pinchPose,
  type LabHandPoseInput,
  type LabHandPoseName,
  type LabPoseAngles,
} from './lab-hand-poses';

export { LAB_HAND_BOUNDS, LAB_HAND_CHAINS };
export type { LabHandPoseInput, LabHandPoseName };

export interface LabHandOptions {
  skinTone?: THREE.ColorRepresentation;
  sleeveColor?: THREE.ColorRepresentation;
  gloves?: boolean;
  voxelStep?: number;
  includeSleeve?: boolean;
}

export interface HandLike {
  readonly side: HandSide;
  readonly root: THREE.Group;
  readonly gripSocket: THREE.Object3D;
  readonly pinchSocket: THREE.Object3D;
  readonly mirrorsViaScale: boolean;
  setPose(name: HandPoseName, duration?: number): void;
  alignForearm?(forearmBackDirLocal: THREE.Vector3): void;
  update(dt: number): void;
  dispose(): void;
}

export const LAB_TO_THREEKIT_QUAT = new THREE.Quaternion().setFromEuler(
  new THREE.Euler(Math.PI / 2, 0, Math.PI, 'XYZ')
);
const THREEKIT_TO_LAB_QUAT = LAB_TO_THREEKIT_QUAT.clone().invert();
const LAB_FOREARM_AXIS = new THREE.Vector3(0, 0, 1);
const MAX_FOREARM_BEND_RAD = 1.48; // ~85° safety clamp against degenerate 180° flips
const LAB_SCALE = 0.1;

const CUFF_REST_POS = new THREE.Vector3(0, -0.003, GLOVE_Z);
const CUFF_FOREARM_WEIGHT = THREE.MathUtils.smoothstep(
  GLOVE_Z,
  WRIST_BLEND_CENTER - WRIST_BLEND_HALF,
  WRIST_BLEND_CENTER + WRIST_BLEND_HALF
);
const _foreDirLab = new THREE.Vector3();
const _foreAxis = new THREE.Vector3();
const _cuffWristPos = new THREE.Vector3();
const _cuffForePos = new THREE.Vector3();

/**
 * Adapter đưa `lab-hands` (1 ≈ 10cm, ngón -Z, mu +Y) về đúng hợp đồng `HandLike`
 * của `three-kit` (1 = 1m, ngón +Y, lòng +Z, socket luôn scale 1.0 không âm).
 */
export class LabHandAdapter implements HandLike {
  public readonly side: HandSide;
  public readonly root = new THREE.Group();
  public readonly gripSocket = new THREE.Object3D();
  public readonly pinchSocket = new THREE.Object3D();
  public readonly mirrorsViaScale = false;

  private readonly inner = new THREE.Group();
  private readonly forearm: THREE.Bone;
  private readonly wrist: THREE.Bone;
  private readonly bones: THREE.Bone[];
  private readonly mesh: THREE.SkinnedMesh;
  private readonly skin: THREE.MeshPhysicalMaterial;
  private readonly armSkin: THREE.MeshPhysicalMaterial;
  private readonly cuff: THREE.Mesh;
  private readonly cuffMat: THREE.MeshPhysicalMaterial;
  private readonly nails: THREE.Mesh[];
  private readonly nailMat: THREE.MeshPhysicalMaterial;
  private readonly clothMat: THREE.MeshPhysicalMaterial | null = null;
  private readonly gripAnchorLab = new THREE.Vector3();
  private readonly pinchAnchorLab = new THREE.Vector3();
  private readonly mirrorFn: (v: THREE.Vector3) => THREE.Vector3;
  private readonly m: number;

  private targetPose: LabPoseAngles = LAB_POSES.relaxed;
  private currentPose: LabPoseAngles = LAB_POSES.relaxed.map((f) => f.slice());
  private time: number;
  private breathingScale = 1;

  constructor(side: HandSide, opts: LabHandOptions = {}) {
    this.side = side;
    this.m = side === 'right' ? 1 : -1;
    this.time = this.m;
    this.mirrorFn = (v) => V(v.x * this.m, v.y, v.z);

    this.root.name = `lab-hand-${side}`;
    this.inner.scale.setScalar(LAB_SCALE);
    this.inner.quaternion.copy(LAB_TO_THREEKIT_QUAT);
    this.root.add(this.inner);
    this.root.add(this.gripSocket, this.pinchSocket);

    const voxelStep = opts.voxelStep ?? 0.024;
    this.forearm = new THREE.Bone();
    this.wrist = new THREE.Bone();
    this.forearm.position.set(0, 0, 0);
    this.wrist.position.set(0, 0, 0);

    const bones: THREE.Bone[] = [this.forearm, this.wrist];
    CHAINS.forEach((c) => {
      let parent: THREE.Bone = this.wrist;
      let at = V(0, 0, 0);
      for (let j = 1; j <= 3; j++) {
        const b = new THREE.Bone();
        const w = this.mirrorFn(c.joints[j]);
        b.position.copy(w).sub(at);
        at = w;
        parent.add(b);
        parent = b;
        bones.push(b);
      }
    });
    this.bones = bones;

    this.skin = createLabSkinMaterial();
    this.armSkin = createLabSkinMaterial();
    const geom = buildLabHandGeometry(side, opts.skinTone ?? 0xdca283, voxelStep);
    this.mesh = new THREE.SkinnedMesh(geom, [this.skin, this.armSkin]);
    this.mesh.castShadow = true;
    this.mesh.receiveShadow = true;
    this.mesh.frustumCulled = false;
    this.mesh.add(this.forearm, this.wrist);
    this.mesh.updateMatrixWorld(true);
    this.mesh.bind(new THREE.Skeleton(this.bones));
    this.inner.add(this.mesh);

    // Cổ găng nitrile xanh (nội suy LBS tại GLOVE_Z để luôn ôm khít mép găng–da khi gập cổ tay)
    this.cuffMat = new THREE.MeshPhysicalMaterial({
      color: 0x3b78d8,
      roughness: 0.3,
      clearcoat: 0.6,
    });
    this.cuff = new THREE.Mesh(new THREE.TorusGeometry(0.266, 0.022, 12, 72), this.cuffMat);
    this.cuff.scale.set(1.0, 0.785, 1.8);
    this.cuff.position.copy(CUFF_REST_POS);
    this.cuff.visible = false;
    this.mesh.add(this.cuff);

    // Móng tay cong
    this.nailMat = new THREE.MeshPhysicalMaterial({
      color: 0xe6a596,
      roughness: 0.18,
      clearcoat: 1,
      clearcoatRoughness: 0.08,
    });
    this.nails = CHAINS.map((c, i) => {
      const a = this.mirrorFn(c.joints[3]);
      const b = this.mirrorFn(c.joints[4]);
      const dir = b.clone().sub(a);
      const len = dir.length();
      const r = c.radii[3] * 0.6 + c.radii[4] * 0.4;
      const geo = new THREE.SphereGeometry(1, 20, 14);
      const pa = geo.attributes.position as THREE.BufferAttribute;
      for (let k = 0; k < pa.count; k++) pa.setY(k, pa.getY(k) - pa.getX(k) ** 2 * 0.9);
      geo.computeVertexNormals();
      const nail = new THREE.Mesh(geo, this.nailMat);
      nail.scale.set(r * 0.68, r * 0.24, len * 0.37);
      const up = i === THUMB ? V(-0.55 * this.m, 0.83, 0).normalize() : V(0, 1, 0);
      const z = dir.clone().normalize().negate();
      const x = new THREE.Vector3().crossVectors(up, z).normalize();
      const y = new THREE.Vector3().crossVectors(z, x);
      nail.quaternion.setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, y, z));
      nail.position.copy(dir).multiplyScalar(0.66).addScaledVector(y, r * 0.86);
      this.bones[boneOf(i, 2)].add(nail);
      return nail;
    });

    // Tay áo blouse gấp nếp (tắt khi Arm tự gắn tay áo kín trên foreBone để không tách khỏi khuỷu)
    if (opts.includeSleeve ?? true) {
      this.clothMat = new THREE.MeshPhysicalMaterial({
        color: opts.sleeveColor ?? 0xf1f4fb,
        roughness: 0.85,
        sheen: 0.5,
        side: THREE.DoubleSide,
      });
      const profile = [
        [0.385, 0],
        [0.4, 0.14],
        [0.415, 0.16],
        [0.405, 0.6],
        [0.46, 1.2],
        [0.5, 2.0],
        [0.54, 2.9],
        [0, 2.9],
      ].map(([r, y]) => new THREE.Vector2(r, y));
      const sg = new THREE.LatheGeometry(profile, 36);
      const sp = sg.attributes.position as THREE.BufferAttribute;
      for (let k = 0; k < sp.count; k++) {
        const x = sp.getX(k);
        const y = sp.getY(k);
        const z = sp.getZ(k);
        const a = Math.atan2(z, x);
        const f =
          1 +
          THREE.MathUtils.smoothstep(y, 0.2, 0.9) *
            (Math.sin(y * 9 + a * 2) * 0.035 + Math.sin(y * 15 - a * 3) * 0.018);
        sp.setXYZ(k, x * f, y, z * f * 0.86);
      }
      sg.computeVertexNormals();
      sg.rotateX(Math.PI / 2);
      const sleeve = new THREE.Mesh(sg, this.clothMat);
      sleeve.castShadow = true;
      sleeve.position.set(0, -0.015, 0.92);
      this.forearm.add(sleeve);
    }

    // Khởi tạo socket grip (r = 0.36) và pinch trước khi về relaxed
    this.gripAnchorLab.copy(gripCenter(0.36));
    const pinch = pinchPose();
    this.pinchAnchorLab.copy(
      this.mirrorFn(fk(0, pinch[0])[3].lerp(fk(THUMB, pinch[THUMB])[3], 0.5))
    );
    this.syncSockets();
    this.applyPose();
    this.syncCuff();
    this.setGloves(Boolean(opts.gloves));
  }

  private syncCuff(): void {
    _cuffWristPos.copy(CUFF_REST_POS).applyQuaternion(this.wrist.quaternion);
    _cuffForePos.copy(CUFF_REST_POS).applyQuaternion(this.forearm.quaternion);
    this.cuff.position.copy(_cuffWristPos).lerp(_cuffForePos, CUFF_FOREARM_WEIGHT);
    this.cuff.quaternion
      .copy(this.wrist.quaternion)
      .slerp(this.forearm.quaternion, CUFF_FOREARM_WEIGHT);
  }

  public alignForearm(forearmBackDirLocal: THREE.Vector3): void {
    _foreDirLab.copy(forearmBackDirLocal).applyQuaternion(THREEKIT_TO_LAB_QUAT);
    if (_foreDirLab.lengthSq() < 1e-8) return;
    _foreDirLab.normalize();

    const dot = THREE.MathUtils.clamp(LAB_FOREARM_AXIS.dot(_foreDirLab), -1, 1);
    const angle = Math.acos(dot);
    if (angle <= 1e-5) {
      this.forearm.quaternion.identity();
    } else if (angle > MAX_FOREARM_BEND_RAD) {
      _foreAxis.crossVectors(LAB_FOREARM_AXIS, _foreDirLab);
      if (_foreAxis.lengthSq() < 1e-8) _foreAxis.set(1, 0, 0);
      else _foreAxis.normalize();
      this.forearm.quaternion.setFromAxisAngle(_foreAxis, MAX_FOREARM_BEND_RAD);
    } else {
      this.forearm.quaternion.setFromUnitVectors(LAB_FOREARM_AXIS, _foreDirLab);
    }
    this.syncCuff();
  }

  private syncSockets(): void {
    this.gripSocket.position
      .copy(this.gripAnchorLab)
      .multiplyScalar(LAB_SCALE)
      .applyQuaternion(LAB_TO_THREEKIT_QUAT);
    this.pinchSocket.position
      .copy(this.pinchAnchorLab)
      .multiplyScalar(LAB_SCALE)
      .applyQuaternion(LAB_TO_THREEKIT_QUAT);
  }

  private applyPose(): void {
    this.currentPose.forEach((f, i) =>
      jointQuats(i, f, this.m).forEach((q, j) => this.bones[boneOf(i, j)].quaternion.copy(q))
    );
  }

  public setLabPose(pose: LabHandPoseInput, instant = false): void {
    if (typeof pose === 'object') {
      this.targetPose = gripPose(pose.cylinder);
      this.gripAnchorLab.copy(gripCenter(pose.cylinder));
    } else if (pose === 'grip') {
      this.setLabPose({ cylinder: 0.36 }, instant);
      return;
    } else if (pose === 'pinch') {
      const p = pinchPose();
      this.targetPose = p;
      this.pinchAnchorLab.copy(this.mirrorFn(fk(0, p[0])[3].lerp(fk(THUMB, p[THUMB])[3], 0.5)));
    } else {
      this.targetPose = LAB_POSES[pose];
    }
    this.syncSockets();
    if (instant) {
      this.currentPose = this.targetPose.map((f) => f.slice());
      this.applyPose();
    }
  }

  public setPose(name: HandPoseName, duration = 0.22): void {
    this.setLabPose(mapPoseName(name), duration <= 0);
  }

  public setGloves(on: boolean): void {
    this.nails.forEach((n) => (n.visible = !on));
    this.cuff.visible = on;
    this.skin.vertexColors = !on;
    this.skin.color.set(on ? 0x3b78d8 : 0xffffff);
    this.skin.roughness = on ? 0.3 : 0.52;
    this.skin.clearcoat = on ? 0.6 : 0.12;
    this.skin.sheen = on ? 0 : 0.35;
    this.skin.userData.uniforms.uPore.value = on ? 0 : 1;
    this.skin.needsUpdate = true;
  }

  public setBreathingScale(scale: number): void {
    this.breathingScale = scale;
  }

  public update(dt: number): void {
    this.time += dt;
    const k = 1 - Math.exp(-dt * 10);
    this.currentPose.forEach((f, i) => f.forEach((_, j) => (f[j] += (this.targetPose[i][j] - f[j]) * k)));
    this.applyPose();
    this.wrist.rotation.x = Math.sin(this.time * 1.3) * 0.012 * this.breathingScale;
    this.syncCuff();
  }

  public dispose(): void {
    const geometries = new Set<THREE.BufferGeometry>();
    this.inner.traverse((o) => {
      const mesh = o as THREE.Mesh;
      if (mesh.geometry) geometries.add(mesh.geometry);
    });
    for (const g of geometries) g.dispose();
    this.skin.dispose();
    this.armSkin.dispose();
    this.cuffMat.dispose();
    this.nailMat.dispose();
    this.clothMat?.dispose();
    this.mesh.skeleton.dispose();
  }
}
