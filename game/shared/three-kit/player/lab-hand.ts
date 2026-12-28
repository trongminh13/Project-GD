/**
 * lab-hand.ts — Bàn tay SDF + Surface Nets liền mạch (từ prototype lab-hands.ts).
 * Đơn vị nội bộ: 1 ≈ 10 cm. `LabHandAdapter` chuyển đổi sang chuẩn mét thật của `three-kit`
 * bằng `scale = 0.1` và phép xoay thuần `Euler(90°, 0°, 180°, 'XYZ')` (`det = +1`).
 * Tay trái lật hình học thật (`m = -1`), KHÔNG dùng `scale.x = -1`.
 */
import * as THREE from 'three';
import type { HandSide } from './hand';
import type { HandPoseName } from './hand-poses';

export type LabHandPoseName = 'relaxed' | 'open' | 'grip' | 'pinch' | 'point' | 'fist';
export type LabHandPoseInput = LabHandPoseName | { cylinder: number };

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
  update(dt: number): void;
  dispose(): void;
}

export const LAB_TO_THREEKIT_QUAT = new THREE.Quaternion().setFromEuler(
  new THREE.Euler(Math.PI / 2, 0, Math.PI, 'XYZ')
);
const LAB_SCALE = 0.1;

const V = (x: number, y: number, z: number) => new THREE.Vector3(x, y, z);

/* ---------- Giải phẫu (tay phải) ---------- */
interface Chain {
  joints: THREE.Vector3[];
  radii: number[];
}

function finger(x: number, kz: number, fan: number, len: number[], r: number): Chain {
  const joints = [V(x * 0.45, 0, -0.06), V(x, 0.015, kz)];
  let p = joints[1];
  for (const l of len) {
    p = p.clone().add(V(Math.sin(fan) * l, -0.012, -Math.cos(fan) * l));
    joints.push(p);
  }
  return { joints, radii: [0.14, r * 1.1, r * 0.96, r * 0.86, r * 0.76] };
}

export const LAB_HAND_CHAINS: ReadonlyArray<Readonly<{ joints: readonly THREE.Vector3[]; radii: readonly number[] }>> = [
  finger(-0.285, -0.87, -0.055, [0.41, 0.26, 0.22], 0.098),
  finger(-0.085, -0.91, 0.0, [0.46, 0.29, 0.23], 0.101),
  finger(0.115, -0.86, 0.05, [0.43, 0.27, 0.22], 0.095),
  finger(0.3, -0.77, 0.12, [0.33, 0.21, 0.2], 0.083),
  {
    joints: [
      V(-0.13, -0.02, -0.02),
      V(-0.27, -0.06, -0.22),
      V(-0.52, -0.11, -0.53),
      V(-0.64, -0.13, -0.77),
      V(-0.7, -0.14, -0.97),
    ],
    radii: [0.17, 0.175, 0.128, 0.108, 0.084],
  },
];
const CHAINS = LAB_HAND_CHAINS as readonly Chain[];
const THUMB = 4;

/** AABB có đủ lề an toàn cho cả đầu ngón giữa (-1.967) lẫn đuôi cẳng tay (+1.59) ở h ≤ 0.036. */
export const LAB_HAND_BOUNDS = {
  min: V(-0.95, -0.52, -2.14),
  max: V(0.72, 0.48, 1.72),
} as const;

/* ---------- Trường khoảng cách (SDF) ---------- */
function capsule(
  p: THREE.Vector3,
  a: THREE.Vector3,
  b: THREE.Vector3,
  ra: number,
  rb: number,
  flat: number
): number {
  const abx = b.x - a.x;
  const aby = b.y - a.y;
  const abz = b.z - a.z;
  let t =
    ((p.x - a.x) * abx + (p.y - a.y) * aby + (p.z - a.z) * abz) /
    (abx * abx + aby * aby + abz * abz);
  t = t < 0 ? 0 : t > 1 ? 1 : t;
  const dx = p.x - a.x - abx * t;
  const dy = (p.y - a.y - aby * t) * flat;
  const dz = p.z - a.z - abz * t;
  return (Math.sqrt(dx * dx + dy * dy + dz * dz) - ra - (rb - ra) * t) / Math.sqrt(flat);
}

const smin = (a: number, b: number, k: number): number => {
  const h = Math.max(k - Math.abs(a - b), 0) / k;
  return Math.min(a, b) - h * h * k * 0.25;
};

const PALM_A = V(0, 0, 0.02);
const PALM_B = V(0, -0.005, 0.55);
const PALM_C = V(0.01, -0.02, 1.25);
const HEEL_A = V(0.2, -0.05, -0.1);
const HEEL_B = V(0.31, -0.04, -0.55);

function sdf(p: THREE.Vector3): number {
  let palm = smin(
    capsule(p, PALM_A, PALM_B, 0.25, 0.29, 1.3),
    capsule(p, PALM_B, PALM_C, 0.29, 0.34, 1.18),
    0.1
  );
  for (let i = 0; i < 4; i++) {
    palm = smin(
      palm,
      capsule(p, CHAINS[i].joints[0], CHAINS[i].joints[1], 0.15, CHAINS[i].radii[1] * 1.04, 1.45),
      0.11
    );
  }
  palm = smin(palm, capsule(p, HEEL_A, HEEL_B, 0.15, 0.09, 1.2), 0.12);
  palm = smin(palm, capsule(p, CHAINS[THUMB].joints[0], CHAINS[THUMB].joints[2], 0.18, 0.12, 1.25), 0.2);

  let d = palm;
  CHAINS.forEach((c, i) => {
    let f = 1e9;
    for (let j = 1; j < 4; j++) {
      f = smin(f, capsule(p, c.joints[j], c.joints[j + 1], c.radii[j], c.radii[j + 1], 1.08), 0.018);
      if (j > 1) {
        f = smin(f, p.distanceTo(c.joints[j]) - c.radii[j] * 0.985, 0.05);
      }
    }
    d = Math.min(d, smin(palm, f, i === THUMB ? 0.09 : 0.055));
  });
  return d;
}

/* ---------- Surface nets ---------- */
function polygonize(voxelStep: number) {
  const h = voxelStep;
  const min = LAB_HAND_BOUNDS.min;
  const max = LAB_HAND_BOUNDS.max;
  const nx = Math.ceil((max.x - min.x) / h) + 1;
  const ny = Math.ceil((max.y - min.y) / h) + 1;
  const nz = Math.ceil((max.z - min.z) / h) + 1;
  const val = new Float32Array(nx * ny * nz);
  const p = new THREE.Vector3();
  const id = (x: number, y: number, z: number) => x + nx * (y + ny * z);

  for (let z = 0; z < nz; z++) {
    for (let y = 0; y < ny; y++) {
      for (let x = 0; x < nx; x++) {
        val[id(x, y, z)] = sdf(p.set(min.x + x * h, min.y + y * h, min.z + z * h));
      }
    }
  }

  const cell = new Int32Array(nx * ny * nz).fill(-1);
  const pos: number[] = [];
  const edges: [number, number][] = [
    [0, 1], [2, 3], [4, 5], [6, 7],
    [0, 2], [1, 3], [4, 6], [5, 7],
    [0, 4], [1, 5], [2, 6], [3, 7],
  ];
  const c = new Array<number>(8);

  for (let z = 0; z < nz - 1; z++) {
    for (let y = 0; y < ny - 1; y++) {
      for (let x = 0; x < nx - 1; x++) {
        let mask = 0;
        for (let i = 0; i < 8; i++) {
          c[i] = val[id(x + (i & 1), y + ((i >> 1) & 1), z + (i >> 2))];
          if (c[i] < 0) mask |= 1 << i;
        }
        if (mask === 0 || mask === 255) continue;
        let sx = 0;
        let sy = 0;
        let sz = 0;
        let n = 0;
        for (const [a, b] of edges) {
          if ((c[a] < 0) === (c[b] < 0)) continue;
          const t = c[a] / (c[a] - c[b]);
          sx += (a & 1) + ((b & 1) - (a & 1)) * t;
          sy += ((a >> 1) & 1) + (((b >> 1) & 1) - ((a >> 1) & 1)) * t;
          sz += (a >> 2) + ((b >> 2) - (a >> 2)) * t;
          n++;
        }
        cell[id(x, y, z)] = pos.length / 3;
        pos.push(min.x + (x + sx / n) * h, min.y + (y + sy / n) * h, min.z + (z + sz / n) * h);
      }
    }
  }

  const index: number[] = [];
  const dims = [nx, ny, nz];
  for (let z = 1; z < nz - 1; z++) {
    for (let y = 1; y < ny - 1; y++) {
      for (let x = 1; x < nx - 1; x++) {
        const inside = val[id(x, y, z)] < 0;
        for (let axis = 0; axis < 3; axis++) {
          const q = [x, y, z];
          q[axis]++;
          if (q[axis] >= dims[axis]) continue;
          if (inside === val[id(q[0], q[1], q[2])] < 0) continue;
          const u = (axis + 1) % 3;
          const w = (axis + 2) % 3;
          const at = (du: number, dw: number) => {
            const r = [x, y, z];
            r[u] -= du;
            r[w] -= dw;
            return cell[id(r[0], r[1], r[2])];
          };
          const a = at(1, 1);
          const b = at(0, 1);
          const cc = at(0, 0);
          const d = at(1, 0);
          if (a < 0 || b < 0 || cc < 0 || d < 0) continue;
          if (inside) index.push(a, b, cc, a, cc, d);
          else index.push(a, cc, b, a, d, cc);
        }
      }
    }
  }

  const nor: number[] = [];
  const e = 0.012;
  const n = new THREE.Vector3();
  const q = new THREE.Vector3();
  const grad = (x: number, y: number, z: number) =>
    n
      .set(
        sdf(q.set(x + e, y, z)) - sdf(q.set(x - e, y, z)),
        sdf(q.set(x, y + e, z)) - sdf(q.set(x, y - e, z)),
        sdf(q.set(x, y, z + e)) - sdf(q.set(x, y, z - e))
      )
      .normalize();

  for (let i = 0; i < pos.length; i += 3) {
    grad(pos[i], pos[i + 1], pos[i + 2]);
    nor.push(n.x, n.y, n.z);
  }
  return { pos, nor, index };
}

/* ---------- Trọng số xương + màu da ---------- */
const boneOf = (chain: number, j: number) => 2 + chain * 3 + j;

function nearest(p: THREE.Vector3) {
  const px = p.x;
  const py = p.y;
  const pz = p.z;
  let bestD = 1e9;
  let bestChain = 0;
  let bestS = 0;
  for (let i = 0; i < CHAINS.length; i++) {
    const c = CHAINS[i];
    const j0 = c.joints[0];
    const j1 = c.joints[1];
    let acc = -Math.hypot(j1.x - j0.x, j1.y - j0.y, j1.z - j0.z);
    for (let j = 0; j < 4; j++) {
      const a = c.joints[j];
      const b = c.joints[j + 1];
      const abx = b.x - a.x;
      const aby = b.y - a.y;
      const abz = b.z - a.z;
      const lenSq = abx * abx + aby * aby + abz * abz;
      const len = Math.sqrt(lenSq);
      let t = ((px - a.x) * abx + (py - a.y) * aby + (pz - a.z) * abz) / lenSq;
      if (t < 0) t = 0;
      else if (t > 1) t = 1;
      const dx = px - (a.x + abx * t);
      const dy = py - (a.y + aby * t);
      const dz = pz - (a.z + abz * t);
      const r = c.radii[j] + (c.radii[j + 1] - c.radii[j]) * t;
      const d = Math.sqrt(dx * dx + dy * dy + dz * dz) - r;
      if (d < bestD) {
        bestD = d;
        bestChain = i;
        bestS = acc + t * len;
      }
      acc += len;
    }
  }
  return { d: bestD, chain: bestChain, s: bestS };
}

const noise = (x: number, y: number, z: number) => {
  const s = Math.sin(x * 12.9898 + y * 78.233 + z * 37.719) * 43758.5453;
  return s - Math.floor(s);
};

function vnoise(p: THREE.Vector3, f: number) {
  const x = p.x * f;
  const y = p.y * f;
  const z = p.z * f;
  const X = Math.floor(x);
  const Y = Math.floor(y);
  const Z = Math.floor(z);
  const s = (t: number) => t * t * (3 - 2 * t);
  const u = s(x - X);
  const v = s(y - Y);
  const w = s(z - Z);
  const L = THREE.MathUtils.lerp;
  const q = (i: number, j: number, k: number) => noise(X + i, Y + j, Z + k);
  return L(
    L(L(q(0, 0, 0), q(1, 0, 0), u), L(q(0, 1, 0), q(1, 1, 0), u), v),
    L(L(q(0, 0, 1), q(1, 0, 1), u), L(q(0, 1, 1), q(1, 1, 1), u), v),
    w
  );
}

const GLOVE_Z = 0.2;
type CachedMeshData = ReturnType<typeof buildMeshData>;
const meshCache = new Map<string, CachedMeshData>();

function buildMeshData(tone: THREE.ColorRepresentation, voxelStep: number) {
  const { pos, nor, index } = polygonize(voxelStep);
  const skinIndex: number[] = [];
  const skinWeight: number[] = [];
  const color: number[] = [];
  const base = new THREE.Color(tone);
  const red = new THREE.Color(0xc4695c);
  const pale = new THREE.Color(0xefc3a6);
  const shade = new THREE.Color(0x8f5543);
  const p = new THREE.Vector3();
  const col = new THREE.Color();
  const soft = (s: number, at: number, w: number) => THREE.MathUtils.smoothstep(s, at - w, at + w);

  for (let i = 0; i < pos.length; i += 3) {
    p.set(pos[i], pos[i + 1], pos[i + 2]);
    const { chain, s, d } = nearest(p);
    const c = CHAINS[chain];
    const l1 = c.joints[1].distanceTo(c.joints[2]);
    const l2 = c.joints[2].distanceTo(c.joints[3]);
    const l3 = c.joints[3].distanceTo(c.joints[4]);
    const meta = c.joints[0].distanceTo(c.joints[1]);
    const cuts = chain === THUMB ? [-meta, 0, l1] : [0, l1, l1 + l2];
    const t0 = soft(s, cuts[0], chain === THUMB ? 0.12 : 0.09);
    const t1 = soft(s, cuts[1], 0.06);
    const t2 = soft(s, cuts[2], 0.05);

    let w: [number, number][];
    if ((p.z > -0.12 && d > -0.02 && chain !== THUMB) || p.z > 0.08) {
      const k = soft(p.z, 0.3, 0.28);
      w = [
        [1, 1 - k],
        [0, k],
      ];
    } else {
      w = [
        [1, 1 - t0],
        [boneOf(chain, 0), t0 * (1 - t1)],
        [boneOf(chain, 1), t1 * (1 - t2)],
        [boneOf(chain, 2), t2],
      ];
    }
    w = w
      .filter((x) => x[1] > 0.001)
      .sort((a, b) => b[1] - a[1])
      .slice(0, 4);
    const sum = w.reduce((a, x) => a + x[1], 0);
    for (let k = 0; k < 4; k++) {
      skinIndex.push(w[k]?.[0] ?? 0);
      skinWeight.push((w[k]?.[1] ?? 0) / sum);
    }

    const ny = nor[i + 1];
    col.copy(base);
    col.lerp(pale, THREE.MathUtils.smoothstep(-ny, 0.2, 0.9) * (p.z < 0.3 ? 0.55 : 0.25));
    if (p.z < -0.15) {
      const bump = (at: number, wd: number) => Math.exp(-(((s - at) / wd) ** 2));
      const joint = bump(cuts[1], 0.07) + bump(cuts[2], 0.05) + (chain === THUMB ? 0 : bump(0, 0.08));
      const tip = THREE.MathUtils.smoothstep(
        s,
        l1 + l2 + l3 * (chain === THUMB ? -0.4 : 0.35),
        l1 + l2 + l3
      );
      col.lerp(red, THREE.MathUtils.clamp(joint * (ny > 0 ? 0.34 : 0.14) + tip * 0.3, 0, 0.5));
      const crease = bump(cuts[1] - 0.012, 0.011) + bump(cuts[1] + 0.022, 0.009) + bump(cuts[2], 0.01);
      if (chain !== THUMB || s > 0) col.lerp(shade, Math.min(crease, 1) * (ny < 0 ? 0.45 : 0.22));
    }
    // Giảm tần số noise màu da để tránh rỗ hạt Nyquist trên cẳng tay trần
    col.lerp(red, Math.max(0, vnoise(p, 7) - 0.52) * 0.16);
    col.lerp(shade, Math.max(0, vnoise(p, 23) - 0.58) * 0.08);
    color.push(col.r, col.g, col.b);
  }
  return { pos, nor, index, skinIndex, skinWeight, color };
}

function buildGeometry(side: HandSide, tone: THREE.ColorRepresentation, voxelStep: number) {
  const toneHex = new THREE.Color(tone).getHexString();
  const key = `${voxelStep.toFixed(3)}:${toneHex}`;
  let data = meshCache.get(key);
  if (!data) {
    data = buildMeshData(tone, voxelStep);
    meshCache.set(key, data);
  }

  const m = side === 'right' ? 1 : -1;
  const g = new THREE.BufferGeometry();
  const posArr = new Float32Array(data.pos.length);
  const norArr = new Float32Array(data.nor.length);
  for (let i = 0; i < data.pos.length; i += 3) {
    posArr[i] = data.pos[i] * m;
    posArr[i + 1] = data.pos[i + 1];
    posArr[i + 2] = data.pos[i + 2];
    norArr[i] = data.nor[i] * m;
    norArr[i + 1] = data.nor[i + 1];
    norArr[i + 2] = data.nor[i + 2];
  }
  g.setAttribute('position', new THREE.BufferAttribute(posArr, 3));
  g.setAttribute('normal', new THREE.BufferAttribute(norArr, 3));
  g.setAttribute('color', new THREE.BufferAttribute(new Float32Array(data.color), 3));
  g.setAttribute('skinIndex', new THREE.BufferAttribute(new Uint16Array(data.skinIndex), 4));
  g.setAttribute('skinWeight', new THREE.BufferAttribute(new Float32Array(data.skinWeight), 4));

  const idx = data.index.slice();
  if (m < 0) {
    for (let i = 0; i < idx.length; i += 3) {
      [idx[i + 1], idx[i + 2]] = [idx[i + 2], idx[i + 1]];
    }
  }
  const hand: number[] = [];
  const arm: number[] = [];
  for (let i = 0; i < idx.length; i += 3) {
    const z =
      (data.pos[idx[i] * 3 + 2] + data.pos[idx[i + 1] * 3 + 2] + data.pos[idx[i + 2] * 3 + 2]) / 3;
    (z < GLOVE_Z ? hand : arm).push(idx[i], idx[i + 1], idx[i + 2]);
  }
  g.setIndex(hand.concat(arm));
  g.addGroup(0, hand.length, 0);
  g.addGroup(hand.length, arm.length, 1);
  return g;
}

function createSkinMaterial() {
  const m = new THREE.MeshPhysicalMaterial({
    vertexColors: true,
    roughness: 0.52,
    clearcoat: 0.12,
    clearcoatRoughness: 0.45,
    sheen: 0.35,
    sheenColor: new THREE.Color(0xffb59a),
    sheenRoughness: 0.5,
  });
  const uniforms = { uPore: { value: 1 } };
  m.userData.uniforms = uniforms;
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, uniforms);
    s.vertexShader =
      'varying vec3 vRest;\n' +
      s.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\n vRest = position;');
    s.fragmentShader =
      `varying vec3 vRest; uniform float uPore;
      float h3(vec3 p){ return fract(sin(dot(p, vec3(12.99,78.23,37.72)))*43758.55); }
      float n3(vec3 p){ vec3 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
        return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x), mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x), f.y),
                   mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x), mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x), f.y), f.z); }
      ` +
      s.fragmentShader
        .replace(
          '#include <normal_fragment_maps>',
          `#include <normal_fragment_maps>
        float hgt = n3(vRest*12.0) * 0.00035 * uPore;
        vec3 sx = dFdx(-vViewPosition), sy = dFdy(-vViewPosition);
        vec3 r1 = cross(sy, normal), r2 = cross(normal, sx); float det = dot(sx, r1);
        normal = normalize(abs(det)*normal - sign(det)*(dFdx(hgt)*r1 + dFdy(hgt)*r2));`
        )
        .replace(
          '#include <emissivemap_fragment>',
          `#include <emissivemap_fragment>
        totalEmissiveRadiance += vec3(0.14,0.032,0.015) * pow(1.0 - abs(dot(normalize(vNormal), normalize(vViewPosition))), 2.0) * uPore;`
        );
  };
  return m;
}

/* ---------- Tư thế ---------- */
type Pose = number[][];
const POSES: Record<Exclude<LabHandPoseName, 'pinch' | 'grip'>, Pose> = {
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

function jointQuats(chain: number, pose: number[], m: number) {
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

function fk(chain: number, pose: number[]) {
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

function searchThumb(cost: (pts: THREE.Vector3[]) => number) {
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

const gripCache = new Map<number, Pose>();
const gripCenter = (r: number) => V(0, -(r + 0.13), -0.78);

function gripPose(r: number): Pose {
  const key = Math.round(r * 100) / 100;
  const hit = gripCache.get(key);
  if (hit) return hit;
  const cen = gripCenter(key);
  const gap = (p: THREE.Vector3) => Math.hypot(p.y - cen.y, p.z - cen.z) - key;
  const pose: Pose = [0, 1, 2, 3].map((i) => {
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

let pinchCache: Pose | null = null;
function pinchPose(): Pose {
  if (pinchCache) return pinchCache;
  const index = [0, 0.6, 0.65, 0.35];
  const tip = fk(0, index)[3];
  const thumb = searchThumb((pts) => (pts[3].distanceTo(tip) - 0.14) ** 2 * 8);
  pinchCache = [index, [0, 0.3, 0.4, 0.22], [0.03, 0.36, 0.5, 0.26], [0.08, 0.44, 0.58, 0.3], thumb];
  return pinchCache;
}

function mapPoseName(name: HandPoseName): LabHandPoseInput {
  if (name === 'power') return { cylinder: 0.36 };
  if (name === 'tripod') return 'pinch';
  return name;
}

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

  private targetPose: Pose = POSES.relaxed;
  private currentPose: Pose = POSES.relaxed.map((f) => f.slice());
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
    this.forearm.position.set(0, 0, 0.75);
    this.wrist.position.set(0, 0, -0.75);
    this.forearm.add(this.wrist);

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

    this.skin = createSkinMaterial();
    this.armSkin = createSkinMaterial();
    const geom = buildGeometry(side, opts.skinTone ?? 0xdca283, voxelStep);
    this.mesh = new THREE.SkinnedMesh(geom, [this.skin, this.armSkin]);
    this.mesh.castShadow = true;
    this.mesh.receiveShadow = true;
    this.mesh.frustumCulled = false;
    this.mesh.add(this.forearm);
    this.mesh.updateMatrixWorld(true);
    this.mesh.bind(new THREE.Skeleton(this.bones));
    this.inner.add(this.mesh);

    // Cổ găng nitrile xanh
    this.cuffMat = new THREE.MeshPhysicalMaterial({
      color: 0x3b78d8,
      roughness: 0.3,
      clearcoat: 0.6,
    });
    this.cuff = new THREE.Mesh(new THREE.TorusGeometry(0.266, 0.022, 12, 72), this.cuffMat);
    this.cuff.scale.set(1.0, 0.785, 1.8);
    this.cuff.position.set(0, -0.003, GLOVE_Z - 0.75);
    this.cuff.visible = false;
    this.forearm.add(this.cuff);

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
      sleeve.position.set(0, -0.015, 0.17);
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
    this.setGloves(Boolean(opts.gloves));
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
      this.targetPose = POSES[pose];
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
