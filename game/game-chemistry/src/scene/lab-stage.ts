import * as THREE from 'three';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { QualityManager } from '../../../shared/three-kit';
import { LAB_PALETTE } from './lab-theme';

export const LAB_TOP_Y = 0.75;

export interface LabStage {
  scene: THREE.Scene;
  camera: THREE.PerspectiveCamera;
  renderer: THREE.WebGLRenderer;
  quality: QualityManager;
  tableTopY: number;
  glowLight: THREE.PointLight;
  dispose: () => void;
  resize: () => void;
}

function fitLabFov(aspect: number): number {
  const baseFov = 58;
  if (aspect < 1.6) {
    return THREE.MathUtils.clamp(baseFov + (1.6 - aspect) * 18, baseFov, 70);
  }
  return baseFov;
}

export function createLabStage(container: HTMLElement): LabStage {
  const isTouch =
    typeof navigator !== 'undefined' &&
    ((navigator.maxTouchPoints ?? 0) > 0 ||
      (typeof window !== 'undefined' &&
        window.matchMedia?.('(pointer: coarse)').matches));

  const quality = new QualityManager();
  const qCfg = quality.config;

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(LAB_PALETTE.background);
  scene.fog = new THREE.Fog(
    LAB_PALETTE.fog,
    LAB_PALETTE.fogNear,
    LAB_PALETTE.fogFar
  );

  const initAspect = Math.max(1, container.clientWidth) / Math.max(1, container.clientHeight);
  const camera = new THREE.PerspectiveCamera(
    fitLabFov(initAspect),
    initAspect,
    0.04,
    20
  );

  const renderer = new THREE.WebGLRenderer({
    antialias: !isTouch,
    alpha: false,
    powerPreference: 'high-performance',
  });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, qCfg.maxPixelRatio));
  renderer.setSize(
    Math.max(1, container.clientWidth),
    Math.max(1, container.clientHeight)
  );
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = LAB_PALETTE.toneMappingExposure;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  container.replaceChildren(renderer.domElement);

  const pmrem = new THREE.PMREMGenerator(renderer);
  const envTarget = pmrem.fromScene(new RoomEnvironment(), 0.04);
  scene.environment = envTarget.texture;
  scene.environmentIntensity = LAB_PALETTE.environmentIntensity;

  const hemi = new THREE.HemisphereLight(
    LAB_PALETTE.hemiSky,
    LAB_PALETTE.hemiGround,
    LAB_PALETTE.hemiIntensity
  );
  scene.add(hemi);

  const keyLight = new THREE.DirectionalLight(
    LAB_PALETTE.keyLight,
    LAB_PALETTE.keyIntensity
  );
  keyLight.position.set(-0.9, 2.2, 1.3);
  keyLight.castShadow = true;
  keyLight.shadow.mapSize.set(qCfg.shadowMapSize, qCfg.shadowMapSize);
  keyLight.shadow.camera.near = 0.4;
  keyLight.shadow.camera.far = 5;
  keyLight.shadow.camera.left = -1.1;
  keyLight.shadow.camera.right = 1.1;
  keyLight.shadow.camera.top = 1.1;
  keyLight.shadow.camera.bottom = -1.1;
  keyLight.shadow.bias = -0.0004;
  scene.add(keyLight);

  const fillLight = new THREE.DirectionalLight(
    LAB_PALETTE.fillLight,
    LAB_PALETTE.fillIntensity
  );
  fillLight.position.set(1.2, 1.4, 0.8);
  scene.add(fillLight);

  const rimLight = new THREE.DirectionalLight(
    LAB_PALETTE.rimLight,
    LAB_PALETTE.rimIntensity
  );
  rimLight.position.set(0.2, 1.5, -1.6);
  scene.add(rimLight);

  const glowLight = new THREE.PointLight(LAB_PALETTE.glowLight, 0, 1.2, 2);
  glowLight.position.set(0, LAB_TOP_Y + 0.16, -0.14);
  scene.add(glowLight);

  // Mặt bàn thí nghiệm chuẩn mét thật 1:1 (y = 0.75m giống game-tech)
  const tableTop = new THREE.Mesh(
    new THREE.BoxGeometry(2.2, 0.05, 1.2),
    new THREE.MeshStandardMaterial({
      color: LAB_PALETTE.tableTop,
      roughness: 0.42,
      metalness: 0.06,
    })
  );
  tableTop.position.set(0, LAB_TOP_Y - 0.025, -0.14);
  tableTop.receiveShadow = true;
  scene.add(tableTop);

  // Thảm silicone chống trượt dưới cốc trung tâm
  const matMesh = new THREE.Mesh(
    new THREE.BoxGeometry(0.46, 0.004, 0.26),
    new THREE.MeshStandardMaterial({
      color: LAB_PALETTE.siliconeMat,
      roughness: 0.86,
      metalness: 0.05,
    })
  );
  matMesh.position.set(0, LAB_TOP_Y + 0.002, -0.15);
  matMesh.receiveShadow = true;
  scene.add(matMesh);

  // Tường hậu phủ kín toàn chiều ngang để không lộ nền trên 844×390 lẫn 1024×768
  const backPanel = new THREE.Mesh(
    new THREE.BoxGeometry(6.4, 3.2, 0.06),
    new THREE.MeshStandardMaterial({
      color: LAB_PALETTE.backPanel,
      roughness: 0.84,
      metalness: 0.08,
    })
  );
  backPanel.position.set(0, LAB_TOP_Y + 0.7, -0.78);
  backPanel.receiveShadow = true;
  scene.add(backPanel);

  const ledStrip = new THREE.Mesh(
    new THREE.BoxGeometry(3.2, 0.004, 0.01),
    new THREE.MeshBasicMaterial({ color: LAB_PALETTE.ledStrip })
  );
  ledStrip.position.set(0, LAB_TOP_Y + 0.06, -0.74);
  scene.add(ledStrip);

  const shelf = new THREE.Mesh(
    new THREE.BoxGeometry(1.9, 0.018, 0.12),
    new THREE.MeshStandardMaterial({
      color: LAB_PALETTE.shelf,
      roughness: 0.5,
      metalness: 0.18,
    })
  );
  shelf.position.set(0, LAB_TOP_Y + 0.42, -0.68);
  shelf.receiveShadow = true;
  scene.add(shelf);

  // Ống nghiệm trang trí nhỏ phía sau đúng tỉ lệ mét thật
  const decoGlass = new THREE.MeshStandardMaterial({
    color: LAB_PALETTE.decoGlass,
    transparent: true,
    opacity: 0.24,
    roughness: 0.15,
    metalness: 0.1,
  });
  const decoColors = LAB_PALETTE.decoColors;
  decoColors.forEach((hex, idx) => {
    const x = -0.34 + idx * 0.11;
    const tube = new THREE.Mesh(new THREE.CylinderGeometry(0.014, 0.014, 0.12, 12), decoGlass);
    tube.position.set(x, LAB_TOP_Y + 0.49, -0.68);
    scene.add(tube);
    const liq = new THREE.Mesh(
      new THREE.CylinderGeometry(0.011, 0.011, 0.055 + (idx % 3) * 0.012, 10),
      new THREE.MeshStandardMaterial({ color: hex, roughness: 0.25, emissive: hex, emissiveIntensity: 0.32 })
    );
    liq.position.set(x, LAB_TOP_Y + 0.46 + (idx % 3) * 0.006, -0.68);
    scene.add(liq);
  });

  const resize = (): void => {
    const w = Math.max(1, container.clientWidth);
    const h = Math.max(1, container.clientHeight);
    const aspect = w / h;
    camera.fov = fitLabFov(aspect);
    camera.aspect = aspect;
    camera.updateProjectionMatrix();
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, quality.config.maxPixelRatio));
    renderer.setSize(w, h);
  };

  quality.setOnChange((cfg) => {
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, cfg.maxPixelRatio));
    keyLight.shadow.mapSize.set(cfg.shadowMapSize, cfg.shadowMapSize);
    keyLight.shadow.map?.dispose();
    keyLight.shadow.map = null;
  });

  const dispose = (): void => {
    envTarget.dispose();
    pmrem.dispose();
    renderer.dispose();
  };

  return {
    scene,
    camera,
    renderer,
    quality,
    tableTopY: LAB_TOP_Y,
    glowLight,
    dispose,
    resize,
  };
}
