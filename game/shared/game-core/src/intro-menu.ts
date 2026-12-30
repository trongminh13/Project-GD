export interface IntroMenuItem {
  id: string;
  title: string;
  subtitle?: string;
}

export interface IntroMenuToggle {
  id: string;
  label: string;
  subtitle?: string;
  pressed: boolean;
  onToggle: (next: boolean) => void;
}

export interface IntroMenuOptions {
  id?: string;
  listTitle?: string;
  optionsTitle?: string;
  title: string;
  tagline: string;
  startLabel: string;
  backLabel?: string;
  iconSvg: string;
  items: IntroMenuItem[];
  selectedItemId: string;
  toggles?: IntroMenuToggle[];
  theme?: 'royal' | 'cobalt';
  onSelectItem?: (id: string) => void;
  onStart: (selectedId: string) => void;
  onBack?: () => void;
}

export interface IntroMenuHandle {
  element: HTMLElement;
  show(): void;
  hide(): void;
  isVisible(): boolean;
  getSelectedItemId(): string;
  setSelectedItem(id: string): void;
  setToggleState(id: string, pressed: boolean): void;
  dispose(): void;
}

const STAGE_WIDTH = 844;
const STAGE_HEIGHT = 390;

function stopInputLeak(el: HTMLElement): () => void {
  const stop = (e: Event) => {
    e.stopPropagation();
  };
  const events = ['pointerdown', 'pointermove', 'pointerup', 'touchstart', 'touchmove', 'wheel'];
  for (const name of events) {
    el.addEventListener(name, stop, { passive: true });
  }
  return () => {
    for (const name of events) {
      el.removeEventListener(name, stop);
    }
  };
}

function readSafeInsets(el: HTMLElement): { top: number; right: number; bottom: number; left: number } {
  const num = (name: string): number => {
    const raw = getComputedStyle(el).getPropertyValue(name).trim();
    const value = Number.parseFloat(raw);
    return Number.isFinite(value) ? value : 0;
  };
  return { top: num('--sat'), right: num('--sar'), bottom: num('--sab'), left: num('--sal') };
}

/**
 * Màn chọn bài / tuỳ chỉnh ngang 844×390 dùng chung (không phụ thuộc framework / Three.js).
 * Bố cục 3 cột lấy từ màn menu Âm nhạc; mọi hook và hành vi của IntroMenuHandle giữ nguyên.
 */
export function createIntroMenu(parent: HTMLElement, opts: IntroMenuOptions): IntroMenuHandle {
  const root = document.createElement('section');
  root.className = 'gm-intro-overlay';
  root.id = opts.id ?? 'intro-menu';
  root.setAttribute('role', 'dialog');
  root.setAttribute('aria-modal', 'true');
  root.setAttribute('aria-label', opts.title);
  root.dataset.theme = opts.theme ?? 'royal';

  const stage = document.createElement('div');
  stage.className = 'gm-intro-stage';

  // Cột trái: nút thoát tròn + danh sách nhiệm vụ / bộ thực hành
  const leftCol = document.createElement('div');
  leftCol.className = 'gm-intro-col gm-intro-left';
  const leftHead = document.createElement('div');
  leftHead.className = 'gm-intro-head';

  let backBtn: HTMLButtonElement | null = null;
  if (opts.onBack) {
    backBtn = document.createElement('button');
    backBtn.type = 'button';
    backBtn.className = 'gm-intro-back gm-intro-round';
    backBtn.setAttribute('data-intro-back', '');
    backBtn.setAttribute('aria-label', opts.backLabel ?? 'Quay lại');
    backBtn.textContent = '‹';
    leftHead.appendChild(backBtn);
  }
  const leftHeadTitle = document.createElement('span');
  leftHeadTitle.className = 'gm-intro-head-title';
  leftHeadTitle.textContent = opts.listTitle ?? 'Chọn bài';
  leftHead.appendChild(leftHeadTitle);
  const listEl = document.createElement('div');
  listEl.className = 'gm-intro-list';
  leftCol.append(leftHead, listEl);

  let selectedId = opts.selectedItemId;
  const itemButtons = new Map<string, HTMLButtonElement>();
  const itemMap = new Map<string, IntroMenuItem>();

  // Cột giữa: tiêu đề + khung xem trước + nút bắt đầu
  const center = document.createElement('div');
  center.className = 'gm-intro-center';

  const titleEl = document.createElement('h1');
  titleEl.className = 'gm-intro-title';
  titleEl.textContent = opts.title;

  const preview = document.createElement('div');
  preview.className = 'gm-intro-preview';

  const emblem = document.createElement('div');
  emblem.className = 'gm-intro-emblem';
  emblem.setAttribute('aria-hidden', 'true');
  emblem.innerHTML = opts.iconSvg;

  const previewTag = document.createElement('span');
  previewTag.className = 'gm-intro-preview-tag';
  previewTag.textContent = 'Xem trước';

  const taglineEl = document.createElement('p');
  taglineEl.className = 'gm-intro-tagline';

  const startBtn = document.createElement('button');
  startBtn.type = 'button';
  startBtn.className = 'gm-intro-start gm-intro-cta';
  startBtn.setAttribute('data-intro-start', '');
  startBtn.textContent = opts.startLabel;

  preview.append(emblem, previewTag, taglineEl);
  center.append(titleEl, preview, startBtn);

  // Cột phải: tuỳ chỉnh nhanh
  const rightCol = document.createElement('div');
  rightCol.className = 'gm-intro-col gm-intro-right';
  const rightHead = document.createElement('div');
  rightHead.className = 'gm-intro-head gm-intro-head-right';
  const rightHeadTitle = document.createElement('span');
  rightHeadTitle.className = 'gm-intro-head-title';
  rightHeadTitle.textContent = opts.optionsTitle ?? 'Tùy chỉnh';
  rightHead.appendChild(rightHeadTitle);
  const togglesEl = document.createElement('div');
  togglesEl.className = 'gm-intro-list';
  rightCol.append(rightHead, togglesEl);

  const toggleState = new Map<string, boolean>();
  const toggleButtons = new Map<string, HTMLButtonElement>();
  const cleanups: Array<() => void> = [];

  const updateTagline = () => {
    const item = itemMap.get(selectedId);
    taglineEl.textContent = item?.subtitle?.trim() || opts.tagline;
  };

  const setSelectedItem = (id: string) => {
    if (!itemButtons.has(id)) return;
    selectedId = id;
    for (const [itemId, btn] of itemButtons) {
      if (itemId === id) {
        btn.setAttribute('aria-current', 'true');
      } else {
        btn.removeAttribute('aria-current');
      }
    }
    updateTagline();
  };

  for (const [index, item] of opts.items.entries()) {
    itemMap.set(item.id, item);
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'gm-intro-item';
    btn.setAttribute('data-intro-item', item.id);

    const num = document.createElement('span');
    num.className = 'gm-intro-num';
    num.setAttribute('aria-hidden', 'true');
    num.textContent = String(index + 1);
    btn.appendChild(num);

    const text = document.createElement('span');
    text.className = 'gm-intro-item-text';
    const t = document.createElement('span');
    t.className = 'gm-intro-item-title';
    t.textContent = item.title;
    text.appendChild(t);
    if (item.subtitle) {
      const sub = document.createElement('span');
      sub.className = 'gm-intro-item-sub';
      sub.textContent = item.subtitle;
      text.appendChild(sub);
    }
    btn.appendChild(text);

    const onClick = () => {
      setSelectedItem(item.id);
      opts.onSelectItem?.(item.id);
    };
    btn.addEventListener('click', onClick);
    cleanups.push(() => btn.removeEventListener('click', onClick));
    itemButtons.set(item.id, btn);
    listEl.appendChild(btn);
  }

  for (const toggle of opts.toggles ?? []) {
    toggleState.set(toggle.id, toggle.pressed);
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'gm-intro-toggle';
    btn.setAttribute('data-intro-toggle', toggle.id);
    btn.setAttribute('aria-pressed', toggle.pressed ? 'true' : 'false');

    const t = document.createElement('span');
    t.className = 'gm-intro-toggle-title';
    t.textContent = toggle.label;
    btn.appendChild(t);

    if (toggle.subtitle) {
      const sub = document.createElement('span');
      sub.className = 'gm-intro-toggle-sub';
      sub.textContent = toggle.subtitle;
      btn.appendChild(sub);
    }

    const onClick = () => {
      const next = !(toggleState.get(toggle.id) ?? false);
      toggleState.set(toggle.id, next);
      btn.setAttribute('aria-pressed', next ? 'true' : 'false');
      toggle.onToggle(next);
    };
    btn.addEventListener('click', onClick);
    cleanups.push(() => btn.removeEventListener('click', onClick));
    toggleButtons.set(toggle.id, btn);
    togglesEl.appendChild(btn);
  }

  if (opts.items.length > 0 && !itemButtons.has(selectedId)) {
    selectedId = opts.items[0].id;
  }
  setSelectedItem(selectedId);

  const onStartClick = () => opts.onStart(selectedId);
  startBtn.addEventListener('click', onStartClick);
  cleanups.push(() => startBtn.removeEventListener('click', onStartClick));

  if (backBtn && opts.onBack) {
    const onBackClick = () => opts.onBack!();
    backBtn.addEventListener('click', onBackClick);
    cleanups.push(() => backBtn!.removeEventListener('click', onBackClick));
  }

  cleanups.push(stopInputLeak(root));

  stage.append(leftCol, center);
  if ((opts.toggles ?? []).length > 0) {
    stage.appendChild(rightCol);
  }
  root.appendChild(stage);
  parent.appendChild(root);

  // Scale sân 844×390 theo viewport + safe-area, giống menu Âm nhạc
  const fitStage = (): void => {
    if (typeof window === 'undefined' || typeof window.addEventListener !== 'function') return;
    const insets = readSafeInsets(root);
    const w = Math.max(320, window.innerWidth - insets.left - insets.right);
    const h = Math.max(240, window.innerHeight - insets.top - insets.bottom);
    const scale = Math.min(w / STAGE_WIDTH, h / STAGE_HEIGHT);
    const offsetX = (insets.left - insets.right) * 0.5;
    const offsetY = (insets.top - insets.bottom) * 0.5;
    stage.style.transform =
      `translate(calc(-50% + ${offsetX.toFixed(1)}px), calc(-50% + ${offsetY.toFixed(1)}px)) scale(${scale.toFixed(4)})`;
  };
  fitStage();
  if (typeof window !== 'undefined' && typeof window.addEventListener === 'function') {
    window.addEventListener('resize', fitStage);
    cleanups.push(() => window.removeEventListener('resize', fitStage));
  }

  return {
    element: root,
    show() {
      root.classList.remove('hidden');
      fitStage();
    },
    hide() {
      root.classList.add('hidden');
    },
    isVisible() {
      return !root.classList.contains('hidden');
    },
    getSelectedItemId() {
      return selectedId;
    },
    setSelectedItem,
    setToggleState(id: string, pressed: boolean) {
      const btn = toggleButtons.get(id);
      if (!btn) return;
      toggleState.set(id, pressed);
      btn.setAttribute('aria-pressed', pressed ? 'true' : 'false');
    },
    dispose() {
      for (const fn of cleanups) fn();
      cleanups.length = 0;
      root.remove();
    },
  };
}
