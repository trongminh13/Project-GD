import * as THREE from 'three';
import { describe, expect, it, vi } from 'vitest';
import { createBottle, createTargetBeaker, disposeBottle } from '../src/scene/glassware';

describe('glassware bottle spout & disposal', () => {
  it('places spoutAnchor flush with the open glass neck top (0.132m)', () => {
    const bottle = createBottle({
      id: 'vinegar',
      kind: 'reagent',
      label: 'Giấm ăn',
      formula: 'CH₃COOH',
      color: '#f59e0b',
      position: new THREE.Vector3(),
    });
    expect(bottle.spoutAnchor.position.y).toBeCloseTo(0.132, 5);
  });

  it('disposes each unique geometry and material once including haloMesh', () => {
    const bottle = createBottle({
      id: 'hcl',
      kind: 'reagent',
      label: 'Axit loãng',
      formula: 'HCl',
      color: '#fde047',
      position: new THREE.Vector3(),
    });

    const geometries = new Set<THREE.BufferGeometry>();
    const materials = new Set<THREE.Material>();
    for (const obj of [bottle.group, bottle.haloMesh]) {
      obj.traverse((node) => {
        const mesh = node as THREE.Mesh;
        if (mesh.geometry) geometries.add(mesh.geometry);
        if (Array.isArray(mesh.material)) {
          for (const m of mesh.material) materials.add(m);
        } else if (mesh.material) {
          materials.add(mesh.material);
        }
      });
    }

    const geoSpies = [...geometries].map((g) => vi.spyOn(g, 'dispose'));
    const matSpies = [...materials].map((m) => vi.spyOn(m, 'dispose'));

    disposeBottle(bottle);

    for (const s of geoSpies) expect(s).toHaveBeenCalledTimes(1);
    for (const s of matSpies) expect(s).toHaveBeenCalledTimes(1);
  });

  it('disposes attached CanvasTexture maps once on disposeBottle()', () => {
    const bottle = createBottle({
      id: 'naoh',
      kind: 'reagent',
      label: 'NaOH',
      formula: 'NaOH',
      color: '#38bdf8',
      position: new THREE.Vector3(),
    });

    const tex = new THREE.Texture();
    const texSpy = vi.spyOn(tex, 'dispose');
    const matA = new THREE.MeshStandardMaterial({ map: tex });
    const matB = new THREE.MeshStandardMaterial({ map: tex });
    bottle.group.add(new THREE.Mesh(new THREE.PlaneGeometry(0.01, 0.01), matA));
    bottle.group.add(new THREE.Mesh(new THREE.PlaneGeometry(0.01, 0.01), matB));

    disposeBottle(bottle);
    expect(texSpy).toHaveBeenCalledTimes(1);
  });

  it('creates target beaker without unused InstancedMesh pools', () => {
    const beaker = createTargetBeaker(new THREE.Vector3());
    let instancedCount = 0;
    beaker.group.traverse((obj) => {
      if ((obj as THREE.InstancedMesh).isInstancedMesh) instancedCount += 1;
    });
    expect(instancedCount).toBe(0);
  });
});
