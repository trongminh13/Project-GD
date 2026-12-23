import '../../shared/tactile-ui/tactile-ui.css';
import './ui/hud.css';
import rawLevels from './charts/levels.json';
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
import { RhythmCanvasRenderer } from './render/rhythm-canvas-renderer';

const levels = rawLevels as ChartDefinition[];

class MusicRhythmApp {
  private synth = new SynthEngine();
  private clock: AudioClock | null = null;
  private bridge = new Bridge();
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
  private lanePadsEl = document.getElementById('lane-pads')!;
  private padLeft = document.getElementById('pad-left') as HTMLButtonElement;
  private padRight = document.getElementById('pad-right') as HTMLButtonElement;
  private activeInputIds: Record<'left' | 'right', Set<number>> = {
    left: new Set<number>(),
    right: new Set<number>(),
  };
  private canvasPointerSides = new Map<number, 'left' | 'right'>();

  constructor() {
    for (const lvl of levels) {
      const check = validateChart(lvl);
      if (!check.valid) {
        console.error(`Chart ${lvl.id} lỗi:`, check.errors);
      }
    }

    const canvas = document.getElementById('rhythm-canvas') as HTMLCanvasElement;
    this.renderer = new RhythmCanvasRenderer(canvas);
    this.mascot = new MascotController(document.getElementById('mascot-slot')!);

    this.calValEl.textContent = String(this.calibrationOffsetMs);
    this.loadPreferences();
    this.renderer.setNoteLabelMode(this.noteLabelMode);
    this.renderLevelList();
    initTactileButtons(document.body, {
      getAudioContext: () => this.synth.getAudioContext(),
      isMuted: () => this.synth.isMuted(),
    });
    this.syncWaitButtonUi();
    this.syncLabelModeButtonUi();
    this.bindEvents(canvas);
    this.bridge.attach((cmd) => this.handleBridgeCommand(cmd));
    this.bridge.send({ type: 'ready', version: '1.0.0' });

    window.addEventListener('resize', () => {
      this.renderer.resize();
      this.handleOrientationChange();
    });
    this.portraitQuery?.addEventListener('change', this.handleOrientationChange);
    document.addEventListener('visibilitychange', () => {
      if (document.hidden && (this.state === 'playing' || this.state === 'countin')) {
        this.pauseGame();
      }
    });

    this.lastFrameMs = performance.now();
    this.loop(this.lastFrameMs);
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
    try {
      const raw = window.localStorage.getItem('game_music_piano_prefs');
      if (!raw) return;
      const parsed = JSON.parse(raw) as { waitMode?: boolean; noteLabelMode?: string };
      if (typeof parsed.waitMode === 'boolean') this.waitMode = parsed.waitMode;
      if (
        parsed.noteLabelMode === 'finger' ||
        parsed.noteLabelMode === 'beat' ||
        parsed.noteLabelMode === 'none'
      ) {
        this.noteLabelMode = parsed.noteLabelMode;
      }
    } catch {
      // Ignore storage errors in restricted WebView contexts
    }
  }

  private savePreferences(): void {
    try {
      window.localStorage.setItem(
        'game_music_piano_prefs',
        JSON.stringify({ waitMode: this.waitMode, noteLabelMode: this.noteLabelMode })
      );
    } catch {
      // Ignore storage errors
    }
  }

  private syncWaitButtonUi(): void {
    this.btnWaitToggle.classList.toggle('on', this.waitMode);
    this.btnWaitToggle.setAttribute('data-variant', this.waitMode ? 'success' : 'neutral');
  }

  private syncLabelModeButtonUi(): void {
    const map: Record<'finger' | 'beat' | 'none', string> = {
      finger: '🔢 Nhãn: Ngón tay',
      beat: '🔢 Nhãn: Số phách',
      none: '🔢 Nhãn: Tên nốt',
    };
    this.updateButtonFaceText(this.btnLabelMode, map[this.noteLabelMode]);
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
    levels.forEach((lvl, idx) => {
      const btn = document.createElement('button');
      btn.className = `level-card ${idx === this.selectedLevelIndex ? 'active' : ''}`;
      btn.innerHTML = `<strong>${lvl.title}</strong><span>${lvl.subtitle}</span>`;
      btn.addEventListener('click', () => {
        this.selectedLevelIndex = idx;
        this.renderLevelList();
      });
      listEl.appendChild(btn);
    });
  }

  private bindEvents(canvas: HTMLCanvasElement): void {
    document.getElementById('btn-start')!.addEventListener('click', () => {
      void this.startGame(this.slowMode ? 'slow' : 'normal');
    });
    document.getElementById('btn-preview')!.addEventListener('click', () => {
      void this.startGame('preview');
    });
    this.btnSlowToggle.addEventListener('click', () => {
      this.slowMode = !this.slowMode;
      this.btnSlowToggle.classList.toggle('on', this.slowMode);
      this.btnSlowToggle.setAttribute('data-variant', this.slowMode ? 'primary' : 'neutral');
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
      this.rotateEl.classList.remove('off');
    } else if (!blocked && !this.launching) {
      this.rotateEl.classList.add('off');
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

  private async startGame(mode: PlayMode, skipLogo = false): Promise<void> {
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

    // 2. Logo hiện rồi nhạt dần; "Chơi lại" trong cùng phiên thì bỏ qua logo
    if (!skipLogo) {
      this.logoEl.classList.add('on');
      await this.gateWait(100, run);
      if (run !== this.launchRun) return;
      this.logoEl.classList.add('in');
      await this.gateWait(1900, run);
      if (run !== this.launchRun) return;
      this.logoEl.classList.replace('in', 'out');
      await this.gateWait(1700, run);
      if (run !== this.launchRun) return;
      this.logoEl.classList.remove('on', 'in', 'out');
      await this.gateWait(450, run);
      if (run !== this.launchRun) return;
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

    window.requestAnimationFrame(this.loop);
  };
}

new MusicRhythmApp();
