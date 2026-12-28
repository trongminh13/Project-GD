import * as THREE from 'three';
import type { PartLabelInput } from '../../../shared/three-kit';
import {
  findReagent,
  findSample,
  REAGENT_BOTTLES,
  type LabMission,
  type ToolId,
} from '../core/chemistry-data';
import { createBottle, disposeBottle, type InteractiveBottle, type TargetBeaker } from './glassware';
import { LAB_TOP_Y } from './lab-stage';
import type { LabToolsRig } from './tools';

// Hàng sau ngăn nắp, cách đều cốc phản ứng ở tâm (0, LAB_TOP_Y, -0.14)
const REAGENT_POSITIONS = [
  new THREE.Vector3(-0.4, LAB_TOP_Y, -0.18),
  new THREE.Vector3(-0.24, LAB_TOP_Y, -0.24),
  new THREE.Vector3(0.24, LAB_TOP_Y, -0.24),
  new THREE.Vector3(0.4, LAB_TOP_Y, -0.18),
];

export interface MissionSceneRefs {
  sampleBottle: Pick<InteractiveBottle, 'id' | 'labelAnchor'>;
  activeBottles: Array<Pick<InteractiveBottle, 'id' | 'label' | 'formula' | 'labelAnchor' | 'hitMesh'>>;
  toolsRig: Pick<LabToolsRig, 'tools' | 'burner'>;
  beaker: Pick<TargetBeaker, 'labelAnchor' | 'hitMesh'>;
}

export function buildPartLabelsForScene(
  mission: LabMission,
  refs: Pick<MissionSceneRefs, 'sampleBottle' | 'activeBottles' | 'toolsRig' | 'beaker'>
): PartLabelInput[] {
  const items: PartLabelInput[] = [];
  if (mission.kind === 'identify') {
    items.push(
      { partId: refs.sampleBottle.id, text: 'Lọ mẫu ?', isTool: false, anchor: refs.sampleBottle.labelAnchor },
      { partId: 'target_beaker', text: 'Cốc phản ứng', isTool: true, anchor: refs.beaker.labelAnchor },
      { partId: 'litmus', text: 'Giấy quỳ tím', isTool: true, anchor: refs.toolsRig.tools.litmus.labelAnchor },
      { partId: 'ph', text: 'Đầu đo pH', isTool: true, anchor: refs.toolsRig.tools.ph.labelAnchor },
      { partId: 'conductivity', text: 'Đo dẫn điện', isTool: true, anchor: refs.toolsRig.tools.conductivity.labelAnchor }
    );
  } else {
    for (const b of refs.activeBottles) {
      items.push({ partId: b.id, text: `${b.label} · ${b.formula}`, isTool: false, anchor: b.labelAnchor });
    }
    items.push({ partId: 'target_beaker', text: 'Cốc phản ứng', isTool: true, anchor: refs.beaker.labelAnchor });
    if (mission.needsHeat) {
      items.push({ partId: 'alcohol_burner', text: 'Đèn cồn', isTool: true, anchor: refs.toolsRig.burner.labelAnchor });
    }
  }
  return items;
}

export function getInteractMeshesForScene(
  mission: LabMission,
  refs: Pick<MissionSceneRefs, 'activeBottles' | 'toolsRig' | 'beaker'>,
  heldBottleId: string | null,
  heldToolId: string | null
): THREE.Object3D[] {
  const list: THREE.Object3D[] = refs.activeBottles
    .filter((b) => b.id !== heldBottleId)
    .map((b) => b.hitMesh);
  if (mission.kind === 'identify') {
    for (const tid of ['litmus', 'ph', 'conductivity'] as ToolId[]) {
      if (heldToolId !== tid) list.push(refs.toolsRig.tools[tid].hitMesh);
    }
  } else {
    list.push(refs.beaker.hitMesh);
    if (mission.needsHeat) list.push(refs.toolsRig.burner.hitMesh);
  }
  return list;
}

export interface MissionScene {
  sampleBottle: InteractiveBottle;
  activeBottles: InteractiveBottle[];
  clearReagentBottles: () => void;
  restorePropsToHome: () => void;
  setupMissionScene: (mission: LabMission) => void;
  buildPartLabels: (mission: LabMission) => PartLabelInput[];
  getInteractMeshes: (
    mission: LabMission,
    heldBottleId: string | null,
    heldToolId: string | null
  ) => THREE.Object3D[];
}

export interface MissionSceneDeps {
  scene: THREE.Scene;
  beaker: TargetBeaker;
  toolsRig: LabToolsRig;
  clearFx: () => void;
  beforeSetup: () => void;
  onLabelsChanged: (items: PartLabelInput[]) => void;
}

export function createMissionScene(deps: MissionSceneDeps): MissionScene {
  // Lọ mẫu dùng cho NV1–2 (mét thật 1:1 trên bàn 0.75m)
  const sampleBottle = createBottle({
    id: 'unknown_sample',
    kind: 'sample',
    label: 'Lọ mẫu ?',
    formula: 'Chưa rõ nhãn',
    color: '#38bdf8',
    position: new THREE.Vector3(-0.24, LAB_TOP_Y, -0.16),
  });
  deps.scene.add(sampleBottle.group, sampleBottle.haloMesh);

  const reagentBottleMap = new Map<string, InteractiveBottle>();
  const activeBottles: InteractiveBottle[] = [];

  function clearReagentBottles(): void {
    for (const b of reagentBottleMap.values()) {
      deps.scene.remove(b.group, b.haloMesh);
      disposeBottle(b);
    }
    reagentBottleMap.clear();
  }

  function restorePropsToHome(): void {
    for (const b of activeBottles) {
      if (b.group.parent !== deps.scene) deps.scene.attach(b.group);
      b.group.position.copy(b.homePos);
      b.group.quaternion.copy(b.homeQuat);
      b.group.scale.set(1, 1, 1);
      b.setCapOpen(false);
      b.setSelected(false);
    }
    for (const id of ['litmus', 'ph', 'conductivity'] as ToolId[]) {
      const t = deps.toolsRig.tools[id];
      if (t.pickGroup && t.pickHomeParent && t.pickHomePos && t.pickHomeQuat) {
        if (t.pickGroup.parent !== t.pickHomeParent) t.pickHomeParent.attach(t.pickGroup);
        t.pickGroup.position.copy(t.pickHomePos);
        t.pickGroup.quaternion.copy(t.pickHomeQuat);
        t.pickGroup.scale.set(1, 1, 1);
      }
      if (t.group.parent !== deps.toolsRig.group) deps.toolsRig.group.attach(t.group);
      t.group.position.copy(t.homePos);
      t.group.quaternion.copy(t.homeQuat);
      t.group.scale.set(1, 1, 1);
      t.setActive(false);
    }
  }

  function buildPartLabels(mission: LabMission): PartLabelInput[] {
    return buildPartLabelsForScene(mission, {
      sampleBottle,
      activeBottles,
      toolsRig: deps.toolsRig,
      beaker: deps.beaker,
    });
  }

  function getInteractMeshes(
    mission: LabMission,
    heldBottleId: string | null,
    heldToolId: string | null
  ): THREE.Object3D[] {
    return getInteractMeshesForScene(
      mission,
      { activeBottles, toolsRig: deps.toolsRig, beaker: deps.beaker },
      heldBottleId,
      heldToolId
    );
  }

  function setupMissionScene(mission: LabMission): void {
    deps.beforeSetup();
    deps.clearFx();
    deps.beaker.resetLiquid();
    deps.toolsRig.resetResults();
    deps.toolsRig.resetLitmusFresh();
    clearReagentBottles();
    activeBottles.length = 0;

    if (mission.kind === 'identify') {
      const sample = findSample(mission.targetId);
      const mat = sampleBottle.liquidMesh.material as THREE.MeshStandardMaterial;
      mat.color.set(sample.color);
      mat.emissive.set(sample.color);
      sampleBottle.setVisible(true);
      sampleBottle.group.position.copy(sampleBottle.homePos);
      sampleBottle.group.quaternion.copy(sampleBottle.homeQuat);
      sampleBottle.group.scale.set(1, 1, 1);
      sampleBottle.setSelected(false);
      activeBottles.push(sampleBottle);

      // Cốc phản ứng có sẵn từ NV1 (rỗng, nằm cạnh lọ mẫu ?)
      deps.beaker.group.visible = true;
      deps.toolsRig.burner.setVisible(false);
      deps.toolsRig.tools.litmus.setVisible(true);
      deps.toolsRig.tools.ph.setVisible(true);
      deps.toolsRig.tools.conductivity.setVisible(true);
    } else {
      sampleBottle.setVisible(false);
      deps.beaker.group.visible = true;
      deps.toolsRig.tools.litmus.setVisible(false);
      deps.toolsRig.tools.ph.setVisible(false);
      deps.toolsRig.tools.conductivity.setVisible(false);
      deps.toolsRig.burner.setVisible(mission.needsHeat);

      const ids = [...mission.reagents];
      for (const r of REAGENT_BOTTLES) {
        if (ids.length >= 4) break;
        if (!ids.includes(r.id)) ids.push(r.id);
      }
      ids.sort((a, b) => a.localeCompare(b));
      ids.forEach((id, idx) => {
        const def = findReagent(id);
        const b = createBottle({
          id: def.id,
          kind: 'reagent',
          label: def.name,
          formula: def.formula,
          color: def.color,
          position: REAGENT_POSITIONS[idx] ?? new THREE.Vector3((idx - 1.5) * 0.14, LAB_TOP_Y, -0.1),
        });
        reagentBottleMap.set(def.id, b);
        deps.scene.add(b.group, b.haloMesh);
        activeBottles.push(b);
      });
    }
    deps.onLabelsChanged(buildPartLabels(mission));
  }

  return {
    sampleBottle,
    activeBottles,
    clearReagentBottles,
    restorePropsToHome,
    setupMissionScene,
    buildPartLabels,
    getInteractMeshes,
  };
}
