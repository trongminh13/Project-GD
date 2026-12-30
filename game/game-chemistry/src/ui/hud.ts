import {
  ArrowDownToLine,
  createElement,
  Eye,
  LayoutGrid,
  Lightbulb,
  RotateCcw,
  Tag,
  Volume2,
  VolumeX,
  Wind,
  type IconNode,
} from 'lucide';
import { createStorage } from '../../../shared/game-core/src';
import { initTactileButtons } from '../../../shared/tactile-ui';
import { PartLabels, type PartLabelInput, type Rect } from '../../../shared/three-kit';
import { findSample, type LabMission, type SenseId } from '../core/chemistry-data';
import { createPortraitOverlay } from '../core/portrait-gate';
import type { MissionOutcome } from '../core/state-machine';
import { pickToastColor, toastPolygon } from './toast-style';

export interface HudCallbacks {
  onHint: () => void;
  onToggleMute: () => void;
  onReset: () => void;
  onDrop: () => void;
  onIdentifyChoice: (candidateId: string) => boolean | void;
  onSense: (sense: SenseId) => void;
  onLabelTap: (partId: string) => void;
  onSummaryContinue: () => void;
  onOpenMenu?: () => void;
}

export interface ChemistryHud {
  partLabels: PartLabels;
  updateMission: (
    mission: LabMission,
    index: number,
    total: number,
    progress: { current: number; total: number },
    score: number,
    evidenceLog: readonly string[]
  ) => void;
  setMuted: (muted: boolean) => void;
  setSenseBarVisible: (visible: boolean) => void;
  setLabels: (items: PartLabelInput[]) => void;
  setLabelsDimmed: (dimmed: boolean) => void;
  getAvoidRects: () => Rect[];
  notify: (icon: IconNode, title: string, text: string) => void;
  showIdentifyChoices: (mission: LabMission, show: boolean) => void;
  showSummary: (
    outcome: MissionOutcome,
    isSessionEnd: boolean,
    totalScore: number,
    maxScore: number
  ) => void;
  hideSummary: () => void;
}

function makeIcon(node: IconNode, size = 18): SVGElement {
  const el = createElement(node);
  el.setAttribute('width', String(size));
  el.setAttribute('height', String(size));
  return el;
}

const LABELS_STORAGE_KEY = 'chemistry_lab_labels';

export function createChemistryHud(
  root: HTMLElement,
  labelLayer: HTMLElement,
  callbacks: HudCallbacks,
  getAudioContext?: () => AudioContext | null,
  isMuted?: () => boolean
): ChemistryHud {
  root.replaceChildren();
  labelLayer.replaceChildren();

  const hudStorage = createStorage('chemistry');
  const partLabels = new PartLabels(labelLayer, (id) => callbacks.onLabelTap(id));
  partLabels.setVisible(hudStorage.getBoolean(LABELS_STORAGE_KEY, true, { raw: true }));

  const top = document.createElement('div');
  top.className = 'hud-top';

  const pill = document.createElement('button');
  pill.type = 'button';
  pill.className = 'mission-pill';
  const pillTitle = document.createElement('span');
  pillTitle.className = 'title';
  const pillStep = document.createElement('span');
  pillStep.className = 'step';
  pill.append(pillTitle, pillStep);

  const drawer = document.createElement('div');
  drawer.className = 'hud-drawer';
  const drawerTitle = document.createElement('h3');
  const drawerGoal = document.createElement('div');
  const drawerMeta = document.createElement('div');
  drawerMeta.className = 'meta';
  const drawerLogHeading = document.createElement('div');
  drawerLogHeading.className = 'log-heading';
  drawerLogHeading.textContent = 'Sổ ghi chép';
  drawerLogHeading.hidden = true;
  const drawerLog = document.createElement('ul');
  drawerLog.className = 'log-list';
  drawer.append(drawerTitle, drawerGoal, drawerMeta, drawerLogHeading, drawerLog);
  pill.addEventListener('click', () => drawer.classList.toggle('open'));

  // 4 nút góc trên phải chuẩn game-tech: Gợi ý, Nhãn, Âm thanh, Làm lại
  const actions = document.createElement('div');
  actions.className = 'hud-actions';

  const makeIconBtn = (
    icon: IconNode,
    variant: 'warning' | 'neutral' | 'danger',
    label: string,
    onClick: () => void
  ): HTMLButtonElement => {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = 'hud-icon-btn';
    b.setAttribute('data-t3d', '');
    b.setAttribute('data-variant', variant);
    b.setAttribute('data-shape', 'icon');
    b.setAttribute('aria-label', label);
    b.append(makeIcon(icon, 19));
    b.addEventListener('click', onClick);
    return b;
  };

  const hintBtn = makeIconBtn(Lightbulb, 'warning', 'Gợi ý', callbacks.onHint);
  const labelBtn = makeIconBtn(Tag, 'neutral', 'Bật/tắt nhãn', () => {
    const next = !partLabels.isVisible();
    partLabels.setVisible(next);
    hudStorage.setBoolean(LABELS_STORAGE_KEY, next, { raw: true });
  });
  const muteBtn = makeIconBtn(Volume2, 'neutral', 'Bật/tắt âm thanh', callbacks.onToggleMute);
  const dropBtn = makeIconBtn(ArrowDownToLine, 'neutral', 'Đặt xuống', callbacks.onDrop);
  const resetBtn = makeIconBtn(RotateCcw, 'danger', 'Làm lại', callbacks.onReset);

  if (callbacks.onOpenMenu) {
    const menuBtn = makeIconBtn(LayoutGrid, 'neutral', 'Chọn nhiệm vụ', callbacks.onOpenMenu);
    actions.append(menuBtn);
  }
  actions.append(hintBtn, labelBtn, muteBtn, dropBtn, resetBtn);
  top.append(pill, actions);

  // Thanh đáp án ở phía trên (ngay dưới top HUD, cao >= 44px)
  const identifyBar = document.createElement('div');
  identifyBar.className = 'identify-bar';
  const identifyTitle = document.createElement('p');
  identifyTitle.className = 'identify-title';
  identifyTitle.textContent = 'Hãy chọn đáp án đúng sau phản ứng :';
  const identifySubtitle = document.createElement('p');
  identifySubtitle.className = 'identify-subtitle';
  identifySubtitle.textContent = 'Vậy chất đó là...';
  const identifyChips = document.createElement('div');
  identifyChips.className = 'identify-chips';
  identifyBar.append(identifyTitle, identifySubtitle, identifyChips);

  // Thanh Quan sát / Ngửi khi đang cầm lọ mẫu (NV1–2)
  const senseBar = document.createElement('div');
  senseBar.className = 'sense-bar';

  const observeBtn = document.createElement('button');
  observeBtn.type = 'button';
  observeBtn.className = 'sense-btn';
  observeBtn.setAttribute('data-t3d', '');
  observeBtn.setAttribute('data-variant', 'accent');
  observeBtn.setAttribute('data-shape', 'pill');
  observeBtn.append(makeIcon(Eye, 16), document.createTextNode('Quan sát'));
  observeBtn.addEventListener('click', () => callbacks.onSense('observe'));

  const smellBtn = document.createElement('button');
  smellBtn.type = 'button';
  smellBtn.className = 'sense-btn';
  smellBtn.setAttribute('data-t3d', '');
  smellBtn.setAttribute('data-variant', 'primary');
  smellBtn.setAttribute('data-shape', 'pill');
  smellBtn.append(makeIcon(Wind, 16), document.createTextNode('Ngửi'));
  smellBtn.addEventListener('click', () => callbacks.onSense('smell'));

  senseBar.append(observeBtn, smellBtn);

  // Thông báo: nảy từ mép trái, giữ 4 giây có thanh tiến trình, tối đa 3 toast
  const toastStack = document.createElement('div');
  toastStack.id = 'toast-stack';
  toastStack.setAttribute('role', 'status');
  toastStack.setAttribute('aria-live', 'polite');
  let prevToastColor: string | undefined;

  const notify = (icon: IconNode, title: string, text: string): void => {
    const el = document.createElement('div');
    el.className = 'toast';

    const iconEl = document.createElement('i');
    iconEl.append(makeIcon(icon, 24));
    const body = document.createElement('div');
    const titleEl = document.createElement('b');
    titleEl.textContent = title;
    body.append(titleEl, document.createTextNode(text));
    const bar = document.createElement('span');
    bar.className = 'bar';

    el.append(iconEl, body, bar);
    prevToastColor = pickToastColor(prevToastColor);
    el.style.background = prevToastColor;
    el.style.clipPath = toastPolygon();
    toastStack.prepend(el);
    while (toastStack.children.length > 2) {
      toastStack.lastElementChild?.remove();
    }
    window.setTimeout(() => {
      el.classList.add('out');
      window.setTimeout(() => el.remove(), 400);
    }, 4000);
  };

  const backdrop = document.createElement('div');
  backdrop.className = 'summary-backdrop';
  const card = document.createElement('div');
  card.className = 'summary-card';
  const summaryLabel = document.createElement('div');
  summaryLabel.className = 'summary-label';
  const heading = document.createElement('h2');
  const eq = document.createElement('div');
  eq.className = 'equation';
  const desc = document.createElement('p');
  const scorePill = document.createElement('div');
  scorePill.className = 'score-pill';
  const cta = document.createElement('button');
  cta.type = 'button';
  cta.className = 'summary-cta';
  cta.setAttribute('data-t3d', '');
  cta.setAttribute('data-variant', 'primary');
  cta.setAttribute('data-shape', 'pill');
  cta.addEventListener('click', callbacks.onSummaryContinue);

  card.append(summaryLabel, heading, eq, desc, scorePill, cta);
  backdrop.append(card);

  const portraitOverlay = createPortraitOverlay();
  root.append(top, drawer, identifyBar, senseBar, toastStack, backdrop, portraitOverlay);

  initTactileButtons(root, { getAudioContext, isMuted });

  // Giữ node chữ riêng bên trong .t3d-face để đổi nhãn không xóa cấu trúc 3D
  const ctaLabel = document.createTextNode('Tiếp tục');
  (cta.querySelector('.t3d-face') ?? cta).append(ctaLabel);

  const toRect = (el: HTMLElement): Rect | null => {
    const r = el.getBoundingClientRect();
    if (r.width <= 0 || r.height <= 0) return null;
    return { x: r.left, y: r.top, w: r.width, h: r.height };
  };

  return {
    partLabels,
    updateMission: (mission, index, total, progress, score, evidenceLog) => {
      pillTitle.textContent = `${index + 1}/${total} ${mission.title}`;
      pillStep.textContent = `${progress.current}/${progress.total}`;
      drawerTitle.textContent = mission.title;
      drawerGoal.textContent = mission.goal;
      drawerMeta.textContent = `Tổng điểm: ${score}`;
      drawerLogHeading.hidden = evidenceLog.length === 0;
      drawerLog.replaceChildren();
      for (const entry of evidenceLog) {
        const li = document.createElement('li');
        li.textContent = entry;
        drawerLog.append(li);
      }
    },
    setMuted: (muted) => {
      const face = muteBtn.querySelector('.t3d-face') ?? muteBtn;
      face.replaceChildren(makeIcon(muted ? VolumeX : Volume2, 19));
    },
    setSenseBarVisible: (visible) => {
      senseBar.classList.toggle('show', visible);
    },
    setLabels: (items) => {
      partLabels.setItems(items);
    },
    setLabelsDimmed: (dimmed) => {
      labelLayer.classList.toggle('labels-busy', dimmed);
    },
    getAvoidRects: () => {
      const rects: Rect[] = [];
      for (const el of [pill, actions, identifyBar, senseBar, drawer]) {
        const rect = toRect(el);
        if (rect) rects.push(rect);
      }
      return rects;
    },
    notify,
    showIdentifyChoices: (mission, show) => {
      identifyChips.replaceChildren();
      if (!show || mission.kind !== 'identify') {
        identifyBar.classList.remove('show');
        root.classList.remove('has-identify');
        return;
      }
      for (const id of mission.candidateIds) {
        const s = findSample(id);
        const chip = document.createElement('button');
        chip.type = 'button';
        chip.className = 'identify-chip';
        chip.setAttribute('data-t3d', '');
        chip.setAttribute('data-variant', 'primary');
        chip.setAttribute('data-shape', 'pill');
        chip.textContent = `${s.shortName} (${s.formula})`;

        chip.addEventListener('click', () => {
          const result = callbacks.onIdentifyChoice(id);
          if (result === false) {
            chip.classList.remove('is-wrong');
            // restart animation
            void chip.offsetWidth;
            chip.classList.add('is-wrong');
            window.setTimeout(() => chip.classList.remove('is-wrong'), 420);
          }
        });
        identifyChips.append(chip);
      }
      initTactileButtons(identifyChips, { getAudioContext, isMuted });
      identifyBar.classList.add('show');
      root.classList.add('has-identify');
    },
    showSummary: (outcome, isSessionEnd, totalScore, maxScore) => {
      summaryLabel.textContent = isSessionEnd ? 'Hoàn thành phòng thí nghiệm' : 'Phản ứng thành công';
      heading.textContent = outcome.title;
      eq.textContent = (outcome.equations ?? [outcome.equation]).join('\n');
      desc.textContent = outcome.phenomenon;
      scorePill.textContent = isSessionEnd
        ? `Tổng điểm: ${totalScore} / ${maxScore}`
        : `+${outcome.scoreEarned} điểm, tổng ${totalScore}`;
      ctaLabel.textContent = isSessionEnd ? 'Chơi lại' : 'Tiếp tục';
      backdrop.classList.add('open');
      drawer.classList.remove('open');
    },
    hideSummary: () => {
      backdrop.classList.remove('open');
    },
  };
}
