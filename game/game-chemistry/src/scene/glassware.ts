import * as THREE from 'three';
import { createBeaker, createSampleBottle } from './lab-props';

export interface InteractiveBottle {
  id: string;
  kind: 'sample' | 'reagent';
  label: string;
  formula: string;
  color: string;
  group: THREE.Group;
  hitMesh: THREE.Mesh;
  liquidMesh: THREE.Mesh;
  /** Halo cố định trên mặt bàn (KHÔNG phải con của `group` nên không bay theo lọ khi cầm) */
  haloMesh: THREE.Mesh;
  spoutAnchor: THREE.Object3D;
  labelAnchor: THREE.Object3D;
  gripLocal: THREE.Vector3;
  homePos: THREE.Vector3;
  homeQuat: THREE.Quaternion;
  setCapOpen: (open: boolean) => void;
  setLiquidColor: (hexColor: string) => void;
  setSelected: (selected: boolean) => void;
  setVisible: (visible: boolean) => void;
}

export interface TargetBeaker {
  group: THREE.Group;
  hitMesh: THREE.Mesh;
  liquidMesh: THREE.Mesh;
  liquidMat: THREE.MeshStandardMaterial;
  haloMesh: THREE.Mesh;
  labelAnchor: THREE.Object3D;
  fillLevel: number;
  targetFill: number;
  targetColor: THREE.Color;
  setLiquid: (level: number, hexColor: string) => void;
  resetLiquid: () => void;
  update: (dt: number) => void;
  setHighlight: (on: boolean) => void;
}

/** `lab-props.ts` dùng đơn vị `1 ≈ 10cm` → scale 0.10 giữ `R = 0.036m` khớp tay `side-grasp`. */
const BOTTLE_SCALE = 0.1;
/** `createBeaker` R=0.48, H=1.05 → scale 0.125 cho `R = 0.060m`, `H = 0.131m`. */
const BEAKER_SCALE = 0.125;

/**
 * Lọ hóa chất chuẩn mét thật 1:1 (~0.132m cao, r = 0.036m — cầm vừa lòng bàn tay).
 */
export function createBottle(opts: {
  id: string;
  kind: 'sample' | 'reagent';
  label: string;
  formula: string;
  color: string;
  position: THREE.Vector3;
}): InteractiveBottle {
  const group = new THREE.Group();
  group.position.copy(opts.position);

  const prop = createSampleBottle({
    title: opts.kind === 'sample' ? 'MẪU X' : opts.label,
    sub: opts.kind === 'sample' ? 'Chưa xác định' : opts.formula,
    color: opts.color,
    level: 0.72,
  });
  prop.group.scale.setScalar(BOTTLE_SCALE);
  group.add(prop.group);

  const liquidColor = new THREE.Color(opts.color);
  prop.liquidMat.emissive.copy(liquidColor);
  prop.liquidMat.emissiveIntensity = 0.14;
  prop.liquidTopMat.emissive.copy(liquidColor);
  prop.liquidTopMat.emissiveIntensity = 0.14;

  const spoutAnchor = new THREE.Object3D();
  spoutAnchor.position.set(0, 0.132, 0);
  group.add(spoutAnchor);

  const labelAnchor = new THREE.Object3D();
  labelAnchor.position.set(0, 0.165, 0);
  group.add(labelAnchor);

  // Vòng halo nằm riêng trên mặt bàn (scene add riêng)
  const haloMat = new THREE.MeshBasicMaterial({
    color: 0x5eead4,
    transparent: true,
    opacity: 0,
    side: THREE.DoubleSide,
  });
  const haloMesh = new THREE.Mesh(new THREE.RingGeometry(0.042, 0.052, 28), haloMat);
  haloMesh.rotation.x = -Math.PI / 2;
  haloMesh.position.set(opts.position.x, opts.position.y + 0.003, opts.position.z);

  // Hitbox rộng hơn chút cho cảm ứng dễ bấm trên mobile
  const hitMesh = new THREE.Mesh(
    new THREE.CylinderGeometry(0.052, 0.052, 0.165, 12),
    new THREE.MeshBasicMaterial({ visible: false })
  );
  hitMesh.position.y = 0.082;
  hitMesh.userData = { interactType: 'bottle', id: opts.id, kind: opts.kind };
  group.add(hitMesh);

  const homePos = opts.position.clone();
  const homeQuat = group.quaternion.clone();
  const gripLocal = new THREE.Vector3(0, 0.056, 0);

  return {
    id: opts.id,
    kind: opts.kind,
    label: opts.label,
    formula: opts.formula,
    color: opts.color,
    group,
    hitMesh,
    liquidMesh: prop.liquidBody,
    haloMesh,
    spoutAnchor,
    labelAnchor,
    gripLocal,
    homePos,
    homeQuat,
    setCapOpen: (open: boolean) => {
      prop.setOpen(open);
    },
    setLiquidColor: (hexColor: string) => {
      prop.setLiquidColor(hexColor);
      prop.liquidMat.emissive.set(hexColor);
      prop.liquidTopMat.emissive.set(hexColor);
    },
    setSelected: (selected: boolean) => {
      haloMat.opacity = selected ? 0.85 : 0;
      const intensity = selected ? 0.42 : 0.14;
      prop.liquidMat.emissiveIntensity = intensity;
      prop.liquidTopMat.emissiveIntensity = intensity;
    },
    setVisible: (visible: boolean) => {
      group.visible = visible;
      haloMesh.visible = visible;
    },
  };
}

/**
 * Giải phóng toàn bộ geometry, material và CanvasTexture (`map`) duy nhất của một lọ
 * (bao gồm `haloMesh`), tránh double-dispose vật liệu dùng chung giữa các phần thủy tinh.
 */
export function disposeBottle(bottle: Pick<InteractiveBottle, 'group' | 'haloMesh'>): void {
  const geometries = new Set<THREE.BufferGeometry>();
  const materials = new Set<THREE.Material>();
  const textures = new Set<THREE.Texture>();

  const collect = (obj: THREE.Object3D): void => {
    obj.traverse((node) => {
      const mesh = node as THREE.Mesh;
      if (mesh.geometry) geometries.add(mesh.geometry);
      const list = Array.isArray(mesh.material)
        ? mesh.material
        : mesh.material
          ? [mesh.material]
          : [];
      for (const m of list) {
        materials.add(m);
        const map = (m as THREE.MeshStandardMaterial).map;
        if (map) textures.add(map);
      }
    });
  };

  collect(bottle.group);
  collect(bottle.haloMesh);

  for (const geo of geometries) geo.dispose();
  for (const tex of textures) tex.dispose();
  for (const mat of materials) mat.dispose();
}

/**
 * Cốc phản ứng thủy tinh chuẩn mét thật 1:1 (r ≈ 0.060m, cao ≈ 0.131m).
 */
export function createTargetBeaker(position: THREE.Vector3): TargetBeaker {
  const group = new THREE.Group();
  group.position.copy(position);

  const prop = createBeaker({ color: 0x38bdf8, level: 0, withEffects: false });
  prop.group.scale.setScalar(BEAKER_SCALE);
  group.add(prop.group);

  const labelAnchor = new THREE.Object3D();
  labelAnchor.position.set(0, 0.155, 0);
  group.add(labelAnchor);

  const haloMat = new THREE.MeshBasicMaterial({
    color: 0x38bdf8,
    transparent: true,
    opacity: 0,
    side: THREE.DoubleSide,
  });
  const haloMesh = new THREE.Mesh(new THREE.RingGeometry(0.068, 0.082, 32), haloMat);
  haloMesh.rotation.x = -Math.PI / 2;
  haloMesh.position.y = 0.003;
  group.add(haloMesh);

  const hitMesh = new THREE.Mesh(
    new THREE.CylinderGeometry(0.082, 0.082, 0.16, 12),
    new THREE.MeshBasicMaterial({ visible: false })
  );
  hitMesh.position.y = 0.08;
  hitMesh.userData = { interactType: 'beaker', id: 'target_beaker' };
  group.add(hitMesh);

  const currentColor = new THREE.Color(0x38bdf8);

  const state: TargetBeaker = {
    group,
    hitMesh,
    liquidMesh: prop.liquidBody,
    liquidMat: prop.liquidMat,
    haloMesh,
    labelAnchor,
    fillLevel: 0,
    targetFill: 0,
    targetColor: new THREE.Color(0x38bdf8),
    setLiquid: (level: number, hexColor: string) => {
      state.targetFill = Math.max(0, Math.min(0.85, level));
      state.targetColor.set(hexColor);
    },
    resetLiquid: () => {
      state.targetFill = 0;
      state.fillLevel = 0;
      prop.setLiquid(0);
    },
    update: (dt: number) => {
      const k = Math.min(1, dt * 4.5);
      state.fillLevel += (state.targetFill - state.fillLevel) * k;
      currentColor.lerp(state.targetColor, Math.min(1, dt * 3.2));
      prop.setLiquidColor(currentColor);
      prop.liquidMat.emissive.lerp(state.targetColor, Math.min(1, dt * 2.5));
      prop.liquidMat.emissiveIntensity = state.fillLevel > 0.01 ? 0.12 : 0;
      prop.liquidTopMat.emissive.copy(prop.liquidMat.emissive);
      prop.liquidTopMat.emissiveIntensity = prop.liquidMat.emissiveIntensity;
      prop.setLiquid(state.fillLevel);
    },
    setHighlight: (on: boolean) => {
      haloMat.opacity = on ? 0.85 : 0;
    },
  };

  return state;
}
