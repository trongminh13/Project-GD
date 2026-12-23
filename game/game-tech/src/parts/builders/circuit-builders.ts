import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { getMaterials } from '../../materials/materials';
import { createLcdTexture } from '../../materials/procedural-textures';

export const ITEM_SCALE = 1.6;

function addShadow(obj: THREE.Object3D): void {
  obj.traverse((c) => {
    if ((c as THREE.Mesh).isMesh) {
      c.castShadow = true;
      c.receiveShadow = true;
    }
  });
}

function makeBindingPost(capMat: THREE.Material): THREE.Group {
  const mats = getMaterials();
  const g = new THREE.Group();
  const base = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0048, 0.0055, 0.006, 12),
    mats.metalBrass
  );
  base.rotation.x = Math.PI / 2;
  g.add(base);

  const cap = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0042, 0.0045, 0.007, 12),
    capMat
  );
  cap.rotation.x = Math.PI / 2;
  cap.position.z = 0.005;
  g.add(cap);
  return g;
}

export function buildBatteryHolder(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  const tray = new THREE.Mesh(
    new RoundedBoxGeometry(0.068, 0.016, 0.056, 2, 0.003),
    mats.plasticBlack
  );
  tray.position.y = 0.008;
  root.add(tray);

  // Inner divider
  const div = new THREE.Mesh(new THREE.BoxGeometry(0.003, 0.014, 0.05), mats.plasticBlack);
  div.position.set(0, 0.013, 0);
  root.add(div);

  // Spring contacts
  for (const sx of [-0.014, 0.014]) {
    const c1 = new THREE.Mesh(new THREE.BoxGeometry(0.009, 0.011, 0.002), mats.metalSteel);
    c1.position.set(sx, 0.013, -0.025);
    root.add(c1);
    const c2 = new THREE.Mesh(new THREE.BoxGeometry(0.009, 0.011, 0.002), mats.metalSteel);
    c2.position.set(sx, 0.013, 0.025);
    root.add(c2);
  }

  const posPost = makeBindingPost(mats.plasticRed);
  posPost.position.set(-0.024, 0.014, 0.028);
  root.add(posPost);

  const negPost = makeBindingPost(mats.plasticBlack);
  negPost.position.set(0.024, 0.014, 0.028);
  root.add(negPost);

  addShadow(root);
  return root;
}

export function buildBatteryAA(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  // Body lies horizontally along Z (from -0.024 to +0.024)
  const body = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0072, 0.0072, 0.034, 16),
    mats.plasticBlack
  );
  body.rotation.x = Math.PI / 2;
  body.position.set(0, 0.0072, -0.006);
  root.add(body);

  const topJacket = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0073, 0.0073, 0.013, 16),
    mats.metalBrass
  );
  topJacket.rotation.x = Math.PI / 2;
  topJacket.position.set(0, 0.0072, 0.017);
  root.add(topJacket);

  const nub = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0028, 0.0028, 0.003, 12),
    mats.metalSteel
  );
  nub.rotation.x = Math.PI / 2;
  nub.position.set(0, 0.0072, 0.025);
  root.add(nub);

  addShadow(root);
  return root;
}

function buildAlligatorClip(bootMat: THREE.Material): THREE.Group {
  const mats = getMaterials();
  const clip = new THREE.Group();

  const sleeve = new THREE.Mesh(
    new RoundedBoxGeometry(0.0085, 0.0085, 0.018, 2, 0.002),
    bootMat
  );
  sleeve.position.z = -0.006;
  clip.add(sleeve);

  const jaw = new THREE.Mesh(
    new THREE.BoxGeometry(0.0055, 0.006, 0.012),
    mats.metalSteel
  );
  jaw.position.z = 0.006;
  clip.add(jaw);

  return clip;
}

export function buildAlligatorWire(color: 'red' | 'yellow' | 'black'): THREE.Object3D {
  const mats = getMaterials();
  const bootMat =
    color === 'red'
      ? mats.plasticRed
      : color === 'yellow'
        ? mats.plasticYellow
        : mats.plasticBlack;

  const root = new THREE.Group();
  const clipA = buildAlligatorClip(bootMat);
  clipA.name = 'wire_clip_a';
  clipA.position.set(-0.036, 0.005, 0);
  clipA.rotation.y = -Math.PI / 2;

  const clipB = buildAlligatorClip(bootMat);
  clipB.name = 'wire_clip_b';
  clipB.position.set(0.036, 0.005, 0);
  clipB.rotation.y = Math.PI / 2;

  root.add(clipA, clipB);

  const tubeMesh = new THREE.Mesh(new THREE.BufferGeometry(), bootMat);
  tubeMesh.name = 'wire_tube';
  root.add(tubeMesh);

  rebuildWireTube(root);
  addShadow(root);
  return root;
}

export function rebuildWireTube(wireRoot: THREE.Object3D): void {
  const clipA = wireRoot.getObjectByName('wire_clip_a');
  const clipB = wireRoot.getObjectByName('wire_clip_b');
  const tubeMesh = wireRoot.getObjectByName('wire_tube') as THREE.Mesh | undefined;
  if (!clipA || !clipB || !tubeMesh) return;

  wireRoot.updateMatrixWorld(true);
  const invRoot = new THREE.Matrix4().copy(wireRoot.matrixWorld).invert();

  const p0 = new THREE.Vector3(0, 0, -0.013)
    .applyMatrix4(clipA.matrixWorld)
    .applyMatrix4(invRoot);
  const p3 = new THREE.Vector3(0, 0, -0.013)
    .applyMatrix4(clipB.matrixWorld)
    .applyMatrix4(invRoot);

  const dirA = new THREE.Vector3(0, 0, -1)
    .transformDirection(clipA.matrixWorld)
    .transformDirection(invRoot);
  const dirB = new THREE.Vector3(0, 0, -1)
    .transformDirection(clipB.matrixWorld)
    .transformDirection(invRoot);

  const dist = p0.distanceTo(p3);
  const handleLen = Math.max(0.018, Math.min(0.055, dist * 0.4));

  const p1 = p0.clone().addScaledVector(dirA, handleLen);
  const p2 = p3.clone().addScaledVector(dirB, handleLen);

  // Gentle arch/sag so wire doesn't clip flat through the mat
  const midY = (p1.y + p2.y) * 0.5;
  p1.y = Math.max(0.006, midY + 0.018);
  p2.y = Math.max(0.006, midY + 0.018);

  const curve = new THREE.CubicBezierCurve3(p0, p1, p2, p3);
  const oldGeo = tubeMesh.geometry;
  tubeMesh.geometry = new THREE.TubeGeometry(curve, 22, 0.0028, 7, false);
  oldGeo.dispose();
}

export function buildSwitch(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  const base = new THREE.Mesh(
    new RoundedBoxGeometry(0.048, 0.012, 0.036, 2, 0.003),
    mats.plasticBlue
  );
  base.position.y = 0.006;
  root.add(base);

  for (const sx of [-0.019, 0.019]) {
    const post = makeBindingPost(mats.metalBrass);
    post.position.set(sx, 0.012, 0);
    post.rotation.y = sx < 0 ? -Math.PI / 2 : Math.PI / 2;
    root.add(post);
  }

  // Knife lever pivot
  const pivot = new THREE.Group();
  pivot.name = 'switch_lever';
  pivot.position.set(-0.01, 0.014, 0);

  const blade = new THREE.Mesh(
    new THREE.BoxGeometry(0.024, 0.003, 0.005),
    mats.metalCopper
  );
  blade.position.x = 0.012;
  pivot.add(blade);

  const knob = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0045, 0.0045, 0.009, 10),
    mats.plasticRed
  );
  knob.position.set(0.024, 0.004, 0);
  pivot.add(knob);

  // Default ON (flat)
  pivot.rotation.z = 0;
  root.add(pivot);

  addShadow(root);
  return root;
}

export function buildBulbSocket(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  const base = new THREE.Mesh(
    new RoundedBoxGeometry(0.046, 0.011, 0.046, 2, 0.003),
    mats.plasticWhite
  );
  base.position.y = 0.0055;
  root.add(base);

  const cup = new THREE.Mesh(
    new THREE.CylinderGeometry(0.013, 0.014, 0.014, 18),
    mats.metalBrass
  );
  cup.position.y = 0.016;
  root.add(cup);

  const rim = new THREE.Mesh(
    new THREE.TorusGeometry(0.013, 0.0022, 8, 18),
    mats.metalBrass
  );
  rim.rotation.x = Math.PI / 2;
  rim.position.y = 0.023;
  root.add(rim);

  for (const sx of [-0.02, 0.02]) {
    const post = makeBindingPost(mats.metalSteel);
    post.position.set(sx, 0.011, 0);
    post.rotation.y = sx < 0 ? -Math.PI / 2 : Math.PI / 2;
    root.add(post);
  }

  addShadow(root);
  return root;
}

export function buildBulb(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  const screwBase = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0095, 0.0085, 0.013, 16),
    mats.metalBrass
  );
  screwBase.position.y = 0.0065;
  root.add(screwBase);

  const glass = new THREE.Mesh(
    new THREE.SphereGeometry(0.0145, 18, 14),
    mats.bulbGlass
  );
  glass.position.y = 0.025;
  root.add(glass);

  const filamentMat = new THREE.MeshStandardMaterial({
    color: 0xffd27a,
    emissive: 0xffa020,
    emissiveIntensity: 0.05,
    roughness: 0.3,
  });
  const filament = new THREE.Mesh(
    new THREE.TorusGeometry(0.0045, 0.001, 6, 12),
    filamentMat
  );
  filament.name = 'bulb_filament';
  filament.position.y = 0.024;
  root.add(filament);

  addShadow(root);
  return root;
}

export function buildLedModule(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  const pcb = new THREE.Mesh(
    new RoundedBoxGeometry(0.044, 0.006, 0.032, 2, 0.002),
    mats.pcbGreen
  );
  pcb.position.y = 0.003;
  root.add(pcb);

  const domeMat = new THREE.MeshStandardMaterial({
    color: 0x38e56b,
    emissive: 0x18d850,
    emissiveIntensity: 0.06,
    roughness: 0.25,
    transparent: true,
    opacity: 0.88,
  });

  const ledBody = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0065, 0.0075, 0.012, 16),
    domeMat
  );
  ledBody.name = 'led_dome';
  ledBody.position.set(0, 0.012, 0);
  root.add(ledBody);

  const ledTop = new THREE.Mesh(
    new THREE.SphereGeometry(0.0065, 14, 10),
    domeMat
  );
  ledTop.name = 'led_top';
  ledTop.position.set(0, 0.018, 0);
  root.add(ledTop);

  // Small protective resistor
  const res = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0024, 0.0024, 0.012, 10),
    mats.plasticOrange
  );
  res.rotation.z = Math.PI / 2;
  res.position.set(0, 0.0085, 0.01);
  root.add(res);

  for (const sx of [-0.019, 0.019]) {
    const post = makeBindingPost(sx < 0 ? mats.plasticRed : mats.plasticBlack);
    post.position.set(sx, 0.008, 0);
    post.rotation.y = sx < 0 ? -Math.PI / 2 : Math.PI / 2;
    root.add(post);
  }

  addShadow(root);
  return root;
}

export function buildMultimeter(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  const body = new THREE.Mesh(
    new RoundedBoxGeometry(0.056, 0.018, 0.088, 3, 0.005),
    mats.plasticYellow
  );
  body.position.y = 0.009;
  root.add(body);

  const bezel = new THREE.Mesh(
    new RoundedBoxGeometry(0.044, 0.004, 0.028, 2, 0.002),
    mats.plasticBlack
  );
  bezel.position.set(0, 0.018, -0.022);
  root.add(bezel);

  const lcdTex = createLcdTexture('0.00 V');
  const lcdMat = new THREE.MeshBasicMaterial({ map: lcdTex });
  const screen = new THREE.Mesh(new THREE.PlaneGeometry(0.038, 0.02), lcdMat);
  screen.name = 'multimeter_lcd';
  screen.userData.lcdTex = lcdTex;
  screen.rotation.x = -Math.PI / 2;
  screen.position.set(0, 0.0205, -0.022);
  root.add(screen);

  const dial = new THREE.Mesh(
    new THREE.CylinderGeometry(0.014, 0.015, 0.006, 18),
    mats.plasticBlack
  );
  dial.position.set(0, 0.019, 0.014);
  root.add(dial);

  addShadow(root);
  return root;
}

export function buildPliers(): THREE.Object3D {
  const mats = getMaterials();
  const root = new THREE.Group();

  for (const side of [-1, 1]) {
    const handle = new THREE.Mesh(
      new THREE.CapsuleGeometry(0.0045, 0.044, 4, 8),
      mats.plasticRed
    );
    handle.rotation.x = Math.PI / 2;
    handle.rotation.z = side * 0.14;
    handle.position.set(side * 0.011, 0.005, 0.024);
    root.add(handle);

    const jaw = new THREE.Mesh(
      new THREE.BoxGeometry(0.004, 0.006, 0.024),
      mats.metalSteel
    );
    jaw.rotation.y = -side * 0.1;
    jaw.position.set(side * 0.003, 0.005, -0.014);
    root.add(jaw);
  }

  const rivet = new THREE.Mesh(
    new THREE.CylinderGeometry(0.0055, 0.0055, 0.008, 12),
    mats.metalDark
  );
  rivet.position.set(0, 0.005, -0.001);
  root.add(rivet);

  addShadow(root);
  return root;
}
