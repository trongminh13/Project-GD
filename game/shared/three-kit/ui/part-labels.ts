import * as THREE from 'three';
import type { Rect } from './bubble-geometry';
import { layoutLabels, type LabelLayoutItem } from './label-layout';

const SVG_NS = 'http://www.w3.org/2000/svg';

export interface PartLabelInput {
  partId: string;
  text: string;
  isTool: boolean;
  anchor: THREE.Object3D;
}

interface LabelDomNode {
  item: PartLabelInput;
  btn: HTMLButtonElement;
  line: SVGLineElement;
  dot: SVGCircleElement;
  w: number;
  h: number;
  lastLeft: number;
  lastTop: number;
  lastAx: number;
  lastAy: number;
  shown: boolean;
}

export class PartLabels {
  private container: HTMLDivElement;
  private svg: SVGSVGElement;
  private onTap: (partId: string) => void;
  private nodes: LabelDomNode[] = [];
  private prevCand = new Map<string, number>();
  private visible = true;
  private pulseTimers = new Map<string, number>();

  private _proj = new THREE.Vector3();

  constructor(parent: HTMLElement, onTap: (partId: string) => void) {
    this.onTap = onTap;

    this.container = document.createElement('div');
    this.container.className = 'part-labels';

    this.svg = document.createElementNS(SVG_NS, 'svg');
    this.svg.setAttribute('class', 'part-labels-svg');
    this.container.appendChild(this.svg);

    parent.appendChild(this.container);
  }

  public isVisible(): boolean {
    return this.visible;
  }

  public setVisible(val: boolean): void {
    this.visible = val;
    this.container.style.display = val ? 'block' : 'none';
  }

  public setItems(items: PartLabelInput[]): void {
    for (const n of this.nodes) {
      n.btn.remove();
      n.line.remove();
      n.dot.remove();
    }
    this.nodes = [];
    this.prevCand.clear();

    for (const item of items) {
      const color = item.isTool ? '#ea580c' : '#2563eb';
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = `part-label${item.isTool ? ' tool' : ''}`;
      const statusDot = document.createElement('span');
      statusDot.className = 'part-label-dot';
      btn.append(statusDot, document.createTextNode(item.text));
      btn.onclick = (e) => {
        e.stopPropagation();
        this.onTap(item.partId);
      };
      this.container.appendChild(btn);

      // Measure once at creation time
      const w = Math.max(44, btn.offsetWidth || 70);
      const h = Math.max(22, btn.offsetHeight || 24);

      const line = document.createElementNS(SVG_NS, 'line');
      line.setAttribute('stroke', color);
      line.setAttribute('stroke-width', '1.5');
      line.setAttribute('stroke-dasharray', '3 3');

      const dot = document.createElementNS(SVG_NS, 'circle');
      dot.setAttribute('r', '2.5');
      dot.setAttribute('fill', color);

      this.svg.append(line, dot);

      const node: LabelDomNode = {
        item,
        btn,
        line,
        dot,
        w,
        h,
        lastLeft: NaN,
        lastTop: NaN,
        lastAx: NaN,
        lastAy: NaN,
        shown: true,
      };
      this.setNodeDisplay(node, false);
      this.nodes.push(node);
    }
  }

  public pulse(partId: string): void {
    const node = this.nodes.find((n) => n.item.partId === partId);
    if (!node) return;

    const existing = this.pulseTimers.get(partId);
    if (existing !== undefined) {
      window.clearTimeout(existing);
    }
    node.btn.classList.remove('pulse');
    void node.btn.offsetWidth;
    node.btn.classList.add('pulse');

    const t = window.setTimeout(() => {
      node.btn.classList.remove('pulse');
      this.pulseTimers.delete(partId);
    }, 2500);
    this.pulseTimers.set(partId, t);
  }

  public update(
    camera: THREE.Camera,
    viewW: number,
    viewH: number,
    avoid: Rect[],
    hiddenPartIds: Set<string>
  ): void {
    if (!this.visible || viewW <= 0 || viewH <= 0) return;

    const layoutInput: LabelLayoutItem[] = [];
    const anchorById = new Map<string, { ax: number; ay: number }>();

    for (const node of this.nodes) {
      const id = node.item.partId;
      if (hiddenPartIds.has(id)) {
        this.setNodeDisplay(node, false);
        continue;
      }

      node.item.anchor.getWorldPosition(this._proj);
      this._proj.project(camera);

      if (this._proj.z < -1 || this._proj.z > 1) {
        this.setNodeDisplay(node, false);
        continue;
      }

      const ax = (this._proj.x * 0.5 + 0.5) * viewW;
      const ay = (-this._proj.y * 0.5 + 0.5) * viewH;

      if (ax < -10 || ax > viewW + 10 || ay < -10 || ay > viewH + 10) {
        this.setNodeDisplay(node, false);
        continue;
      }

      anchorById.set(id, { ax, ay });
      layoutInput.push({ id, ax, ay, w: node.w, h: node.h });
    }

    const placed = layoutLabels(layoutInput, avoid, viewW, viewH, this.prevCand);

    for (const node of this.nodes) {
      const id = node.item.partId;
      const p = placed.get(id);
      const anch = anchorById.get(id);
      if (!p || !anch) {
        this.setNodeDisplay(node, false);
        continue;
      }

      this.prevCand.set(id, p.cand);
      this.setNodeDisplay(node, true);

      const moved =
        Number.isNaN(node.lastLeft) ||
        Math.abs(p.left - node.lastLeft) > 0.5 ||
        Math.abs(p.top - node.lastTop) > 0.5 ||
        Math.abs(anch.ax - node.lastAx) > 0.5 ||
        Math.abs(anch.ay - node.lastAy) > 0.5;

      if (!moved) continue;

      node.lastLeft = p.left;
      node.lastTop = p.top;
      node.lastAx = anch.ax;
      node.lastAy = anch.ay;

      node.btn.style.transform = `translate3d(${p.left.toFixed(1)}px, ${p.top.toFixed(1)}px, 0)`;

      // Connect leader line from the edge center closest to the anchor
      let lx = p.left + node.w * 0.5;
      let ly = p.top + node.h;
      if (p.top >= anch.ay) {
        ly = p.top;
      } else if (p.top + node.h < anch.ay) {
        ly = p.top + node.h;
      } else if (p.left + node.w < anch.ax) {
        lx = p.left + node.w;
        ly = p.top + node.h * 0.5;
      } else if (p.left > anch.ax) {
        lx = p.left;
        ly = p.top + node.h * 0.5;
      }

      node.line.setAttribute('x1', lx.toFixed(1));
      node.line.setAttribute('y1', ly.toFixed(1));
      node.line.setAttribute('x2', anch.ax.toFixed(1));
      node.line.setAttribute('y2', anch.ay.toFixed(1));

      node.dot.setAttribute('cx', anch.ax.toFixed(1));
      node.dot.setAttribute('cy', anch.ay.toFixed(1));
    }
  }

  private setNodeDisplay(node: LabelDomNode, show: boolean): void {
    if (node.shown === show) return;
    node.shown = show;
    const d = show ? '' : 'none';
    node.btn.style.display = d;
    node.line.style.display = d;
    node.dot.style.display = d;
  }
}
