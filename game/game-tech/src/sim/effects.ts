import * as THREE from 'three';
import type { Assembly } from '../assembly/Assembly';

interface Particle {
  mesh: THREE.Mesh;
  vel: THREE.Vector3;
  life: number;
  maxLife: number;
}

function makeGlowTexture(colorHex: string): THREE.CanvasTexture {
  const canvas = document.createElement('canvas');
  canvas.width = 128;
  canvas.height = 128;
  const ctx = canvas.getContext('2d')!;
  const grad = ctx.createRadialGradient(64, 64, 4, 64, 64, 64);
  grad.addColorStop(0, '#ffffff');
  grad.addColorStop(0.28, colorHex);
  grad.addColorStop(1, 'rgba(0,0,0,0)');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, 128, 128);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

export class EffectsManager {
  private scene: THREE.Scene;
  private particles: Particle[] = [];
  private sharedGeo = new THREE.BoxGeometry(0.01, 0.01, 0.01);
  private warmGlowTex = makeGlowTexture('#ffca4a');
  private greenGlowTex = makeGlowTexture('#4aff80');
  private bulbLight: THREE.PointLight;
  private runningGears = new Set<Assembly>();

  constructor(scene: THREE.Scene) {
    this.scene = scene;
    this.bulbLight = new THREE.PointLight(0xffcf70, 0, 1.2, 2);
    this.scene.add(this.bulbLight);
  }

  public spawnSnapSparks(worldPos: THREE.Vector3): void {
    const colors = [0xffdf59, 0x38bdf8, 0x34d399];
    for (let i = 0; i < 12; i++) {
      const mat = new THREE.MeshBasicMaterial({
        color: colors[i % colors.length],
        transparent: true,
        opacity: 1,
      });
      const m = new THREE.Mesh(this.sharedGeo, mat);
      m.position.copy(worldPos);
      const angle = (i / 12) * Math.PI * 2 + Math.random() * 0.4;
      const speed = 0.35 + Math.random() * 0.45;
      this.scene.add(m);
      this.particles.push({
        mesh: m,
        vel: new THREE.Vector3(
          Math.cos(angle) * speed,
          0.35 + Math.random() * 0.45,
          Math.sin(angle) * speed
        ),
        life: 0,
        maxLife: 0.45,
      });
    }
  }

  public spawnConfetti(worldPos: THREE.Vector3): void {
    const colors = [0xf43f5e, 0x38bdf8, 0xfacc15, 0x4ade80, 0xa855f7];
    for (let i = 0; i < 28; i++) {
      const mat = new THREE.MeshBasicMaterial({
        color: colors[i % colors.length],
        transparent: true,
        opacity: 1,
      });
      const m = new THREE.Mesh(this.sharedGeo, mat);
      m.scale.set(1.3, 0.5, 1.8);
      m.position.copy(worldPos).add(new THREE.Vector3(0, 0.08, 0));
      const angle = Math.random() * Math.PI * 2;
      const speed = 0.4 + Math.random() * 0.65;
      this.scene.add(m);
      this.particles.push({
        mesh: m,
        vel: new THREE.Vector3(
          Math.cos(angle) * speed,
          0.7 + Math.random() * 0.75,
          Math.sin(angle) * speed
        ),
        life: 0,
        maxLife: 1.15,
      });
    }
  }

  public applyCircuitVisuals(
    assemblies: Assembly[],
    litPartsByAsm: Map<Assembly, string[]>,
    allowPointLight: boolean
  ): void {
    let lightPlaced = false;

    for (const asm of assemblies) {
      const lit = litPartsByAsm.get(asm) ?? [];

      for (const part of asm.parts) {
        if (part.def.id === 'bulb') {
          const isLit = lit.includes('bulb');
          const filament = part.root.getObjectByName('bulb_filament') as THREE.Mesh | undefined;
          if (filament) {
            const mat = filament.material as THREE.MeshStandardMaterial;
            mat.emissiveIntensity = isLit ? 4.2 : 0.05;
          }
          this.setGlowSprite(part.root, isLit, this.warmGlowTex, new THREE.Vector3(0, 0.026, 0), 0.14);
          if (isLit && allowPointLight && !lightPlaced) {
            part.root.getWorldPosition(this.bulbLight.position);
            this.bulbLight.position.y += 0.04;
            this.bulbLight.intensity = 1.6;
            lightPlaced = true;
          }
        }

        if (part.def.id === 'led_module') {
          const isLit = lit.includes('led_module');
          const dome = part.root.getObjectByName('led_dome') as THREE.Mesh | undefined;
          if (dome) {
            const mat = dome.material as THREE.MeshStandardMaterial;
            mat.emissiveIntensity = isLit ? 3.8 : 0.06;
          }
          this.setGlowSprite(part.root, isLit, this.greenGlowTex, new THREE.Vector3(0, 0.018, 0), 0.1);
        }
      }
    }

    if (!lightPlaced) {
      this.bulbLight.intensity = 0;
    }
  }

  public setMechanicSpin(asm: Assembly, spinning: boolean): void {
    if (spinning) this.runningGears.add(asm);
    else this.runningGears.delete(asm);
  }

  public clearMechanicSpin(): void {
    this.runningGears.clear();
  }

  public update(dt: number): void {
    // Update particles
    if (this.particles.length > 0) {
      const alive: Particle[] = [];
      for (const p of this.particles) {
        p.life += dt;
        if (p.life >= p.maxLife) {
          this.scene.remove(p.mesh);
          (p.mesh.material as THREE.Material).dispose();
          continue;
        }
        p.vel.y -= 2.4 * dt;
        p.mesh.position.addScaledVector(p.vel, dt);
        p.mesh.rotation.x += dt * 6;
        p.mesh.rotation.y += dt * 4;
        const alpha = 1 - p.life / p.maxLife;
        (p.mesh.material as THREE.MeshBasicMaterial).opacity = alpha;
        alive.push(p);
      }
      this.particles = alive;
    }

    // Update running gear assemblies
    for (const asm of this.runningGears) {
      for (const part of asm.parts) {
        if (part.def.id === 'gear_small') {
          const spin = part.root.getObjectByName('gear_spin');
          if (spin) spin.rotation.z += 6.0 * dt;
        } else if (part.def.id === 'gear_big') {
          const spin = part.root.getObjectByName('gear_spin');
          if (spin) spin.rotation.z -= 3.0 * dt;
        } else if (part.def.id === 'wheel_1') {
          part.root.rotation.z -= 3.0 * dt;
        }
      }
    }
  }

  private setGlowSprite(
    partRoot: THREE.Object3D,
    visible: boolean,
    tex: THREE.CanvasTexture,
    localPos: THREE.Vector3,
    scale: number
  ): void {
    let sprite = partRoot.getObjectByName('glow_halo') as THREE.Sprite | undefined;
    if (!visible) {
      if (sprite) sprite.visible = false;
      return;
    }
    if (!sprite) {
      const mat = new THREE.SpriteMaterial({
        map: tex,
        transparent: true,
        opacity: 0.78,
        blending: THREE.AdditiveBlending,
        depthWrite: false,
      });
      sprite = new THREE.Sprite(mat);
      sprite.name = 'glow_halo';
      sprite.position.copy(localPos);
      sprite.scale.setScalar(scale);
      partRoot.add(sprite);
    }
    sprite.visible = true;
  }
}
