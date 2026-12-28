import type { MascotMood } from '../core/types';

/**
 * Giao diện mở rộng để có thể cắm Three.js + @pixiv/three-vrm sau này
 * mà không phải sửa lõi game (đồng bộ kiến trúc game-tech).
 */
export interface VrmMascotAdapter {
  setMood(mood: MascotMood): void;
  dispose(): void;
}

/**
 * Nhân vật phẳng "Cậu Sách" bằng SVG động (siêu nhẹ, mượt trên iPhone SE / 120Hz).
 * Có thể vỗ tay khi đếm nhịp 1-2-3-4, nhảy khi combo cao, buồn nhẹ khi trượt nhiều.
 */
export class MascotController {
  private container: HTMLElement;
  private mood: MascotMood = 'idle';
  private speechEl: HTMLElement;
  private bodyEl: HTMLElement;
  private resetTimer: number | null = null;
  private vrmAdapter?: VrmMascotAdapter;

  constructor(container: HTMLElement, vrmAdapter?: VrmMascotAdapter) {
    this.container = container;
    this.vrmAdapter = vrmAdapter;
    this.container.innerHTML = `
      <div class="mascot-wrap" data-mood="idle">
        <div class="mascot-svg" aria-label="Cậu Sách">
          <svg viewBox="0 0 88 88" width="62" height="62" xmlns="http://www.w3.org/2000/svg">
            <g class="book-body">
              <rect x="18" y="18" width="52" height="54" rx="8" fill="#4B39B5" stroke="#312E81" stroke-width="3"/>
              <rect x="24" y="22" width="42" height="46" rx="4" fill="#EEF2FF"/>
              <rect x="18" y="18" width="8" height="54" rx="3" fill="#F59E0B"/>
              <circle class="eye eye-l" cx="38" cy="40" r="3.4" fill="#1E293B"/>
              <circle class="eye eye-r" cx="54" cy="40" r="3.4" fill="#1E293B"/>
              <path class="mouth-happy" d="M37 51 Q46 59 55 51" fill="none" stroke="#1E293B" stroke-width="3" stroke-linecap="round"/>
              <path class="mouth-sad" d="M38 56 Q46 49 54 56" fill="none" stroke="#1E293B" stroke-width="3" stroke-linecap="round" style="display:none"/>
            </g>
            <g class="hand hand-l">
              <circle cx="14" cy="46" r="7" fill="#FDE68A" stroke="#D97706" stroke-width="2.5"/>
            </g>
            <g class="hand hand-r">
              <circle cx="74" cy="46" r="7" fill="#FDE68A" stroke="#D97706" stroke-width="2.5"/>
            </g>
          </svg>
        </div>
        <div class="mascot-speech">Sẵn sàng cùng cô gõ nhịp nhé!</div>
      </div>
    `;
    this.bodyEl = this.container.querySelector('.mascot-wrap') as HTMLElement;
    this.speechEl = this.container.querySelector('.mascot-speech') as HTMLElement;
  }

  public setMood(mood: MascotMood, speech?: string, autoResetMs?: number): void {
    this.mood = mood;
    this.bodyEl.setAttribute('data-mood', mood);
    const happyMouth = this.container.querySelector('.mouth-happy') as SVGElement | null;
    const sadMouth = this.container.querySelector('.mouth-sad') as SVGElement | null;
    if (happyMouth && sadMouth) {
      const isSad = mood === 'sad';
      happyMouth.style.display = isSad ? 'none' : 'block';
      sadMouth.style.display = isSad ? 'block' : 'none';
    }
    if (speech) {
      this.speechEl.textContent = speech;
    }
    this.vrmAdapter?.setMood(mood);

    if (this.resetTimer !== null) {
      window.clearTimeout(this.resetTimer);
      this.resetTimer = null;
    }
    if (autoResetMs && autoResetMs > 0) {
      this.resetTimer = window.setTimeout(() => {
        if (this.mood === mood) {
          this.setMood('idle');
        }
      }, autoResetMs);
    }
  }

  public dispose(): void {
    if (this.resetTimer !== null) {
      window.clearTimeout(this.resetTimer);
    }
    this.vrmAdapter?.dispose();
  }
}
