export type TactileVariant =
  | 'primary'
  | 'success'
  | 'warning'
  | 'danger'
  | 'neutral'
  | 'accent';

export type TactileShape = 'rect' | 'pill' | 'icon';

export interface TactileOptions {
  /** Optional external AudioContext (shared with game audio engine). */
  getAudioContext?: () => AudioContext | null;
  /** Optional mute checker; defaults to false. */
  isMuted?: () => boolean;
  /** Enable/disable micro-particle burst on confirmed release (default true). */
  particles?: boolean;
}

interface ButtonRuntime {
  activePointerId: number | null;
  bounceTimer: number | null;
}

const SPARK_COLORS: Record<TactileVariant, readonly string[]> = {
  primary: ['#a5b4fc', '#818cf8', '#facc15'],
  success: ['#86efac', '#34d399', '#fef08a'],
  warning: ['#fde68a', '#fbbf24', '#ffffff'],
  danger: ['#fca5a5', '#f87171', '#fef08a'],
  neutral: ['#cbd5e1', '#94a3b8', '#ffffff'],
  accent: ['#7dd3fc', '#38bdf8', '#fef08a'],
};

let fallbackAudioCtx: AudioContext | null = null;

function resolveAudioContext(opts?: TactileOptions): AudioContext | null {
  if (opts?.isMuted?.()) return null;
  const external = opts?.getAudioContext?.();
  if (external) return external;
  if (typeof window === 'undefined') return null;
  const AC =
    window.AudioContext ||
    (window as unknown as { webkitAudioContext?: typeof AudioContext })
      .webkitAudioContext;
  if (!AC) return null;
  if (!fallbackAudioCtx) {
    try {
      fallbackAudioCtx = new AC();
    } catch {
      return null;
    }
  }
  return fallbackAudioCtx;
}

export function playClickDown(opts?: TactileOptions): void {
  const ctx = resolveAudioContext(opts);
  if (!ctx || ctx.state === 'suspended') return;
  try {
    const t = ctx.currentTime;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(340, t);
    osc.frequency.exponentialRampToValueAtTime(170, t + 0.032);
    gain.gain.setValueAtTime(0.11, t);
    gain.gain.exponentialRampToValueAtTime(0.001, t + 0.035);
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(t);
    osc.stop(t + 0.04);
  } catch {
    // Fail silently if audio is locked
  }
}

export function playClickUp(opts?: TactileOptions): void {
  const ctx = resolveAudioContext(opts);
  if (!ctx || ctx.state === 'suspended') return;
  try {
    const t = ctx.currentTime;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(520, t);
    osc.frequency.exponentialRampToValueAtTime(760, t + 0.04);
    gain.gain.setValueAtTime(0.09, t);
    gain.gain.exponentialRampToValueAtTime(0.001, t + 0.045);
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(t);
    osc.stop(t + 0.05);
  } catch {
    // Fail silently if audio is locked
  }
}

/**
 * Returns the moving face element inside a Tactile3D button so dynamic DOM
 * updates (such as toggling mute icons) never overwrite `.t3d-base` or `.t3d-face`.
 */
export function getTactileFace(btn: HTMLElement): HTMLElement {
  return (btn.querySelector('.t3d-face') as HTMLElement | null) ?? btn;
}

function prefersReducedMotion(): boolean {
  if (typeof window === 'undefined' || typeof window.matchMedia !== 'function') {
    return false;
  }
  return window.matchMedia('(prefers-reduced-motion: reduce)').matches;
}

function spawnSparks(btn: HTMLElement): void {
  if (prefersReducedMotion() || typeof document === 'undefined') return;
  const rect = btn.getBoundingClientRect();
  if (rect.width <= 0 || rect.height <= 0) return;

  const variant =
    (btn.getAttribute('data-variant') as TactileVariant | null) ?? 'primary';
  const palette = SPARK_COLORS[variant] ?? SPARK_COLORS.primary;
  const count = 7;

  for (let i = 0; i < count; i++) {
    const spark = document.createElement('span');
    spark.className = 't3d-spark';
    spark.style.backgroundColor = palette[i % palette.length];

    const angle = (Math.PI * 2 * i) / count + (Math.random() - 0.5) * 0.45;
    const startX = rect.left + rect.width * (0.5 + Math.cos(angle) * 0.42);
    const startY = rect.top + rect.height * (0.5 + Math.sin(angle) * 0.42);
    const dist = 16 + Math.random() * 18;
    const dx = Math.cos(angle) * dist;
    const dy = Math.sin(angle) * dist - 4;

    spark.style.left = `${Math.round(startX)}px`;
    spark.style.top = `${Math.round(startY)}px`;
    spark.style.opacity = '1';
    spark.style.transform = 'translate3d(-3px, -3px, 0) scale(1)';

    document.body.appendChild(spark);

    // Force initial layout commit then animate on GPU
    void spark.offsetWidth;
    spark.style.transform = `translate3d(${Math.round(dx - 3)}px, ${Math.round(dy - 3)}px, 0) scale(0.35)`;
    spark.style.opacity = '0';

    window.setTimeout(() => {
      spark.remove();
    }, 300);
  }
}

function wrapButtonStructure(btn: HTMLElement): HTMLElement {
  btn.classList.add('t3d-btn');
  if (!btn.hasAttribute('data-variant')) {
    btn.setAttribute('data-variant', 'primary');
  }
  if (!btn.hasAttribute('data-shape')) {
    btn.setAttribute('data-shape', 'rect');
  }

  if (btn.getAttribute('data-t3d-ready') === '1') {
    return getTactileFace(btn);
  }

  const base = document.createElement('span');
  base.className = 't3d-base';
  base.setAttribute('aria-hidden', 'true');

  const face = document.createElement('span');
  face.className = 't3d-face';

  const sheen = document.createElement('span');
  sheen.className = 't3d-sheen';
  sheen.setAttribute('aria-hidden', 'true');
  face.appendChild(sheen);

  while (btn.firstChild) {
    face.appendChild(btn.firstChild);
  }

  btn.append(base, face);
  btn.setAttribute('data-t3d-ready', '1');
  return face;
}

/**
 * Enhances every `[data-t3d]` button inside `root` with 2-edge 3D extrusion,
 * pointer-event tactile physics, specular sheen, micro-particles, and optional SFX.
 * Idempotent: safe to call multiple times after dynamic DOM additions.
 */
export function initTactileButtons(
  root: ParentNode = document,
  options: TactileOptions = {}
): void {
  const buttons = root.querySelectorAll<HTMLElement>('[data-t3d]');
  const enableParticles = options.particles !== false;

  buttons.forEach((btn) => {
    if (btn.getAttribute('data-t3d-bound') === '1') {
      wrapButtonStructure(btn);
      return;
    }

    const face = wrapButtonStructure(btn);
    btn.setAttribute('data-t3d-bound', '1');

    const runtime: ButtonRuntime = {
      activePointerId: null,
      bounceTimer: null,
    };

    const clearPressed = () => {
      btn.classList.remove('is-pressed');
      runtime.activePointerId = null;
    };

    const triggerBounce = () => {
      if (runtime.bounceTimer !== null) {
        window.clearTimeout(runtime.bounceTimer);
        runtime.bounceTimer = null;
      }
      btn.classList.remove('is-bouncing');
      void face.offsetWidth;
      btn.classList.add('is-bouncing');
      runtime.bounceTimer = window.setTimeout(() => {
        btn.classList.remove('is-bouncing');
        runtime.bounceTimer = null;
      }, 290);
    };

    btn.addEventListener('pointerdown', (ev: PointerEvent) => {
      if ((btn as HTMLButtonElement).disabled) return;
      if (ev.button !== 0 && ev.pointerType === 'mouse') return;

      runtime.activePointerId = ev.pointerId;
      btn.classList.remove('is-bouncing');
      btn.classList.add('is-pressed');

      if (typeof btn.setPointerCapture === 'function') {
        try {
          btn.setPointerCapture(ev.pointerId);
        } catch {
          // Ignore synthetic events in tests
        }
      }
      playClickDown(options);
    });

    btn.addEventListener('pointerup', (ev: PointerEvent) => {
      if (runtime.activePointerId !== ev.pointerId) return;
      clearPressed();
      if ((btn as HTMLButtonElement).disabled) return;

      triggerBounce();
      playClickUp(options);
      if (enableParticles) {
        spawnSparks(btn);
      }
    });

    btn.addEventListener('pointercancel', () => {
      clearPressed();
    });

    btn.addEventListener('lostpointercapture', () => {
      clearPressed();
    });
  });
}
