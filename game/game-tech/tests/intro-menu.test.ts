import { afterEach, describe, expect, it, vi } from 'vitest';
import { createIntroMenu } from '../../shared/game-core/src';

function createFakeDom() {
  class FakeClassList {
    private set = new Set<string>();
    add(...names: string[]) {
      for (const n of names) this.set.add(n);
    }
    remove(...names: string[]) {
      for (const n of names) this.set.delete(n);
    }
    contains(name: string) {
      return this.set.has(name);
    }
  }

  class FakeElement {
    tagName: string;
    id = '';
    className = '';
    textContent = '';
    innerHTML = '';
    type = '';
    dataset: Record<string, string> = {};
    style: Record<string, string> = {};
    classList = new FakeClassList();
    children: FakeElement[] = [];
    parent: FakeElement | null = null;
    private attrs = new Map<string, string>();
    private listeners = new Map<string, Array<(e: unknown) => void>>();

    constructor(tag: string) {
      this.tagName = tag.toUpperCase();
    }
    setAttribute(k: string, v: string) {
      this.attrs.set(k, v);
    }
    getAttribute(k: string) {
      return this.attrs.get(k) ?? null;
    }
    removeAttribute(k: string) {
      this.attrs.delete(k);
    }
    append(...els: FakeElement[]) {
      for (const el of els) this.appendChild(el);
    }
    appendChild(el: FakeElement) {
      el.parent = this;
      this.children.push(el);
      return el;
    }
    addEventListener(name: string, fn: (e: unknown) => void) {
      const list = this.listeners.get(name) ?? [];
      list.push(fn);
      this.listeners.set(name, list);
    }
    removeEventListener(name: string, fn: (e: unknown) => void) {
      const list = this.listeners.get(name);
      if (!list) return;
      this.listeners.set(
        name,
        list.filter((f) => f !== fn)
      );
    }
    dispatch(name: string) {
      const event = { stopPropagation: vi.fn() };
      for (const fn of this.listeners.get(name) ?? []) fn(event);
      return event;
    }
    remove() {
      if (!this.parent) return;
      this.parent.children = this.parent.children.filter((c) => c !== this);
      this.parent = null;
    }
    findByAttr(k: string, v?: string): FakeElement | null {
      const val = this.attrs.get(k);
      if (val !== undefined && (v === undefined || val === v)) return this;
      for (const c of this.children) {
        const hit = c.findByAttr(k, v);
        if (hit) return hit;
      }
      return null;
    }
    findByClass(cls: string): FakeElement | null {
      if (this.className.split(/\s+/).includes(cls)) return this;
      for (const c of this.children) {
        const hit = c.findByClass(cls);
        if (hit) return hit;
      }
      return null;
    }
    listenerCount(name: string) {
      return (this.listeners.get(name) ?? []).length;
    }
  }

  const body = new FakeElement('body');
  const doc = { createElement: (tag: string) => new FakeElement(tag) };
  vi.stubGlobal('document', doc);
  return { body };
}

afterEach(() => {
  vi.unstubAllGlobals();
});

describe('shared createIntroMenu', () => {
  it('selects items, toggles aria-pressed, invokes onStart/onBack, and disposes cleanly', () => {
    const { body } = createFakeDom();
    const onSelectItem = vi.fn();
    const onStart = vi.fn();
    const onBack = vi.fn();
    const onToggleSound = vi.fn();

    const menu = createIntroMenu(body as unknown as HTMLElement, {
      id: 'test-intro',
      title: 'Bàn thực hành',
      tagline: 'Mô tả mặc định',
      startLabel: 'Bắt đầu',
      backLabel: 'Thoát',
      iconSvg: '<svg></svg>',
      items: [
        { id: 'circuit', title: 'Mạch điện', subtitle: 'Lắp mạch cơ bản' },
        { id: 'mechanics', title: 'Cơ khí', subtitle: 'Lắp bánh răng' },
      ],
      selectedItemId: 'circuit',
      toggles: [
        {
          id: 'sound',
          label: 'Âm thanh',
          pressed: true,
          onToggle: onToggleSound,
        },
      ],
      onSelectItem,
      onStart,
      onBack,
    });

    expect(menu.isVisible()).toBe(true);
    expect(menu.getSelectedItemId()).toBe('circuit');

    const root = menu.element as unknown as ReturnType<typeof createFakeDom>['body'];
    const taglineEl = root.findByClass('gm-intro-tagline')!;
    expect(taglineEl.textContent).toBe('Lắp mạch cơ bản');

    // Switch item
    const mechBtn = root.findByAttr('data-intro-item', 'mechanics')!;
    mechBtn.dispatch('click');
    expect(onSelectItem).toHaveBeenCalledWith('mechanics');
    expect(menu.getSelectedItemId()).toBe('mechanics');
    expect(mechBtn.getAttribute('aria-current')).toBe('true');
    expect(taglineEl.textContent).toBe('Lắp bánh răng');

    // Toggle sound off
    const soundBtn = root.findByAttr('data-intro-toggle', 'sound')!;
    expect(soundBtn.getAttribute('aria-pressed')).toBe('true');
    soundBtn.dispatch('click');
    expect(onToggleSound).toHaveBeenCalledWith(false);
    expect(soundBtn.getAttribute('aria-pressed')).toBe('false');

    // Start & hide
    const startBtn = root.findByAttr('data-intro-start')!;
    startBtn.dispatch('click');
    expect(onStart).toHaveBeenCalledWith('mechanics');
    menu.hide();
    expect(menu.isVisible()).toBe(false);

    // Back
    const backBtn = root.findByAttr('data-intro-back')!;
    backBtn.dispatch('click');
    expect(onBack).toHaveBeenCalledTimes(1);

    // Pointer leak guard
    const pointerEvent = root.dispatch('pointerdown');
    expect(pointerEvent.stopPropagation).toHaveBeenCalledTimes(1);

    // Dispose removes DOM & listeners
    menu.dispose();
    expect(body.children.length).toBe(0);
    expect(root.listenerCount('pointerdown')).toBe(0);
  });

  it('renders the music-style 844x390 stage and scales/resizes without leaking listeners', () => {
    const { body } = createFakeDom();
    const resizeListeners = new Set<(e: unknown) => void>();
    vi.stubGlobal('window', {
      innerWidth: 844,
      innerHeight: 390,
      addEventListener: (name: string, fn: (e: unknown) => void) => {
        if (name === 'resize') resizeListeners.add(fn);
      },
      removeEventListener: (name: string, fn: (e: unknown) => void) => {
        if (name === 'resize') resizeListeners.delete(fn);
      },
    });
    vi.stubGlobal('getComputedStyle', () => ({
      getPropertyValue: (name: string) => (name === '--sal' || name === '--sar' || name === '--sat' || name === '--sab' ? '0px' : ''),
    }));

    const menu = createIntroMenu(body as unknown as HTMLElement, {
      id: 'stage-intro',
      title: 'Bàn thực hành',
      tagline: 'Mô tả mặc định',
      startLabel: 'Bắt đầu',
      backLabel: 'Thoát',
      iconSvg: '<svg></svg>',
      items: [{ id: 'circuit', title: 'Mạch điện', subtitle: 'Lắp mạch cơ bản' }],
      selectedItemId: 'circuit',
      onStart: () => {},
      onBack: () => {},
    });
    const root = menu.element as unknown as ReturnType<typeof createFakeDom>['body'];
    const stage = root.findByClass('gm-intro-stage')!;
    expect(root.findByClass('gm-intro-preview')).not.toBeNull();
    expect(stage.style.transform).toContain('scale(1.0000)');
    expect(resizeListeners.size).toBe(1);

    menu.dispose();
    expect(resizeListeners.size).toBe(0);
  });
});
