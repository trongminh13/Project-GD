import type { KitId } from '../core/Bridge';

export interface InputCallbacks {
  onTap: (clientX: number, clientY: number) => void;
  onLookDelta: (dx: number, dy: number) => void;
  onLookEnd: () => void;
  onFirstInteraction?: () => void;
}

export class InputController {
  private element: HTMLElement;
  private callbacks: InputCallbacks;
  private activePointerId: number | null = null;
  private startX = 0;
  private startY = 0;
  private lastX = 0;
  private lastY = 0;
  private startTime = 0;
  private movedDist = 0;
  private unlocked = false;

  private onPointerDownBound = (e: PointerEvent) => this.handleDown(e);
  private onPointerMoveBound = (e: PointerEvent) => this.handleMove(e);
  private onPointerUpBound = (e: PointerEvent) => this.handleUp(e);
  private onPointerCancelBound = (e: PointerEvent) => this.handleCancel(e);

  constructor(element: HTMLElement, callbacks: InputCallbacks) {
    this.element = element;
    this.callbacks = callbacks;
    element.addEventListener('pointerdown', this.onPointerDownBound, { passive: true });
    window.addEventListener('pointermove', this.onPointerMoveBound, { passive: true });
    window.addEventListener('pointerup', this.onPointerUpBound, { passive: true });
    window.addEventListener('pointercancel', this.onPointerCancelBound, { passive: true });
  }

  private handleDown(e: PointerEvent): void {
    if (!this.unlocked) {
      this.unlocked = true;
      this.callbacks.onFirstInteraction?.();
    }
    if (this.activePointerId !== null) return;
    this.activePointerId = e.pointerId;
    this.startX = e.clientX;
    this.startY = e.clientY;
    this.lastX = e.clientX;
    this.lastY = e.clientY;
    this.startTime = performance.now();
    this.movedDist = 0;
  }

  private handleMove(e: PointerEvent): void {
    if (e.pointerId !== this.activePointerId) return;
    const dx = e.clientX - this.lastX;
    const dy = e.clientY - this.lastY;
    this.lastX = e.clientX;
    this.lastY = e.clientY;
    this.movedDist = Math.hypot(e.clientX - this.startX, e.clientY - this.startY);
    if (this.movedDist >= 6) {
      this.callbacks.onLookDelta(dx, dy);
    }
  }

  private handleUp(e: PointerEvent): void {
    if (e.pointerId !== this.activePointerId) return;
    this.activePointerId = null;
    const elapsed = performance.now() - this.startTime;
    const dist = Math.hypot(e.clientX - this.startX, e.clientY - this.startY);
    if (elapsed < 280 && dist < 12) {
      this.callbacks.onTap(e.clientX, e.clientY);
    } else {
      this.callbacks.onLookEnd();
    }
  }

  private handleCancel(e: PointerEvent): void {
    if (e.pointerId !== this.activePointerId) return;
    this.activePointerId = null;
    this.callbacks.onLookEnd();
  }

  public dispose(): void {
    this.element.removeEventListener('pointerdown', this.onPointerDownBound);
    window.removeEventListener('pointermove', this.onPointerMoveBound);
    window.removeEventListener('pointerup', this.onPointerUpBound);
    window.removeEventListener('pointercancel', this.onPointerCancelBound);
  }
}

export type { KitId };
