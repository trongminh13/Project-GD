import * as THREE from 'three';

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

function createGlassMaterial(opacity = 0.28): THREE.MeshStandardMaterial {
  return new THREE.MeshStandardMaterial({
    color: 0xdff4ff,
    transparent: true,
    opacity,
    roughness: 0.08,
    metalness: 0.14,
    depthWrite: false,
  });
}

/**
 * Lọ hóa chất chuẩn mét thật 1:1 (~0.145m cao, r ≈ 0.036m — cầm vừa lòng bàn tay).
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

  const glassMat = createGlassMaterial(0.32);
  const body = new THREE.Mesh(new THREE.CylinderGeometry(0.033, 0.036, 0.088, 22), glassMat);
  body.position.y = 0.044;
  body.castShadow = true;
  group.add(body);

  const shoulder = new THREE.Mesh(new THREE.CylinderGeometry(0.017, 0.033, 0.025, 22), glassMat);
  shoulder.position.y = 0.1;
  group.add(shoulder);

  const neck = new THREE.Mesh(new THREE.CylinderGeometry(0.016, 0.017, 0.02, 18), glassMat);
  neck.position.y = 0.122;
  group.add(neck);

  const cap = new THREE.Mesh(
    new THREE.CylinderGeometry(0.019, 0.019, 0.018, 18),
    new THREE.MeshStandardMaterial({
      color: opts.kind === 'sample' ? 0x334155 : 0x1e293b,
      roughness: 0.45,
      metalness: 0.2,
    })
  );
  cap.position.y = 0.138;
  cap.castShadow = true;
  group.add(cap);

  const spoutAnchor = new THREE.Object3D();
  spoutAnchor.position.set(0, 0.132, 0);
  group.add(spoutAnchor);

  const labelAnchor = new THREE.Object3D();
  labelAnchor.position.set(0, 0.165, 0);
  group.add(labelAnchor);

  const liquidColor = new THREE.Color(opts.color);
  const liquidMat = new THREE.MeshStandardMaterial({
    color: liquidColor,
    roughness: 0.2,
    metalness: 0.04,
    transparent: true,
    opacity: 0.9,
    emissive: liquidColor,
    emissiveIntensity: 0.18,
  });
  const liquidMesh = new THREE.Mesh(new THREE.CylinderGeometry(0.029, 0.032, 0.06, 20), liquidMat);
  liquidMesh.position.y = 0.033;
  group.add(liquidMesh);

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
    liquidMesh,
    haloMesh,
    spoutAnchor,
    labelAnchor,
    gripLocal,
    homePos,
    homeQuat,
    setCapOpen: (open: boolean) => {
      cap.visible = !open;
    },
    setSelected: (selected: boolean) => {
      haloMat.opacity = selected ? 0.85 : 0;
      liquidMat.emissiveIntensity = selected ? 0.45 : 0.18;
    },
    setVisible: (visible: boolean) => {
      group.visible = visible;
      haloMesh.visible = visible;
    },
  };
}

/**
 * Giải phóng toàn bộ geometry và material duy nhất của một lọ (bao gồm `haloMesh`),
 * tránh double-dispose vật liệu dùng chung giữa các phần thủy tinh.
 */
export function disposeBottle(bottle: Pick<InteractiveBottle, 'group' | 'haloMesh'>): void {
  const geometries = new Set<THREE.BufferGeometry>();
  const materials = new Set<THREE.Material>();

  const collect = (obj: THREE.Object3D): void => {
    obj.traverse((node) => {
      const mesh = node as THREE.Mesh;
      if (mesh.geometry) geometries.add(mesh.geometry);
      if (Array.isArray(mesh.material)) {
        for (const m of mesh.material) materials.add(m);
      } else if (mesh.material) {
        materials.add(mesh.material);
      }
    });
  };

  collect(bottle.group);
  collect(bottle.haloMesh);

  for (const geo of geometries) geo.dispose();
  for (const mat of materials) mat.dispose();
}

/**
 * Cốc phản ứng thủy tinh chuẩn mét thật 1:1 (r ≈ 0.062m, cao 0.132m).
 */
export function createTargetBeaker(position: THREE.Vector3): TargetBeaker {
  const group = new THREE.Group();
  group.position.copy(position);

  const glassMat = createGlassMaterial(0.26);
  const outer = new THREE.Mesh(
    new THREE.CylinderGeometry(0.062, 0.056, 0.132, 28, 1, true),
    glassMat
  );
  outer.position.y = 0.066;
  outer.castShadow = true;
  group.add(outer);

  const rim = new THREE.Mesh(
    new THREE.TorusGeometry(0.062, 0.0038, 10, 28),
    createGlassMaterial(0.55)
  );
  rim.rotation.x = Math.PI / 2;
  rim.position.y = 0.132;
  group.add(rim);

  const base = new THREE.Mesh(
    new THREE.CylinderGeometry(0.056, 0.056, 0.005, 24),
    createGlassMaterial(0.45)
  );
  base.position.y = 0.0025;
  group.add(base);

  const labelAnchor = new THREE.Object3D();
  labelAnchor.position.set(0, 0.155, 0);
  group.add(labelAnchor);

  const liquidMat = new THREE.MeshStandardMaterial({
    color: 0x38bdf8,
    roughness: 0.18,
    metalness: 0.06,
    transparent: true,
    opacity: 0.88,
    emissive: 0x0ea5e9,
    emissiveIntensity: 0.15,
  });
  const liquidGeo = new THREE.CylinderGeometry(0.055, 0.052, 0.11, 24);
  const liquidMesh = new THREE.Mesh(liquidGeo, liquidMat);
  liquidMesh.position.y = 0.006;
  liquidMesh.scale.y = 0.001;
  liquidMesh.visible = false;
  group.add(liquidMesh);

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

  const state: TargetBeaker = {
    group,
    hitMesh,
    liquidMesh,
    liquidMat,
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
      liquidMesh.scale.y = 0.001;
      liquidMesh.visible = false;
    },
    update: (dt: number) => {
      const k = Math.min(1, dt * 4.5);
      state.fillLevel += (state.targetFill - state.fillLevel) * k;
      liquidMat.color.lerp(state.targetColor, Math.min(1, dt * 3.2));
      liquidMat.emissive.lerp(state.targetColor, Math.min(1, dt * 2.5));
      if (state.fillLevel > 0.01) {
        liquidMesh.visible = true;
        liquidMesh.scale.y = state.fillLevel;
        liquidMesh.position.y = 0.005 + state.fillLevel * 0.055;
      } else {
        liquidMesh.visible = false;
      }
    },
    setHighlight: (on: boolean) => {
      haloMat.opacity = on ? 0.85 : 0;
    },
  };

  return state;
}
