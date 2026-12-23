import { afterEach, describe, expect, it, vi } from 'vitest';
import {
  getTactileFace,
  initTactileButtons,
} from '../../shared/tactile-ui/tactile-ui';

class FakeClassList {
  private set = new Set<string>();
  add(...tokens: string[]) {
    for (const t of tokens) this.set.add(t);
  }
  remove(...tokens: string[]) {
    for (const t of tokens) this.set.delete(t);
  }
  contains(token: string) {
    return this.set.has(token);
  }
}

class FakeElement {
  public tagName: string;
  public className = '';
  public classList = new FakeClassList();
  public style: Record<string, string> = {};
  public attributes = new Map<string, string>();
  public children: FakeElement[] = [];
  public listeners = new Map<string, Array<(ev: unknown) => void>>();
  public disabled = false;
  public textContent = '';
  public offsetWidth = 100;
  public parent: FakeElement | null = null;

  constructor(tagName = 'div') {
    this.tagName = tagName.toUpperCase();
  }

  get firstChild(): FakeElement | null {
    return this.children[0] ?? null;
  }

  setAttribute(k: string, v: string) {
    this.attributes.set(k, v);
  }

  getAttribute(k: string): string | null {
    return this.attributes.get(k) ?? null;
  }

  hasAttribute(k: string): boolean {
    return this.attributes.has(k);
  }

  appendChild(child: FakeElement): FakeElement {
    if (child.parent) {
      const idx = child.parent.children.indexOf(child);
      if (idx >= 0) child.parent.children.splice(idx, 1);
    }
    child.parent = this;
    this.children.push(child);
    return child;
  }

  append(...nodes: FakeElement[]) {
    for (const n of nodes) this.appendChild(n);
  }

  remove() {}

  getBoundingClientRect() {
    return { left: 10, top: 20, width: 120, height: 44 };
  }

  querySelector(selector: string): FakeElement | null {
    const cls = selector.startsWith('.') ? selector.slice(1) : selector;
    for (const child of this.children) {
      if (child.className.split(' ').includes(cls) || child.classList.contains(cls)) {
        return child;
      }
      const nested = child.querySelector(selector);
      if (nested) return nested;
    }
    return null;
  }

  querySelectorAll<T = FakeElement>(selector: string): T[] {
    const out: FakeElement[] = [];
    const attr = selector.startsWith('[') && selector.endsWith(']')
      ? selector.slice(1, -1)
      : null;
    const walk = (el: FakeElement) => {
      for (const child of el.children) {
        if (attr && child.hasAttribute(attr)) {
          out.push(child);
        } else if (!attr && child.className.split(' ').includes(selector.replace('.', ''))) {
          out.push(child);
        }
        walk(child);
      }
    };
    walk(this);
    return out as unknown as T[];
  }

  addEventListener(type: string, fn: (ev: unknown) => void) {
    const list = this.listeners.get(type) ?? [];
    list.push(fn);
    this.listeners.set(type, list);
  }

  dispatch(type: string, ev: Record<string, unknown> = {}) {
    for (const fn of this.listeners.get(type) ?? []) {
      fn(ev);
    }
  }
}

describe('Tactile3D (initTactileButtons & pointer physics)', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  function setupDom() {
    const body = new FakeElement('body');
    const doc = {
      body,
      createElement: (tag: string) => new FakeElement(tag),
      querySelectorAll: <T = FakeElement>(sel: string) =>
        body.querySelectorAll<T>(sel),
    };
    const win = {
      setTimeout: globalThis.setTimeout.bind(globalThis),
      clearTimeout: globalThis.clearTimeout.bind(globalThis),
      matchMedia: () => ({ matches: false }),
    };
    vi.stubGlobal('document', doc);
    vi.stubGlobal('window', win);
    return { body, doc };
  }

  it('bọc đúng cấu trúc .t3d-base + .t3d-face, idempotent và giữ nguyên listener click', () => {
    const { body, doc } = setupDom();
    const btn = new FakeElement('button');
    btn.setAttribute('data-t3d', '');
    btn.setAttribute('data-variant', 'success');
    btn.setAttribute('data-shape', 'pill');
    const label = new FakeElement('span');
    label.textContent = 'Đặt xuống';
    btn.appendChild(label);
    body.appendChild(btn);

    const onClick = vi.fn();
    btn.addEventListener('click', onClick);

    initTactileButtons(doc as unknown as ParentNode, { particles: false });
    initTactileButtons(doc as unknown as ParentNode, { particles: false });

    expect(btn.classList.contains('t3d-btn')).toBe(true);
    expect(btn.getAttribute('data-t3d-ready')).toBe('1');
    expect(btn.children.length).toBe(2); // .t3d-base & .t3d-face

    const face = getTactileFace(btn as unknown as HTMLElement) as unknown as FakeElement;
    expect(face.className).toBe('t3d-face');
    expect(face.children.some((c) => c.textContent === 'Đặt xuống')).toBe(true);

    btn.dispatch('click');
    expect(onClick).toHaveBeenCalledTimes(1);
  });

  it('xử lý pointerdown -> is-pressed, pointerup -> is-bouncing + particles, pointercancel dọn sạch', () => {
    const { body, doc } = setupDom();
    const btn = new FakeElement('button');
    btn.setAttribute('data-t3d', '');
    body.appendChild(btn);

    initTactileButtons(doc as unknown as ParentNode, { particles: true });

    btn.dispatch('pointerdown', { pointerId: 7, button: 0, pointerType: 'touch' });
    expect(btn.classList.contains('is-pressed')).toBe(true);

    btn.dispatch('pointerup', { pointerId: 7 });
    expect(btn.classList.contains('is-pressed')).toBe(false);
    expect(btn.classList.contains('is-bouncing')).toBe(true);
    expect(body.querySelectorAll('.t3d-spark').length).toBe(7);

    // Kiểm tra pointercancel và lostpointercapture không bao giờ để kẹt is-pressed
    btn.dispatch('pointerdown', { pointerId: 8, button: 0, pointerType: 'mouse' });
    expect(btn.classList.contains('is-pressed')).toBe(true);
    btn.dispatch('pointercancel', { pointerId: 8 });
    expect(btn.classList.contains('is-pressed')).toBe(false);

    btn.dispatch('pointerdown', { pointerId: 9, button: 0, pointerType: 'mouse' });
    btn.dispatch('lostpointercapture', { pointerId: 9 });
    expect(btn.classList.contains('is-pressed')).toBe(false);
  });

  it('nút :disabled không nhận is-pressed và không sinh particles', () => {
    const { body, doc } = setupDom();
    const btn = new FakeElement('button');
    btn.setAttribute('data-t3d', '');
    btn.disabled = true;
    body.appendChild(btn);

    initTactileButtons(doc as unknown as ParentNode, { particles: true });

    btn.dispatch('pointerdown', { pointerId: 1, button: 0, pointerType: 'mouse' });
    btn.dispatch('pointerup', { pointerId: 1 });

    expect(btn.classList.contains('is-pressed')).toBe(false);
    expect(btn.classList.contains('is-bouncing')).toBe(false);
    expect(body.querySelectorAll('.t3d-spark').length).toBe(0);
  });
});
