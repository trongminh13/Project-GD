import * as THREE from 'three';
import {
  AlertTriangle,
  ArrowDownToLine,
  BookOpen,
  CheckCircle2,
  ChevronDown,
  ChevronUp,
  Circle,
  Cog,
  Crosshair,
  LayoutGrid,
  Lightbulb,
  Power,
  RotateCcw,
  Smartphone,
  Tag,
  Volume2,
  VolumeX,
  X,
  Zap,
  createElement,
  type IconNode,
} from 'lucide';
import { createStorage } from '../../../shared/game-core/src';
import { Sfx } from '../audio/sfx';
import type { KitId } from '../core/bridge';
import type { ChecklistItem } from '../sim/recipes';
import type { Rect } from './bubble-geometry';
import { getDiagramSvg } from './diagrams';
import { PartLabels, type PartLabelInput } from './part-labels';
import { TeacherBubble } from './teacher-bubble';
import '../../../shared/tactile-ui/tactile-ui.css';
import { getTactileFace, initTactileButtons } from '../../../shared/tactile-ui/index';
import './hud.css';

const LABELS_STORAGE_KEY = 'rophim_tech_labels';
const hudStorage = createStorage('tech');

export interface HudCallbacks {
  onSelectKit: (kit: KitId) => void;
  onHint: () => void;
  onResetView: () => void;
  onResetAll: () => void;
  onToggleMute: () => void;
  onPutDown: () => void;
  onToggleSwitch: () => void;
  onLabelTap: (partId: string) => void;
  onOpenMenu?: () => void;
}

function makeIcon(node: IconNode, size = 18): SVGElement {
  const el = createElement(node);
  el.setAttribute('width', String(size));
  el.setAttribute('height', String(size));
  return el;
}

export class Hud {
  private root: HTMLDivElement;
  private canvas: HTMLCanvasElement;
  private cb: HudCallbacks;

  private kitWrap!: HTMLDivElement;
  private tasksBox!: HTMLDivElement;
  private tasksBadge!: HTMLSpanElement;
  private tasksChevron!: HTMLSpanElement;
  private tasksFill!: HTMLDivElement;
  private tasksListEl!: HTMLDivElement;
  private leftActions!: HTMLDivElement;
  private rightActions!: HTMLDivElement;
  private btnCircuit!: HTMLButtonElement;
  private btnMechanic!: HTMLButtonElement;
  private leftCard!: HTMLDivElement;
  private rightCard!: HTMLDivElement;
  private btnPutDown!: HTMLButtonElement;
  private btnSwitch!: HTMLButtonElement;
  private btnMute!: HTMLButtonElement;
  private btnLabels!: HTMLButtonElement;
  private toastEl!: HTMLDivElement;
  private toastIconEl!: HTMLSpanElement;
  private toastTextEl!: HTMLSpanElement;
  private modalBackdrop!: HTMLDivElement;
  private modalBody!: HTMLDivElement;

  private teacherBubble: TeacherBubble;
  private partLabels: PartLabels;

  private tasksCollapsed = false;
  private toastTimer: number | null = null;
  private currentKit: KitId = 'circuit';
  public lastSpeechText = '';
  public lastToastText = '';

  private viewW = 844;
  private viewH = 390;
  private cachedAvoid: Rect[] = [];
  private avoidCacheTime = -1;

  private _headProj = new THREE.Vector3();
  private _rightProj = new THREE.Vector3();
  private _camRight = new THREE.Vector3();

  private onResizeBound = () => this.measureViewport();

  constructor(container: HTMLElement, canvas: HTMLCanvasElement, cb: HudCallbacks) {
    this.canvas = canvas;
    this.cb = cb;

    this.root = document.createElement('div');
    this.root.className = 'hud-root';
    container.appendChild(this.root);

    this.partLabels = new PartLabels(container, (id) => this.cb.onLabelTap(id));
    this.teacherBubble = new TeacherBubble(container);

    this.buildDom();
    this.initLabelPreference();
    this.measureViewport();

    window.addEventListener('resize', this.onResizeBound);
    window.visualViewport?.addEventListener('resize', this.onResizeBound);
  }

  private initLabelPreference(): void {
    const visible = hudStorage.get(LABELS_STORAGE_KEY, { raw: true }) !== '0';
    this.setLabelsVisible(visible, false);
  }

  private measureViewport(): void {
    const r = this.canvas.getBoundingClientRect();
    this.viewW = Math.max(1, r.width || window.innerWidth);
    this.viewH = Math.max(1, r.height || window.innerHeight);
    this.avoidCacheTime = -1;
  }

  private buildDom(): void {
    // Top row: Kit switcher (left) and Collapsible Checklist (right)
    const top = document.createElement('div');
    top.className = 'hud-top';

    this.kitWrap = document.createElement('div');
    this.kitWrap.className = 'hud-kit-switch hud-glass';

    this.btnCircuit = document.createElement('button');
    this.btnCircuit.className = 'hud-kit-btn active';
    this.btnCircuit.type = 'button';
    this.btnCircuit.setAttribute('data-t3d', '');
    this.btnCircuit.setAttribute('data-variant', 'accent');
    this.btnCircuit.setAttribute('data-shape', 'pill');
    this.btnCircuit.append(makeIcon(Zap, 15), document.createTextNode('Mạch điện'));
    this.btnCircuit.onclick = () => this.cb.onSelectKit('circuit');

    this.btnMechanic = document.createElement('button');
    this.btnMechanic.className = 'hud-kit-btn';
    this.btnMechanic.type = 'button';
    this.btnMechanic.setAttribute('data-t3d', '');
    this.btnMechanic.setAttribute('data-variant', 'neutral');
    this.btnMechanic.setAttribute('data-shape', 'pill');
    this.btnMechanic.append(makeIcon(Cog, 15), document.createTextNode('Cơ khí'));
    this.btnMechanic.onclick = () => this.cb.onSelectKit('mechanic');

    this.kitWrap.append(this.btnCircuit, this.btnMechanic);

    this.tasksBox = document.createElement('div');
    this.tasksBox.className = 'hud-tasks hud-glass';

    const tasksHeader = document.createElement('button');
    tasksHeader.type = 'button';
    tasksHeader.className = 'hud-tasks-header';
    tasksHeader.setAttribute('aria-label', 'Thu gọn hoặc mở rộng danh sách nhiệm vụ');
    tasksHeader.onclick = () => this.toggleTasksCollapsed();

    const titleRow = document.createElement('div');
    titleRow.className = 'hud-tasks-title-row';

    const tasksTitle = document.createElement('span');
    tasksTitle.className = 'hud-tasks-title';
    tasksTitle.textContent = 'Nhiệm vụ';

    const meta = document.createElement('span');
    meta.className = 'hud-tasks-meta';
    this.tasksBadge = document.createElement('span');
    this.tasksBadge.className = 'hud-tasks-badge';
    this.tasksBadge.textContent = '0/4';
    this.tasksChevron = document.createElement('span');
    this.tasksChevron.style.display = 'inline-flex';
    this.tasksChevron.appendChild(makeIcon(ChevronUp, 14));
    meta.append(this.tasksBadge, this.tasksChevron);

    titleRow.append(tasksTitle, meta);

    const progressTrack = document.createElement('div');
    progressTrack.className = 'hud-tasks-progress';
    this.tasksFill = document.createElement('div');
    this.tasksFill.className = 'hud-tasks-progress-fill';
    progressTrack.appendChild(this.tasksFill);

    tasksHeader.append(titleRow, progressTrack);

    this.tasksListEl = document.createElement('div');
    this.tasksListEl.className = 'hud-tasks-list';
    this.tasksBox.append(tasksHeader, this.tasksListEl);

    top.append(this.kitWrap, this.tasksBox);

    // Bottom row: Left & Right stacks (Held Card neatly above Action Dock)
    const bottom = document.createElement('div');
    bottom.className = 'hud-bottom';

    const leftCol = document.createElement('div');
    leftCol.className = 'hud-bottom-col left';

    this.leftCard = this.makeHeldCard('Tay trái', 'left');

    this.leftActions = document.createElement('div');
    this.leftActions.className = 'hud-actions hud-glass';

    const btnHint = this.makeBtn(Lightbulb, '', () => this.cb.onHint(), 'Gợi ý');
    btnHint.classList.add('hint-btn', 'square');
    btnHint.setAttribute('data-t3d', '');
    btnHint.setAttribute('data-variant', 'warning');
    btnHint.setAttribute('data-shape', 'icon');

    const btnDiagram = this.makeBtn(BookOpen, '', () => this.openDiagram(), 'Sơ đồ hướng dẫn');
    btnDiagram.classList.add('square');
    btnDiagram.setAttribute('data-t3d', '');
    btnDiagram.setAttribute('data-variant', 'accent');
    btnDiagram.setAttribute('data-shape', 'icon');

    const btnResetView = this.makeBtn(Crosshair, '', () => this.cb.onResetView(), 'Về góc nhìn');
    btnResetView.classList.add('square');
    btnResetView.setAttribute('data-t3d', '');
    btnResetView.setAttribute('data-variant', 'neutral');
    btnResetView.setAttribute('data-shape', 'icon');

    const btnResetAll = this.makeBtn(RotateCcw, '', () => this.cb.onResetAll(), 'Làm lại');
    btnResetAll.classList.add('square');
    btnResetAll.setAttribute('data-t3d', '');
    btnResetAll.setAttribute('data-variant', 'danger');
    btnResetAll.setAttribute('data-shape', 'icon');

    this.btnLabels = this.makeBtn(
      Tag,
      '',
      () => this.setLabelsVisible(!this.partLabels.isVisible()),
      'Bật/tắt nhãn'
    );
    this.btnLabels.classList.add('square');
    this.btnLabels.setAttribute('data-t3d', '');
    this.btnLabels.setAttribute('data-variant', 'neutral');
    this.btnLabels.setAttribute('data-shape', 'icon');
    const labelDot = document.createElement('span');
    labelDot.className = 'hud-label-dot';
    this.btnLabels.appendChild(labelDot);

    this.btnMute = this.makeBtn(Volume2, '', () => this.cb.onToggleMute(), 'Bật/tắt âm thanh');
    this.btnMute.classList.add('square');
    this.btnMute.setAttribute('data-t3d', '');
    this.btnMute.setAttribute('data-variant', 'neutral');
    this.btnMute.setAttribute('data-shape', 'icon');

    this.leftActions.append(
      btnHint,
      btnDiagram,
      btnResetView,
      btnResetAll,
      this.btnLabels,
      this.btnMute
    );
    if (this.cb.onOpenMenu) {
      const btnMenu = this.makeBtn(LayoutGrid, '', () => this.cb.onOpenMenu?.(), 'Chọn bài');
      btnMenu.classList.add('square');
      btnMenu.setAttribute('data-t3d', '');
      btnMenu.setAttribute('data-variant', 'neutral');
      btnMenu.setAttribute('data-shape', 'icon');
      this.leftActions.prepend(btnMenu);
    }
    leftCol.append(this.leftCard, this.leftActions);

    const rightCol = document.createElement('div');
    rightCol.className = 'hud-bottom-col right';

    this.rightCard = this.makeHeldCard('Tay phải', 'right');

    this.rightActions = document.createElement('div');
    this.rightActions.className = 'hud-actions hud-glass empty';

    this.btnSwitch = this.makeBtn(Power, 'Công tắc: Bật', () => this.cb.onToggleSwitch());
    this.btnSwitch.classList.add('switch-btn', 'switch-on', 'hidden');
    this.btnSwitch.setAttribute('data-t3d', '');
    this.btnSwitch.setAttribute('data-variant', 'warning');
    this.btnSwitch.setAttribute('data-shape', 'rect');
    const led = document.createElement('span');
    led.className = 'switch-led';
    this.btnSwitch.prepend(led);

    this.btnPutDown = this.makeBtn(ArrowDownToLine, 'Đặt xuống', () => this.cb.onPutDown());
    this.btnPutDown.classList.add('primary', 'hidden');
    this.btnPutDown.setAttribute('data-t3d', '');
    this.btnPutDown.setAttribute('data-variant', 'success');
    this.btnPutDown.setAttribute('data-shape', 'rect');

    this.rightActions.append(this.btnSwitch, this.btnPutDown);
    rightCol.append(this.rightCard, this.rightActions);

    bottom.append(leftCol, rightCol);

    this.root.append(top, bottom);

    // Toast
    this.toastEl = document.createElement('div');
    this.toastEl.className = 'hud-toast hud-glass';
    this.toastIconEl = document.createElement('span');
    this.toastIconEl.style.display = 'inline-flex';
    this.toastTextEl = document.createElement('span');
    this.toastEl.append(this.toastIconEl, this.toastTextEl);
    document.body.appendChild(this.toastEl);

    // Diagram modal
    this.modalBackdrop = document.createElement('div');
    this.modalBackdrop.className = 'hud-modal-backdrop';
    this.modalBackdrop.onclick = (e) => {
      if (e.target === this.modalBackdrop) this.closeDiagram();
    };
    const modal = document.createElement('div');
    modal.className = 'hud-modal hud-glass';
    const header = document.createElement('div');
    header.className = 'hud-modal-header';
    const title = document.createElement('div');
    title.className = 'hud-modal-title';
    title.append(makeIcon(BookOpen, 17), document.createTextNode('Sơ đồ hướng dẫn thực hành'));
    const closeBtn = this.makeBtn(X, '', () => this.closeDiagram(), 'Đóng');
    closeBtn.classList.add('square');
    closeBtn.setAttribute('data-t3d', '');
    closeBtn.setAttribute('data-variant', 'neutral');
    closeBtn.setAttribute('data-shape', 'icon');
    header.append(title, closeBtn);
    this.modalBody = document.createElement('div');
    modal.append(header, this.modalBody);
    this.modalBackdrop.appendChild(modal);
    document.body.appendChild(this.modalBackdrop);

    // Portrait orientation overlay
    const portrait = document.createElement('div');
    portrait.className = 'portrait-overlay';
    const phoneIcon = makeIcon(Smartphone, 48);
    phoneIcon.style.transform = 'rotate(90deg)';
    const msg = document.createElement('div');
    msg.style.fontSize = '16px';
    msg.style.fontWeight = '700';
    msg.textContent = 'Hãy xoay ngang điện thoại để thực hành tốt nhất';
    portrait.append(phoneIcon, msg);
    document.body.appendChild(portrait);

    initTactileButtons(document.body, {
      getAudioContext: () => Sfx.getAudioContext(),
      isMuted: () => Sfx.isMuted(),
    });
  }

  private toggleTasksCollapsed(): void {
    this.tasksCollapsed = !this.tasksCollapsed;
    this.tasksBox.classList.toggle('collapsed', this.tasksCollapsed);
    this.tasksChevron.replaceChildren(
      makeIcon(this.tasksCollapsed ? ChevronDown : ChevronUp, 14)
    );
    this.avoidCacheTime = -1;
  }

  private makeHeldCard(tag: string, side: 'left' | 'right'): HTMLDivElement {
    const card = document.createElement('div');
    card.className = `hud-held-card hud-glass ${side}`;
    const tagEl = document.createElement('div');
    tagEl.className = 'hud-held-tag';
    tagEl.textContent = tag;
    const nameEl = document.createElement('div');
    nameEl.className = 'hud-held-name';
    const descEl = document.createElement('div');
    descEl.className = 'hud-held-desc';
    card.append(tagEl, nameEl, descEl);
    return card;
  }

  private makeBtn(
    icon: IconNode,
    label: string,
    onClick: () => void,
    ariaLabel?: string
  ): HTMLButtonElement {
    const btn = document.createElement('button');
    btn.className = 'hud-icon-btn';
    btn.type = 'button';
    const titleText = ariaLabel ?? label;
    if (titleText) {
      btn.setAttribute('aria-label', titleText);
      btn.title = titleText;
    }
    btn.appendChild(makeIcon(icon, 18));
    if (label) {
      const span = document.createElement('span');
      span.textContent = label;
      btn.appendChild(span);
    }
    btn.onclick = onClick;
    return btn;
  }

  private syncRightDockVisibility(): void {
    const bothHidden =
      this.btnSwitch.classList.contains('hidden') &&
      this.btnPutDown.classList.contains('hidden');
    this.rightActions.classList.toggle('empty', bothHidden);
    this.avoidCacheTime = -1;
  }

  public setKit(kit: KitId): void {
    this.currentKit = kit;
    this.btnCircuit.classList.toggle('active', kit === 'circuit');
    this.btnMechanic.classList.toggle('active', kit === 'mechanic');
    this.btnCircuit.setAttribute('data-variant', kit === 'circuit' ? 'accent' : 'neutral');
    this.btnMechanic.setAttribute('data-variant', kit === 'mechanic' ? 'accent' : 'neutral');
    this.avoidCacheTime = -1;
  }

  public setMuted(muted: boolean): void {
    const face = getTactileFace(this.btnMute);
    const sheen = face.querySelector('.t3d-sheen');
    const nodes: Node[] = [];
    if (sheen) nodes.push(sheen);
    nodes.push(makeIcon(muted ? VolumeX : Volume2, 18));
    face.replaceChildren(...nodes);
  }

  public setPutDownVisible(visible: boolean): void {
    this.btnPutDown.classList.toggle('hidden', !visible);
    this.syncRightDockVisibility();
  }

  public setSwitchControl(visible: boolean, isOn: boolean): void {
    this.btnSwitch.classList.toggle('hidden', !visible);
    this.btnSwitch.classList.toggle('switch-on', isOn);
    this.btnSwitch.setAttribute('data-variant', isOn ? 'warning' : 'neutral');
    const span = this.btnSwitch.querySelector('span:not(.switch-led):not(.t3d-base):not(.t3d-face):not(.t3d-sheen)');
    if (span) {
      span.textContent = isOn ? 'Công tắc: Bật' : 'Công tắc: Tắt';
    }
    this.syncRightDockVisibility();
  }

  public setHeldItem(side: 'left' | 'right', name?: string, desc?: string): void {
    const card = side === 'left' ? this.leftCard : this.rightCard;
    if (!name) {
      card.classList.remove('visible');
      this.avoidCacheTime = -1;
      return;
    }
    const nameEl = card.querySelector('.hud-held-name')!;
    const descEl = card.querySelector('.hud-held-desc')!;
    nameEl.textContent = name;
    descEl.textContent = desc ?? '';
    card.classList.add('visible');
    this.avoidCacheTime = -1;
  }

  public setChecklist(items: ChecklistItem[]): void {
    this.tasksListEl.replaceChildren();
    let doneCount = 0;
    for (const item of items) {
      if (item.done) doneCount++;
      const row = document.createElement('div');
      row.className = `hud-task-item${item.done ? ' done' : ''}`;
      row.append(
        makeIcon(item.done ? CheckCircle2 : Circle, 13),
        document.createTextNode(item.label)
      );
      this.tasksListEl.appendChild(row);
    }

    const total = items.length;
    this.tasksBadge.textContent = `${doneCount}/${total}`;
    const pct = total > 0 ? Math.round((doneCount / total) * 100) : 0;
    this.tasksFill.style.width = `${pct}%`;
    this.tasksBox.classList.toggle('complete', total > 0 && doneCount === total);
    this.avoidCacheTime = -1;
  }

  public setLabelItems(items: PartLabelInput[]): void {
    this.partLabels.setItems(items);
  }

  public pulseLabel(partId: string): void {
    this.partLabels.pulse(partId);
  }

  public areLabelsVisible(): boolean {
    return this.partLabels.isVisible();
  }

  public getCurrentKit(): KitId {
    return this.currentKit;
  }

  public setLabelsVisible(visible: boolean, persist = true): void {
    this.partLabels.setVisible(visible);
    this.btnLabels.classList.toggle('dimmed', !visible);
    if (persist) {
      hudStorage.set(LABELS_STORAGE_KEY, visible ? '1' : '0', { raw: true });
    }
  }

  public showTeacherSpeech(text: string, onDoneTyping?: () => void): void {
    this.lastSpeechText = text;
    this.teacherBubble.say(text, onDoneTyping);
  }

  public showToast(text: string, kind: 'error' | 'success'): void {
    this.lastToastText = text;
    if (this.toastTimer !== null) {
      window.clearTimeout(this.toastTimer);
    }
    this.toastIconEl.replaceChildren(
      makeIcon(kind === 'success' ? CheckCircle2 : AlertTriangle, 16)
    );
    this.toastTextEl.textContent = text;
    this.toastEl.className = `hud-toast hud-glass visible ${kind}`;
    this.toastTimer = window.setTimeout(() => {
      this.toastEl.classList.remove('visible');
    }, 3200);
  }

  public getAvoidRects(): Rect[] {
    const now = performance.now();
    if (this.avoidCacheTime >= 0 && now - this.avoidCacheTime < 250) {
      return this.cachedAvoid;
    }
    this.avoidCacheTime = now;

    const elements: HTMLElement[] = [
      this.kitWrap,
      this.tasksBox,
      this.leftActions,
      this.rightActions,
    ];
    if (this.leftCard.classList.contains('visible')) elements.push(this.leftCard);
    if (this.rightCard.classList.contains('visible')) elements.push(this.rightCard);

    const out: Rect[] = [];
    for (const el of elements) {
      const r = el.getBoundingClientRect();
      if (r.width > 1 && r.height > 1) {
        out.push({ x: r.left, y: r.top, w: r.width, h: r.height });
      }
    }
    this.cachedAvoid = out;
    return out;
  }

  public updateOverlays(
    camera: THREE.Camera,
    headWorld: THREE.Vector3,
    headRadiusWorld: number,
    hiddenPartIds: Set<string>
  ): void {
    camera.updateMatrixWorld();

    this._headProj.copy(headWorld).project(camera);
    const hx = (this._headProj.x * 0.5 + 0.5) * this.viewW;
    const hy = (-this._headProj.y * 0.5 + 0.5) * this.viewH;
    const headVisible =
      this._headProj.z >= -1 &&
      this._headProj.z <= 1 &&
      hx >= -40 &&
      hx <= this.viewW + 40 &&
      hy >= -40 &&
      hy <= this.viewH + 40;

    this._camRight.setFromMatrixColumn(camera.matrixWorld, 0).normalize();
    this._rightProj
      .copy(headWorld)
      .addScaledVector(this._camRight, headRadiusWorld)
      .project(camera);
    const rxPx = (this._rightProj.x * 0.5 + 0.5) * this.viewW - hx;
    const headR = Math.max(12, Math.abs(rxPx));

    const avoid = this.getAvoidRects();
    this.teacherBubble.update(
      { x: hx, y: hy, r: headR, visible: headVisible },
      avoid,
      this.viewW,
      this.viewH
    );

    const bubbleRect = this.teacherBubble.getRect();
    const labelAvoid = bubbleRect ? [...avoid, bubbleRect] : avoid;
    this.partLabels.update(
      camera,
      this.viewW,
      this.viewH,
      labelAvoid,
      hiddenPartIds
    );
  }

  private openDiagram(): void {
    this.modalBody.innerHTML = getDiagramSvg(this.currentKit);
    this.modalBackdrop.classList.add('open');
  }

  private closeDiagram(): void {
    this.modalBackdrop.classList.remove('open');
  }
}
