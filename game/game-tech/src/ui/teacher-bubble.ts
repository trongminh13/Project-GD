import {
  computeTail,
  layoutTeacherBubble,
  type BubblePlacement,
  type Rect,
} from './bubble-geometry';

const SVG_NS = 'http://www.w3.org/2000/svg';

export class TeacherBubble {
  private svg: SVGSVGElement;
  private outlineEllipse: SVGEllipseElement;
  private outlineTail: SVGPathElement;
  private fillEllipse: SVGEllipseElement;
  private fillTail: SVGPathElement;
  private textEl: HTMLDivElement;
  private measurer: HTMLDivElement;

  private visible = false;
  private cx = 200;
  private cy = 100;
  private rx = 100;
  private ry = 36;
  private placement: BubblePlacement | undefined;

  private typingTimer: number | null = null;
  private hideTimer: number | null = null;
  private forceLayout = true;

  private lastHeadX = NaN;
  private lastHeadY = NaN;
  private lastHeadR = NaN;
  private lastHeadVisible = false;
  private lastViewW = 0;
  private lastViewH = 0;
  private lastAvoidKey = '';

  constructor(parent: HTMLElement) {
    this.svg = document.createElementNS(SVG_NS, 'svg');
    this.svg.setAttribute('class', 'manga-bubble-svg');
    this.svg.style.opacity = '0';

    const outlineGroup = document.createElementNS(SVG_NS, 'g');
    outlineGroup.setAttribute('fill', '#111827');
    outlineGroup.setAttribute('stroke', '#111827');
    outlineGroup.setAttribute('stroke-width', '4.5');
    outlineGroup.setAttribute('stroke-linejoin', 'round');

    this.outlineEllipse = document.createElementNS(SVG_NS, 'ellipse');
    this.outlineTail = document.createElementNS(SVG_NS, 'path');
    outlineGroup.append(this.outlineEllipse, this.outlineTail);

    const fillGroup = document.createElementNS(SVG_NS, 'g');
    fillGroup.setAttribute('fill', '#fffef9');
    fillGroup.setAttribute('stroke', 'none');

    this.fillEllipse = document.createElementNS(SVG_NS, 'ellipse');
    this.fillTail = document.createElementNS(SVG_NS, 'path');
    fillGroup.append(this.fillEllipse, this.fillTail);

    this.svg.append(outlineGroup, fillGroup);

    this.textEl = document.createElement('div');
    this.textEl.className = 'manga-text';
    this.textEl.style.opacity = '0';

    this.measurer = document.createElement('div');
    this.measurer.className = 'manga-text manga-measurer';

    parent.append(this.svg, this.textEl, this.measurer);
  }

  public say(text: string, onDoneTyping?: () => void): void {
    if (this.typingTimer !== null) {
      window.clearInterval(this.typingTimer);
      this.typingTimer = null;
    }
    if (this.hideTimer !== null) {
      window.clearTimeout(this.hideTimer);
      this.hideTimer = null;
    }

    // Pre-measure full text so the oval stays fixed size while typing
    this.measurer.textContent = text;
    const rect = this.measurer.getBoundingClientRect();
    this.rx = Math.max(70, Math.ceil(rect.width * 0.5) + 28);
    this.ry = Math.max(30, Math.ceil(rect.height * 0.5) + 18);

    this.visible = true;
    this.forceLayout = true;
    this.svg.style.opacity = '1';
    this.textEl.style.opacity = '1';
    this.textEl.classList.add('pop-in');
    requestAnimationFrame(() => this.textEl.classList.remove('pop-in'));
    this.textEl.textContent = '';

    let idx = 0;
    this.typingTimer = window.setInterval(() => {
      idx += 2;
      this.textEl.textContent = text.slice(0, idx);
      if (idx >= text.length) {
        if (this.typingTimer !== null) {
          window.clearInterval(this.typingTimer);
          this.typingTimer = null;
        }
        onDoneTyping?.();

        const keepMs = Math.min(9000, Math.max(4000, 3500 + text.length * 45));
        this.hideTimer = window.setTimeout(() => {
          this.hide();
        }, keepMs);
      }
    }, 22);
  }

  public hide(): void {
    this.visible = false;
    this.svg.style.opacity = '0';
    this.textEl.style.opacity = '0';
  }

  public getRect(): Rect | null {
    if (!this.visible) return null;
    return {
      x: this.cx - this.rx,
      y: this.cy - this.ry,
      w: this.rx * 2,
      h: this.ry * 2,
    };
  }

  public update(
    headScreen: { x: number; y: number; r: number; visible: boolean },
    avoid: Rect[],
    viewW: number,
    viewH: number
  ): void {
    if (!this.visible || viewW <= 0 || viewH <= 0) return;

    const avoidKey = avoid
      .map((r) => `${Math.round(r.x)},${Math.round(r.y)},${Math.round(r.w)},${Math.round(r.h)}`)
      .join('|');

    const moved =
      this.forceLayout ||
      headScreen.visible !== this.lastHeadVisible ||
      Math.abs(headScreen.x - this.lastHeadX) > 0.5 ||
      Math.abs(headScreen.y - this.lastHeadY) > 0.5 ||
      Math.abs(headScreen.r - this.lastHeadR) > 0.5 ||
      viewW !== this.lastViewW ||
      viewH !== this.lastViewH ||
      avoidKey !== this.lastAvoidKey;

    if (!moved) return;

    this.forceLayout = false;
    this.lastHeadX = headScreen.x;
    this.lastHeadY = headScreen.y;
    this.lastHeadR = headScreen.r;
    this.lastHeadVisible = headScreen.visible;
    this.lastViewW = viewW;
    this.lastViewH = viewH;
    this.lastAvoidKey = avoidKey;

    if (headScreen.visible) {
      const layout = layoutTeacherBubble({
        headX: headScreen.x,
        headY: headScreen.y,
        headR: headScreen.r,
        rx: this.rx,
        ry: this.ry,
        viewW,
        viewH,
        avoid,
        prev: this.placement,
      });
      this.cx = layout.cx;
      this.cy = layout.cy;
      this.placement = layout.placement;

      const tail = computeTail(
        this.cx,
        this.cy,
        this.rx,
        this.ry,
        headScreen.x,
        headScreen.y,
        headScreen.r
      );
      this.outlineTail.setAttribute('d', tail.path);
      this.fillTail.setAttribute('d', tail.path);
      this.outlineTail.style.display = '';
      this.fillTail.style.display = '';
    } else {
      const margin = 6;
      const minCx = Math.min(viewW / 2, margin + this.rx);
      const maxCx = Math.max(minCx, viewW - margin - this.rx);
      this.cx = Math.max(minCx, Math.min(maxCx, viewW * 0.5));
      this.cy = Math.min(viewH - margin - this.ry, 14 + this.ry);
      this.outlineTail.style.display = 'none';
      this.fillTail.style.display = 'none';
    }

    const cxStr = this.cx.toFixed(1);
    const cyStr = this.cy.toFixed(1);
    const rxStr = this.rx.toFixed(1);
    const ryStr = this.ry.toFixed(1);

    this.outlineEllipse.setAttribute('cx', cxStr);
    this.outlineEllipse.setAttribute('cy', cyStr);
    this.outlineEllipse.setAttribute('rx', rxStr);
    this.outlineEllipse.setAttribute('ry', ryStr);

    this.fillEllipse.setAttribute('cx', cxStr);
    this.fillEllipse.setAttribute('cy', cyStr);
    this.fillEllipse.setAttribute('rx', rxStr);
    this.fillEllipse.setAttribute('ry', ryStr);

    this.textEl.style.left = `${cxStr}px`;
    this.textEl.style.top = `${cyStr}px`;
  }
}
