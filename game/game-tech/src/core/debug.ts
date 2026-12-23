import type { Engine } from './engine';

export interface DebugApi {
  tap: (partId: string) => void;
  state: () => Record<string, unknown>;
  putDown: () => void;
  reset: () => void;
}

export class DebugOverlay {
  private el: HTMLDivElement | null = null;
  private accum = 0;
  private engine: Engine;

  constructor(engine: Engine) {
    this.engine = engine;
    const isDebug =
      typeof window !== 'undefined' &&
      new URLSearchParams(window.location.search).get('debug') === '1';

    if (isDebug) {
      this.el = document.createElement('div');
      this.el.style.cssText =
        'position:fixed;top:6px;left:50%;transform:translateX(-50%);z-index:99;padding:3px 10px;border-radius:999px;background:rgba(15,23,42,0.74);color:#7ef7a0;font:10.5px/1.3 monospace;pointer-events:none;white-space:nowrap;';
      document.body.appendChild(this.el);
    }
  }

  public update(dt: number): void {
    if (!this.el) return;
    this.accum += dt;
    if (this.accum < 0.35) return;
    this.accum = 0;

    const info = this.engine.renderer.info;
    this.el.textContent =
      `FPS: ${this.engine.quality.fps} · Tier: ${this.engine.quality.tier} · Calls: ${info.render.calls} · Tris: ${info.render.triangles}`;
  }
}
