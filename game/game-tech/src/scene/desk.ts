import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { getMaterials } from '../materials/materials';

export const DESK_TOP_Y = 0.75;

export interface SlotPose {
  x: number;
  y: number;
  z: number;
  rotY: number;
}

export class Desk {
  public readonly root = new THREE.Group();
  public readonly matSlots: SlotPose[] = [
    { x: -0.14, y: DESK_TOP_Y + 0.004, z: -0.14, rotY: 0 },
    { x: 0.16, y: DESK_TOP_Y + 0.004, z: -0.14, rotY: 0 },
  ];

  constructor() {
    const mats = getMaterials();

    // Main workbench tabletop: x in [-0.8, 0.8], z in [-0.65, 0.45], top surface at y = 0.75
    const topGeo = new RoundedBoxGeometry(1.62, 0.05, 1.12, 3, 0.014);
    const tabletop = new THREE.Mesh(topGeo, mats.woodDesk);
    tabletop.position.set(0, DESK_TOP_Y - 0.025, -0.1);
    tabletop.receiveShadow = true;
    tabletop.castShadow = true;
    tabletop.matrixAutoUpdate = false;
    tabletop.updateMatrix();
    this.root.add(tabletop);

    // Desk legs
    const legGeo = new THREE.BoxGeometry(0.055, 0.72, 0.055);
    const legCoords: [number, number][] = [
      [-0.73, -0.58],
      [0.73, -0.58],
      [-0.73, 0.38],
      [0.73, 0.38],
    ];
    for (const [lx, lz] of legCoords) {
      const leg = new THREE.Mesh(legGeo, mats.metalDark);
      leg.position.set(lx, 0.36, lz);
      leg.matrixAutoUpdate = false;
      leg.updateMatrix();
      this.root.add(leg);
    }

    // Green cutting mat centered in front of the student
    const matGeo = new RoundedBoxGeometry(0.64, 0.004, 0.44, 2, 0.002);
    const matMesh = new THREE.Mesh(matGeo, mats.cuttingMat);
    matMesh.position.set(0.01, DESK_TOP_Y + 0.002, -0.13);
    matMesh.receiveShadow = true;
    matMesh.matrixAutoUpdate = false;
    matMesh.updateMatrix();
    this.root.add(matMesh);

    // Plastic organizer trays on left & right wings
    const trayGeo = new RoundedBoxGeometry(0.32, 0.018, 0.24, 2, 0.006);
    for (const tx of [-0.56, 0.56]) {
      const tray = new THREE.Mesh(trayGeo, mats.plasticWhite);
      tray.position.set(tx, DESK_TOP_Y + 0.009, -0.04);
      tray.receiveShadow = true;
      tray.matrixAutoUpdate = false;
      tray.updateMatrix();
      this.root.add(tray);
    }
  }
}
