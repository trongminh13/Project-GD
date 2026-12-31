import * as THREE from 'three';
import type { LitmusColor, ToolId } from '../core/chemistry-data';
import {
  createAlcoholLamp,
  createConductivityMeter,
  createLitmusPaper,
  createPhProbe,
} from './lab-props';
import { LAB_TOP_Y } from './lab-stage';

export interface LabToolMesh {
  id: ToolId;
  group: THREE.Group;
  /** Sub-object actually lifted by the hand (e.g. litmus paper strip while its box stays on the desk). */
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

const LITMUS_SCALE = 0.1;
const LITMUS_INNER_SCALE = 1.2 * LITMUS_SCALE; // 0.12 (lab-props scales content by 1.2)
const PH_SCALE = 0.1;
const COND_SCALE = 0.095;
const BURNER_SCALE = 0.115;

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
 * Dụng cụ thí nghiệm chuẩn mét thật 1:1 trên bàn `LAB_TOP_Y = 0.75m`,
 * dựng từ `lab-props.ts` (kính Fresnel, LCD canvas, ngọn lửa shader GLSL).
 */
export function createLabTools(): LabToolsRig {
  const group = new THREE.Group();

  // 1) Giấy quỳ tím (hộp + đế nằm yên trên bàn, tay trái nhón riêng `litmusStripGroup`)
  const litmusGroup = new THREE.Group();
  litmusGroup.position.set(-0.145, LAB_TOP_Y, -0.1);
  const litmusProp = createLitmusPaper();
  litmusProp.group.scale.setScalar(LITMUS_SCALE);
  litmusGroup.add(litmusProp.group);

  // Tách `stripMesh` ra `pickGroup` riêng với `scale = (1,1,1)` để `restorePropsToHome()`
  // không làm co dải quỳ, đồng thời xoay sao cho đầu nhúng (v=0) là +Z và mặt giấy là +Y.
  const litmusStripGroup = new THREE.Group();
  const stripVisual = litmusProp.stripMesh;
  litmusProp.strip.removeFromParent();
  stripVisual.removeFromParent();
  stripVisual.scale.setScalar(LITMUS_INNER_SCALE);
  stripVisual.position.set(0, 0, 0);
  stripVisual.rotation.set(-Math.PI / 2, 0, 0);
  litmusStripGroup.add(stripVisual);

  const litmusContactAnchor = new THREE.Object3D();
  litmusContactAnchor.position.set(0, 0, 0.46 * LITMUS_INNER_SCALE);
  litmusStripGroup.add(litmusContactAnchor);

  // Đặt lại vị trí đứng nghiêng trên đế thép khớp bản gốc `lab-props.ts`
  litmusStripGroup.position.set(
    (0.32 + Math.sin(0.16) * 0.46) * LITMUS_INNER_SCALE,
    (0.04 + Math.cos(0.16) * 0.46) * LITMUS_INNER_SCALE,
    0
  );
  litmusStripGroup.rotation.set(Math.PI / 2, 0, -0.16);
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
  litmusLabel.position.set(0, 0.145, 0);
  litmusGroup.add(litmusLabel);
  const litmusHit = makeHitBox(0.14, 0.13, 0.12, { interactType: 'tool', id: 'litmus' });
  litmusGroup.add(litmusHit);
  group.add(litmusGroup);

  // 2) Đầu đo pH (dạng bút có màn hình LCD canvas)
  const phGroup = new THREE.Group();
  phGroup.position.set(0.14, LAB_TOP_Y, -0.11);
  const phProp = createPhProbe();
  phProp.group.scale.setScalar(PH_SCALE);
  phGroup.add(phProp.group);
  const phContactAnchor = new THREE.Object3D();
  phContactAnchor.position.set(0, 0.012, 0);
  phGroup.add(phContactAnchor);
  const phHalo = new THREE.MeshBasicMaterial({
    color: 0x38bdf8,
    transparent: true,
    opacity: 0,
    side: THREE.DoubleSide,
  });
  const pHaloMesh = new THREE.Mesh(new THREE.RingGeometry(0.048, 0.06, 24), phHalo);
  pHaloMesh.rotation.x = -Math.PI / 2;
  pHaloMesh.position.set(phGroup.position.x, LAB_TOP_Y + 0.003, phGroup.position.z);
  const phLabel = new THREE.Object3D();
  phLabel.position.set(0, 0.175, 0);
  phGroup.add(phLabel);
  const phHit = makeHitBox(0.11, 0.16, 0.1, { interactType: 'tool', id: 'ph' });
  phGroup.add(phHit);
  group.add(phGroup);

  // 3) Bộ đo độ dẫn điện (LCD canvas + bóng đèn LED + 2 điện cực)
  const condGroup = new THREE.Group();
  condGroup.position.set(0.27, LAB_TOP_Y, -0.11);
  const condProp = createConductivityMeter();
  condProp.group.scale.setScalar(COND_SCALE);
  condGroup.add(condProp.group);
  const conductivityContactAnchor = new THREE.Object3D();
  conductivityContactAnchor.position.set(0, 0.006, 0);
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
  condLabel.position.set(0, 0.165, 0);
  condGroup.add(condLabel);
  const condHit = makeHitBox(0.13, 0.15, 0.11, { interactType: 'tool', id: 'conductivity' });
  condGroup.add(condHit);
  group.add(condGroup);

  // 4) Đèn cồn (bầu thủy tinh + bấc + nắp + ngọn lửa shader GLSL)
  const burnerGroup = new THREE.Group();
  burnerGroup.position.set(0.14, LAB_TOP_Y, -0.09);
  const lampProp = createAlcoholLamp({ lit: false });
  lampProp.group.scale.setScalar(BURNER_SCALE);
  burnerGroup.add(lampProp.group);
  const burnerLabel = new THREE.Object3D();
  burnerLabel.position.set(0, 0.135, 0);
  burnerGroup.add(burnerLabel);
  const burnerHit = makeHitBox(0.14, 0.14, 0.12, { interactType: 'burner', id: 'alcohol_burner' });
  burnerGroup.add(burnerHit);
  burnerGroup.visible = false;
  group.add(burnerGroup);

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
      gripLocal: new THREE.Vector3(0, 0.1, 0),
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
      gripLocal: new THREE.Vector3(0, 0.09, 0),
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
      lampProp.setLit(on);
    },
    setVisible: (visible) => {
      burnerGroup.visible = visible;
    },
    update: (elapsed) => {
      lampProp.update(elapsed);
    },
  };

  const colorHexForLitmus = (color: LitmusColor | null): string => {
    if (color === 'đỏ') return '#e0405e';
    if (color === 'xanh') return '#2f6fe0';
    return '#8a5bb5';
  };

  return {
    group,
    tools,
    burner,
    setLitmusResult: (color) => {
      if (color === null) {
        litmusProp.reset();
        return;
      }
      litmusProp.setColor(colorHexForLitmus(color), 0.52);
    },
    setLitmusProgress: (color, t) => {
      litmusProp.setColor(colorHexForLitmus(color), Math.max(0.05, Math.min(0.6, 0.1 + t * 0.42)));
    },
    resetLitmusFresh: () => {
      litmusProp.reset();
    },
    setPhResult: (ph) => {
      phProp.setReading(ph);
    },
    setConductivityResult: (conductive) => {
      condProp.setConductivity(conductive === null ? null : conductive ? 2 : 0);
    },
    setConductivityLevel: (level) => {
      condProp.setConductivity(level === 'high' ? 2 : level === 'low' ? 1 : 0);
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
      litmusProp.reset();
      phProp.setReading(null);
      condProp.setConductivity(null);
      burner.setOn(false);
    },
  };
}
