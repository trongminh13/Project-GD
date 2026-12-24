import * as THREE from 'three';
import { createDefaultSkinMaterial, Hand, type HandSide } from './hand';
import { orientBone, solveTwoBoneIK } from './ik';

function createDefaultSleeveMaterial(): THREE.MeshStandardMaterial {
  return new THREE.MeshStandardMaterial({
    color: 0xe8edf5,
    roughness: 0.78,
    metalness: 0.02,
  });
}

export interface ArmStyle {
  upperLength?: number;
  foreLength?: number;
  sleeveMaterial?: THREE.Material;
  skinMaterial?: THREE.Material;
  scale?: number;
}

const _shoulderWorld = new THREE.Vector3();
const _poleWorld = new THREE.Vector3();
const _poleDir = new THREE.Vector3();
const _parentQuatInv = new THREE.Quaternion();

export class Arm {
  public readonly side: HandSide;
  public readonly shoulderAnchor = new THREE.Object3D();
  public readonly root = new THREE.Group();
  public readonly hand: Hand;

  public readonly upperLength: number;
  public readonly foreLength: number;

  public readonly wristTarget = new THREE.Vector3();
  public readonly wristOrientTarget = new THREE.Quaternion();
  public readonly poleOffset = new THREE.Vector3();

  private upperBone = new THREE.Object3D();
  private foreBone = new THREE.Object3D();

  constructor(side: HandSide, style: ArmStyle = {}) {
    this.side = side;
    const s = style.scale ?? 1.0;
    this.upperLength = (style.upperLength ?? 0.34) * s;
    this.foreLength = (style.foreLength ?? 0.31) * s;

    const sleeveMat = style.sleeveMaterial ?? createDefaultSleeveMaterial();
    const skinMat = style.skinMaterial ?? createDefaultSkinMaterial();

    this.poleOffset.set(side === 'right' ? 0.34 : -0.34, -0.25, 0.08);

    // Upper arm (uniform sleeve)
    const upperGeo = new THREE.CylinderGeometry(0.036 * s, 0.044 * s, this.upperLength, 12);
    const upperMesh = new THREE.Mesh(upperGeo, sleeveMat);
    upperMesh.position.y = this.upperLength * 0.5;
    upperMesh.castShadow = true;
    this.upperBone.add(upperMesh);

    // Forearm: upper half rolled sleeve cuff, lower half skin
    const cuffLen = this.foreLength * 0.36;
    const cuffGeo = new THREE.CylinderGeometry(0.035 * s, 0.037 * s, cuffLen, 12);
    const cuffMesh = new THREE.Mesh(cuffGeo, sleeveMat);
    cuffMesh.position.y = cuffLen * 0.5;
    cuffMesh.castShadow = true;
    this.foreBone.add(cuffMesh);

    const skinLen = this.foreLength * 0.68;
    const skinGeo = new THREE.CylinderGeometry(0.025 * s, 0.032 * s, skinLen, 12);
    const skinMesh = new THREE.Mesh(skinGeo, skinMat);
    skinMesh.position.y = cuffLen * 0.85 + skinLen * 0.5;
    skinMesh.castShadow = true;
    this.foreBone.add(skinMesh);

    this.hand = new Hand(side, skinMat);
    this.hand.root.scale.multiplyScalar(s);

    this.root.add(this.upperBone, this.foreBone, this.hand.root);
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

    return res.reached;
  }
}
