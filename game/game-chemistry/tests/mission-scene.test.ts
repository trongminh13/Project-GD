import * as THREE from 'three';
import { describe, expect, it } from 'vitest';
import type { LabMission } from '../src/core/chemistry-data';
import {
  buildPartLabelsForScene,
  getInteractMeshesForScene,
  type MissionSceneRefs,
} from '../src/scene/mission-scene';

function makeMesh(id: string): THREE.Mesh {
  const m = new THREE.Mesh();
  m.userData = { id };
  return m;
}

function makeMockRefs(): MissionSceneRefs {
  return {
    sampleBottle: { id: 'unknown_sample', labelAnchor: new THREE.Object3D() },
    activeBottles: [
      {
        id: 'vinegar',
        label: 'Giấm ăn',
        formula: 'CH₃COOH',
        labelAnchor: new THREE.Object3D(),
        hitMesh: makeMesh('vinegar'),
      },
      {
        id: 'baking_soda',
        label: 'Baking soda',
        formula: 'NaHCO₃',
        labelAnchor: new THREE.Object3D(),
        hitMesh: makeMesh('baking_soda'),
      },
    ],
    toolsRig: {
      tools: {
        litmus: {
          id: 'litmus',
          group: new THREE.Group(),
          hitMesh: makeMesh('litmus'),
          haloMesh: new THREE.Mesh(),
          haloMat: new THREE.MeshBasicMaterial(),
          labelAnchor: new THREE.Object3D(),
          contactAnchor: new THREE.Object3D(),
          gripLocal: new THREE.Vector3(),
          homePos: new THREE.Vector3(),
          homeQuat: new THREE.Quaternion(),
          setActive: () => {},
          setVisible: () => {},
        },
        ph: {
          id: 'ph',
          group: new THREE.Group(),
          hitMesh: makeMesh('ph'),
          haloMesh: new THREE.Mesh(),
          haloMat: new THREE.MeshBasicMaterial(),
          labelAnchor: new THREE.Object3D(),
          contactAnchor: new THREE.Object3D(),
          gripLocal: new THREE.Vector3(),
          homePos: new THREE.Vector3(),
          homeQuat: new THREE.Quaternion(),
          setActive: () => {},
          setVisible: () => {},
        },
        conductivity: {
          id: 'conductivity',
          group: new THREE.Group(),
          hitMesh: makeMesh('conductivity'),
          haloMesh: new THREE.Mesh(),
          haloMat: new THREE.MeshBasicMaterial(),
          labelAnchor: new THREE.Object3D(),
          contactAnchor: new THREE.Object3D(),
          gripLocal: new THREE.Vector3(),
          homePos: new THREE.Vector3(),
          homeQuat: new THREE.Quaternion(),
          setActive: () => {},
          setVisible: () => {},
        },
      },
      burner: {
        group: new THREE.Group(),
        hitMesh: makeMesh('alcohol_burner'),
        labelAnchor: new THREE.Object3D(),
        setOn: () => {},
        setVisible: () => {},
        update: () => {},
      },
    },
    beaker: {
      labelAnchor: new THREE.Object3D(),
      hitMesh: makeMesh('target_beaker'),
    },
  };
}

const identifyMission: LabMission = {
  id: 'm1',
  kind: 'identify',
  title: 'Identify',
  goal: '',
  hint: '',
  targetId: 'lemon',
  candidateIds: ['lemon', 'vinegar'],
  requiredTools: ['litmus', 'ph'],
  maxScore: 100,
};

const reactionMissionNoHeat: LabMission = {
  id: 'm3',
  kind: 'reaction',
  title: 'Reaction',
  goal: '',
  hint: '',
  reagents: ['vinegar', 'baking_soda'],
  needsHeat: false,
  equation: '',
  phenomenon: '',
  fx: ['bubbles'],
  resultColor: '#ffffff',
  maxScore: 100,
};

const reactionMissionWithHeat: LabMission = {
  ...reactionMissionNoHeat,
  id: 'm5',
  needsHeat: true,
};

describe('mission-scene pure helpers', () => {
  it('builds labels for identify and reaction missions (with/without burner)', () => {
    const refs = makeMockRefs();
    expect(buildPartLabelsForScene(identifyMission, refs).map((l) => l.partId)).toEqual([
      'unknown_sample',
      'litmus',
      'ph',
      'conductivity',
    ]);

    expect(buildPartLabelsForScene(reactionMissionNoHeat, refs).map((l) => l.partId)).toEqual([
      'vinegar',
      'baking_soda',
      'target_beaker',
    ]);

    expect(buildPartLabelsForScene(reactionMissionWithHeat, refs).map((l) => l.partId)).toEqual([
      'vinegar',
      'baking_soda',
      'target_beaker',
      'alcohol_burner',
    ]);
  });

  it('excludes currently held bottle and tool from interact meshes', () => {
    const refs = makeMockRefs();
    const identifyIds = getInteractMeshesForScene(identifyMission, refs, 'vinegar', 'ph').map(
      (m) => (m.userData as { id: string }).id
    );
    expect(identifyIds).toEqual(['baking_soda', 'litmus', 'conductivity']);

    const reactionNoHeatIds = getInteractMeshesForScene(
      reactionMissionNoHeat,
      refs,
      'vinegar',
      null
    ).map((m) => (m.userData as { id: string }).id);
    expect(reactionNoHeatIds).toEqual(['baking_soda', 'target_beaker']);

    const reactionHeatIds = getInteractMeshesForScene(
      reactionMissionWithHeat,
      refs,
      null,
      null
    ).map((m) => (m.userData as { id: string }).id);
    expect(reactionHeatIds).toEqual([
      'vinegar',
      'baking_soda',
      'target_beaker',
      'alcohol_burner',
    ]);
  });
});
