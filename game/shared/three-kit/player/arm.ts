import * as THREE from 'three';
import { createDefaultSkinMaterial, Hand, type HandSide } from './hand';
import { orientBone, solveTwoBoneIK } from './ik';
import type { HandLike } from './lab-hand';

function createDefaultSleeveMaterial(): THREE.MeshStandardMaterial {
  return new THREE.MeshStandardMaterial({
    color: 0xe8edf5,
    roughness: 0.78,
    metalness: 0.02,
  });
}

function createClosedForearmSleeveGeometry(length: number, scale: number): THREE.LatheGeometry {
  const s = scale;
  const profile = [
    [0, -0.02 * s],
    [0.049 * s, -0.02 * s],
    [0.052 * s, 0.015 * s],
    [0.048 * s, length * 0.35],
    [0.043 * s, length * 0.72],
    [0.041 * s, length * 0.92],
    [0.039 * s, length],
    [0.033 * s, length - 0.008 * s],
    [0.024 * s, length - 0.012 * s],
  ].map(([r, y]) => new THREE.Vector2(r, y));
  const geo = new THREE.LatheGeometry(profile, 32);
  const pos = geo.attributes.position as THREE.BufferAttribute;
  for (let k = 0; k < pos.count; k++) {
    const x = pos.getX(k);
    const y = pos.getY(k);
    const z = pos.getZ(k);
    if (y <= 0 || y >= length - 0.015 * s) continue;
    const a = Math.atan2(z, x);
    const fold =
      1 +
      THREE.MathUtils.smoothstep(length - y, 0.02 * s, 0.09 * s) *
        (Math.sin(y * 90 + a * 2) * 0.028 + Math.sin(y * 145 - a * 3) * 0.014);
    pos.setXYZ(k, x * fold, y, z * fold);
  }
  geo.computeVertexNormals();
  return geo;
}

export interface ArmStyle {
  upperLength?: number;
  foreLength?: number;
  sleeveMaterial?: THREE.Material;
  skinMaterial?: THREE.Material;
  scale?: number;
  handVariant?: 'classic' | 'organic';
  handFactory?: (side: HandSide) => HandLike;
  gloves?: boolean;
  handVoxelStep?: number;
  handSleeveColor?: THREE.ColorRepresentation;
}

const _shoulderWorld = new THREE.Vector3();
const _poleWorld = new THREE.Vector3();
const _poleDir = new THREE.Vector3();
const _parentQuatInv = new THREE.Quaternion();
const _foreBackDir = new THREE.Vector3();
const _wristQuatInv = new THREE.Quaternion();

export class Arm {
  public readonly side: HandSide;
  public readonly shoulderAnchor = new THREE.Object3D();
  public readonly root = new THREE.Group();
  public readonly hand: HandLike;

  public readonly upperLength: number;
  public readonly foreLength: number;

  public readonly wristTarget = new THREE.Vector3();
  public readonly wristOrientTarget = new THREE.Quaternion();
  public readonly poleOffset = new THREE.Vector3();

  private upperBone = new THREE.Object3D();
  private foreBone = new THREE.Object3D();
  private ownedGeometries: THREE.BufferGeometry[] = [];
  private ownedMaterials: THREE.Material[] = [];

  constructor(side: HandSide, style: ArmStyle = {}) {
    this.side = side;
    const s = style.scale ?? 1.0;
    this.upperLength = (style.upperLength ?? 0.34) * s;
    this.foreLength = (style.foreLength ?? 0.31) * s;

    const sleeveMat = style.sleeveMaterial ?? (() => {
      const m = createDefaultSleeveMaterial();
      this.ownedMaterials.push(m);
      return m;
    })();
    const useOrganic = style.handVariant === 'organic' || Boolean(style.handFactory);

    this.poleOffset.set(side === 'right' ? 0.34 : -0.34, -0.25, 0.08);

    // Upper arm (uniform sleeve)
    const upperGeo = new THREE.CylinderGeometry(
      (useOrganic ? 0.049 : 0.036) * s,
      (useOrganic ? 0.054 : 0.044) * s,
      this.upperLength,
      useOrganic ? 20 : 12
    );
    this.ownedGeometries.push(upperGeo);
    const upperMesh = new THREE.Mesh(upperGeo, sleeveMat);
    upperMesh.position.y = this.upperLength * 0.5;
    upperMesh.castShadow = true;
    this.upperBone.add(upperMesh);

    if (useOrganic) {
      // Closed pleated forearm sleeve + elbow sphere follow foreBone so wrist tilt never opens the tube
      const elbowGeo = new THREE.SphereGeometry(0.05 * s, 16, 12);
      this.ownedGeometries.push(elbowGeo);
      const elbowMesh = new THREE.Mesh(elbowGeo, sleeveMat);
      elbowMesh.castShadow = true;
      this.foreBone.add(elbowMesh);

      const sleeveLen = Math.max(0.12 * s, this.foreLength - 0.092 * s);
      const sleeveGeo = createClosedForearmSleeveGeometry(sleeveLen, s);
      this.ownedGeometries.push(sleeveGeo);
      const sleeveMesh = new THREE.Mesh(sleeveGeo, sleeveMat);
      sleeveMesh.castShadow = true;
      this.foreBone.add(sleeveMesh);

      this.hand = style.handFactory
        ? style.handFactory(side)
        : new Hand(side, style.skinMaterial ?? (() => {
            const m = createDefaultSkinMaterial();
            this.ownedMaterials.push(m);
            return m;
          })());
    } else {
      const skinMat = style.skinMaterial ?? (() => {
        const m = createDefaultSkinMaterial();
        this.ownedMaterials.push(m);
        return m;
      })();
      const cuffLen = this.foreLength * 0.36;
      const cuffGeo = new THREE.CylinderGeometry(0.035 * s, 0.037 * s, cuffLen, 12);
      this.ownedGeometries.push(cuffGeo);
      const cuffMesh = new THREE.Mesh(cuffGeo, sleeveMat);
      cuffMesh.position.y = cuffLen * 0.5;
      cuffMesh.castShadow = true;
      this.foreBone.add(cuffMesh);

      const skinLen = this.foreLength * 0.68;
      const skinGeo = new THREE.CylinderGeometry(0.025 * s, 0.032 * s, skinLen, 12);
      this.ownedGeometries.push(skinGeo);
      const skinMesh = new THREE.Mesh(skinGeo, skinMat);
      skinMesh.position.y = cuffLen * 0.85 + skinLen * 0.5;
      skinMesh.castShadow = true;
      this.foreBone.add(skinMesh);

      this.hand = new Hand(side, skinMat);
    }
    this.hand.root.scale.multiplyScalar(s);

    this.root.add(this.upperBone, this.foreBone, this.hand.root);
  }

  public dispose(): void {
    this.hand.dispose();
    for (const geo of this.ownedGeometries) geo.dispose();
    for (const mat of this.ownedMaterials) mat.dispose();
    this.ownedGeometries = [];
    this.ownedMaterials = [];
  }

  public solve(dt: number): boolean {
    this.hand.update(dt);

    this.shoulderAnchor.getWorldPosition(_shoulderWorld);
    _poleWorld.copy(_shoulderWorld).add(this.poleOffset);

    const res = solveTwoBoneIK(
      _shoulderWorld,
      this.wristTarget,
      this.upperLength,
      this.foreLength,
      _poleWorld
    );

    _poleDir.subVectors(_poleWorld, _shoulderWorld);

    this.upperBone.position.copy(_shoulderWorld);
    orientBone(this.upperBone, _shoulderWorld, res.elbow, _poleDir);

    this.foreBone.position.copy(res.elbow);
    orientBone(this.foreBone, res.elbow, res.end, _poleDir);

    this.hand.root.position.copy(res.end);
    if (this.root.parent) {
      this.root.parent.getWorldQuaternion(_parentQuatInv).invert();
      this.hand.root.quaternion.copy(_parentQuatInv).multiply(this.wristOrientTarget);
    } else {
      this.hand.root.quaternion.copy(this.wristOrientTarget);
    }

    if (this.hand.alignForearm) {
      _foreBackDir.subVectors(res.elbow, res.end);
      if (_foreBackDir.lengthSq() > 1e-8) {
        _foreBackDir.normalize();
        _wristQuatInv.copy(this.wristOrientTarget).invert();
        _foreBackDir.applyQuaternion(_wristQuatInv);
        this.hand.alignForearm(_foreBackDir);
      }
    }

    return res.reached;
  }
}
