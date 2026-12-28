import '../../shared/tactile-ui/tactile-ui.css';
import './ui/hud.css';
import './ui/loading-overlay.css';
import rawLevels from './charts/levels.json';
import { bindLifecycle, createStorage, type LifecycleBinding } from '../../shared/game-core/src';
import { getTactileFace, initTactileButtons } from '../../shared/tactile-ui/index';
import { AudioClock } from './audio/audio-clock';
import { SynthEngine } from './audio/synth-engine';
import { Bridge } from './core/bridge';
import {
  CALIBRATION_TAPS_REQUIRED,
  computeCalibrationOffsetMs,
  loadSavedCalibrationMs,
  saveCalibrationMs,
} from './core/calibration';
import { compileChart, msPerBeatOf, validateChart } from './core/chart-schema';
import { getJudgeWindows, RhythmJudge } from './core/judge';
import {
  advanceGateWait,
  isPortraitGateActive,
  PORTRAIT_GATE_QUERY,
  shouldPauseForPortrait,
} from './core/orientation';
import type { ChartDefinition, PlayMode } from './core/types';
import { MascotController } from './mascot/mascot-controller';
import { PIANO_BLACK_KEY_INDICES, PIANO_KEY_LABELS, pitchToKeyIndex } from './render/projection';
import { assignNoteColors, RhythmCanvasRenderer } from './render/rhythm-canvas-renderer';
import {
  attachLoadingView,
  createLoadingController,
  normalizeErrorMessage,
  sendBridgeEvent,
  type LoadingSink,
} from './ui/loading-overlay';

const MENU_CARD_COLORS = ['#c4294a', '#1c66c4', '#7436c2'] as const;
const DEMO_COLORS = ['#3ea8ff', '#ff4d6d', '#a86bff'] as const;

interface DemoLantern {
  key: number;
  x: number;
  y: number;
  life: number;
  color: string;
}

const levels = rawLevels as ChartDefinition[];

class MusicRhythmApp {
  private synth = new SynthEngine();
  private clock: AudioClock | null = null;
  private bridge = new Bridge();
  private storage = createStorage('music');
  private lifecycle: LifecycleBinding;
  private rafId: number | null = null;
  private disposed = false;
  private onResizeBound = () => {
    this.renderer.resize();
    this.fitMenuStage();
    this.handleOrientationChange();
  };
  private renderer: RhythmCanvasRenderer;
  private mascot: MascotController;

  private selectedLevelIndex = 0;
  private slowMode = false;
  private waitMode = false;
  private noteLabelMode: 'finger' | 'beat' | 'none' = 'finger';
  private playMode: PlayMode = 'normal';
  private calibrationOffsetMs = loadSavedCalibrationMs();

  private judge: RhythmJudge | null = null;
  private state: 'menu' | 'launching' | 'countin' | 'playing' | 'paused' | 'calibrating' | 'summary' = 'menu';
  private launching = false;
  private launchRun = 0;
  private hasPlayedEntryIntro = false;
  private entryIntroRunning = false;
  private portraitQuery: MediaQueryList | null =
    typeof window !== 'undefined' && typeof window.matchMedia === 'function'
      ? window.matchMedia(PORTRAIT_GATE_QUERY)
      : null;
  private rotateEl = document.getElementById('rotate')!;
  private logoEl = document.getElementById('logo')!;
  private lastFrameMs = 0;
  private lastBeatIndex = -1;
  private lastCountInBeat = -1;
  private beatPulse = 0;
  private strongBeatPulse = 0;
  private startedAtWallMs = 0;

  // Calibration state
  private calOffsets: number[] = [];
  private calIntervalId: number | null = null;
  private calLastBeatMs = 0;

  // DOM refs
  private menuOverlay = document.getElementById('menu-overlay')!;
  private pauseOverlay = document.getElementById('pause-overlay')!;
  private summaryOverlay = document.getElementById('summary-overlay')!;
  private calOverlay = document.getElementById('calibration-overlay')!;
  private comboPill = document.getElementById('combo-pill')!;
  private starStrip = document.getElementById('star-strip')!;
  private calValEl = document.getElementById('cal-val')!;
  private btnSlowToggle = document.getElementById('btn-slow-toggle')!;
  private btnWaitToggle = document.getElementById('btn-wait-toggle')!;
  private btnLabelMode = document.getElementById('btn-label-mode')!;
  private btnMute = document.getElementById('btn-mute')!;
  private menuStageEl = document.getElementById('menu-stage')!;
  private menuToastEl = document.getElementById('menu-toast')!;
  private menuBgCanvas = document.getElementById('menu-bg') as HTMLCanvasElement;
  private menuDemoCanvas = document.getElementById('menu-demo') as HTMLCanvasElement;
  private menuBgCtx: CanvasRenderingContext2D | null = null;
  private menuDemoCtx: CanvasRenderingContext2D | null = null;
  private menuBgW = 844;
  private menuBgH = 390;
  private menuClockSec = 0;
  private menuPrevCardColor = '';
  private menuToastTimer: number | null = null;
  private menuDemoTints: string[] = [];
  private menuDemoLanterns: DemoLantern[] = [];
  private readonly menuDots = Array.from({ length: 90 }, (_, i) => ({
    x: (i * 0.618) % 1,
    y: ((i * 0.755) % 1) * 0.42,
    p: i,
  }));
  private readonly menuLamps = Array.from({ length: 14 }, (_, i) => ({
    x: (i * 0.618 + 0.1) % 1,
    y: (i * 0.37) % 1,
    v: 0.015 + (i % 5) * 0.005,
    s: 4 + (i % 4),
  }));
  private lanePadsEl = document.getElementById('lane-pads')!;
  private padLeft = document.getElementById('pad-left') as HTMLButtonElement;
  private padRight = document.getElementById('pad-right') as HTMLButtonElement;
  private activeInputIds: Record<'left' | 'right', Set<number>> = {
    left: new Set<number>(),
    right: new Set<number>(),
  };
  private canvasPointerSides = new Map<number, 'left' | 'right'>();

  constructor(loadingSink: LoadingSink) {
    loadingSink.setProgress(25, 'Kiểm tra bản nhạc…');
    for (const lvl of levels) {
      const check = validateChart(lvl);
      if (!check.valid) {
        console.error(`Chart ${lvl.id} lỗi:`, check.errors);
      }
    }

    const canvas = document.getElementById('rhythm-canvas') as HTMLCanvasElement;
    this.renderer = new RhythmCanvasRenderer(canvas);
    this.mascot = new MascotController(document.getElementById('mascot-slot')!);
    loadingSink.setProgress(55, 'Chuẩn bị nhịp điệu…');

    this.calValEl.textContent = String(this.calibrationOffsetMs);
    this.loadPreferences();
    this.renderer.setNoteLabelMode(this.noteLabelMode);
    this.initMenuVisuals();
    this.renderLevelList();
    initTactileButtons(document.body, {
      getAudioContext: () => this.synth.getAudioContext(),
      isMuted: () => this.synth.isMuted(),
    });
    this.fitMenuStage();
    this.syncSlowButtonUi();
    this.syncWaitButtonUi();
    this.syncLabelModeButtonUi();
    this.bindEvents(canvas);
    this.bridge.attach((cmd) => this.handleBridgeCommand(cmd));
    loadingSink.setProgress(85, 'Kết nối giao diện…');

    window.addEventListener('resize', this.onResizeBound);
    this.portraitQuery?.addEventListener('change', this.handleOrientationChange);
    this.lifecycle = bindLifecycle({
      onPause: () => {
        if (this.state === 'playing' || this.state === 'countin') {
          this.pauseGame();
        }
      },
      // KHÔNG tự chạy tiếp nốt rơi khi quay lại game: giữ nguyên trạng thái tạm dừng.
      onResume: () => {},
      onUnload: () => this.dispose(),
    });

    this.lastFrameMs = performance.now();
    this.loop(this.lastFrameMs);
    void this.playEntryIntroOnce();

    loadingSink.setProgress(100, 'Sẵn sàng!');
    loadingSink.hide();
    this.bridge.send({ type: 'ready', version: '1.0.0' });
  }

  public dispose(): void {
    if (this.disposed) return;
    this.disposed = true;
    if (this.rafId !== null) {
      window.cancelAnimationFrame(this.rafId);
      this.rafId = null;
    }
    window.removeEventListener('resize', this.onResizeBound);
    this.portraitQuery?.removeEventListener('change', this.handleOrientationChange);
    this.bridge.dispose();
    this.lifecycle.dispose();
  }

  private updateButtonFaceText(el: HTMLElement, text: string): void {
    const face = getTactileFace(el);
    const sheen = face.querySelector('.t3d-sheen');
    const nodes: Node[] = [];
    if (sheen) nodes.push(sheen);
    nodes.push(document.createTextNode(text));
    face.replaceChildren(...nodes);
  }

  private updateMuteIcon(muted: boolean): void {
    this.updateButtonFaceText(this.btnMute, muted ? '🔇' : '🔊');
  }

  private loadPreferences(): void {
    const parsed = this.storage.getJson<{ waitMode?: boolean; noteLabelMode?: string } | null>(
      'game_music_piano_prefs',
      null,
      { raw: true }
    );
    if (!parsed) return;
    if (typeof parsed.waitMode === 'boolean') this.waitMode = parsed.waitMode;
    if (
      parsed.noteLabelMode === 'finger' ||
      parsed.noteLabelMode === 'beat' ||
      parsed.noteLabelMode === 'none'
    ) {
      this.noteLabelMode = parsed.noteLabelMode;
    }
  }

  private savePreferences(): void {
    this.storage.setJson(
      'game_music_piano_prefs',
      { waitMode: this.waitMode, noteLabelMode: this.noteLabelMode },
      { raw: true }
    );
  }

  private syncSlowButtonUi(): void {
    this.btnSlowToggle.setAttribute('aria-pressed', String(this.slowMode));
  }

  private syncWaitButtonUi(): void {
    this.btnWaitToggle.setAttribute('aria-pressed', String(this.waitMode));
  }

  private syncLabelModeButtonUi(): void {
    const map: Record<'finger' | 'beat' | 'none', string> = {
      finger: 'Ngón tay',
      beat: 'Số phách',
      none: 'Ẩn',
    };
    const labEl = document.getElementById('lab');
    if (labEl) labEl.textContent = map[this.noteLabelMode];
  }

  private showMenuToast(msg: string): void {
    this.menuToastEl.textContent = msg;
    this.menuToastEl.classList.add('on');
    if (this.menuToastTimer !== null) window.clearTimeout(this.menuToastTimer);
    this.menuToastTimer = window.setTimeout(() => {
      this.menuToastEl.classList.remove('on');
      this.menuToastTimer = null;
    }, 2600);
  }

  private readSafeInsets(): { top: number; right: number; bottom: number; left: number } {
    const cs = window.getComputedStyle(document.documentElement);
    const num = (prop: string) => parseFloat(cs.getPropertyValue(prop)) || 0;
    return {
      top: num('--sat'),
      right: num('--sar'),
      bottom: num('--sab'),
      left: num('--sal'),
    };
  }

  private resizeMenuBg(): void {
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const w = Math.max(320, window.innerWidth);
    const h = Math.max(240, window.innerHeight);
    this.menuBgW = w;
    this.menuBgH = h;
    this.menuBgCanvas.width = Math.round(w * dpr);
    this.menuBgCanvas.height = Math.round(h * dpr);
    const bgCtx = this.menuBgCanvas.getContext('2d');
    if (bgCtx) {
      bgCtx.setTransform(dpr, 0, 0, dpr, 0, 0);
      this.menuBgCtx = bgCtx;
    }
  }

  private fitMenuStage(): void {
    this.resizeMenuBg();
    const insets = this.readSafeInsets();
    const w = Math.max(320, window.innerWidth - insets.left - insets.right);
    const h = Math.max(240, window.innerHeight - insets.top - insets.bottom);
    const scale = Math.min(w / 844, h / 390);
    const offsetX = (insets.left - insets.right) * 0.5;
    const offsetY = (insets.top - insets.bottom) * 0.5;
    this.menuStageEl.style.transform = `translate(calc(-50% + ${offsetX.toFixed(1)}px), calc(-50% + ${offsetY.toFixed(1)}px)) scale(${scale.toFixed(4)})`;
  }

  private reshapeMenuCard(el: HTMLElement): void {
    const p = () => `${Math.round(Math.random() * 7)}px`;
    const q = () => `calc(100% - ${p()})`;
    el.style.clipPath = `polygon(${p()} ${p()},${q()} ${p()},${q()} ${q()},${p()} ${q()})`;
  }

  private dressMenuCard(el: HTMLElement): void {
    let color = MENU_CARD_COLORS[0] as string;
    do {
      color = MENU_CARD_COLORS[Math.floor(Math.random() * MENU_CARD_COLORS.length)];
    } while (color === this.menuPrevCardColor);
    this.menuPrevCardColor = color;
    const width = Math.round(192 + Math.random() * 20);
    const height = Math.round(50 + Math.random() * 7);
    el.style.background = color;
    el.style.width = `${width}px`;
    el.style.height = `${height}px`;
    this.reshapeMenuCard(el);
    el.addEventListener('click', () => {
      this.reshapeMenuCard(el);
      if (el.classList.contains('lv')) {
        el.parentElement?.querySelectorAll('.pop').forEach((x) => x.classList.remove('pop'));
        el.classList.add('pop');
      } else if (!el.hasAttribute('aria-pressed')) {
        el.classList.add('pop');
        window.setTimeout(() => el.classList.remove('pop'), 700);
      }
    });
  }

  private initMenuVisuals(): void {
    this.resizeMenuBg();
    const demoCtx = this.menuDemoCanvas.getContext('2d');
    if (demoCtx) {
      demoCtx.scale(2, 2);
      this.menuDemoCtx = demoCtx;
    }
    this.menuPrevCardColor = '';
    document.querySelectorAll<HTMLElement>('#menu-right .opt').forEach((opt) => {
      this.dressMenuCard(opt);
    });
  }

  private drawMenuLantern(
    ctx: CanvasRenderingContext2D,
    x: number,
    y: number,
    s: number,
    color: string
  ): void {
    ctx.fillStyle = color;
    ctx.shadowColor = color;
    ctx.shadowBlur = 14;
    ctx.beginPath();
    ctx.moveTo(x - s * 0.6, y + s);
    ctx.bezierCurveTo(x - s * 1.3, y - s * 1.3, x + s * 1.3, y - s * 1.3, x + s * 0.6, y + s);
    ctx.fill();
    ctx.shadowBlur = 0;
  }

  private renderMenuVisuals(nowMs: number, dtSec: number): void {
    const tSec = nowMs / 1000;
    const bg = this.menuBgCtx;
    if (bg) {
      const bw = this.menuBgW;
      const bh = this.menuBgH;
      const horizon = bh * 0.43;
      const grad = bg.createLinearGradient(0, 0, 0, bh);
      grad.addColorStop(0, '#081028');
      grad.addColorStop(0.42, '#4a3d77');
      grad.addColorStop(0.43, '#1c2a5e');
      grad.addColorStop(1, '#060d22');
      bg.fillStyle = grad;
      bg.fillRect(0, 0, bw, bh);

      bg.fillStyle = '#fff';
      for (const d of this.menuDots) {
        bg.globalAlpha = 0.4 + 0.4 * Math.sin(tSec + d.p);
        bg.fillRect(d.x * bw, d.y * bh, 1.4, 1.4);
      }
      bg.globalAlpha = 1;

      bg.fillStyle = '#1a1f4a';
      const isles: Array<[number, number, number]> = [
        [0.04, 0.11, 0.19],
        [0.22, 0.07, 0.11],
        [0.77, 0.07, 0.10],
        [0.92, 0.12, 0.22],
      ];
      for (const [fx, fw, fh] of isles) {
        const x = fx * bw;
        const w = fw * Math.max(bw, 600);
        const h = fh * bh;
        bg.beginPath();
        bg.moveTo(x - w, horizon);
        bg.bezierCurveTo(x - w * 0.6, horizon - h, x - w * 0.3, horizon - h, x, horizon - h * 0.8);
        bg.bezierCurveTo(x + w * 0.3, horizon - h * 1.15, x + w * 0.6, horizon - h * 0.5, x + w, horizon);
        bg.fill();
      }

      for (const l of this.menuLamps) {
        l.y -= l.v * dtSec;
        if (l.y < -0.05) l.y = 1.05;
        this.drawMenuLantern(
          bg,
          l.x * bw + Math.sin(tSec * 0.7 + l.s * 3) * 8,
          l.y * bh,
          l.s,
          '#ffb454'
        );
      }
    }

    const demo = this.menuDemoCtx;
    if (!demo) return;
    const chart = this.currentChart;
    const speedMult = this.slowMode ? 0.5 : 1;
    const secPerBeat = 60 / (chart.bpm * speedMult);
    this.menuClockSec += dtSec;

    demo.clearRect(0, 0, 336, 236);
    const hitY = 178;
    const keyW = 52;
    const x0 = 12;
    const fallSpeed = (62 / secPerBeat) * 0.9;

    demo.strokeStyle = '#ffffff1c';
    demo.lineWidth = 1;
    for (let i = 0; i <= 6; i++) {
      demo.beginPath();
      demo.moveTo(x0 + i * keyW, 0);
      demo.lineTo(x0 + i * keyW, hitY);
      demo.stroke();
    }

    const seq = chart.notes.length > 0 ? chart.notes : [{ pitch: 'C4', duration: 1 }];
    const nowBeat = Math.floor(this.menuClockSec / secPerBeat);
    let pressed = -1;
    for (let k = nowBeat - 1; k < nowBeat + 6; k++) {
      if (k < 0) continue;
      const n = seq[k % seq.length];
      const keyIdx = pitchToKeyIndex(n.pitch);
      const y = hitY - ((k + 1) * secPerBeat - this.menuClockSec) * fallSpeed;
      while (this.menuDemoTints.length <= k) {
        let c = DEMO_COLORS[0] as string;
        do {
          c = DEMO_COLORS[Math.floor(Math.random() * DEMO_COLORS.length)];
        } while (c === this.menuDemoTints[this.menuDemoTints.length - 1]);
        this.menuDemoTints.push(c);
      }
      const color = this.menuDemoTints[k];
      if (y < hitY) {
        if (y > -4) {
          demo.fillStyle = color;
          demo.shadowColor = color;
          demo.shadowBlur = 12;
          demo.fillRect(x0 + keyIdx * keyW + 5, y - 44, keyW - 10, 44);
          demo.shadowBlur = 0;
        }
      } else if (y - hitY < fallSpeed * 0.22) {
        pressed = keyIdx;
        if (!this.menuDemoLanterns.some((u) => u.key === k)) {
          this.menuDemoLanterns.push({
            key: k,
            x: x0 + keyIdx * keyW + keyW * 0.5,
            y: hitY,
            life: 1,
            color,
          });
        }
      }
    }

    for (let i = 0; i < 6; i++) {
      demo.fillStyle = i === pressed ? '#ffe59a' : '#f1f0fa';
      demo.beginPath();
      if (typeof demo.roundRect === 'function') {
        demo.roundRect(x0 + i * keyW + 1.5, hitY + 3 + (i === pressed ? 3 : 0), keyW - 3, 50, [2, 2, 9, 9]);
      } else {
        demo.rect(x0 + i * keyW + 1.5, hitY + 3 + (i === pressed ? 3 : 0), keyW - 3, 50);
      }
      demo.fill();

      demo.fillStyle = '#252b55';
      demo.textAlign = 'center';
      demo.textBaseline = 'alphabetic';
      demo.font = '800 12px system-ui, -apple-system, sans-serif';
      demo.fillText(PIANO_KEY_LABELS[i], x0 + i * keyW + keyW * 0.5, hitY + 46);
    }

    demo.fillStyle = '#141a3c';
    for (const i of PIANO_BLACK_KEY_INDICES) {
      demo.fillRect(x0 + i * keyW - 12, hitY + 3, 24, 25);
    }

    demo.fillStyle = '#ffefc4';
    demo.fillRect(x0 - 4, hitY - 1.5, keyW * 6 + 8, 3);

    this.menuDemoLanterns = this.menuDemoLanterns.filter((u) => {
      u.life -= dtSec * 0.7;
      return u.life > 0;
    });
    for (const u of this.menuDemoLanterns) {
      u.y -= 55 * dtSec;
      demo.globalAlpha = u.life;
      this.drawMenuLantern(demo, u.x, u.y, 8, u.color);
      demo.globalAlpha = 1;
    }
  }

  private get currentChart(): ChartDefinition {
    return levels[this.selectedLevelIndex];
  }

  private get speedMultiplier(): number {
    return this.slowMode && this.playMode !== 'preview' ? 0.5 : this.playMode === 'preview' && this.slowMode ? 0.5 : 1.0;
  }

  private renderLevelList(): void {
    const listEl = document.getElementById('level-list')!;
    listEl.innerHTML = '';
    this.menuPrevCardColor = '';
    levels.forEach((lvl, idx) => {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = idx === this.selectedLevelIndex ? 'lv pop' : 'lv';
      btn.setAttribute('aria-pressed', String(idx === this.selectedLevelIndex));
      this.dressMenuCard(btn);
      btn.innerHTML = `<span class="n">${idx + 1}</span><span><b>${lvl.title}</b><small>${lvl.subtitle}</small></span>`;
      btn.addEventListener('click', () => {
        this.selectedLevelIndex = idx;
        this.menuClockSec = 0;
        this.menuDemoLanterns = [];
        listEl.querySelectorAll<HTMLButtonElement>('.lv').forEach((x, j) => {
          x.setAttribute('aria-pressed', String(j === idx));
          x.classList.toggle('pop', j === idx);
        });
      });
      listEl.appendChild(btn);
    });
  }

  private bindEvents(canvas: HTMLCanvasElement): void {
    document.getElementById('btn-back')!.addEventListener('click', () => {
      this.bridge.send({ type: 'exit' });
      this.showMenuToast('Đang quay lại màn hình chính...');
    });
    document.getElementById('btn-help')!.addEventListener('click', () => {
      this.showMenuToast(
        'Trên iPhone, hãy gạt mở công tắc chuông để nghe tiếng đàn. Tắt tiếng vẫn chơi được nhờ đèn nhịp.'
      );
    });
    document.getElementById('btn-start')!.addEventListener('click', () => {
      void this.startGame(this.slowMode ? 'slow' : 'normal');
    });
    document.getElementById('btn-preview')!.addEventListener('click', () => {
      void this.startGame('preview');
    });
    this.btnSlowToggle.addEventListener('click', () => {
      this.slowMode = !this.slowMode;
      this.syncSlowButtonUi();
    });
    this.btnWaitToggle.addEventListener('click', () => {
      this.waitMode = !this.waitMode;
      this.savePreferences();
      this.syncWaitButtonUi();
    });
    this.btnLabelMode.addEventListener('click', () => {
      this.noteLabelMode =
        this.noteLabelMode === 'finger'
          ? 'beat'
          : this.noteLabelMode === 'beat'
          ? 'none'
          : 'finger';
      this.renderer.setNoteLabelMode(this.noteLabelMode);
      this.savePreferences();
      this.syncLabelModeButtonUi();
    });
    this.btnMute.addEventListener('click', () => {
      const next = !this.synth.isMuted();
      this.synth.setMuted(next);
      this.updateMuteIcon(next);
    });
    document.getElementById('btn-pause')!.addEventListener('click', () => {
      if (this.state === 'playing' || this.state === 'countin') {
        this.pauseGame();
      }
    });
    document.getElementById('btn-resume')!.addEventListener('click', () => {
      this.resumeWithCountIn();
    });
    document.getElementById('btn-menu')!.addEventListener('click', () => this.openMenu());
    document.getElementById('btn-retry')!.addEventListener('click', () => {
      void this.startGame(this.playMode, true);
    });
    document.getElementById('btn-next')!.addEventListener('click', () => this.openMenu());

    // Calibration controls
    document.getElementById('btn-calibrate')!.addEventListener('click', () => {
      void this.openCalibration();
    });
    document.getElementById('btn-cal-tap')!.addEventListener('pointerdown', (ev) => {
      ev.preventDefault();
      this.onCalibrationTap();
    });
    document.getElementById('btn-cal-reset')!.addEventListener('click', () => {
      this.calibrationOffsetMs = saveCalibrationMs(0);
      this.clock?.setCalibrationOffsetMs(0);
      this.calValEl.textContent = '0';
      document.getElementById('cal-status')!.textContent = 'Đã đặt lại về 0ms';
    });
    document.getElementById('btn-cal-close')!.addEventListener('click', () => {
      this.closeCalibration();
    });

    // Low-latency input: 2 nút cảm ứng Trái/Phải + bàn phím Desktop + chạm phụ trên Canvas
    this.bindPadInput(this.padLeft, 'left');
    this.bindPadInput(this.padRight, 'right');

    canvas.addEventListener(
      'pointerdown',
      (ev: PointerEvent) => {
        if (this.state !== 'playing' || this.playMode === 'preview') return;
        if (!this.renderer.isPointInHitZone(ev.clientX, ev.clientY, this.currentChart.lanes)) {
          return;
        }
        ev.preventDefault();
        const side = this.renderer.hitTestSide(ev.clientX);
        this.canvasPointerSides.set(ev.pointerId, side);
        this.onLanePress(side, ev.pointerId, true);
      },
      { passive: false }
    );

    const handleCanvasUp = (ev: PointerEvent) => {
      const side = this.canvasPointerSides.get(ev.pointerId);
      if (!side) return;
      this.canvasPointerSides.delete(ev.pointerId);
      this.onLaneRelease(side, ev.pointerId);
    };
    canvas.addEventListener('pointerup', handleCanvasUp);
    canvas.addEventListener('pointercancel', handleCanvasUp);
    canvas.addEventListener('lostpointercapture', handleCanvasUp);

    window.addEventListener('keydown', (ev: KeyboardEvent) => {
      if (ev.repeat || this.state !== 'playing' || this.playMode === 'preview') return;
      const side = this.mapKeyToSide(ev.code);
      if (!side) return;
      ev.preventDefault();
      this.onLanePress(side, side === 'left' ? -101 : -102, true);
    });

    window.addEventListener('keyup', (ev: KeyboardEvent) => {
      const side = this.mapKeyToSide(ev.code);
      if (!side) return;
      this.onLaneRelease(side, side === 'left' ? -101 : -102);
    });
  }

  private mapKeyToSide(code: string): 'left' | 'right' | null {
    if (code === 'KeyA' || code === 'ArrowLeft' || code === 'KeyF') return 'left';
    if (code === 'KeyD' || code === 'ArrowRight' || code === 'KeyJ') return 'right';
    return null;
  }

  private bindPadInput(pad: HTMLButtonElement, side: 'left' | 'right'): void {
    pad.addEventListener(
      'pointerdown',
      (ev: PointerEvent) => {
        if (this.state !== 'playing' || this.playMode === 'preview') return;
        ev.preventDefault();
        this.onLanePress(side, ev.pointerId, false);
      },
      { passive: false }
    );

    const release = (ev: PointerEvent) => {
      if (!this.activeInputIds[side].has(ev.pointerId)) return;
      this.onLaneRelease(side, ev.pointerId);
    };
    pad.addEventListener('pointerup', release);
    pad.addEventListener('pointercancel', release);
    pad.addEventListener('lostpointercapture', release);
  }

  private resolveLane(side: 'left' | 'right'): number {
    if (this.currentChart.lanes === 1) return 0;
    return side === 'left' ? 0 : 1;
  }

  private syncPadVisualState(side: 'left' | 'right'): void {
    const active = this.activeInputIds[side].size > 0;
    const pad = side === 'left' ? this.padLeft : this.padRight;
    pad.classList.toggle('is-pressed', active);
    this.renderer.setSidePressed(side, active);
  }

  private clearAllLaneInputs(): void {
    this.activeInputIds.left.clear();
    this.activeInputIds.right.clear();
    this.canvasPointerSides.clear();
    this.syncPadVisualState('left');
    this.syncPadVisualState('right');
  }

  private syncLanePadsVisibility(visible: boolean): void {
    this.lanePadsEl.classList.toggle('hidden', !visible);
  }

  public onLanePress(
    side: 'left' | 'right',
    inputId: number,
    syncVisualPressed = true
  ): void {
    if (this.state !== 'playing' || this.playMode === 'preview' || !this.judge || !this.clock) {
      return;
    }
    this.activeInputIds[side].add(inputId);
    if (syncVisualPressed) {
      this.syncPadVisualState(side);
    } else {
      this.renderer.setSidePressed(side, true);
    }

    const lane = this.resolveLane(side);
    const res = this.judge.handlePointerDown(lane, this.clock.getJudgedTimeMs(), inputId);
    if (!res) {
      this.synth.playCountInClap(false);
      return;
    }
    this.synth.playMelodyNote(
      res.pitch,
      res.isHoldStart ? 820 : 420,
      res.judgment === 'perfect' ? 1.0 : 0.85
    );
    this.bridge.sendHaptic(res.judgment === 'perfect' ? 'medium' : 'light');
    this.renderer.triggerLaneFeedback(
      lane,
      this.currentChart.lanes,
      res.judgment,
      res.isHoldStart,
      side,
      res.pitch
    );
    this.syncHudAndMascot(res.judgment === 'perfect');
  }

  public onLaneRelease(side: 'left' | 'right', inputId: number): void {
    this.activeInputIds[side].delete(inputId);
    this.syncPadVisualState(side);

    if (this.state !== 'playing' || this.playMode === 'preview' || !this.judge || !this.clock) {
      return;
    }
    const lane = this.resolveLane(side);
    const res = this.judge.handlePointerUp(lane, this.clock.getJudgedTimeMs(), inputId);
    if (res) {
      this.renderer.triggerLaneFeedback(
        lane,
        this.currentChart.lanes,
        res.judgment,
        true,
        side
      );
      if (res.judgment === 'miss') {
        this.bridge.sendHaptic('light');
      }
      this.syncHudAndMascot(res.judgment === 'perfect');
    }
  }

  private handleBridgeCommand(cmd: { type: string; muted?: boolean; level?: number }): void {
    switch (cmd.type) {
      case 'pause':
        if (this.state === 'playing' || this.state === 'countin') this.pauseGame();
        else this.cancelLaunch();
        break;
      case 'resume':
        if (this.state === 'paused' && !this.launching) this.resumeWithCountIn();
        break;
      case 'setMuted':
        if (typeof cmd.muted === 'boolean') {
          this.synth.setMuted(cmd.muted);
          this.updateMuteIcon(cmd.muted);
        }
        break;
      case 'selectLevel':
        if (typeof cmd.level === 'number') {
          const idx = levels.findIndex((l) => l.level === cmd.level);
          if (idx >= 0) {
            this.selectedLevelIndex = idx;
            this.renderLevelList();
          }
        }
        break;
    }
  }

  private isPortraitGateActive(): boolean {
    if (!this.portraitQuery) return false;
    // Media query đã gồm cả hai điều kiện: portrait AND pointer: coarse
    return isPortraitGateActive(this.portraitQuery.matches, this.portraitQuery.matches);
  }

  private handleOrientationChange = (): void => {
    const blocked = this.isPortraitGateActive();
    if (shouldPauseForPortrait(blocked, blocked, this.state)) {
      this.pauseGame();
    }
    this.rotateEl.classList.toggle('off', !blocked && !this.launching);
    if (!blocked && !this.hasPlayedEntryIntro && !this.entryIntroRunning) {
      void this.playEntryIntroOnce();
    }
  };

  private getOrientationApi(): (ScreenOrientation & {
    lock?: (orientation: string) => Promise<void>;
    unlock?: () => void;
  }) | undefined {
    return screen.orientation as
      | (ScreenOrientation & { lock?: (orientation: string) => Promise<void>; unlock?: () => void })
      | undefined;
  }

  private async tryLockLandscape(): Promise<void> {
    try {
      await document.documentElement.requestFullscreen?.();
      await this.getOrientationApi()?.lock?.('landscape');
    } catch (err) {
      console.warn('Không thể khóa xoay ngang, dùng lớp nhắc xoay:', err);
    }
  }

  private unlockLandscape(): void {
    try {
      void this.getOrientationApi()?.unlock?.();
      if (document.fullscreenElement) {
        void document.exitFullscreen().catch((err) => console.warn('Không thể thoát toàn màn hình:', err));
      }
    } catch (err) {
      console.warn('Không thể mở khóa xoay màn hình:', err);
    }
  }

  /** Đếm thời gian hiệu ứng chỉ khi không bị cổng xoay chặn; có thể hủy bằng launchRun. */
  private gateWait(ms: number, run: number): Promise<void> {
    return new Promise((done) => {
      let remainingMs = ms;
      let lastMs = performance.now();
      const tick = (nowMs: number): void => {
        if (run !== this.launchRun) {
          done();
          return;
        }
        const step = advanceGateWait(remainingMs, nowMs, lastMs, this.isPortraitGateActive());
        remainingMs = step.remainingMs;
        lastMs = step.lastMs;
        if (step.done) done();
        else window.requestAnimationFrame(tick);
      };
      window.requestAnimationFrame(tick);
    });
  }

  private cancelLaunch(): void {
    if (!this.launching) return;
    this.launchRun++;
    this.launching = false;
    this.state = 'menu';
    this.rotateEl.classList.remove('on');
    this.rotateEl.classList.add('off');
    this.logoEl.classList.remove('on', 'in', 'out');
    this.unlockLandscape();
  }

  private async playLogoIntro(run: number): Promise<boolean> {
    this.logoEl.classList.add('on');
    await this.gateWait(100, run);
    if (run !== this.launchRun) return false;
    this.logoEl.classList.add('in');
    await this.gateWait(1900, run);
    if (run !== this.launchRun) return false;
    this.logoEl.classList.replace('in', 'out');
    await this.gateWait(1700, run);
    if (run !== this.launchRun) return false;
    this.logoEl.classList.remove('on', 'in', 'out');
    await this.gateWait(450, run);
    return run === this.launchRun;
  }

  private async playEntryIntroOnce(): Promise<void> {
    if (this.hasPlayedEntryIntro || this.entryIntroRunning) return;
    if (this.isPortraitGateActive()) return;
    this.entryIntroRunning = true;
    const run = ++this.launchRun;
    const completed = await this.playLogoIntro(run);
    this.entryIntroRunning = false;
    if (completed) {
      this.hasPlayedEntryIntro = true;
    }
  }

  private async startGame(mode: PlayMode, skipLogo = true): Promise<void> {
    // Tạo/resume AudioContext đồng bộ ngay trong cú chạm, TRƯỚC mọi await
    this.synth.prepareForGesture();
    // Gọi ngay trong user gesture để trình duyệt cho phép khóa xoay
    void this.tryLockLandscape();
    await this.synth.unlock();
    const run = ++this.launchRun;
    this.launching = true;
    this.state = 'launching';

    this.menuOverlay.classList.add('hidden');
    this.pauseOverlay.classList.add('hidden');
    this.summaryOverlay.classList.add('hidden');
    this.clearAllLaneInputs();
    this.syncLanePadsVisibility(false);
    this.syncHudAndMascot(false);

    // 1. Chỉ hiện màn xoay khi đang cầm dọc; đã nằm ngang thì vào thẳng logo
    if (this.isPortraitGateActive()) {
      this.rotateEl.classList.remove('off');
      this.rotateEl.classList.add('on');
      await this.gateWait(1600, run);
      if (run !== this.launchRun) return;
      this.rotateEl.classList.remove('on');
    }
    this.rotateEl.classList.add('off');

    // 2. Logo hiện rồi nhạt dần (chỉ chạy nếu được yêu cầu tường minh; mặc định đã chạy lúc vào game)
    if (!skipLogo) {
      const ok = await this.playLogoIntro(run);
      if (!ok) return;
    }

    this.launching = false;
    this.beginPlay(mode);
  }

  private beginPlay(mode: PlayMode): void {
    const ctx = this.synth.ensureContext();
    this.clock = new AudioClock(ctx);
    this.clock.setCalibrationOffsetMs(this.calibrationOffsetMs);

    this.playMode = mode;
    const compiled = compileChart(this.currentChart, this.speedMultiplier);
    assignNoteColors(compiled);
    this.judge = new RhythmJudge(compiled, this.speedMultiplier);
    this.synth.updateComboLayers(0, 0);
    this.renderer.clearEffects();

    const countInMs = this.currentChart.countInBeats * msPerBeatOf(this.currentChart, this.speedMultiplier);
    this.clock.start(-countInMs);
    this.lastBeatIndex = -1;
    this.lastCountInBeat = -1;
    this.startedAtWallMs = performance.now();
    this.state = 'countin';

    this.menuOverlay.classList.add('hidden');
    this.pauseOverlay.classList.add('hidden');
    this.summaryOverlay.classList.add('hidden');
    this.clearAllLaneInputs();
    this.syncLanePadsVisibility(mode !== 'preview');
    this.syncHudAndMascot(false);
    this.mascot.setMood('clap', 'Nghe cô đếm nhịp: 1, 2, 3, 4 nhé!');
  }

  private pauseGame(): void {
    if (this.state === 'paused') return;
    const songMs = this.clock?.getVisualTimeMs() ?? 0;
    this.clock?.pause();
    void this.synth.suspend();
    // Chốt nốt đang giữ thành đạt ngay, một lần duy nhất trước khi tiếp tục
    this.judge?.completeHeldNotesOnPause(songMs);
    this.state = 'paused';
    this.clearAllLaneInputs();
    this.syncLanePadsVisibility(false);
    this.pauseOverlay.classList.remove('hidden');
    this.mascot.setMood('idle', 'Đang tạm dừng. Khi sẵn sàng bấm Tiếp tục!');
  }

  private resumeWithCountIn(): void {
    if (!this.clock || this.launching || this.isPortraitGateActive()) return;
    const msPerBeat = msPerBeatOf(this.currentChart, this.speedMultiplier);
    const resumeAt = Math.max(0, this.clock.rawElapsedMs());
    const countInMs = this.currentChart.countInBeats * msPerBeat;
    this.clock.seekTo(resumeAt - countInMs);
    // AudioContext mở lại cùng mốc với đồng hồ: khoảng thời gian tạm dừng không làm trôi nốt
    void this.synth.resume();
    this.clock.resume();
    this.lastCountInBeat = -1;
    this.state = 'countin';
    this.pauseOverlay.classList.add('hidden');
    this.syncLanePadsVisibility(this.playMode !== 'preview');
    this.mascot.setMood('clap', 'Đếm lại nhịp cùng cậu Sách nhé!');
  }

  private openMenu(): void {
    this.cancelLaunch();
    this.unlockLandscape();
    this.rotateEl.classList.remove('off');
    this.clock?.pause();
    this.state = 'menu';
    this.clearAllLaneInputs();
    this.syncLanePadsVisibility(false);
    this.menuOverlay.classList.remove('hidden');
    this.pauseOverlay.classList.add('hidden');
    this.summaryOverlay.classList.add('hidden');
    this.renderer.clearEffects();
    this.mascot.setMood('idle', 'Chọn một bài hát để cùng luyện nhịp nhé!');
  }

  private async openCalibration(): Promise<void> {
    await this.synth.unlock();
    this.state = 'calibrating';
    this.calOffsets = [];
    document.getElementById('cal-status')!.textContent = `Đã gõ: 0 / ${CALIBRATION_TAPS_REQUIRED} nhịp`;
    this.calOverlay.classList.remove('hidden');
    this.menuOverlay.classList.add('hidden');

    const startMetronome = () => {
      this.calLastBeatMs = performance.now();
      this.synth.playCountInClap(true);
      this.beatPulse = 1;
    };
    startMetronome();
    this.calIntervalId = window.setInterval(() => {
      this.calLastBeatMs = performance.now();
      this.synth.playCountInClap(this.calOffsets.length % 4 === 0);
      this.beatPulse = 1;
    }, 650);
  }

  private onCalibrationTap(): void {
    if (this.state !== 'calibrating') return;
    const delta = performance.now() - this.calLastBeatMs;
    const wrapped = delta > 325 ? delta - 650 : delta;
    this.calOffsets.push(wrapped);
    this.bridge.sendHaptic('light');
    document.getElementById('cal-status')!.textContent =
      `Đã gõ: ${this.calOffsets.length} / ${CALIBRATION_TAPS_REQUIRED} nhịp (lệch ${Math.round(wrapped)}ms)`;

    if (this.calOffsets.length >= CALIBRATION_TAPS_REQUIRED) {
      const avg = computeCalibrationOffsetMs(this.calOffsets);
      this.calibrationOffsetMs = saveCalibrationMs(avg);
      this.clock?.setCalibrationOffsetMs(this.calibrationOffsetMs);
      this.calValEl.textContent = String(this.calibrationOffsetMs);
      this.bridge.sendHaptic('success');
      document.getElementById('cal-status')!.textContent =
        `Hoàn tất! Đã lưu bù độ trễ: ${this.calibrationOffsetMs}ms`;
      if (this.calIntervalId !== null) {
        window.clearInterval(this.calIntervalId);
        this.calIntervalId = null;
      }
    }
  }

  private closeCalibration(): void {
    if (this.calIntervalId !== null) {
      window.clearInterval(this.calIntervalId);
      this.calIntervalId = null;
    }
    this.calOverlay.classList.add('hidden');
    this.openMenu();
  }

  private syncHudAndMascot(bounceCombo: boolean): void {
    if (!this.judge) return;
    this.comboPill.textContent = `${this.judge.combo}x`;
    if (bounceCombo) {
      this.comboPill.classList.remove('bounce');
      void this.comboPill.offsetWidth;
      this.comboPill.classList.add('bounce');
      window.setTimeout(() => this.comboPill.classList.remove('bounce'), 130);
    }

    const stars = this.judge.stars;
    this.starStrip.innerHTML = [1, 2, 3]
      .map((i) => `<span class="${i <= stars ? 'on' : ''}">★</span>`)
      .join('');

    this.synth.updateComboLayers(this.judge.combo, this.judge.consecutiveMisses);

    if (this.judge.consecutiveMisses >= 2) {
      this.mascot.setMood('sad', 'Không sao đâu, em thử lại theo đèn nhịp nhé!', 1800);
    } else if (this.judge.combo >= 7) {
      this.mascot.setMood('jump', 'Tuyệt vời! Cả hòa âm đang vang lên!');
    } else if (this.judge.combo >= 3) {
      this.mascot.setMood('happy', 'Tốt lắm! Thêm lớp trống bass nhé!');
    }
  }

  private finishGame(): void {
    if (!this.judge) return;
    this.clock?.pause();
    this.state = 'summary';
    this.clearAllLaneInputs();
    this.syncLanePadsVisibility(false);
    const elapsedSec = (performance.now() - this.startedAtWallMs) / 1000;
    const summary = this.judge.buildSummary(
      this.currentChart,
      this.playMode,
      elapsedSec,
      this.calibrationOffsetMs
    );

    const isPracticeWait = this.waitMode && this.playMode !== 'preview';
    if (this.playMode !== 'preview' && !isPracticeWait) {
      this.synth.playCompleteFanfare();
      this.bridge.sendHaptic('success');
      this.bridge.send({ type: 'attemptComplete', payload: summary });
      this.bridge.send({
        type: 'lessonComplete',
        kit: this.currentChart.id,
        score: summary.score,
        accuracy: summary.accuracy,
        maxCombo: summary.maxCombo,
      });
    } else if (isPracticeWait) {
      this.synth.playCompleteFanfare();
    }

    this.mascot.setMood(
      'celebrate',
      isPracticeWait ? 'Tập xong rồi! Tắt Phím chờ bạn để ghi điểm nhé!' : `Hoan hô! Em đạt ${summary.stars} sao!`
    );
    document.getElementById('sum-title')!.textContent =
      this.playMode === 'preview'
        ? 'Đã nghe mẫu xong!'
        : isPracticeWait
        ? `Hoàn thành tập: ${this.currentChart.title}`
        : `Hoàn thành ${this.currentChart.title}`;
    document.getElementById('sum-stars')!.innerHTML = [1, 2, 3]
      .map((i) => `<span class="${i <= summary.stars ? 'on' : ''}">★</span>`)
      .join('');
    document.getElementById('sum-badge')!.textContent = `Huy hiệu: ${summary.badgeTitle}`;
    document.getElementById('sum-acc')!.textContent = `${summary.accuracy}%`;
    document.getElementById('sum-combo')!.textContent = `${summary.maxCombo}x`;
    document.getElementById('sum-score')!.textContent = `${summary.score}/${summary.maxScore}`;
    document.getElementById('sum-offset')!.textContent =
      `${summary.avgOffsetMs > 0 ? '+' : ''}${summary.avgOffsetMs}ms`;
    this.summaryOverlay.classList.remove('hidden');
  }

  private loop = (nowMs: number): void => {
    const dtSec = Math.min(0.05, Math.max(0.001, (nowMs - this.lastFrameMs) / 1000));
    this.lastFrameMs = nowMs;

    this.beatPulse = Math.max(0, this.beatPulse - dtSec * 3.2);
    this.strongBeatPulse = Math.max(0, this.strongBeatPulse - dtSec * 2.5);

    const chart = this.currentChart;
    const msPerBeat = msPerBeatOf(chart, this.speedMultiplier);
    let countInLabel: string | null = null;

    if (this.state === 'menu') {
      this.renderMenuVisuals(nowMs, dtSec);
    }

    if (this.clock && this.judge && (this.state === 'countin' || this.state === 'playing')) {
      const songMs = this.clock.getVisualTimeMs();

      if (songMs < 0) {
        const beatsRemaining = Math.ceil(-songMs / msPerBeat);
        const currentCount = chart.countInBeats - beatsRemaining + 1;
        countInLabel = String(Math.max(1, Math.min(chart.countInBeats, currentCount)));
        if (currentCount !== this.lastCountInBeat) {
          this.lastCountInBeat = currentCount;
          this.synth.playCountInClap(currentCount === 1);
          this.beatPulse = 1;
          if (currentCount === 1) this.strongBeatPulse = 1;
        }
      } else {
        if (this.state === 'countin') {
          this.state = 'playing';
          this.mascot.setMood('happy', 'Bắt đầu nào!');
        }

        const beatIdx = Math.floor(songMs / msPerBeat);
        if (beatIdx !== this.lastBeatIndex && beatIdx >= 0) {
          this.lastBeatIndex = beatIdx;
          const isStrong = beatIdx % chart.timeSignature[0] === 0;
          this.beatPulse = 1;
          if (isStrong) this.strongBeatPulse = 1;
          this.synth.playBeatBacking(beatIdx, chart.timeSignature[0]);
        }

        if (this.playMode === 'preview') {
          for (const note of this.judge.notes) {
            if (note.state === 'pending' && songMs >= note.timeMs) {
              note.state = 'hit';
              this.synth.playMelodyNote(note.pitch, note.durationMs * 0.9, 0.9);
              this.renderer.triggerLaneFeedback(
                note.lane,
                chart.lanes,
                'perfect',
                note.isHold,
                undefined,
                note.pitch
              );
            }
          }
        } else {
          const completedHolds = this.judge.updateHolds(songMs);
          for (const h of completedHolds) {
            this.renderer.triggerLaneFeedback(h.lane, chart.lanes, h.judgment, true, undefined, h.pitch);
            this.bridge.sendHaptic('light');
            this.syncHudAndMascot(h.judgment === 'perfect');
          }

          if (this.waitMode) {
            const nextPending = this.judge.notes.find((n) => n.state === 'pending');
            if (nextPending && songMs > nextPending.timeMs) {
              this.clock.seekTo(nextPending.timeMs + this.calibrationOffsetMs);
            }
          } else {
            const misses = this.judge.collectAutoMisses(songMs);
            for (const m of misses) {
              this.renderer.triggerLaneFeedback(m.lane, chart.lanes, 'miss', false, undefined, m.pitch);
              this.syncHudAndMascot(false);
            }
          }
        }

        if (this.judge.isFinished(songMs)) {
          this.finishGame();
        }
      }

      this.renderer.render({
        dtSec,
        chart,
        notes: this.judge.notes,
        visualTimeMs: songMs,
        msPerBeat,
        beatPulse: this.beatPulse,
        strongBeatPulse: this.strongBeatPulse,
        countInLabel,
        isPreview: this.playMode === 'preview',
        hitWindows: this.judge.windows,
      });
    } else {
      this.renderer.render({
        dtSec,
        chart,
        notes: [],
        visualTimeMs: 0,
        msPerBeat,
        beatPulse: this.beatPulse,
        strongBeatPulse: this.strongBeatPulse,
        countInLabel: null,
        isPreview: false,
        hitWindows: getJudgeWindows(this.speedMultiplier),
      });
    }

    if (!this.disposed) {
      this.rafId = window.requestAnimationFrame(this.loop);
    }
  };
}

const loading = createLoadingController('Đang chuẩn bị nhịp điệu…');
const loadingEl = document.getElementById('loading');
if (loadingEl) attachLoadingView(loading, loadingEl);

try {
  new MusicRhythmApp(loading);
} catch (err) {
  const message = normalizeErrorMessage(err);
  loading.showError(message);
  sendBridgeEvent({ type: 'error', message });
}
