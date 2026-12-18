import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { getMaterials } from '../../materials/Materials';

function addShadow(obj: THREE.Object3D): void {
  obj.traverse((c) => {
    if ((c as THREE.Mesh).isMesh) {
      c.castShadow = true;
      c.receiveShadow = true;
    }
  });
}

export function buildBasePlate(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  const plate = new THREE.Mesh(
    new RoundedBoxGeometry(0.14, 0.008, 0.085, 2, 0.002),
    mats.metalSteel
  );
  plate.position.y = 0.004;
  root.add(plate);

  // Decorative instanced mounting holes
  const cols = 7;
  const rows = 4;
  const holeGeo = new THREE.CylinderGeometry(0.0028, 0.0028, 0.0084, 10);
  const holes = new THREE.InstancedMesh(holeGeo, mats.metalDark, cols * rows);
  const dummy = new THREE.Object3D();
  let idx = 0;
  for (let r = 0; r < rows; r++) {
    for (let c = 0; c < cols; c++) {
      dummy.position.set(-0.054 + c * 0.018, 0.0042, -0.027 + r * 0.018);
      dummy.updateMatrix();
      holes.setMatrixAt(idx++, dummy.matrix);
    }
  }
  holes.instanceMatrix.needsUpdate = true;
  root.add(holes);

  // Highlighted mount pads at x = -0.024 (motor) and x = +0.024 (bracket)
  for (const mx of [-0.024, 0.024]) {
    const pad = new THREE.Mesh(
      new THREE.CylinderGeometry(0.007, 0.007, 0.002, 16),
      mats.metalBrass
    );
    pad.position.set(mx, 0.0085, 0);
    root.add(pad);
  }

  addShadow(root);
  return root;
}

export function buildBracket(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  // Horizontal foot
  const foot = new THREE.Mesh(
    new RoundedBoxGeometry(0.026, 0.005, 0.024, 2, 0.0015),
    mats.plasticBlue
  );
  foot.position.set(0, 0.0025, 0);
  root.add(foot);

  // Vertical upright up to y = 0.036
  const upright = new THREE.Mesh(
    new RoundedBoxGeometry(0.024, 0.034, 0.007, 2, 0.002),
    mats.plasticBlue
  );
  upright.position.set(0, 0.019, 0);
  root.add(upright);

  // Bearing collar at y = 0.026
  const bearing = new THREE.Mesh(
    new THREE.TorusGeometry(0.0068, 0.0024, 8, 18),
    mats.metalBrass
  );
  bearing.position.set(0, 0.026, 0);
  root.add(bearing);

  // Foot screw head (toggled visually when tightened)
  const screw = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0034, 0.0034, 0.003, 12),
    mats.metalSteel
  );
  screw.name = 'mount_screw';
  screw.position.set(0, 0.0065, 0.008);
  root.add(screw);

  addShadow(root);
  return root;
}

export function buildAxle(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  // Steel rod along Z axis, total length 0.072
  const rod = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0042, 0.0042, 0.072, 14),
    mats.metalSteel
  );
  rod.rotation.x = Math.PI / 2;
  root.add(rod);

  // Center collar
  const collar = new THREE.Mesh(
    new THREE.CylinderGeometry(0.006, 0.006, 0.006, 14),
    mats.metalBrass
  );
  collar.rotation.x = Math.PI / 2;
  root.add(collar);

  addShadow(root);
  return root;
}

export function buildWheel(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  const tire = new THREE.Mesh(
    new THREE.TorusGeometry(0.021, 0.0065, 10, 24),
    mats.rubber
  );
  root.add(tire);

  const hub = new THREE.Mesh(
    new THREE.CylinderGeometry(0.016, 0.016, 0.008, 18),
    mats.plasticRed
  );
  hub.rotation.x = Math.PI / 2;
  root.add(hub);

  const bore = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0055, 0.0055, 0.01, 12),
    mats.metalSteel
  );
  bore.rotation.x = Math.PI / 2;
  root.add(bore);

  addShadow(root);
  return root;
}

function makeGearShape(teeth: number, pitchRadius: number): THREE.Shape {
  const shape = new THREE.Shape();
  const addendum = 0.0026;
  const dedendum = 0.0026;
  const rOut = pitchRadius + addendum;
  const rIn = Math.max(0.005, pitchRadius - dedendum);
  const step = (Math.PI * 2) / teeth;

  for (let i = 0; i < teeth; i++) {
    const a0 = i * step;
    const a1 = a0 + step * 0.2;
    const a2 = a0 + step * 0.34;
    const a3 = a0 + step * 0.66;
    const a4 = a0 + step * 0.8;

    const p0x = Math.cos(a0) * rIn;
    const p0y = Math.sin(a0) * rIn;
    if (i === 0) shape.moveTo(p0x, p0y);
    else shape.lineTo(p0x, p0y);

    shape.lineTo(Math.cos(a1) * rIn, Math.sin(a1) * rIn);
    shape.lineTo(Math.cos(a2) * rOut, Math.sin(a2) * rOut);
    shape.lineTo(Math.cos(a3) * rOut, Math.sin(a3) * rOut);
    shape.lineTo(Math.cos(a4) * rIn, Math.sin(a4) * rIn);
  }
  shape.closePath();

  const hole = new THREE.Path();
  hole.absarc(0, 0, 0.0044, 0, Math.PI * 2, true);
  shape.holes.push(hole);

  return shape;
}

export function buildGear(teeth: number, pitchRadius: number, brass: boolean): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  const shape = makeGearShape(teeth, pitchRadius);
  const geo = new THREE.ExtrudeGeometry(shape, {
    depth: 0.006,
    bevelEnabled: true,
    bevelThickness: 0.0008,
    bevelSize: 0.0006,
    bevelSegments: 1,
    curveSegments: 8,
  });
  geo.translate(0, 0, -0.003);

  const spinGroup = new THREE.Group();
  spinGroup.name = 'gear_spin';
  const gearMesh = new THREE.Mesh(geo, brass ? mats.metalBrass : mats.metalSteel);
  spinGroup.add(gearMesh);

  // Indicator spoke so rotation is clearly visible
  const spoke = new THREE.Mesh(
    new THREE.BoxGeometry(pitchRadius * 0.7, 0.0028, 0.0082),
    mats.plasticRed
  );
  spoke.position.x = pitchRadius * 0.36;
  spinGroup.add(spoke);

  root.add(spinGroup);
  addShadow(root);
  return root;
}

export function buildMotor(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  // Foot bracket
  const foot = new THREE.Mesh(
    new RoundedBoxGeometry(0.028, 0.005, 0.026, 2, 0.0015),
    mats.plasticOrange
  );
  foot.position.set(0, 0.0025, 0);
  root.add(foot);

  // Motor cylinder body centered at y = 0.026
  const body = new THREE.Mesh(
    new THREE.CylinderGeometry(0.015, 0.015, 0.038, 18),
    mats.metalSteel
  );
  body.rotation.x = Math.PI / 2;
  body.position.set(0, 0.026, 0);
  root.add(body);

  // End cap
  const cap = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0152, 0.0152, 0.008, 18),
    mats.plasticOrange
  );
  cap.rotation.x = Math.PI / 2;
  cap.position.set(0, 0.026, -0.018);
  root.add(cap);

  // Output shaft sticking out along +Z to z = 0.030
  const shaft = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0035, 0.0035, 0.016, 12),
    mats.metalSteel
  );
  shaft.rotation.x = Math.PI / 2;
  shaft.position.set(0, 0.026, 0.025);
  root.add(shaft);

  const screw = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0034, 0.0034, 0.003, 12),
    mats.metalSteel
  );
  screw.name = 'mount_screw';
  screw.position.set(0, 0.0065, 0.009);
  root.add(screw);

  addShadow(root);
  return root;
}

export function buildScrewdriver(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  const handle = new THREE.Mesh(
    new THREE.CapsuleGeometry(0.0085, 0.044, 4, 12),
    mats.plasticYellow
  );
  handle.rotation.x = Math.PI / 2;
  handle.position.set(0, 0.0085, 0.022);
  root.add(handle);

  const shaft = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0024, 0.0024, 0.048, 10),
    mats.metalSteel
  );
  shaft.rotation.x = Math.PI / 2;
  shaft.position.set(0, 0.0085, -0.026);
  root.add(shaft);

  addShadow(root);
  return root;
}

export function buildWrench(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  const bar = new THREE.Mesh(
    new RoundedBoxGeometry(0.012, 0.0045, 0.078, 2, 0.0015),
    mats.metalSteel
  );
  bar.position.set(0, 0.004, 0);
  root.add(bar);

  for (const sz of [-0.04, 0.04]) {
    const jaw = new THREE.Mesh(
      new THREE.TorusGeometry(0.01, 0.0035, 6, 14, Math.PI * 1.45),
      mats.metalSteel
    );
    jaw.rotation.x = Math.PI / 2;
    jaw.rotation.z = sz < 0 ? 0.8 : -2.3;
    jaw.position.set(0, 0.004, sz);
    root.add(jaw);
  }

  addShadow(root);
  return root;
}
