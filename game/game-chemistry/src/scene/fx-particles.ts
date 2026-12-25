import * as THREE from 'three';
import type { ReactionFxType } from '../core/chemistry-data';

interface ParticlePool {
  points: THREE.Points;
  velocities: Float32Array;
  life: Float32Array;
  active: boolean;
  mode: ReactionFxType;
}

/**
 * Hệ hiệu ứng hạt chuẩn mét thật 1:1 (khớp cốc 0.132m).
 */
export class ChemistryFxSystem {
  public readonly group = new THREE.Group();
  private pools: ParticlePool[] = [];
  private streamMesh: THREE.Mesh;
  private streamMat: THREE.MeshBasicMaterial;
  private glowTimer = 0;
  private glowLight: THREE.PointLight;
  private litmusDrop: THREE.Mesh;
  private dropStart = new THREE.Vector3();
  private dropEnd = new THREE.Vector3();
  private dropElapsed = 0;
  private readonly dropDuration = 0.32;
  private effectTimers = new Set<ReturnType<typeof setTimeout>>();

  private scheduleEffectTimeout(fn: () => void, delayMs: number): void {
    const id = globalThis.setTimeout(() => {
      this.effectTimers.delete(id);
      fn();
    }, delayMs);
    this.effectTimers.add(id);
  }

  constructor(glowLight: THREE.PointLight) {
    this.glowLight = glowLight;
    this.streamMat = new THREE.MeshBasicMaterial({
      color: 0x38bdf8,
      transparent: true,
      opacity: 0.85,
    });
    this.streamMesh = new THREE.Mesh(
      new THREE.CylinderGeometry(0.0055, 0.0075, 0.14, 10),
      this.streamMat
    );
    this.streamMesh.visible = false;
    this.group.add(this.streamMesh);

    this.litmusDrop = new THREE.Mesh(
      new THREE.SphereGeometry(0.006, 10, 8),
      new THREE.MeshBasicMaterial({ color: 0x38bdf8 })
    );
    this.litmusDrop.visible = false;
    this.group.add(this.litmusDrop);

    this.pools.push(this.createPool('bubbles', 60, 0xe0f2fe, 0.009));
    this.pools.push(this.createPool('steam', 40, 0xcbd5e1, 0.018));
    this.pools.push(this.createPool('precipitate', 70, 0x38bdf8, 0.01));
    this.pools.push(this.createPool('glow', 36, 0xfef08a, 0.012));
  }

  private createPool(
    mode: ReactionFxType,
    count: number,
    colorHex: number,
    size: number
  ): ParticlePool {
    const geo = new THREE.BufferGeometry();
    const pos = new Float32Array(count * 3);
    const vel = new Float32Array(count * 3);
    const life = new Float32Array(count);
    for (let i = 0; i < count; i++) {
      pos[i * 3 + 1] = -10;
    }
    geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    const mat = new THREE.PointsMaterial({
      color: colorHex,
      size,
      transparent: true,
      opacity: mode === 'steam' ? 0.35 : 0.85,
      depthWrite: false,
    });
    const points = new THREE.Points(geo, mat);
    points.visible = false;
    this.group.add(points);
    return { points, velocities: vel, life, active: false, mode };
  }

  public showPourStream(from: THREE.Vector3, to: THREE.Vector3, hexColor: string): void {
    this.streamMat.color.set(hexColor);
    const mid = new THREE.Vector3().addVectors(from, to).multiplyScalar(0.5);
    this.streamMesh.position.copy(mid);
    const len = Math.max(0.04, from.distanceTo(to));
    this.streamMesh.scale.set(1, len / 0.14, 1);
    this.streamMesh.visible = true;
  }

  public hidePourStream(): void {
    this.streamMesh.visible = false;
  }

  public startDroplet(from: THREE.Vector3, to: THREE.Vector3, hexColor: string): void {
    this.dropStart.copy(from);
    this.dropEnd.copy(to);
    this.dropElapsed = 0;
    (this.litmusDrop.material as THREE.MeshBasicMaterial).color.set(hexColor);
    this.litmusDrop.position.copy(from);
    this.litmusDrop.visible = true;
  }

  public trigger(
    modes: ReactionFxType[],
    origin: THREE.Vector3,
    precipitateColor?: string
  ): void {
    if (precipitateColor) {
      const precipPool = this.pools.find((p) => p.mode === 'precipitate');
      if (precipPool) {
        (precipPool.points.material as THREE.PointsMaterial).color.set(precipitateColor);
      }
    }
    for (const pool of this.pools) {
      if (!modes.includes(pool.mode)) continue;
      pool.active = true;
      pool.points.visible = true;
      const posAttr = pool.points.geometry.getAttribute('position') as THREE.BufferAttribute;
      for (let i = 0; i < pool.life.length; i++) {
        this.respawn(pool, i, origin, posAttr);
      }
      posAttr.needsUpdate = true;
    }
    if (modes.includes('glow')) {
      this.glowTimer = 2.2;
      this.glowLight.color.set(0xfde68a);
    } else if (modes.includes('bubbles')) {
      this.glowTimer = 1.6;
      this.glowLight.color.set(0x7dd3fc);
    } else {
      this.glowTimer = 1.8;
      this.glowLight.color.set(0x38bdf8);
    }
  }

  public triggerProbeRinse(origin: THREE.Vector3): void {
    const bubblePool = this.pools.find((p) => p.mode === 'bubbles');
    if (!bubblePool) return;
    bubblePool.active = true;
    bubblePool.points.visible = true;
    const posAttr = bubblePool.points.geometry.getAttribute('position') as THREE.BufferAttribute;
    for (let i = 0; i < bubblePool.life.length; i++) {
      const angle = Math.random() * Math.PI * 2;
      const r = 0.008 + Math.random() * 0.025;
      posAttr.setXYZ(
        i,
        origin.x + Math.cos(angle) * r,
        origin.y + 0.06 + Math.random() * 0.02,
        origin.z + Math.sin(angle) * r
      );
      bubblePool.velocities[i * 3] = Math.cos(angle) * 0.08;
      bubblePool.velocities[i * 3 + 1] = -0.14 - Math.random() * 0.08;
      bubblePool.velocities[i * 3 + 2] = Math.sin(angle) * 0.08;
      bubblePool.life[i] = 0.25 + Math.random() * 0.08;
    }
    posAttr.needsUpdate = true;
    this.scheduleEffectTimeout(() => {
      bubblePool.active = false;
      bubblePool.points.visible = false;
    }, 320);
  }

  public triggerDroplets(from: THREE.Vector3, _to: THREE.Vector3, hexColor: string): void {
    const bubblePool = this.pools.find((p) => p.mode === 'bubbles');
    if (!bubblePool) return;
    (bubblePool.points.material as THREE.PointsMaterial).color.set(hexColor);
    bubblePool.active = true;
    bubblePool.points.visible = true;
    const posAttr = bubblePool.points.geometry.getAttribute('position') as THREE.BufferAttribute;
    for (let i = 0; i < bubblePool.life.length; i++) {
      posAttr.setXYZ(
        i,
        from.x + (Math.random() - 0.5) * 0.015,
        from.y - Math.random() * 0.02,
        from.z + (Math.random() - 0.5) * 0.015
      );
      bubblePool.velocities[i * 3] = (Math.random() - 0.5) * 0.02;
      bubblePool.velocities[i * 3 + 1] = -0.22 - Math.random() * 0.1;
      bubblePool.velocities[i * 3 + 2] = (Math.random() - 0.5) * 0.02;
      bubblePool.life[i] = 0.25 + Math.random() * 0.2;
    }
    posAttr.needsUpdate = true;
    this.scheduleEffectTimeout(() => {
      bubblePool.active = false;
      bubblePool.points.visible = false;
      (bubblePool.points.material as THREE.PointsMaterial).color.set(0xe0f2fe);
    }, 450);
  }

  public triggerElectricSpark(origin: THREE.Vector3): void {
    const glowPool = this.pools.find((p) => p.mode === 'glow');
    if (!glowPool) return;
    glowPool.active = true;
    glowPool.points.visible = true;
    const posAttr = glowPool.points.geometry.getAttribute('position') as THREE.BufferAttribute;
    for (let i = 0; i < glowPool.life.length; i++) {
      const a = Math.random() * Math.PI * 2;
      posAttr.setXYZ(i, origin.x, origin.y + 0.05, origin.z);
      glowPool.velocities[i * 3] = Math.cos(a) * 0.14;
      glowPool.velocities[i * 3 + 1] = (Math.random() - 0.2) * 0.16;
      glowPool.velocities[i * 3 + 2] = Math.sin(a) * 0.14;
      glowPool.life[i] = 0.28 + Math.random() * 0.16;
    }
    posAttr.needsUpdate = true;
    this.glowTimer = 0.8;
    this.glowLight.color.set(0xfef08a);
    this.scheduleEffectTimeout(() => {
      glowPool.active = false;
      glowPool.points.visible = false;
    }, 520);
  }

  public clearAll(): void {
    for (const id of this.effectTimers) {
      globalThis.clearTimeout(id);
    }
    this.effectTimers.clear();
    this.hidePourStream();
    this.litmusDrop.visible = false;
    this.dropElapsed = this.dropDuration;
    this.glowTimer = 0;
    this.glowLight.intensity = 0;
    for (const pool of this.pools) {
      pool.active = false;
      pool.points.visible = false;
      if (pool.mode === 'bubbles') {
        (pool.points.material as THREE.PointsMaterial).color.set(0xe0f2fe);
      }
    }
  }

  private respawn(
    pool: ParticlePool,
    i: number,
    origin: THREE.Vector3,
    posAttr: THREE.BufferAttribute
  ): void {
    const r = Math.random() * 0.042;
    const a = Math.random() * Math.PI * 2;
    const x = origin.x + Math.cos(a) * r;
    const z = origin.z + Math.sin(a) * r;
    const baseY =
      pool.mode === 'precipitate'
        ? origin.y + 0.06 + Math.random() * 0.04
        : pool.mode === 'steam'
          ? origin.y + 0.13
          : origin.y + 0.025 + Math.random() * 0.045;

    posAttr.setXYZ(i, x, baseY, z);
    pool.velocities[i * 3] = (Math.random() - 0.5) * 0.02;
    pool.velocities[i * 3 + 1] =
      pool.mode === 'precipitate'
        ? -0.025 - Math.random() * 0.02
        : pool.mode === 'steam'
          ? 0.08 + Math.random() * 0.05
          : 0.1 + Math.random() * 0.07;
    pool.velocities[i * 3 + 2] = (Math.random() - 0.5) * 0.02;
    pool.life[i] = 0.7 + Math.random() * 1.1;
  }

  public update(dt: number, origin: THREE.Vector3): void {
    if (this.litmusDrop.visible) {
      this.dropElapsed = Math.min(this.dropDuration, this.dropElapsed + dt);
      const t = this.dropElapsed / this.dropDuration;
      this.litmusDrop.position.lerpVectors(this.dropStart, this.dropEnd, t);
      if (t >= 1) this.litmusDrop.visible = false;
    }
    if (this.glowTimer > 0) {
      this.glowTimer = Math.max(0, this.glowTimer - dt);
      this.glowLight.intensity = Math.min(2.2, this.glowTimer * 1.1);
    } else if (this.glowLight.intensity > 0) {
      this.glowLight.intensity = 0;
    }

    for (const pool of this.pools) {
      if (!pool.active) continue;
      const posAttr = pool.points.geometry.getAttribute('position') as THREE.BufferAttribute;
      for (let i = 0; i < pool.life.length; i++) {
        pool.life[i] -= dt;
        const x = posAttr.getX(i) + pool.velocities[i * 3] * dt;
        let y = posAttr.getY(i) + pool.velocities[i * 3 + 1] * dt;
        const z = posAttr.getZ(i) + pool.velocities[i * 3 + 2] * dt;

        if (pool.mode === 'precipitate' && y < origin.y + 0.01) {
          y = origin.y + 0.01;
        }
        if (pool.life[i] <= 0) {
          this.respawn(pool, i, origin, posAttr);
        } else {
          posAttr.setXYZ(i, x, y, z);
        }
      }
      posAttr.needsUpdate = true;
    }
  }
}
