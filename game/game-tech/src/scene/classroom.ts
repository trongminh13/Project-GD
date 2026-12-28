import * as THREE from 'three';
import { mergeStaticByMaterial } from '../core/merge-by-material';
import { getMaterials } from '../materials/materials';

export function buildClassroom(): THREE.Group {
  const group = new THREE.Group();
  const mats = getMaterials();

  const roomW = 6.0;
  const roomH = 3.0;
  const roomD = 6.0;

  // Floor
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(roomW, roomD), mats.floorTile);
  floor.rotation.x = -Math.PI / 2;
  floor.receiveShadow = true;
  floor.matrixAutoUpdate = false;
  floor.updateMatrix();
  group.add(floor);

  // Ceiling
  const ceiling = new THREE.Mesh(
    new THREE.PlaneGeometry(roomW, roomD),
    new THREE.MeshStandardMaterial({ color: 0xf7f5ef, roughness: 0.95 })
  );
  ceiling.position.y = roomH;
  ceiling.rotation.x = Math.PI / 2;
  ceiling.matrixAutoUpdate = false;
  ceiling.updateMatrix();
  group.add(ceiling);

  // Back wall (behind teacher, z = -2.4)
  const addWallSection = (
    w: number,
    h: number,
    mat: THREE.Material,
    x: number,
    y: number,
    z: number,
    ry: number
  ) => {
    const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), mat);
    m.position.set(x, y, z);
    m.rotation.y = ry;
    m.receiveShadow = true;
    m.matrixAutoUpdate = false;
    m.updateMatrix();
    group.add(m);
  };

  // Back wall upper + lower wainscot
  addWallSection(roomW, 1.85, mats.wallUpper, 0, 2.075, -2.45, 0);
  addWallSection(roomW, 1.15, mats.wallLower, 0, 0.575, -2.44, 0);

  // Left wall (x = -2.5)
  addWallSection(roomD, 1.85, mats.wallUpper, -2.5, 2.075, 0, Math.PI / 2);
  addWallSection(roomD, 1.15, mats.wallLower, -2.49, 0.575, 0, Math.PI / 2);

  // Right wall (x = 2.5)
  addWallSection(roomD, 1.85, mats.wallUpper, 2.5, 2.075, 0, -Math.PI / 2);
  addWallSection(roomD, 1.15, mats.wallLower, 2.49, 0.575, 0, -Math.PI / 2);

  // Blackboard behind teacher
  const boardFrame = new THREE.Mesh(new THREE.BoxGeometry(2.15, 1.05, 0.045), mats.woodDesk);
  boardFrame.position.set(0, 1.68, -2.41);
  boardFrame.castShadow = false;
  boardFrame.receiveShadow = true;
  boardFrame.matrixAutoUpdate = false;
  boardFrame.updateMatrix();
  group.add(boardFrame);

  const board = new THREE.Mesh(new THREE.PlaneGeometry(2.02, 0.92), mats.blackboard);
  board.position.set(0, 1.68, -2.385);
  board.matrixAutoUpdate = false;
  board.updateMatrix();
  group.add(board);

  // Chalk tray
  const tray = new THREE.Mesh(new THREE.BoxGeometry(1.4, 0.03, 0.06), mats.woodDesk);
  tray.position.set(0, 1.15, -2.36);
  tray.matrixAutoUpdate = false;
  tray.updateMatrix();
  group.add(tray);

  // Wall clock above blackboard
  const clockFrame = new THREE.Mesh(
    new THREE.CylinderGeometry(0.15, 0.15, 0.035, 24),
    mats.plasticBlack
  );
  clockFrame.rotation.x = Math.PI / 2;
  clockFrame.position.set(0, 2.46, -2.41);
  clockFrame.matrixAutoUpdate = false;
  clockFrame.updateMatrix();
  group.add(clockFrame);

  const clockFace = new THREE.Mesh(
    new THREE.CircleGeometry(0.13, 24),
    mats.plasticWhite
  );
  clockFace.position.set(0, 2.46, -2.391);
  clockFace.matrixAutoUpdate = false;
  clockFace.updateMatrix();
  group.add(clockFace);

  const hourHand = new THREE.Mesh(new THREE.BoxGeometry(0.012, 0.065, 0.005), mats.plasticBlack);
  hourHand.position.set(0.02, 2.48, -2.387);
  hourHand.rotation.z = -0.7;
  hourHand.matrixAutoUpdate = false;
  hourHand.updateMatrix();
  group.add(hourHand);

  const minHand = new THREE.Mesh(new THREE.BoxGeometry(0.008, 0.095, 0.005), mats.plasticRed);
  minHand.position.set(-0.02, 2.49, -2.386);
  minHand.rotation.z = 0.5;
  minHand.matrixAutoUpdate = false;
  minHand.updateMatrix();
  group.add(minHand);

  // Glowing classroom window on left wall + subtle additive sun shaft
  const winPane = new THREE.Mesh(
    new THREE.PlaneGeometry(1.45, 1.1),
    new THREE.MeshBasicMaterial({ color: 0xf6fbff })
  );
  winPane.position.set(-2.46, 1.78, -0.6);
  winPane.rotation.y = Math.PI / 2;
  winPane.matrixAutoUpdate = false;
  winPane.updateMatrix();
  group.add(winPane);

  const winFrameH = new THREE.Mesh(new THREE.BoxGeometry(0.04, 0.035, 1.52), mats.plasticWhite);
  winFrameH.position.set(-2.45, 1.78, -0.6);
  winFrameH.matrixAutoUpdate = false;
  winFrameH.updateMatrix();
  group.add(winFrameH);

  const winFrameV = new THREE.Mesh(new THREE.BoxGeometry(0.04, 1.14, 0.035), mats.plasticWhite);
  winFrameV.position.set(-2.45, 1.78, -0.6);
  winFrameV.matrixAutoUpdate = false;
  winFrameV.updateMatrix();
  group.add(winFrameV);

  const shaftMat = new THREE.MeshBasicMaterial({
    color: 0xfff7e2,
    transparent: true,
    opacity: 0.055,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
    side: THREE.DoubleSide,
  });
  const sunShaft = new THREE.Mesh(new THREE.PlaneGeometry(1.8, 2.2), shaftMat);
  sunShaft.position.set(-1.35, 1.35, -0.45);
  sunShaft.rotation.set(0.25, Math.PI / 2.4, -0.32);
  sunShaft.matrixAutoUpdate = false;
  sunShaft.updateMatrix();
  group.add(sunShaft);

  // Bookshelf on right-back corner
  const shelfGroup = new THREE.Group();
  shelfGroup.position.set(1.72, 0, -2.18);
  const shelfBody = new THREE.Mesh(new THREE.BoxGeometry(0.75, 1.35, 0.32), mats.woodDesk);
  shelfBody.position.y = 0.675;
  shelfBody.receiveShadow = true;
  shelfGroup.add(shelfBody);

  const bookColors = [mats.plasticBlue, mats.plasticRed, mats.plasticGreen, mats.plasticYellow, mats.plasticOrange];
  for (let row = 0; row < 2; row++) {
    const baseY = row === 0 ? 0.56 : 1.02;
    for (let b = 0; b < 5; b++) {
      const book = new THREE.Mesh(
        new THREE.BoxGeometry(0.055, 0.22 + ((b + row) % 3) * 0.02, 0.18),
        bookColors[(b + row * 2) % bookColors.length]
      );
      book.position.set(-0.22 + b * 0.075, baseY, 0.1);
      shelfGroup.add(book);
    }
  }
  // Small plant pot on top of shelf
  const pot = new THREE.Mesh(new THREE.CylinderGeometry(0.075, 0.055, 0.12, 12), mats.plasticOrange);
  pot.position.set(0.18, 1.41, 0.02);
  shelfGroup.add(pot);
  const leaves = new THREE.Mesh(new THREE.DodecahedronGeometry(0.11, 0), mats.plasticGreen);
  leaves.position.set(0.18, 1.54, 0.02);
  shelfGroup.add(leaves);

  shelfGroup.traverse((o) => {
    o.matrixAutoUpdate = false;
    o.updateMatrix();
  });
  group.add(shelfGroup);

  // Teacher's desk across from the student (z = -0.78)
  const teacherDeskTop = new THREE.Mesh(new THREE.BoxGeometry(1.3, 0.045, 0.55), mats.woodDesk);
  teacherDeskTop.position.set(0, 0.725, -0.95);
  teacherDeskTop.receiveShadow = true;
  teacherDeskTop.matrixAutoUpdate = false;
  teacherDeskTop.updateMatrix();
  group.add(teacherDeskTop);

  const teacherDeskFront = new THREE.Mesh(new THREE.BoxGeometry(1.22, 0.68, 0.04), mats.woodDesk);
  teacherDeskFront.position.set(0, 0.36, -0.7);
  teacherDeskFront.matrixAutoUpdate = false;
  teacherDeskFront.updateMatrix();
  group.add(teacherDeskFront);

  mergeStaticByMaterial(group);
  group.traverse((o) => {
    o.matrixAutoUpdate = false;
    o.updateMatrix();
  });

  return group;
}
