import * as THREE from 'three';
import { describe, expect, it } from 'vitest';
import { computeAlignedRoot } from '../src/assembly/align';

describe('computeAlignedRoot', () => {
  it('aligns portB onto portA face-to-face with matching up vectors', () => {
    const rootA = new THREE.Group();
    rootA.position.set(0.2, 0.75, -0.1);
    rootA.rotation.set(0.1, 0.4, -0.05);

    const portA = new THREE.Object3D();
    portA.position.set(0.05, 0.02, 0.03);
    // +Z = (1,0,0), +Y = (0,1,0)
    portA.rotation.y = Math.PI / 2;
    rootA.add(portA);

    const rootB = new THREE.Group();
    rootB.position.set(-0.3, 0.8, 0.2);
    rootB.rotation.set(-0.2, 1.1, 0.3);

    const portB = new THREE.Object3D();
    portB.position.set(-0.02, 0.01, -0.04);
    portB.rotation.x = 0.25;
    rootB.add(portB);

    const matBInA = computeAlignedRoot(rootA, portA, rootB, portB);

    // Apply matBInA to rootB inside rootA
    rootA.add(rootB);
    rootB.matrix.copy(matBInA);
    rootB.matrix.decompose(rootB.position, rootB.quaternion, rootB.scale);
    rootA.updateMatrixWorld(true);

    const posA = new THREE.Vector3();
    const posB = new THREE.Vector3();
    portA.getWorldPosition(posA);
    portB.getWorldPosition(posB);
    expect(posA.distanceTo(posB)).toBeLessThan(1e-5);

    const normA = new THREE.Vector3(0, 0, 1).transformDirection(portA.matrixWorld);
    const normB = new THREE.Vector3(0, 0, 1).transformDirection(portB.matrixWorld);
    expect(normA.dot(normB)).toBeCloseTo(-1, 5);

    const upA = new THREE.Vector3(0, 1, 0).transformDirection(portA.matrixWorld);
    const upB = new THREE.Vector3(0, 1, 0).transformDirection(portB.matrixWorld);
    expect(upA.dot(upB)).toBeCloseTo(1, 5);
  });
});
