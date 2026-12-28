import * as THREE from 'three';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { bindLifecycle, type LifecycleBinding } from '../../../shared/game-core/src';
import { QualityManager, type QualityConfig, type QualitySetting } from './quality-manager';
import { TweenManager } from './tween';
import { getMaterials } from '../materials/materials';

export type UpdateFn = (dt: number, elapsed: number) => void;

export function fitCameraFov(aspect: number): number {
  const baseFov = 61;
  if (aspect < 1.6) {
    return THREE.MathUtils.clamp(baseFov + (1.6 - aspect) * 16, baseFov, 74);
  }
  return baseFov;
}

export class Engine {
  public readonly scene: THREE.Scene;
  public readonly camera: THREE.PerspectiveCamera;
  public readonly renderer: THREE.WebGLRenderer;
  public readonly tweens: TweenManager;
  public readonly quality: QualityManager;
  public readonly sunLight: THREE.DirectionalLight;

  private container: HTMLElement;
  private updaters: UpdateFn[] = [];
  private clock = new THREE.Clock();
  private elapsed = 0;
  private paused = false;
  private hiddenPaused = false;
  private running = false;
  private teacherShadowObjects: THREE.Object3D[] = [];
  private pmremGenerator: THREE.PMREMGenerator;
  private envRenderTarget: THREE.WebGLRenderTarget;

  private onResizeBound = () => this.resize();
  private lifecycle: LifecycleBinding;

  constructor(container: HTMLElement) {
    this.container = container;
    this.tweens = new TweenManager();
    this.quality = new QualityManager();

    const cfg = this.quality.config;

    this.renderer = new THREE.WebGLRenderer({
      antialias: cfg.tier === 'high',
      powerPreference: 'high-performance',
    });
    this.renderer.outputColorSpace = THREE.SRGBColorSpace;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.02;
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, cfg.maxPixelRatio));

    container.appendChild(this.renderer.domElement);

    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color(0xdce8ef);
    this.scene.fog = new THREE.Fog(0xdce8ef, 3.8, 9.5);

    this.pmremGenerator = new THREE.PMREMGenerator(this.renderer);
    this.envRenderTarget = this.pmremGenerator.fromScene(new RoomEnvironment(), 0.04);
    this.scene.environment = this.envRenderTarget.texture;

    this.camera = new THREE.PerspectiveCamera(58, 16 / 9, 0.04, 25);
    this.camera.position.set(0, 1.24, 0.56);
    this.camera.lookAt(0, 0.86, -0.35);

    // Lighting
    const hemi = new THREE.HemisphereLight(0xf6f9ff, 0xa89278, 0.55);
    this.scene.add(hemi);

    this.sunLight = new THREE.DirectionalLight(0xfff1dc, 1.75);
    this.sunLight.position.set(-1.6, 2.35, 1.15);
    this.sunLight.castShadow = true;
    this.sunLight.shadow.mapSize.set(cfg.shadowMapSize, cfg.shadowMapSize);
    this.sunLight.shadow.camera.near = 0.4;
    this.sunLight.shadow.camera.far = 6.0;
    this.sunLight.shadow.camera.left = -1.25;
    this.sunLight.shadow.camera.right = 1.25;
    this.sunLight.shadow.camera.top = 1.15;
    this.sunLight.shadow.camera.bottom = -1.15;
    this.sunLight.shadow.bias = -0.0005;
    this.sunLight.shadow.normalBias = 0.02;
    this.scene.add(this.sunLight);
    this.scene.add(this.sunLight.target);
    this.sunLight.target.position.set(0, 0.75, -0.2);

    this.quality.setOnChange((nextCfg) => this.applyQualityConfig(nextCfg));
    this.applyQualityConfig(cfg);

    this.resize();
    window.addEventListener('resize', this.onResizeBound);
    window.visualViewport?.addEventListener('resize', this.onResizeBound);
    this.lifecycle = bindLifecycle({
      onPause: () => this.handleHiddenPause(),
      onResume: () => this.handleHiddenResume(),
      onUnload: () => this.renderer.setAnimationLoop(null),
    });
  }

  public registerTeacherShadows(root: THREE.Object3D): void {
    this.teacherShadowObjects.push(root);
    const enabled = this.quality.config.teacherShadows;
    root.traverse((obj) => {
      if ((obj as THREE.Mesh).isMesh) {
        obj.castShadow = enabled;
      }
    });
  }

  public onUpdate(fn: UpdateFn): void {
    this.updaters.push(fn);
  }

  public setQuality(level: QualitySetting): void {
    this.quality.setQuality(level);
  }

  public start(): void {
    if (this.running) return;
    this.running = true;
    this.clock.start();
    this.renderer.setAnimationLoop(() => this.tick());
  }

  public pause(): void {
    this.paused = true;
    this.renderer.setAnimationLoop(null);
  }

  public resume(): void {
    this.paused = false;
    if (!this.hiddenPaused && this.running) {
      this.clock.getDelta();
      this.renderer.setAnimationLoop(() => this.tick());
    }
  }

  public resize(): void {
    const vv = window.visualViewport;
    const width = Math.max(1, vv?.width ?? this.container.clientWidth ?? window.innerWidth);
    const height = Math.max(1, vv?.height ?? this.container.clientHeight ?? window.innerHeight);
    const aspect = width / height;

    this.camera.aspect = aspect;
    this.camera.fov = fitCameraFov(aspect);
    this.camera.updateProjectionMatrix();

    const maxDpr = this.quality.config.maxPixelRatio;
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, maxDpr));
    this.renderer.setSize(width, height, false);
  }

  private handleHiddenPause(): void {
    this.hiddenPaused = true;
    this.renderer.setAnimationLoop(null);
  }

  private handleHiddenResume(): void {
    this.hiddenPaused = false;
    if (!this.paused && this.running) {
      this.clock.getDelta();
      this.renderer.setAnimationLoop(() => this.tick());
    }
  }

  private applyQualityConfig(cfg: QualityConfig): void {
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, cfg.maxPixelRatio));
    if (
      this.sunLight.shadow.mapSize.x !== cfg.shadowMapSize ||
      this.sunLight.shadow.mapSize.y !== cfg.shadowMapSize
    ) {
      this.sunLight.shadow.mapSize.set(cfg.shadowMapSize, cfg.shadowMapSize);
      this.sunLight.shadow.map?.dispose();
      this.sunLight.shadow.map = null;
    }
    for (const root of this.teacherShadowObjects) {
      root.traverse((obj) => {
        if ((obj as THREE.Mesh).isMesh) {
          obj.castShadow = cfg.teacherShadows;
        }
      });
    }
    getMaterials().setTransmission(cfg.transmissionGlass);
  }

  private tick(): void {
    const rawDt = this.clock.getDelta();
    const dt = Math.min(rawDt, 0.05);
    this.elapsed += dt;

    if (rawDt > 0) {
      this.quality.sampleFrame(rawDt);
    }

    this.tweens.update(dt);
    for (let i = 0; i < this.updaters.length; i++) {
      this.updaters[i](dt, this.elapsed);
    }

    this.renderer.render(this.scene, this.camera);
  }

  public dispose(): void {
    this.renderer.setAnimationLoop(null);
    window.removeEventListener('resize', this.onResizeBound);
    window.visualViewport?.removeEventListener('resize', this.onResizeBound);
    this.lifecycle.dispose();
    this.envRenderTarget.dispose();
    this.pmremGenerator.dispose();
    this.renderer.dispose();
  }
}
