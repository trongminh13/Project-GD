export interface Particle {
  active: boolean;
  x: number;
  y: number;
  vx: number;
  vy: number;
  size: number;
  life: number;
  maxLife: number;
  color: string;
  rotation: number;
  vRot: number;
}

/**
 * Object pool tái sử dụng mảng hạt vuông phẳng để không cấp phát bộ nhớ mỗi khung hình
 * (tối ưu cho iPhone SE và màn 120Hz).
 */
export class ParticlePool {
  public readonly items: Particle[];
  private cursor = 0;

  constructor(capacity = 96) {
    this.items = Array.from({ length: capacity }, () => ({
      active: false,
      x: 0,
      y: 0,
      vx: 0,
      vy: 0,
      size: 6,
      life: 0,
      maxLife: 0.4,
      color: '#4B39B5',
      rotation: 0,
      vRot: 0,
    }));
  }

  public spawnBurst(x: number, y: number, color: string, count = 12): void {
    for (let i = 0; i < count; i++) {
      const p = this.items[this.cursor];
      this.cursor = (this.cursor + 1) % this.items.length;

      const angle = (Math.PI * 2 * i) / count + (Math.random() - 0.5) * 0.45;
      const speed = 90 + Math.random() * 190;
      p.active = true;
      p.x = x;
      p.y = y;
      p.vx = Math.cos(angle) * speed;
      p.vy = Math.sin(angle) * speed - 70;
      p.size = 5 + Math.random() * 6;
      p.life = 0;
      p.maxLife = 0.34 + Math.random() * 0.22;
      p.color = color;
      p.rotation = Math.random() * Math.PI;
      p.vRot = (Math.random() - 0.5) * 7;
    }
  }

  public update(dtSec: number): void {
    for (const p of this.items) {
      if (!p.active) continue;
      p.life += dtSec;
      if (p.life >= p.maxLife) {
        p.active = false;
        continue;
      }
      p.vy += 420 * dtSec;
      p.x += p.vx * dtSec;
      p.y += p.vy * dtSec;
      p.rotation += p.vRot * dtSec;
    }
  }

  public clear(): void {
    for (const p of this.items) {
      p.active = false;
    }
  }
}
