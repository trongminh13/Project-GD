/**
 * lab-props.ts — 6 dụng cụ thí nghiệm (three.js, không cần file ảnh/model ngoài)
 * Gốc toạ độ: tâm đáy. Đơn vị: 1 ≈ 10 cm. Đổi cỡ bằng prop.group.scale.
 * Kính đẹp cần scene.environment (xem README cuối file).
 */
import * as THREE from 'three';

export interface LabProp {
  group: THREE.Group;
  /** Điểm để bàn tay nắm vào (toạ độ cục bộ). */
  grip: THREE.Object3D;
  height: number;
  update(timeSec: number): void;
  dispose(): void;
}

const COBALT = 0x1f4fd1;
const INK = '#14244d';
const V = (x: number, y: number) => new THREE.Vector2(x, y);

/* ---------- Vật liệu ---------- */
const std = (color: number, roughness = 0.4, metalness = 0) =>
  new THREE.MeshStandardMaterial({ color, roughness, metalness });
const plastic = (color: number) =>
  new THREE.MeshPhysicalMaterial({ color, roughness: 0.28, clearcoat: 1, clearcoatRoughness: 0.15 });
const steel = () => std(0xcfd6e4, 0.22, 1);

/** Kính giá rẻ (không dùng transmission) để chạy mượt trên WebView. */
function glass(geo: THREE.BufferGeometry): THREE.Group {
  const g = new THREE.Group();
  const body = new THREE.Mesh(
    geo,
    new THREE.MeshPhysicalMaterial({
      color: 0xdcecff,
      transparent: true,
      opacity: 0.13,
      roughness: 0.04,
      metalness: 0,
      clearcoat: 1,
      clearcoatRoughness: 0.02,
      envMapIntensity: 1.8,
      side: THREE.DoubleSide,
      depthWrite: false,
    })
  );
  body.renderOrder = 3;
  // Viền sáng kiểu fresnel: thứ làm kính "ra kính"
  const rim = new THREE.Mesh(
    geo,
    new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      blending: THREE.AdditiveBlending,
      side: THREE.FrontSide,
      uniforms: { uColor: { value: new THREE.Color(0x9fc4ff) } },
      vertexShader: `varying vec3 n; varying vec3 v;
      void main(){ vec4 mv = modelViewMatrix*vec4(position,1.0); n = normalize(normalMatrix*normal);
      v = -mv.xyz; gl_Position = projectionMatrix*mv; }`,
      fragmentShader: `uniform vec3 uColor; varying vec3 n; varying vec3 v;
      void main(){ float f = pow(1.0-abs(dot(normalize(n),normalize(v))),2.6);
      gl_FragColor = vec4(uColor, f*0.75); }`,
    })
  );
  rim.renderOrder = 4;
  g.add(body, rim);
  return g;
}

const lathe = (pts: THREE.Vector2[], seg = 64) => new THREE.LatheGeometry(pts, seg);
function mesh(geo: THREE.BufferGeometry, mat: THREE.Material, y = 0, x = 0, z = 0) {
  const m = new THREE.Mesh(geo, mat);
  m.position.set(x, y, z);
  m.castShadow = true;
  return m;
}
function ring(radius: number, tube: number, y: number, mat: THREE.Material) {
  const m = mesh(new THREE.TorusGeometry(radius, tube, 12, 72), mat, y);
  m.rotation.x = Math.PI / 2;
  return m;
}

/* ---------- Chữ vẽ bằng canvas (an toàn khi chạy test Node không DOM) ---------- */
function canvasTex(w: number, h: number, draw: (c: CanvasRenderingContext2D) => void) {
  if (typeof document === 'undefined') {
    return { tex: null as THREE.CanvasTexture | null, redraw: () => {} };
  }
  const cv = document.createElement('canvas');
  cv.width = w;
  cv.height = h;
  const c = cv.getContext('2d');
  if (!c) {
    return { tex: null as THREE.CanvasTexture | null, redraw: () => {} };
  }
  draw(c);
  const t = new THREE.CanvasTexture(cv);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 8;
  return {
    tex: t as THREE.CanvasTexture | null,
    redraw: () => {
      c.clearRect(0, 0, w, h);
      draw(c);
      t.needsUpdate = true;
    },
  };
}
const font = (px: number, weight = 700) =>
  `${weight} ${px}px system-ui, "Segoe UI", Roboto, sans-serif`;

/* ---------- Chất lỏng ---------- */
function liquid(radius: number, maxH: number, floor: number) {
  const mat = new THREE.MeshPhysicalMaterial({
    color: 0x58b7ff,
    transparent: true,
    opacity: 0.72,
    roughness: 0.12,
    clearcoat: 1,
    depthWrite: false,
  });
  const topMat = mat.clone();
  topMat.opacity = 0.9;
  const body = new THREE.Mesh(new THREE.BufferGeometry(), mat);
  const top = new THREE.Mesh(new THREE.CircleGeometry(radius, 64), topMat);
  top.rotation.x = -Math.PI / 2;
  body.renderOrder = 1;
  top.renderOrder = 2;
  const group = new THREE.Group();
  group.add(body, top);
  let level = -1;

  const setColor = (color: THREE.ColorRepresentation) => {
    mat.color.set(color);
    topMat.color.set(color).lerp(new THREE.Color(0xffffff), 0.28);
  };

  return {
    group,
    body,
    mat,
    topMat,
    setColor,
    set(next: number, color?: THREE.ColorRepresentation) {
      if (color !== undefined) {
        setColor(color);
      }
      next = THREE.MathUtils.clamp(next, 0, 1);
      // Tránh rebuild LatheGeometry liên tục khi lerp nhỏ mỗi frame trên mobile
      if (level >= 0 && Math.abs(next - level) < 0.005 && !(next <= 0.001 && level > 0.001)) {
        return;
      }
      level = next;
      group.visible = level > 0.001;
      if (!group.visible) return;
      const h = level * maxH;
      body.geometry.dispose();
      body.geometry = lathe([
        V(0, floor),
        V(radius - 0.025, floor),
        V(radius, floor + 0.03),
        V(radius, floor + h),
      ]);
      top.position.y = floor + h;
    },
  };
}

function finish(
  group: THREE.Group,
  id: string,
  height: number,
  gripY: number,
  update: (t: number) => void = () => {}
): LabProp {
  const grip = new THREE.Object3D();
  grip.name = 'grip';
  grip.position.set(0, gripY, 0);
  group.add(grip);
  group.name = id;
  group.userData.propId = id;
  return {
    group,
    grip,
    height,
    update,
    dispose() {
      group.traverse((o) => {
        const m = o as THREE.Mesh;
        m.geometry?.dispose();
        const mats = Array.isArray(m.material) ? m.material : m.material ? [m.material] : [];
        mats.forEach((mm) => {
          (mm as THREE.MeshStandardMaterial).map?.dispose();
          mm.dispose();
        });
      });
      group.removeFromParent();
    },
  };
}

/* ================= 1. LỌ MẪU ================= */
export function createSampleBottle(
  opts: {
    title?: string;
    sub?: string;
    color?: THREE.ColorRepresentation;
    level?: number;
  } = {}
) {
  const g = new THREE.Group();
  const R = 0.36;
  g.add(
    glass(
      lathe([
        V(0, 0),
        V(R - 0.05, 0),
        V(R - 0.01, 0.02),
        V(R, 0.07),
        V(R, 0.72),
        V(R - 0.03, 0.8),
        V(0.2, 0.9),
        V(0.15, 0.95),
        V(0.15, 1.07),
        V(0.19, 1.09),
        V(0.19, 1.12),
        V(0.14, 1.13),
      ])
    )
  );
  const liq = liquid(R - 0.04, 0.68, 0.05);
  liq.set(opts.level ?? 0.72, opts.color ?? 0x58b7ff);
  g.add(liq.group);

  const label = canvasTex(512, 256, (c) => {
    c.fillStyle = '#fbf8ee';
    c.fillRect(0, 0, 512, 256);
    c.fillStyle = '#1f4fd1';
    c.fillRect(0, 0, 512, 46);
    c.fillStyle = '#c4294a';
    c.fillRect(0, 46, 512, 8);
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.fillStyle = '#fff';
    c.font = font(27);
    c.fillText('PHÒNG THÍ NGHIỆM', 256, 24);
    c.fillStyle = INK;
    const title = opts.title ?? 'MẪU X';
    c.font = font(title.length > 9 ? 54 : 80, 800);
    c.fillText(title, 256, 137);
    c.fillStyle = '#5a678a';
    c.font = font(32, 600);
    c.fillText(opts.sub ?? 'Chưa xác định', 256, 214);
  });
  const lab = new THREE.Mesh(
    new THREE.CylinderGeometry(R + 0.004, R + 0.004, 0.36, 64, 1, true, -1.05, 2.1),
    new THREE.MeshStandardMaterial({
      ...(label.tex ? { map: label.tex } : {}),
      roughness: 0.85,
    })
  );
  lab.position.y = 0.4;
  lab.renderOrder = 5;
  g.add(lab);

  const stopper = new THREE.Group();
  stopper.add(
    mesh(
      lathe([
        V(0, 1.06),
        V(0.125, 1.06),
        V(0.14, 1.13),
        V(0.2, 1.14),
        V(0.215, 1.17),
        V(0.215, 1.27),
        V(0.19, 1.31),
        V(0, 1.32),
      ]),
      plastic(COBALT)
    )
  );
  stopper.add(ring(0.217, 0.01, 1.22, std(0xffd36b, 0.25, 0.9)));
  g.add(stopper);

  return Object.assign(finish(g, 'sample-bottle', 1.32, 0.55), {
    stopper,
    liquidBody: liq.body,
    liquidMat: liq.mat,
    liquidTopMat: liq.topMat,
    setLiquid: (level: number, color?: THREE.ColorRepresentation) => liq.set(level, color),
    setLiquidColor: (color: THREE.ColorRepresentation) => liq.setColor(color),
    setOpen: (open: boolean) => {
      stopper.visible = !open;
    },
  });
}

/* ================= 2. CỐC PHẢN ỨNG ================= */
export function createBeaker(
  opts: { color?: THREE.ColorRepresentation; level?: number; withEffects?: boolean } = {}
) {
  const withEffects = opts.withEffects ?? true;
  const g = new THREE.Group();
  const R = 0.48,
    H = 1.05;
  const geo = lathe(
    [
      V(0, 0),
      V(R - 0.06, 0),
      V(R - 0.015, 0.02),
      V(R, 0.08),
      V(R, H - 0.05),
      V(R + 0.02, H),
      V(R + 0.04, H + 0.015),
    ],
    96
  );
  // Kéo mỏ rót về phía +X
  const p = geo.attributes.position as THREE.BufferAttribute;
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i),
      y = p.getY(i),
      z = p.getZ(i);
    const a = Math.atan2(z, x);
    const k = Math.exp(-(a * a) / 0.045) * THREE.MathUtils.smoothstep(y, H - 0.2, H + 0.015);
    p.setXYZ(i, x * (1 + 0.24 * k), y, z * (1 + 0.24 * k));
  }
  geo.computeVertexNormals();
  g.add(glass(geo));

  const marks = canvasTex(512, 512, (c) => {
    c.strokeStyle = c.fillStyle = 'rgba(235,245,255,.95)';
    c.textBaseline = 'middle';
    c.font = font(34);
    for (let i = 1; i <= 8; i++) {
      const y = 512 - i * 56,
        major = i % 2 === 0;
      c.lineWidth = major ? 7 : 4;
      c.beginPath();
      c.moveTo(130, y);
      c.lineTo(major ? 270 : 210, y);
      c.stroke();
      if (major) c.fillText(`${i * 25}`, 290, y);
    }
    c.font = font(30, 600);
    c.fillText('mL', 290, 30);
  });
  const scale = new THREE.Mesh(
    new THREE.CylinderGeometry(R + 0.003, R + 0.003, 0.86, 48, 1, true, -0.75, 1.5),
    new THREE.MeshBasicMaterial({
      ...(marks.tex ? { map: marks.tex } : {}),
      transparent: true,
      depthWrite: false,
    })
  );
  scale.position.y = 0.48;
  scale.renderOrder = 5;
  g.add(scale);

  const liq = liquid(R - 0.04, 0.88, 0.05);
  liq.set(opts.level ?? 0.45, opts.color ?? 0x7fd3ff);
  g.add(liq.group);
  let level = opts.level ?? 0.45;

  let bubbles: THREE.InstancedMesh | null = null;
  let flakes: THREE.InstancedMesh | null = null;
  const N = 46;
  const dummy = new THREE.Object3D();
  const rnd = (i: number, k: number) => {
    const s = Math.sin(i * 91.7 + k * 47.3) * 43758.5;
    return s - Math.floor(s);
  };
  if (withEffects) {
    bubbles = new THREE.InstancedMesh(
      new THREE.SphereGeometry(0.02, 10, 8),
      new THREE.MeshBasicMaterial({
        color: 0xffffff,
        transparent: true,
        opacity: 0.75,
        depthWrite: false,
      }),
      N
    );
    bubbles.renderOrder = 2;
    bubbles.visible = false;
    bubbles.frustumCulled = false;
    flakes = new THREE.InstancedMesh(
      new THREE.IcosahedronGeometry(0.035, 0),
      std(0x6fb4ff, 0.8),
      90
    );
    flakes.visible = false;
    for (let i = 0; i < flakes.count; i++) {
      const r = Math.sqrt(rnd(i, 1)) * (R - 0.09),
        a = rnd(i, 2) * Math.PI * 2;
      dummy.position.set(Math.cos(a) * r, 0.07 + rnd(i, 3) * 0.1 * (1 - r / R), Math.sin(a) * r);
      dummy.rotation.set(rnd(i, 4) * 3, rnd(i, 5) * 3, 0);
      dummy.scale.setScalar(0.5 + rnd(i, 6));
      dummy.updateMatrix();
      flakes.setMatrixAt(i, dummy.matrix);
    }
    dummy.rotation.set(0, 0, 0);
    g.add(bubbles, flakes);
  }

  const update = (t: number) => {
    if (!bubbles || !bubbles.visible) return;
    const h = Math.max(level * 0.88, 0.02);
    for (let i = 0; i < N; i++) {
      const f = (t * (0.35 + rnd(i, 7) * 0.45) + rnd(i, 8)) % 1;
      const r = Math.sqrt(rnd(i, 1)) * (R - 0.09),
        a = rnd(i, 2) * Math.PI * 2 + f * 0.8;
      dummy.position.set(Math.cos(a) * r, 0.06 + f * h, Math.sin(a) * r);
      dummy.scale.setScalar(0.45 + rnd(i, 9) * f);
      dummy.updateMatrix();
      bubbles.setMatrixAt(i, dummy.matrix);
    }
    bubbles.instanceMatrix.needsUpdate = true;
  };

  return Object.assign(finish(g, 'beaker', H, 0.55, update), {
    liquidBody: liq.body,
    liquidMat: liq.mat,
    liquidTopMat: liq.topMat,
    setLiquid(next: number, color?: THREE.ColorRepresentation) {
      level = next;
      liq.set(next, color);
      if (bubbles && next <= 0.001) bubbles.visible = false;
    },
    setLiquidColor: (color: THREE.ColorRepresentation) => liq.setColor(color),
    setBubbling(on: boolean) {
      if (bubbles) bubbles.visible = on && level > 0.001;
    },
    setPrecipitate(color: THREE.ColorRepresentation | null) {
      if (!flakes) return;
      flakes.visible = color !== null;
      if (color !== null) (flakes.material as THREE.MeshStandardMaterial).color.set(color);
    },
  });
}

/* ================= 3. GIẤY QUỲ TÍM ================= */
export function createLitmusPaper() {
  const g = new THREE.Group();
  const content = new THREE.Group();
  content.scale.setScalar(1.2);
  g.add(content);

  // Hộp đựng mở nắp
  content.add(mesh(new THREE.BoxGeometry(0.56, 0.12, 0.36), plastic(COBALT), 0.06, -0.12));
  content.add(mesh(new THREE.BoxGeometry(0.5, 0.03, 0.3), std(0x0f1f55, 0.7), 0.125, -0.12));
  for (let i = 0; i < 5; i++) {
    const s = mesh(
      new THREE.BoxGeometry(0.44, 0.008, 0.042),
      std(0x8a5bb5, 0.9),
      0.145 + i * 0.004,
      -0.12,
      -0.1 + i * 0.05
    );
    s.rotation.y = (i - 2) * 0.025;
    content.add(s);
  }
  const front = canvasTex(512, 110, (c) => {
    c.fillStyle = '#fbf8ee';
    c.fillRect(0, 0, 512, 110);
    c.fillStyle = INK;
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.font = font(54, 800);
    c.fillText('QUỲ TÍM', 256, 58);
  });
  content.add(
    mesh(
      new THREE.PlaneGeometry(0.46, 0.098),
      new THREE.MeshStandardMaterial({
        ...(front.tex ? { map: front.tex } : {}),
        roughness: 0.8,
      }),
      0.06,
      -0.12,
      0.1815
    )
  );

  // Đế đỡ dải quỳ
  content.add(mesh(new THREE.CylinderGeometry(0.13, 0.15, 0.07, 32), steel(), 0.035, 0.32));

  // Dải quỳ cầm được (scale riêng để giữ pickGroup.scale === (1,1,1))
  let color = '#8a5bb5',
    dip = 0;
  const paper = canvasTex(96, 512, (c) => {
    c.fillStyle = '#8a5bb5';
    c.fillRect(0, 0, 96, 512);
    if (dip > 0) {
      const y = 512 * (1 - dip);
      const grad = c.createLinearGradient(0, y - 40, 0, y + 30);
      grad.addColorStop(0, '#8a5bb5');
      grad.addColorStop(1, color);
      c.fillStyle = grad;
      c.fillRect(0, y - 40, 96, 512 - y + 40);
    }
    for (let i = 0; i < 700; i++) {
      c.fillStyle = i % 2 ? 'rgba(255,255,255,.09)' : 'rgba(30,0,60,.09)';
      c.fillRect((i * 53) % 96, (i * 131) % 512, 3, 3);
    }
  });
  const stripMat = new THREE.MeshStandardMaterial({
    ...(paper.tex ? { map: paper.tex } : {}),
    color: paper.tex ? 0xffffff : 0x8a5bb5,
    roughness: 0.92,
  });
  const strip = new THREE.Group();
  const stripMesh = mesh(new THREE.BoxGeometry(0.13, 0.92, 0.012), stripMat, 0.46);
  strip.add(stripMesh);
  strip.position.set(0.32, 0.04, 0);
  strip.rotation.z = -0.16;
  content.add(strip);

  const prop = finish(g, 'litmus', 1.18, 0.84);
  prop.grip.position.set(0.52, 0.89, 0);
  return Object.assign(prop, {
    content,
    strip,
    stripMesh,
    stripMat,
    /** vd: axit '#e0405e', bazơ '#2f6fe0'; portion = phần bị nhúng (0..1) */
    setColor(next: string, portion = 0.45) {
      color = next;
      dip = portion;
      if (paper.tex) {
        paper.redraw();
      } else {
        stripMat.color.set(portion > 0 ? next : 0x8a5bb5);
      }
    },
    reset() {
      dip = 0;
      if (paper.tex) {
        paper.redraw();
      } else {
        stripMat.color.set(0x8a5bb5);
      }
    },
  });
}

/* ---------- Thân máy cầm tay dùng chung ---------- */
function roundedBox(w: number, h: number, d: number, r: number, mat: THREE.Material) {
  const s = new THREE.Shape();
  const x = -w / 2,
    y = -h / 2;
  s.moveTo(x + r, y);
  s.lineTo(x + w - r, y);
  s.quadraticCurveTo(x + w, y, x + w, y + r);
  s.lineTo(x + w, y + h - r);
  s.quadraticCurveTo(x + w, y + h, x + w - r, y + h);
  s.lineTo(x + r, y + h);
  s.quadraticCurveTo(x, y + h, x, y + h - r);
  s.lineTo(x, y + r);
  s.quadraticCurveTo(x, y, x + r, y);
  const b = 0.028;
  const geo = new THREE.ExtrudeGeometry(s, {
    depth: d - b * 2,
    bevelEnabled: true,
    bevelThickness: b,
    bevelSize: b,
    bevelSegments: 4,
  });
  geo.translate(0, 0, -(d - b * 2) / 2);
  return mesh(geo, mat);
}
function lcd(w: number, h: number, title: string) {
  let value = '––',
    note = 'SẴN SÀNG',
    tint = '#7dffd4';
  const t = canvasTex(384, 256, (c) => {
    c.fillStyle = '#071a2e';
    c.fillRect(0, 0, 384, 256);
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.fillStyle = '#7fa7d8';
    c.font = font(32);
    c.fillText(title, 192, 36);
    c.fillStyle = tint;
    c.shadowColor = tint;
    c.shadowBlur = 18;
    c.font = font(112, 800);
    c.fillText(value, 192, 130);
    c.shadowBlur = 0;
    c.font = font(32, 600);
    c.fillText(note, 192, 220);
  });
  const m = new THREE.Mesh(
    new THREE.PlaneGeometry(w, h),
    new THREE.MeshBasicMaterial({
      ...(t.tex ? { map: t.tex } : { color: 0x071a2e }),
      toneMapped: false,
    })
  );
  return {
    mesh: m,
    show(v: string, n: string, c = '#7dffd4') {
      value = v;
      note = n;
      tint = c;
      t.redraw();
    },
  };
}

/* ================= 4. ĐẦU ĐO pH (dạng bút) ================= */
export function createPhProbe() {
  const g = new THREE.Group();
  const body = roundedBox(0.42, 0.7, 0.2, 0.09, plastic(0xf4f7fc));
  body.position.y = 1.02;
  g.add(body);
  const cap = roundedBox(0.34, 0.14, 0.18, 0.06, plastic(COBALT));
  cap.position.y = 1.43;
  g.add(cap);
  const screen = lcd(0.32, 0.23, 'pH');
  screen.mesh.position.set(0, 1.12, 0.103);
  g.add(screen.mesh);
  [
    [-0.08, 0xc4294a],
    [0.08, COBALT],
  ].forEach(([x, c]) => {
    const b = mesh(
      new THREE.CylinderGeometry(0.04, 0.04, 0.03, 24),
      plastic(c as number),
      0.83,
      x as number,
      0.11
    );
    b.rotation.x = Math.PI / 2;
    g.add(b);
  });
  g.add(mesh(new THREE.CylinderGeometry(0.12, 0.085, 0.14, 40), plastic(COBALT), 0.6));
  const tube = glass(new THREE.CylinderGeometry(0.058, 0.058, 0.42, 32, 1, true));
  tube.position.y = 0.33;
  g.add(tube);
  g.add(mesh(new THREE.CylinderGeometry(0.01, 0.01, 0.44, 8), steel(), 0.34));
  const bulb = glass(new THREE.SphereGeometry(0.075, 32, 24));
  bulb.position.y = 0.09;
  g.add(bulb);
  g.add(mesh(new THREE.SphereGeometry(0.028, 16, 12), std(0xffd36b, 0.3, 0.8), 0.09));
  // Vòng bảo vệ đầu đo
  for (let i = 0; i < 3; i++) {
    const a = (i / 3) * Math.PI * 2 + 0.5;
    g.add(
      mesh(
        new THREE.CylinderGeometry(0.012, 0.012, 0.5, 10),
        plastic(COBALT),
        0.29,
        Math.cos(a) * 0.1,
        Math.sin(a) * 0.1
      )
    );
  }
  g.add(ring(0.1, 0.014, 0.04, plastic(COBALT)));
  return Object.assign(finish(g, 'ph-probe', 1.5, 1.0), {
    setReading(ph: number | null) {
      if (ph === null) return screen.show('––', 'SẴN SÀNG');
      if (ph < 6.5) screen.show(ph.toFixed(1), 'AXIT', '#ff8095');
      else if (ph > 7.5) screen.show(ph.toFixed(1), 'BAZƠ', '#8fb8ff');
      else screen.show(ph.toFixed(1), 'TRUNG TÍNH');
    },
  });
}

/* ================= 5. MÁY ĐO DẪN ĐIỆN ================= */
export function createConductivityMeter() {
  const g = new THREE.Group();
  const body = roundedBox(0.74, 0.62, 0.3, 0.1, plastic(COBALT));
  body.position.y = 0.95;
  g.add(body);
  const face = roundedBox(0.62, 0.5, 0.07, 0.07, plastic(0xf4f7fc));
  face.position.set(0, 0.95, 0.14);
  g.add(face);
  const screen = lcd(0.45, 0.28, 'DẪN ĐIỆN');
  screen.mesh.position.set(0, 1.0, 0.178);
  g.add(screen.mesh);
  const ledMat = new THREE.MeshStandardMaterial({
    color: 0x57452a,
    emissive: 0xffc53d,
    emissiveIntensity: 0,
    roughness: 0.2,
  });
  g.add(mesh(new THREE.SphereGeometry(0.085, 32, 24), ledMat, 1.34));
  g.add(mesh(new THREE.CylinderGeometry(0.105, 0.12, 0.055, 32), steel(), 1.285));
  const halo = new THREE.PointLight(0xffc53d, 0, 2.2);
  halo.position.set(0, 1.4, 0.1);
  g.add(halo);
  for (const x of [-0.14, 0.14]) {
    g.add(mesh(new THREE.CylinderGeometry(0.07, 0.055, 0.12, 24), std(0x17233f, 0.6), 0.59, x));
    g.add(mesh(new THREE.CylinderGeometry(0.026, 0.026, 0.52, 20), steel(), 0.28, x));
    g.add(mesh(new THREE.SphereGeometry(0.026, 16, 12), steel(), 0.026, x));
  }
  g.add(mesh(new THREE.BoxGeometry(0.34, 0.05, 0.08), std(0x17233f, 0.6), 0.34));
  let strength = 0;
  const update = (t: number) => {
    const flicker = strength === 1 ? 0.85 + Math.sin(t * 11) * 0.15 : 1;
    ledMat.emissiveIntensity = strength * 1.5 * flicker;
    halo.intensity = strength * 0.9 * flicker;
  };
  return Object.assign(finish(g, 'conductivity-meter', 1.43, 0.95, update), {
    ledMat,
    halo,
    /** 0 = không dẫn, 1 = yếu, 2 = mạnh, null = chờ */
    setConductivity(level: 0 | 1 | 2 | null) {
      strength = level ?? 0;
      if (level === null) {
        screen.show('––', 'SẴN SÀNG');
      } else {
        screen.show(
          ['✕', '◐', '●'][level],
          ['KHÔNG DẪN', 'DẪN YẾU', 'DẪN MẠNH'][level],
          ['#9db0c8', '#ffd98a', '#ffc53d'][level]
        );
      }
      update(0);
    },
  });
}

/* ================= 6. ĐÈN CỒN ================= */
function flameMesh(r: number, h: number, inner: number, outer: number, strength: number) {
  const pts: THREE.Vector2[] = [];
  for (let i = 0; i <= 24; i++) {
    const t = i / 24;
    pts.push(
      V(Math.max(0.001, r * Math.sin(Math.PI * Math.pow(t, 0.62)) * (1 - t * 0.35)), t * h)
    );
  }
  const mat = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    uniforms: {
      uTime: { value: 0 },
      uH: { value: h },
      uA: { value: new THREE.Color(inner) },
      uB: { value: new THREE.Color(outer) },
      uS: { value: strength },
    },
    vertexShader: `uniform float uTime, uH; varying float k; varying vec3 n; varying vec3 v;
      void main(){ vec3 p = position; k = p.y/uH;
        p.x += sin(uTime*9.0 + k*5.0)*0.028*k*k; p.z += cos(uTime*7.0 + k*4.0)*0.02*k*k;
        p.y *= 1.0 + sin(uTime*13.0)*0.04;
        vec4 mv = modelViewMatrix*vec4(p,1.0); n = normalize(normalMatrix*normal); v = -mv.xyz;
        gl_Position = projectionMatrix*mv; }`,
    fragmentShader: `uniform vec3 uA, uB; uniform float uS; varying float k; varying vec3 n; varying vec3 v;
      void main(){ float f = abs(dot(normalize(n),normalize(v)));
        vec3 c = mix(uA, uB, smoothstep(0.12,0.55,k));
        gl_FragColor = vec4(c, pow(f,1.4)*(1.0-smoothstep(0.7,1.0,k))*uS); }`,
  });
  return new THREE.Mesh(lathe(pts, 32), mat);
}

export function createAlcoholLamp(opts: { lit?: boolean } = {}) {
  const g = new THREE.Group();
  g.add(
    glass(
      lathe([
        V(0, 0),
        V(0.3, 0),
        V(0.34, 0.03),
        V(0.3, 0.08),
        V(0.44, 0.2),
        V(0.46, 0.34),
        V(0.4, 0.48),
        V(0.24, 0.57),
        V(0.15, 0.6),
        V(0.15, 0.65),
      ])
    )
  );
  const fuel = mesh(
    lathe([V(0, 0.09), V(0.27, 0.09), V(0.4, 0.2), V(0.42, 0.3), V(0, 0.3)]),
    new THREE.MeshPhysicalMaterial({
      color: 0x8a6cff,
      transparent: true,
      opacity: 0.7,
      roughness: 0.1,
      depthWrite: false,
    })
  );
  fuel.renderOrder = 1;
  g.add(fuel);
  const cotton = std(0xf1e6cc, 1);
  const curve = new THREE.CatmullRomCurve3([
    new THREE.Vector3(0.14, 0.12, 0),
    new THREE.Vector3(0.06, 0.28, 0.03),
    new THREE.Vector3(0, 0.5, 0),
    new THREE.Vector3(0, 0.74, 0),
  ]);
  g.add(mesh(new THREE.TubeGeometry(curve, 40, 0.032, 10), cotton));
  g.add(mesh(new THREE.SphereGeometry(0.038, 16, 12), std(0x2b2320, 1), 0.765));
  g.add(mesh(new THREE.CylinderGeometry(0.09, 0.19, 0.11, 40), steel(), 0.68));
  g.add(ring(0.185, 0.022, 0.63, steel()));
  g.add(ring(0.093, 0.012, 0.735, steel()));

  const cap = new THREE.Group();
  cap.add(glass(lathe([V(0.17, 0), V(0.17, 0.22), V(0.13, 0.27), V(0, 0.29)])));
  cap.add(ring(0.172, 0.012, 0.012, plastic(COBALT)));
  cap.position.set(0.68, 0, 0.1);
  g.add(cap);

  const flame = new THREE.Group();
  const outer = flameMesh(0.13, 0.5, 0x3a6bff, 0xff8a1e, 0.95);
  const core = flameMesh(0.06, 0.26, 0x7fb4ff, 0xfff1b0, 1);
  flame.add(outer, core);
  flame.position.y = 0.73;
  outer.renderOrder = 6;
  core.renderOrder = 7;
  const light = new THREE.PointLight(0xffa040, 0.4, 0.9, 2);
  light.position.y = 0.98;
  g.add(flame, light);

  let lit = opts.lit ?? false;
  const apply = () => {
    flame.visible = lit;
    if (!lit) light.intensity = 0;
  };
  apply();
  const update = (t: number) => {
    if (!lit) return;
    for (const m of [outer, core]) (m.material as THREE.ShaderMaterial).uniforms.uTime.value = t;
    light.intensity = 0.38 + Math.sin(t * 12) * 0.05 + Math.sin(t * 23) * 0.03;
  };
  return Object.assign(finish(g, 'alcohol-lamp', 0.8, 0.34, update), {
    cap,
    isLit: () => lit,
    setLit(on: boolean) {
      lit = on;
      cap.visible = true;
      cap.position.set(0.68, 0, 0.1);
      apply();
    },
  });
}
