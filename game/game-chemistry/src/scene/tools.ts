import * as THREE from 'three';
import type { LitmusColor, ToolId } from '../core/chemistry-data';
import { LAB_TOP_Y } from './lab-stage';

export interface LabToolMesh {
  id: ToolId;
  group: THREE.Group;
  /** Sub-object actually lifted by the hand (e.g. litmus paper strip while its dish stays on the desk). */
  pickGroup?: THREE.Object3D;
  pickHomeParent?: THREE.Object3D;
  pickHomePos?: THREE.Vector3;
  pickHomeQuat?: THREE.Quaternion;
  hitMesh: THREE.Mesh;
  haloMesh: THREE.Mesh;
  haloMat: THREE.MeshBasicMaterial;
  labelAnchor: THREE.Object3D;
  contactAnchor: THREE.Object3D;
  gripLocal: THREE.Vector3;
  homePos: THREE.Vector3;
  homeQuat: THREE.Quaternion;
  setActive: (active: boolean) => void;
  setVisible: (visible: boolean) => void;
}

export interface BurnerController {
  group: THREE.Group;
  hitMesh: THREE.Mesh;
  labelAnchor: THREE.Object3D;
  setOn: (on: boolean) => void;
  setVisible: (visible: boolean) => void;
  update: (elapsed: number) => void;
}

export interface LabToolsRig {
  group: THREE.Group;
  tools: Record<ToolId, LabToolMesh>;
  burner: BurnerController;
  setLitmusResult: (color: LitmusColor | null) => void;
  setLitmusProgress: (color: LitmusColor, t: number) => void;
  resetLitmusFresh: () => void;
  setPhResult: (ph: number | null) => void;
  setConductivityResult: (conductive: boolean | null) => void;
  setConductivityLevel: (level: 'high' | 'low' | 'none') => void;
  flashProbeRinse: (toolId: 'ph' | 'conductivity') => void;
  resetResults: () => void;
}

function makeHitBox(w: number, h: number, d: number, userData: Record<string, unknown>): THREE.Mesh {
  const m = new THREE.Mesh(
    new THREE.BoxGeometry(w, h, d),
    new THREE.MeshBasicMaterial({ visible: false })
  );
  m.position.y = h * 0.5;
  m.userData = userData;
  return m;
}

/**
 * Dụng cụ thí nghiệm chuẩn mét thật 1:1 trên bàn `LAB_TOP_Y = 0.75m`.
 */
export function createLabTools(): LabToolsRig {
  const group = new THREE.Group();

  // 1) Giấy quỳ tím
  const litmusGroup = new THREE.Group();
  litmusGroup.position.set(-0.22, LAB_TOP_Y, -0.01);
  const dish = new THREE.Mesh(
    new THREE.CylinderGeometry(0.052, 0.046, 0.012, 22),
    new THREE.MeshStandardMaterial({ color: 0x334155, roughness: 0.45, metalness: 0.2 })
  );
  dish.position.y = 0.006;
  litmusGroup.add(dish);
  const stripMat = new THREE.MeshStandardMaterial({
    color: 0xa78bfa,
    roughness: 0.72,
    emissive: 0x7c3aed,
    emissiveIntensity: 0.14,
  });
  const litmusStripGroup = new THREE.Group();
  litmusStripGroup.position.set(0, 0.015, 0);
  litmusStripGroup.rotation.y = 0.35;
  const strip = new THREE.Mesh(new THREE.BoxGeometry(0.022, 0.004, 0.072), stripMat);
  litmusStripGroup.add(strip);
  const litmusContactAnchor = new THREE.Object3D();
  litmusContactAnchor.position.set(0, 0.002, 0.036);
  litmusStripGroup.add(litmusContactAnchor);
  litmusGroup.add(litmusStripGroup);
  const litmusHalo = new THREE.MeshBasicMaterial({
    color: 0xc084fc,
    transparent: true,
    opacity: 0,
    side: THREE.DoubleSide,
  });
  const lHaloMesh = new THREE.Mesh(new THREE.RingGeometry(0.056, 0.068, 24), litmusHalo);
  lHaloMesh.rotation.x = -Math.PI / 2;
  lHaloMesh.position.set(litmusGroup.position.x, LAB_TOP_Y + 0.003, litmusGroup.position.z);
  const litmusLabel = new THREE.Object3D();
  litmusLabel.position.set(0, 0.048, 0);
  litmusGroup.add(litmusLabel);
  const litmusHit = makeHitBox(0.13, 0.08, 0.13, { interactType: 'tool', id: 'litmus' });
  litmusGroup.add(litmusHit);
  group.add(litmusGroup);

  // 2) Đầu đo pH
  const phGroup = new THREE.Group();
  phGroup.position.set(0, LAB_TOP_Y, -0.01);
  const phBase = new THREE.Mesh(
    new THREE.BoxGeometry(0.076, 0.02, 0.05),
    new THREE.MeshStandardMaterial({ color: 0x1e293b, roughness: 0.4, metalness: 0.45 })
  );
  phBase.position.y = 0.01;
  phGroup.add(phBase);
  const phScreenMat = new THREE.MeshStandardMaterial({
    color: 0x0f172a,
    emissive: 0x38bdf8,
    emissiveIntensity: 0.35,
  });
  const phScreen = new THREE.Mesh(new THREE.BoxGeometry(0.056, 0.005, 0.026), phScreenMat);
  phScreen.position.set(0, 0.021, -0.003);
  phGroup.add(phScreen);
  const phProbe = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0045, 0.0035, 0.095, 10),
    new THREE.MeshStandardMaterial({ color: 0x94a3b8, metalness: 0.75, roughness: 0.25 })
  );
  phProbe.position.set(0.046, 0.048, 0);
  phGroup.add(phProbe);
  const phContactAnchor = new THREE.Object3D();
  phContactAnchor.position.set(0.046, 0.095, 0);
  phGroup.add(phContactAnchor);
  const phHalo = new THREE.MeshBasicMaterial({
    color: 0x38bdf8,
    transparent: true,
    opacity: 0,
    side: THREE.DoubleSide,
  });
  const pHaloMesh = new THREE.Mesh(new THREE.RingGeometry(0.058, 0.07, 24), phHalo);
  pHaloMesh.rotation.x = -Math.PI / 2;
  pHaloMesh.position.set(phGroup.position.x, LAB_TOP_Y + 0.003, phGroup.position.z);
  const phLabel = new THREE.Object3D();
  phLabel.position.set(0, 0.088, 0);
  phGroup.add(phLabel);
  const phHit = makeHitBox(0.13, 0.1, 0.11, { interactType: 'tool', id: 'ph' });
  phGroup.add(phHit);
  group.add(phGroup);

  // 3) Bộ đo độ dẫn điện
  const condGroup = new THREE.Group();
  condGroup.position.set(0.22, LAB_TOP_Y, -0.01);
  const condBox = new THREE.Mesh(
    new THREE.BoxGeometry(0.07, 0.026, 0.054),
    new THREE.MeshStandardMaterial({ color: 0x263244, roughness: 0.45, metalness: 0.35 })
  );
  condBox.position.y = 0.013;
  condGroup.add(condBox);
  const bulbMat = new THREE.MeshStandardMaterial({
    color: 0x64748b,
    emissive: 0xfbbf24,
    emissiveIntensity: 0,
    roughness: 0.2,
  });
  const bulb = new THREE.Mesh(new THREE.SphereGeometry(0.018, 16, 14), bulbMat);
  bulb.position.set(0, 0.052, 0);
  condGroup.add(bulb);
  const conductivityContactAnchor = new THREE.Object3D();
  conductivityContactAnchor.position.set(0, 0.052, 0);
  condGroup.add(conductivityContactAnchor);
  const condHalo = new THREE.MeshBasicMaterial({
    color: 0xfbbf24,
    transparent: true,
    opacity: 0,
    side: THREE.DoubleSide,
  });
  const cHaloMesh = new THREE.Mesh(new THREE.RingGeometry(0.056, 0.068, 24), condHalo);
  cHaloMesh.rotation.x = -Math.PI / 2;
  cHaloMesh.position.set(condGroup.position.x, LAB_TOP_Y + 0.003, condGroup.position.z);
  const condLabel = new THREE.Object3D();
  condLabel.position.set(0, 0.085, 0);
  condGroup.add(condLabel);
  const condHit = makeHitBox(0.13, 0.1, 0.13, { interactType: 'tool', id: 'conductivity' });
  condGroup.add(condHit);
  group.add(condGroup);

  // 4) Đèn cồn (bật/tắt trực tiếp trên vật thể 3D)
  const burnerGroup = new THREE.Group();
  burnerGroup.position.set(0.26, LAB_TOP_Y, 0.04);
  const burnerBody = new THREE.Mesh(
    new THREE.CylinderGeometry(0.036, 0.044, 0.046, 20),
    new THREE.MeshStandardMaterial({
      color: 0xbfe7ff,
      transparent: true,
      opacity: 0.58,
      roughness: 0.14,
      metalness: 0.15,
    })
  );
  burnerBody.position.y = 0.023;
  burnerGroup.add(burnerBody);
  const burnerCap = new THREE.Mesh(
    new THREE.CylinderGeometry(0.014, 0.017, 0.014, 14),
    new THREE.MeshStandardMaterial({ color: 0x94a3b8, metalness: 0.8, roughness: 0.25 })
  );
  burnerCap.position.y = 0.052;
  burnerGroup.add(burnerCap);
  const flameOuter = new THREE.Mesh(
    new THREE.ConeGeometry(0.016, 0.052, 14),
    new THREE.MeshBasicMaterial({ color: 0x38bdf8, transparent: true, opacity: 0.85 })
  );
  flameOuter.position.y = 0.084;
  flameOuter.visible = false;
  burnerGroup.add(flameOuter);
  const flameInner = new THREE.Mesh(
    new THREE.ConeGeometry(0.009, 0.032, 10),
    new THREE.MeshBasicMaterial({ color: 0xfef08a, transparent: true, opacity: 0.95 })
  );
  flameInner.position.y = 0.075;
  flameInner.visible = false;
  burnerGroup.add(flameInner);
  const flameLight = new THREE.PointLight(0xf59e0b, 0, 0.8, 2);
  flameLight.position.set(0, 0.1, 0);
  burnerGroup.add(flameLight);
  const burnerLabel = new THREE.Object3D();
  burnerLabel.position.set(0, 0.115, 0);
  burnerGroup.add(burnerLabel);
  const burnerHit = makeHitBox(0.12, 0.13, 0.12, { interactType: 'burner', id: 'alcohol_burner' });
  burnerGroup.add(burnerHit);
  burnerGroup.visible = false;
  group.add(burnerGroup);

  let burnerOn = false;
  const BASE_HALO_COLORS = { ph: 0x38bdf8, conductivity: 0xfbbf24 } as const;
  const rinseTimers: Partial<Record<'ph' | 'conductivity', ReturnType<typeof setTimeout>>> = {};

  const tools: Record<ToolId, LabToolMesh> = {
    litmus: {
      id: 'litmus',
      group: litmusGroup,
      pickGroup: litmusStripGroup,
      pickHomeParent: litmusGroup,
      pickHomePos: litmusStripGroup.position.clone(),
      pickHomeQuat: litmusStripGroup.quaternion.clone(),
      hitMesh: litmusHit,
      haloMesh: lHaloMesh,
      haloMat: litmusHalo,
      labelAnchor: litmusLabel,
      contactAnchor: litmusContactAnchor,
      gripLocal: new THREE.Vector3(0, 0, -0.028),
      homePos: litmusGroup.position.clone(),
      homeQuat: litmusGroup.quaternion.clone(),
      setActive: (active) => {
        litmusHalo.opacity = active ? 0.85 : 0;
      },
      setVisible: (visible) => {
        litmusGroup.visible = visible;
        lHaloMesh.visible = visible;
      },
    },
    ph: {
      id: 'ph',
      group: phGroup,
      hitMesh: phHit,
      haloMesh: pHaloMesh,
      haloMat: phHalo,
      labelAnchor: phLabel,
      contactAnchor: phContactAnchor,
      gripLocal: new THREE.Vector3(0, 0.012, 0),
      homePos: phGroup.position.clone(),
      homeQuat: phGroup.quaternion.clone(),
      setActive: (active) => {
        phHalo.opacity = active ? 0.85 : 0;
      },
      setVisible: (visible) => {
        phGroup.visible = visible;
        pHaloMesh.visible = visible;
      },
    },
    conductivity: {
      id: 'conductivity',
      group: condGroup,
      hitMesh: condHit,
      haloMesh: cHaloMesh,
      haloMat: condHalo,
      labelAnchor: condLabel,
      contactAnchor: conductivityContactAnchor,
      gripLocal: new THREE.Vector3(0, 0.015, 0),
      homePos: condGroup.position.clone(),
      homeQuat: condGroup.quaternion.clone(),
      setActive: (active) => {
        condHalo.opacity = active ? 0.85 : 0;
      },
      setVisible: (visible) => {
        condGroup.visible = visible;
        cHaloMesh.visible = visible;
      },
    },
  };

  const burner: BurnerController = {
    group: burnerGroup,
    hitMesh: burnerHit,
    labelAnchor: burnerLabel,
    setOn: (on) => {
      burnerOn = on;
      flameOuter.visible = on;
      flameInner.visible = on;
      flameLight.intensity = on ? 1.8 : 0;
    },
    setVisible: (visible) => {
      burnerGroup.visible = visible;
    },
    update: (elapsed) => {
      if (!burnerOn) return;
      const flicker = 1 + Math.sin(elapsed * 22) * 0.08 + Math.cos(elapsed * 15) * 0.06;
      flameOuter.scale.set(1, flicker, 1);
      flameInner.scale.set(1, 0.94 + Math.sin(elapsed * 29) * 0.1, 1);
      flameLight.intensity = 1.6 + Math.sin(elapsed * 19) * 0.25;
    },
  };

  return {
    group,
    tools,
    burner,
    setLitmusResult: (color) => {
      if (color === 'đỏ') {
        stripMat.color.set(0xf87171);
        stripMat.emissive.set(0xef4444);
        stripMat.emissiveIntensity = 0.45;
      } else if (color === 'xanh') {
        stripMat.color.set(0x60a5fa);
        stripMat.emissive.set(0x3b82f6);
        stripMat.emissiveIntensity = 0.45;
      } else {
        stripMat.color.set(0xa78bfa);
        stripMat.emissive.set(0x7c3aed);
        stripMat.emissiveIntensity = 0.14;
      }
    },
    setLitmusProgress: (color, t) => {
      const targetHex = color === 'đỏ' ? 0xf87171 : color === 'xanh' ? 0x60a5fa : 0xa78bfa;
      const targetEmissive = color === 'đỏ' ? 0xef4444 : color === 'xanh' ? 0x3b82f6 : 0x7c3aed;
      const c = new THREE.Color(0xa78bfa).lerp(new THREE.Color(targetHex), t);
      const e = new THREE.Color(0x7c3aed).lerp(new THREE.Color(targetEmissive), t);
      stripMat.color.copy(c);
      stripMat.emissive.copy(e);
      stripMat.emissiveIntensity = 0.14 + t * 0.35;
    },
    resetLitmusFresh: () => {
      stripMat.color.set(0xa78bfa);
      stripMat.emissive.set(0x7c3aed);
      stripMat.emissiveIntensity = 0.14;
    },
    setPhResult: (ph) => {
      if (ph === null) {
        phScreenMat.emissive.set(0x38bdf8);
        phScreenMat.emissiveIntensity = 0.35;
        return;
      }
      phScreenMat.emissive.set(ph < 7 ? 0xfb7185 : ph > 7 ? 0x60a5fa : 0x34d399);
      phScreenMat.emissiveIntensity = 0.85;
    },
    setConductivityResult: (conductive) => {
      bulbMat.emissiveIntensity = conductive ? 1.4 : 0.05;
      bulbMat.color.set(conductive ? 0xfef08a : 0x64748b);
    },
    setConductivityLevel: (level) => {
      if (level === 'high') {
        bulbMat.emissiveIntensity = 1.9;
        bulbMat.color.set(0xfef08a);
      } else if (level === 'low') {
        bulbMat.emissiveIntensity = 0.55;
        bulbMat.color.set(0xfde68a);
      } else {
        bulbMat.emissiveIntensity = 0.02;
        bulbMat.color.set(0x64748b);
      }
    },
    flashProbeRinse: (toolId) => {
      if (rinseTimers[toolId] !== undefined) {
        globalThis.clearTimeout(rinseTimers[toolId]);
        delete rinseTimers[toolId];
      }
      const mat = toolId === 'ph' ? phHalo : condHalo;
      mat.color.set(0x67e8f9);
      mat.opacity = 0.9;
      rinseTimers[toolId] = globalThis.setTimeout(() => {
        delete rinseTimers[toolId];
        mat.opacity = 0;
        mat.color.set(BASE_HALO_COLORS[toolId]);
      }, 300);
    },
    resetResults: () => {
      for (const id of ['ph', 'conductivity'] as const) {
        if (rinseTimers[id] !== undefined) {
          globalThis.clearTimeout(rinseTimers[id]);
          delete rinseTimers[id];
        }
      }
      phHalo.color.set(BASE_HALO_COLORS.ph);
      phHalo.opacity = 0;
      condHalo.color.set(BASE_HALO_COLORS.conductivity);
      condHalo.opacity = 0;
      stripMat.color.set(0xa78bfa);
      stripMat.emissive.set(0x7c3aed);
      stripMat.emissiveIntensity = 0.14;
      phScreenMat.emissive.set(0x38bdf8);
      phScreenMat.emissiveIntensity = 0.35;
      bulbMat.emissiveIntensity = 0;
      bulbMat.color.set(0x64748b);
      burner.setOn(false);
    },
  };
}
