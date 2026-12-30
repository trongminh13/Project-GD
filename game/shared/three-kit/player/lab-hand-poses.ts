/**
 * lab-hand-poses.ts — Dữ liệu tư thế và bộ giải khớp ngón tay (FK + grip/pinch solver) cho LabHandAdapter.
 */
import * as THREE from 'three';
import type { HandPoseName } from './hand-poses';
import { CHAINS, THUMB, V } from './lab-hand-mesh';

export type LabHandPoseName = 'relaxed' | 'open' | 'grip' | 'pinch' | 'point' | 'fist';
export type LabHandPoseInput = LabHandPoseName | { cylinder: number };
export type LabPoseAngles = number[][];

export const LAB_POSES: Record<Exclude<LabHandPoseName, 'pinch' | 'grip'>, LabPoseAngles> = {
  relaxed: [
    [0, 0.22, 0.34, 0.18],
    [0, 0.3, 0.42, 0.22],
    [0, 0.38, 0.5, 0.26],
    [0, 0.45, 0.56, 0.3],
    [0.12, 0.08, 0.18, 0.15],
  ],
  open: [
    [-0.09, 0.02, 0.03, 0.02],
    [-0.02, 0.02, 0.03, 0.02],
    [0.05, 0.02, 0.03, 0.02],
    [0.14, 0.02, 0.03, 0.02],
    [-0.05, -0.15, 0, 0],
  ],
  point: [
    [0, 0.05, 0.05, 0.03],
    [0, 1.35, 1.6, 0.9],
    [0, 1.4, 1.65, 0.9],
    [0, 1.45, 1.65, 0.9],
    [0.7, 0.35, 0.5, 0.5],
  ],
  fist: [
    [0, 1.35, 1.65, 0.95],
    [0, 1.4, 1.7, 0.95],
    [0, 1.45, 1.7, 0.95],
    [0, 1.5, 1.7, 0.95],
    [0.75, 0.35, 0.55, 0.6],
  ],
};

export function jointQuats(chain: number, pose: number[], m: number): THREE.Quaternion[] {
  const c = CHAINS[chain];
  const dir = (j: number) => {
    const d = c.joints[j + 1].clone().sub(c.joints[j]);
    d.x *= m;
    return d.normalize();
  };
  const toward = (from: THREE.Vector3, to: THREE.Vector3) =>
    new THREE.Vector3().crossVectors(from, to).normalize();
  const rot = (axis: THREE.Vector3, a: number) => new THREE.Quaternion().setFromAxisAngle(axis, a);
  const down = V(0, -1, 0);
  if (chain !== THUMB) {
    const q = [1, 2, 3].map((j) => rot(toward(dir(j), down), pose[j]));
    q[0].premultiply(rot(V(0, 1, 0), -pose[0] * m));
    return q;
  }
  const palmSide = V(0.75 * m, -0.66, 0);
  const q0 = rot(toward(dir(1), down), pose[0]).multiply(rot(toward(dir(1), V(m, 0, 0)), pose[1]));
  return [q0, rot(toward(dir(2), palmSide), pose[2]), rot(toward(dir(3), palmSide), pose[3])];
}

export function fk(chain: number, pose: number[]): THREE.Vector3[] {
  const c = CHAINS[chain];
  const qs = jointQuats(chain, pose, 1);
  const out = [c.joints[1].clone()];
  const acc = new THREE.Quaternion();
  for (let j = 1; j <= 3; j++) {
    acc.multiply(qs[j - 1]);
    out.push(out[j - 1].clone().add(c.joints[j + 1].clone().sub(c.joints[j]).applyQuaternion(acc)));
  }
  return out;
}

const range = (a: number, b: number, step: number) =>
  Array.from({ length: Math.round((b - a) / step) + 1 }, (_, i) => a + i * step);

function searchThumb(cost: (pts: THREE.Vector3[]) => number): number[] {
  let best: number[] = [0, 0, 0, 0];
  let score = 1e9;
  for (const a of range(-0.1, 1.2, 0.1)) {
    for (const b of range(-0.4, 0.8, 0.1)) {
      for (const c of range(0, 1, 0.2)) {
        for (const d of range(0, 0.8, 0.2)) {
          const s = cost(fk(THUMB, [a, b, c, d])) + 0.004 * (a * a + b * b + c * c + d * d);
          if (s < score) {
            score = s;
            best = [a, b, c, d];
          }
        }
      }
    }
  }
  return best;
}

const gripCache = new Map<number, LabPoseAngles>();
export const gripCenter = (r: number): THREE.Vector3 => V(0, -(r + 0.13), -0.78);

export function gripPose(r: number): LabPoseAngles {
  const key = Math.round(r * 100) / 100;
  const hit = gripCache.get(key);
  if (hit) return hit;
  const cen = gripCenter(key);
  const gap = (p: THREE.Vector3) => Math.hypot(p.y - cen.y, p.z - cen.z) - key;
  const pose: LabPoseAngles = [0, 1, 2, 3].map((i) => {
    const q = [0, 0, 0, 0];
    const rad = CHAINS[i].radii;
    for (let j = 1; j <= 3; j++) {
      for (let a = 0; a < (j === 1 ? 1.45 : j === 2 ? 1.75 : 1.2); a += 0.03) {
        q[j] = a;
        const pts = fk(i, q);
        let touch = false;
        for (let s = j - 1; s < 3; s++) {
          for (const t of [0.35, 0.7, 1]) {
            if (gap(pts[s].clone().lerp(pts[s + 1], t)) < rad[s + 1] * 0.82) touch = true;
          }
        }
        if (touch) {
          q[j] = Math.max(0, a - 0.03);
          break;
        }
      }
    }
    return q;
  });
  pose.push(
    searchThumb((pts) => {
      const tip = pts[3];
      return (
        (gap(tip) - 0.075) ** 2 * 6 +
        (gap(pts[2]) - 0.1) ** 2 * 2 +
        Math.max(0, cen.z + key * 0.3 - tip.z) ** 2 * 3 +
        Math.max(0, tip.y - cen.y) ** 2 * 2 +
        Math.max(0, -gap(pts[1]) + 0.08) ** 2 * 8 +
        (tip.x + 0.35) ** 2 * 0.3
      );
    })
  );
  gripCache.set(key, pose);
  return pose;
}

let pinchCache: LabPoseAngles | null = null;
export function pinchPose(): LabPoseAngles {
  if (pinchCache) return pinchCache;
  const index = [0, 0.6, 0.65, 0.35];
  const tip = fk(0, index)[3];
  const thumb = searchThumb((pts) => (pts[3].distanceTo(tip) - 0.14) ** 2 * 8);
  pinchCache = [index, [0, 0.3, 0.4, 0.22], [0.03, 0.36, 0.5, 0.26], [0.08, 0.44, 0.58, 0.3], thumb];
  return pinchCache;
}

export function mapPoseName(name: HandPoseName): LabHandPoseInput {
  if (name === 'power') return { cylinder: 0.36 };
  if (name === 'tripod') return 'pinch';
  return name;
}
