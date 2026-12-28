import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { HAND_POSES, type HandPoseData, type HandPoseName } from './hand-poses';

export function createDefaultSkinMaterial(): THREE.MeshStandardMaterial {
  return new THREE.MeshStandardMaterial({
    color: 0xe6b89c,
    roughness: 0.62,
    metalness: 0.02,
  });
}

export function createDefaultNailMaterial(): THREE.MeshStandardMaterial {
  return new THREE.MeshStandardMaterial({
    color: 0xf4d8c8,
    roughness: 0.3,
    metalness: 0.04,
  });
}

export type HandSide = 'left' | 'right';

interface FingerJointChain {
  base: THREE.Object3D;
  joints: [THREE.Object3D, THREE.Object3D, THREE.Object3D];
}

interface PoseTransition {
  from: HandPoseData;
  to: HandPoseData;
  elapsed: number;
  duration: number;
}

const FINGER_SPECS: Array<{
  key: 'index' | 'middle' | 'ring' | 'pinky';
  x: number;
  y: number;
  lengths: [number, number, number];
  radii: [number, number, number];
}> = [
  { key: 'index', x: 0.028, y: 0.09, lengths: [0.042, 0.026, 0.021], radii: [0.0092, 0.0082, 0.0072] },
  { key: 'middle', x: 0.009, y: 0.094, lengths: [0.047, 0.029, 0.023], radii: [0.0095, 0.0085, 0.0075] },
  { key: 'ring', x: -0.011, y: 0.091, lengths: [0.043, 0.027, 0.021], radii: [0.009, 0.008, 0.007] },
  { key: 'pinky', x: -0.03, y: 0.084, lengths: [0.034, 0.021, 0.018], radii: [0.008, 0.0072, 0.0064] },
];

export class Hand {
  public readonly side: HandSide;
  public readonly root = new THREE.Group();
  public readonly gripSocket = new THREE.Object3D();
  public readonly pinchSocket = new THREE.Object3D();
  public readonly mirrorsViaScale = true;

  private thumbChain: FingerJointChain;
  private fingerChains: Record<'index' | 'middle' | 'ring' | 'pinky', FingerJointChain>;
  private currentPose: HandPoseData;
  private transition: PoseTransition | null = null;

  constructor(side: HandSide, skinMaterial?: THREE.Material, nailMaterial?: THREE.Material) {
    this.side = side;
    const skin = skinMaterial ?? createDefaultSkinMaterial();
    const nail = nailMaterial ?? createDefaultNailMaterial();

    // Mirror on X for left hand; Three.js handles negative scale winding automatically
    if (side === 'left') {
      this.root.scale.x = -1;
    }

    // Palm: +Y wrist->knuckles, +Z inner palm, +X thumb side
    const palmGeo = new RoundedBoxGeometry(0.082, 0.092, 0.026, 3, 0.009);
    const palmMesh = new THREE.Mesh(palmGeo, skin);
    palmMesh.position.set(0, 0.048, 0);
    palmMesh.castShadow = true;
    palmMesh.receiveShadow = true;
    this.root.add(palmMesh);

    // Subtle wrist heel pad
    const wristPad = new THREE.Mesh(
      new THREE.CapsuleGeometry(0.022, 0.026, 4, 10),
      skin
    );
    wristPad.rotation.z = Math.PI / 2;
    wristPad.position.set(0, 0.008, 0);
    wristPad.castShadow = true;
    this.root.add(wristPad);

    // Grip socket sits slightly in front of palm center (+Z).
    // Counteract left-hand X mirror (-1) so attached objects keep upright/non-mirrored geometry & text.
    this.gripSocket.position.set(0.004, 0.056, 0.038);
    if (side === 'left') {
      this.gripSocket.scale.x = -1;
    }
    this.root.add(this.gripSocket);

    // Pinch socket sits at the exact midpoint between thumb tip and index fingertip in HAND_POSES.pinch.
    this.pinchSocket.position.set(0.0254, 0.0906, 0.0699);
    if (side === 'left') {
      this.pinchSocket.scale.x = -1;
    }
    this.root.add(this.pinchSocket);

    // Build 4 main fingers
    const chains = {} as Record<'index' | 'middle' | 'ring' | 'pinky', FingerJointChain>;
    for (const spec of FINGER_SPECS) {
      chains[spec.key] = this.buildFinger(
        spec.x,
        spec.y,
        0,
        spec.lengths,
        spec.radii,
        skin,
        nail
      );
    }
    this.fingerChains = chains;

    // Build thumb with anatomical opposition base
    this.thumbChain = this.buildFinger(
      0.036,
      0.032,
      0.009,
      [0.036, 0.028, 0.024],
      [0.011, 0.0095, 0.0084],
      skin,
      nail
    );

    this.currentPose = clonePose(HAND_POSES.relaxed);
    this.applyPose(this.currentPose);
  }

  private buildFinger(
    x: number,
    y: number,
    z: number,
    lengths: [number, number, number],
    radii: [number, number, number],
    skinMat: THREE.Material,
    nailMat: THREE.Material
  ): FingerJointChain {
    const base = new THREE.Object3D();
    base.position.set(x, y, z);
    this.root.add(base);

    const joints: THREE.Object3D[] = [];
    let parent: THREE.Object3D = base;

    for (let i = 0; i < 3; i++) {
      const joint = new THREE.Object3D();
      if (i > 0) {
        joint.position.set(0, lengths[i - 1], 0);
      }
      parent.add(joint);

      const segLen = lengths[i];
      const r = radii[i];
      const capLen = Math.max(0.004, segLen - r * 1.4);
      const geo = new THREE.CapsuleGeometry(r, capLen, 4, 10);
      const mesh = new THREE.Mesh(geo, skinMat);
      mesh.position.set(0, segLen * 0.5, 0);
      mesh.castShadow = i === 0;
      joint.add(mesh);

      if (i === 2) {
        const nail = new THREE.Mesh(
          new THREE.BoxGeometry(r * 1.15, segLen * 0.42, 0.0025),
          nailMat
        );
        nail.position.set(0, segLen * 0.66, -r * 0.85);
        joint.add(nail);
      }

      joints.push(joint);
      parent = joint;
    }

    return {
      base,
      joints: joints as [THREE.Object3D, THREE.Object3D, THREE.Object3D],
    };
  }

  public setPose(name: HandPoseName, duration = 0.22): void {
    const target = HAND_POSES[name];
    if (duration <= 0) {
      this.transition = null;
      this.currentPose = clonePose(target);
      this.applyPose(this.currentPose);
      return;
    }
    this.transition = {
      from: clonePose(this.currentPose),
      to: clonePose(target),
      elapsed: 0,
      duration,
    };
  }

  public update(dt: number): void {
    if (!this.transition) return;
    this.transition.elapsed += dt;
    const raw = Math.min(1, this.transition.elapsed / this.transition.duration);
    this.currentPose = interpolatePoseStaggered(this.transition.from, this.transition.to, raw);
    this.applyPose(this.currentPose);
    if (raw >= 1) {
      this.transition = null;
    }
  }

  public dispose(): void {
    // Geometry/materials on classic Hand are lightweight and managed by scene lifecycle.
  }

  private applyPose(pose: HandPoseData): void {
    this.thumbChain.base.rotation.set(0, pose.thumb.yaw, pose.thumb.abduct);
    for (let i = 0; i < 3; i++) {
      this.thumbChain.joints[i].rotation.x = pose.thumb.curl[i];
    }

    const keys: Array<'index' | 'middle' | 'ring' | 'pinky'> = [
      'index',
      'middle',
      'ring',
      'pinky',
    ];
    for (const k of keys) {
      const chain = this.fingerChains[k];
      const f = pose[k];
      chain.base.rotation.z = f.spread;
      for (let i = 0; i < 3; i++) {
        chain.joints[i].rotation.x = f.curl[i];
      }
    }
  }
}

function clonePose(p: HandPoseData): HandPoseData {
  return {
    thumb: {
      abduct: p.thumb.abduct,
      yaw: p.thumb.yaw,
      curl: [...p.thumb.curl] as [number, number, number],
    },
    index: { spread: p.index.spread, curl: [...p.index.curl] as [number, number, number] },
    middle: { spread: p.middle.spread, curl: [...p.middle.curl] as [number, number, number] },
    ring: { spread: p.ring.spread, curl: [...p.ring.curl] as [number, number, number] },
    pinky: { spread: p.pinky.spread, curl: [...p.pinky.curl] as [number, number, number] },
  };
}

function smoothstep(t: number): number {
  const c = Math.max(0, Math.min(1, t));
  return c * c * (3 - 2 * c);
}

function lerp(a: number, b: number, t: number): number {
  return a + (b - a) * t;
}

function interpolatePoseStaggered(
  from: HandPoseData,
  to: HandPoseData,
  rawT: number
): HandPoseData {
  const stagger = (idx: number) => {
    const start = idx * 0.08;
    const span = 1 - 0.32;
    return smoothstep((rawT - start) / span);
  };

  const tThumb = stagger(0);
  const tIdx = stagger(1);
  const tMid = stagger(2);
  const tRing = stagger(3);
  const tPinky = stagger(4);

  const lerpFinger = (
    a: HandPoseData['index'],
    b: HandPoseData['index'],
    t: number
  ) => ({
    spread: lerp(a.spread, b.spread, t),
    curl: [
      lerp(a.curl[0], b.curl[0], t),
      lerp(a.curl[1], b.curl[1], t),
      lerp(a.curl[2], b.curl[2], t),
    ] as [number, number, number],
  });

  return {
    thumb: {
      abduct: lerp(from.thumb.abduct, to.thumb.abduct, tThumb),
      yaw: lerp(from.thumb.yaw, to.thumb.yaw, tThumb),
      curl: [
        lerp(from.thumb.curl[0], to.thumb.curl[0], tThumb),
        lerp(from.thumb.curl[1], to.thumb.curl[1], tThumb),
        lerp(from.thumb.curl[2], to.thumb.curl[2], tThumb),
      ],
    },
    index: lerpFinger(from.index, to.index, tIdx),
    middle: lerpFinger(from.middle, to.middle, tMid),
    ring: lerpFinger(from.ring, to.ring, tRing),
    pinky: lerpFinger(from.pinky, to.pinky, tPinky),
  };
}
