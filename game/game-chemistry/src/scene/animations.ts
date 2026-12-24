import * as THREE from 'three';
import type { ChemistryFxSystem } from './fx-particles';
import type { InteractiveBottle } from './glassware';

const _spoutWorld = new THREE.Vector3();

/**
 * Quản lý hiệu ứng dòng chất lỏng khi tay đang nghiêng lọ rót vào cốc.
 * Vị trí lọ được điều khiển trực tiếp qua `arm.hand.gripSocket` + `TweenManager`.
 */
export class LabAnimator {
  private pouringBottle: InteractiveBottle | null = null;
  private pourTarget = new THREE.Vector3();
  private pouringColor = '#38bdf8';

  public startStreamFromBottle(
    bottle: InteractiveBottle,
    targetPoint: THREE.Vector3,
    hexColor: string
  ): void {
    this.pouringBottle = bottle;
    this.pourTarget.copy(targetPoint);
    this.pouringColor = hexColor;
  }

  public stopStream(fx: ChemistryFxSystem): void {
    this.pouringBottle = null;
    fx.hidePourStream();
  }

  public update(fx: ChemistryFxSystem): void {
    if (!this.pouringBottle) return;
    this.pouringBottle.spoutAnchor.getWorldPosition(_spoutWorld);
    fx.showPourStream(_spoutWorld, this.pourTarget, this.pouringColor);
  }
}
