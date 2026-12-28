import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import type { KitId } from '../core/bridge';
import { mergeStaticByMaterial } from '../core/merge-by-material';
import { getMaterials } from '../materials/materials';
import { buildWithOverride, preloadModelOverrides } from '../assets/overrides';
import { ITEM_SCALE } from './builders/circuit-builders';
import { CIRCUIT_BUILDERS } from './circuit-kit';
import { MECHANIC_BUILDERS } from './mechanic-kit';
import partsConfig from './parts.config.json';
import type { PartDef, PartJsonEntry, PartRuntime } from './types';

const ANIMATED_PART_NODES = new Set([
  'wire_clip_a',
  'wire_clip_b',
  'wire_tube',
  'switch_lever',
  'bulb_filament',
  'led_dome',
  'led_top',
  'multimeter_lcd',
  'gear_spin',
  'mount_screw',
]);

const BUILDERS: Record<string, () => THREE.Object3D> = {
  ...CIRCUIT_BUILDERS,
  ...MECHANIC_BUILDERS,
};

function buildFallbackBox(): THREE.Object3D {
  const m = new THREE.Mesh(
    new RoundedBoxGeometry(0.04, 0.02, 0.04, 2, 0.004),
    getMaterials().plasticBlue
  );
  m.position.y = 0.01;
  m.castShadow = true;
  m.receiveShadow = true;
  return m;
}

const ALL_PARTS: PartDef[] = (partsConfig as PartJsonEntry[]).map((entry) => ({
  ...entry,
  build: BUILDERS[entry.id] ?? buildFallbackBox,
}));

export function getAllPartDefs(): PartDef[] {
  return ALL_PARTS;
}

export function getKitDefs(kit: KitId): PartDef[] {
  return ALL_PARTS.filter((p) => p.kit === kit);
}

export async function preloadAllOverrides(): Promise<void> {
  await preloadModelOverrides(ALL_PARTS.map((p) => p.id));
}

export function createPartInstance(def: PartDef): PartRuntime {
  const root = new THREE.Group();
  root.name = `part:${def.id}`;
  root.scale.setScalar(ITEM_SCALE);

  const visual = buildWithOverride(def.id, def.build);
  mergeStaticByMaterial(visual, ANIMATED_PART_NODES);
  root.add(visual);

  // Create runtime port nodes inside part root
  const portNodes = new Map<string, THREE.Object3D>();
  const matRot = new THREE.Matrix4();
  const zAxis = new THREE.Vector3();
  const yAxis = new THREE.Vector3();
  const xAxis = new THREE.Vector3();

  for (const p of def.ports) {
    const node = new THREE.Object3D();
    node.name = `port:${p.id}`;
    node.position.set(p.pos[0], p.pos[1], p.pos[2]);

    zAxis.set(p.normal[0], p.normal[1], p.normal[2]).normalize();
    yAxis.set(p.up[0], p.up[1], p.up[2]);
    yAxis.addScaledVector(zAxis, -yAxis.dot(zAxis));
    if (yAxis.lengthSq() < 1e-6) {
      yAxis.set(0, 1, 0);
    }
    yAxis.normalize();
    xAxis.crossVectors(yAxis, zAxis).normalize();
    yAxis.crossVectors(zAxis, xAxis).normalize();

    matRot.makeBasis(xAxis, yAxis, zAxis);
    node.quaternion.setFromRotationMatrix(matRot);

    root.add(node);
    portNodes.set(p.id, node);
  }

  // Compute bounding box for invisible enlarged touch hitbox (>= 44pt on mobile)
  root.updateMatrixWorld(true);
  const box = new THREE.Box3().setFromObject(visual);
  const size = new THREE.Vector3();
  const center = new THREE.Vector3();
  box.getSize(size);
  box.getCenter(center);

  // Convert center back to unscaled local space of root
  const localCenter = center.clone().divideScalar(ITEM_SCALE);
  const localSize = size.clone().divideScalar(ITEM_SCALE);

  const minHit = 0.048; // ~4.8cm unscaled * 1.6 = 7.7cm touch target
  const hitGeo = new THREE.BoxGeometry(
    Math.max(minHit, localSize.x * 1.25),
    Math.max(minHit * 0.75, localSize.y * 1.35),
    Math.max(minHit, localSize.z * 1.25)
  );
  const hitMat = new THREE.MeshBasicMaterial({ visible: false });
  const hitbox = new THREE.Mesh(hitGeo, hitMat);
  hitbox.name = `hitbox:${def.id}`;
  hitbox.position.copy(localCenter);
  root.add(hitbox);

  const labelAnchor = new THREE.Object3D();
  labelAnchor.name = `label_anchor:${def.id}`;
  const localMaxY = box.max.y / ITEM_SCALE;
  labelAnchor.position.set(localCenter.x, localMaxY + 0.004, localCenter.z);
  root.add(labelAnchor);

  const state: Record<string, unknown> = {};
  if (def.id === 'switch') {
    state.on = true;
  }

  return {
    def,
    root,
    hitboxes: [hitbox],
    portNodes,
    labelAnchor,
    state,
  };
}
