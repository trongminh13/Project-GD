import { NOTE_LOOKAHEAD_MS, type JudgeWindows } from '../core/judge';
import type { ChartDefinition, Judgment, RuntimeNote } from '../core/types';
import { ParticlePool } from './particle-pool';
import {
  KEYBOARD_BOTTOM_PROGRESS,
  PIANO_BLACK_KEY_INDICES,
  PIANO_KEY_LABELS,
  buildHighwayConfig,
  hitTestSide,
  keyboardHeight,
  pitchToKeyIndex,
  project,
  timeToProgress,
  type HighwayConfig,
} from './projection';

interface HitRipple {
  active: boolean;
  x: number;
  y: number;
  age: number;
  maxAge: number;
  color: string;
}

interface FloatingText {
  active: boolean;
  x: number;
  y: number;
  text: string;
  color: string;
  age: number;
  maxAge: number;
}

interface TilePop {
  active: boolean;
  x: number;
  y: number;
  w: number;
  h: number;
  age: number;
  maxAge: number;
  color: string;
}

interface SkyLantern {
  active: boolean;
  x: number;
  y: number;
  vx: number;
  vy: number;
  z: number;
  phase: number;
  color: string;
}

interface StarDot {
  xFrac: number;
  yFrac: number;
  r: number;
  phase: number;
}

export const COLOR_JADE = '#4FE0C0';
export const COLOR_AMBER = '#FFB454';
export const NOTE_PALETTE = ['#3ea8ff', '#ff4d6d', '#a86bff'] as const;
const COLOR_MOON = '#FFEFC4';
export const COLOR_NOTE_RIM = '#141A3C';

/** Gán màu ngẫu nhiên từ bảng 3 màu cho từng nốt; hai nốt liền nhau không trùng và giữ cố định suốt bài. */
export function assignNoteColors(
  notes: RuntimeNote[],
  rng: () => number = Math.random
): void {
  let prev = '';
  for (const note of notes) {
    const candidates = NOTE_PALETTE.filter((c) => c !== prev);
    const chosen = candidates[Math.floor(rng() * candidates.length) % candidates.length];
    note.color = chosen;
    prev = chosen;
  }
}

export function noteBaseColor(note: RuntimeNote, index = 0): string {
  return note.color ?? NOTE_PALETTE[index % NOTE_PALETTE.length];
}

export class RhythmCanvasRenderer {
  private canvas: HTMLCanvasElement;
  private ctx: CanvasRenderingContext2D;
  private particles = new ParticlePool(120);
  private lanterns: SkyLantern[] = Array.from({ length: 24 }, () => ({
    active: false,
    x: 0,
    y: 0,
    vx: 0,
    vy: 0,
    z: 1,
    phase: 0,
    color: COLOR_JADE,
  }));
  private ripples: HitRipple[] = Array.from({ length: 12 }, () => ({
    active: false,
    x: 0,
    y: 0,
    age: 0,
    maxAge: 0.4,
    color: COLOR_JADE,
  }));
  private texts: FloatingText[] = Array.from({ length: 12 }, () => ({
    active: false,
    x: 0,
    y: 0,
    text: '',
    color: COLOR_MOON,
    age: 0,
    maxAge: 0.65,
  }));
  private pops: TilePop[] = Array.from({ length: 16 }, () => ({
    active: false,
    x: 0,
    y: 0,
    w: 80,
    h: 40,
    age: 0,
    maxAge: 0.22,
    color: COLOR_JADE,
  }));
  private stars: StarDot[] = Array.from({ length: 110 }, (_, i) => ({
    xFrac: (i * 0.6180339) % 1,
    yFrac: (i * 0.7548776) % 1,
    r: i % 11 === 0 ? 1.7 : 0.85,
    phase: i,
  }));
  private laneGlow = [0, 0];
  private keyFlash = [0, 0, 0, 0, 0, 0];
  private noteLabelMode: 'finger' | 'beat' | 'none' = 'finger';
  private sidePressed: Record<'left' | 'right', boolean> = {
    left: false,
    right: false,
  };

  public setNoteLabelMode(mode: 'finger' | 'beat' | 'none'): void {
    this.noteLabelMode = mode;
  }
  private lanternIdx = 0;
  private rippleIdx = 0;
  private textIdx = 0;
  private popIdx = 0;
  private holdEmitTimer = 0;
  private elapsedSec = 0;
  private width = 844;
  private height = 390;
  private reducedMotion =
    typeof window !== 'undefined' &&
    typeof window.matchMedia === 'function' &&
    window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  /** Khoảng thời gian nhìn trước của làn rơi (ms) */
  private readonly lookaheadMs = NOTE_LOOKAHEAD_MS;

  constructor(canvas: HTMLCanvasElement) {
    this.canvas = canvas;
    const context = canvas.getContext('2d');
    if (!context) {
      throw new Error('Không thể khởi tạo Canvas 2D cho game Âm nhạc.');
    }
    this.ctx = context;
    this.resize();
  }

  public resize(): void {
    const rect = this.canvas.getBoundingClientRect();
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    this.width = Math.max(240, rect.width || window.innerWidth);
    this.height = Math.max(200, rect.height || window.innerHeight);
    this.canvas.width = Math.round(this.width * dpr);
    this.canvas.height = Math.round(this.height * dpr);
    this.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  }

  public getHighwayConfig(lanes: 1 | 2): HighwayConfig {
    return buildHighwayConfig(this.width, this.height, lanes, 6);
  }

  public hitTestSide(clientX: number): 'left' | 'right' {
    const rect = this.canvas.getBoundingClientRect();
    return hitTestSide(clientX, rect.left, rect.width || this.width);
  }

  public isPointInHitZone(clientX: number, clientY: number, lanes: 1 | 2): boolean {
    const rect = this.canvas.getBoundingClientRect();
    const x = clientX - rect.left;
    const y = clientY - rect.top;
    const cfg = this.getHighwayConfig(lanes);
    const minY = cfg.hitY - Math.max(70, this.height * 0.22);
    const maxY = this.height;
    const halfSpread = cfg.bottomHalfWidth + 64;
    return (
      y >= minY &&
      y <= maxY &&
      x >= this.width * 0.5 - halfSpread &&
      x <= this.width * 0.5 + halfSpread
    );
  }

  public setSidePressed(side: 'left' | 'right', pressed: boolean): void {
    this.sidePressed[side] = pressed;
    if (pressed) {
      this.laneGlow[side === 'left' ? 0 : 1] = Math.max(
        this.laneGlow[side === 'left' ? 0 : 1],
        0.55
      );
    }
  }

  private laneNormalizedRange(lane: number, lanes: 1 | 2): [number, number] {
    if (lanes === 1) return [-0.84, 0.84];
    return lane === 0 ? [-0.94, -0.06] : [0.06, 0.94];
  }

  private laneNormalizedCenter(lane: number, lanes: 1 | 2): number {
    if (lanes === 1) return 0;
    return lane === 0 ? -0.5 : 0.5;
  }

  private spawnLantern(x: number, y: number, color: string): void {
    if (this.reducedMotion) return;
    const l = this.lanterns[this.lanternIdx];
    this.lanternIdx = (this.lanternIdx + 1) % this.lanterns.length;
    l.active = true;
    l.x = x;
    l.y = y - 16;
    l.vx = (Math.random() - 0.5) * 26;
    l.vy = -(34 + Math.random() * 26);
    l.z = 1;
    l.phase = Math.random() * Math.PI * 2;
    l.color = color;
  }

  public triggerLaneFeedback(
    lane: number,
    lanes: 1 | 2,
    judgment: Judgment,
    isHoldNote = false,
    sideHint?: 'left' | 'right',
    pitch?: string
  ): void {
    const cfg = this.getHighwayConfig(lanes);
    if (pitch && judgment !== 'miss') {
      this.keyFlash[pitchToKeyIndex(pitch)] = 1.0;
    }
    const normX =
      lanes === 1 && sideHint
        ? sideHint === 'left'
          ? -0.35
          : 0.35
        : this.laneNormalizedCenter(lane, lanes);
    const hitPt = project(normX, 1, cfg);
    const cx = hitPt.x;
    const cy = hitPt.y;

    const glowIdx = lanes === 1 && sideHint === 'right' ? 1 : lane;
    this.laneGlow[glowIdx] = 1.0;

    const sideColor =
      sideHint === 'right' || (lanes === 2 && lane === 1)
        ? COLOR_AMBER
        : COLOR_JADE;

    const color =
      judgment === 'perfect'
        ? COLOR_MOON
        : judgment === 'good'
        ? sideColor
        : '#FF8F9F';
    const label =
      judgment === 'perfect'
        ? 'Tuyệt!'
        : judgment === 'good'
        ? 'Tốt!'
        : 'Trượt nhẹ';

    const rip = this.ripples[this.rippleIdx];
    this.rippleIdx = (this.rippleIdx + 1) % this.ripples.length;
    rip.active = true;
    rip.x = cx;
    rip.y = cy;
    rip.age = 0;
    rip.maxAge = 0.38;
    rip.color = color;

    const txt = this.texts[this.textIdx];
    this.textIdx = (this.textIdx + 1) % this.texts.length;
    txt.active = true;
    txt.x = cx;
    txt.y = cy - 28;
    txt.text = label;
    txt.color = judgment === 'perfect' ? COLOR_MOON : judgment === 'good' ? '#CFD8FF' : '#FF8F9F';
    txt.age = 0;
    txt.maxAge = 0.65;

    if (judgment !== 'miss') {
      const pop = this.pops[this.popIdx];
      this.popIdx = (this.popIdx + 1) % this.pops.length;
      pop.active = true;
      pop.x = cx;
      pop.y = cy;
      pop.w = (cfg.bottomHalfWidth * 2) / lanes - 22;
      pop.h = isHoldNote ? 40 : 30;
      pop.age = 0;
      pop.maxAge = 0.22;
      pop.color = sideColor;

      this.particles.spawnBurst(cx, cy, sideColor, judgment === 'perfect' ? 16 : 9);
      this.spawnLantern(cx, cy, sideColor);
    }
  }

  public clearEffects(): void {
    this.particles.clear();
    this.laneGlow[0] = 0;
    this.laneGlow[1] = 0;
    for (let i = 0; i < this.keyFlash.length; i++) this.keyFlash[i] = 0;
    this.sidePressed.left = false;
    this.sidePressed.right = false;
    for (const l of this.lanterns) l.active = false;
    for (const r of this.ripples) r.active = false;
    for (const t of this.texts) t.active = false;
    for (const p of this.pops) p.active = false;
  }

  private traceQuad(
    ctx: CanvasRenderingContext2D,
    tl: { x: number; y: number },
    tr: { x: number; y: number },
    br: { x: number; y: number },
    bl: { x: number; y: number }
  ): void {
    ctx.beginPath();
    ctx.moveTo(tl.x, tl.y);
    ctx.lineTo(tr.x, tr.y);
    ctx.lineTo(br.x, br.y);
    ctx.lineTo(bl.x, bl.y);
    ctx.closePath();
  }

  private drawIsles(
    ctx: CanvasRenderingContext2D,
    hy: number,
    list: ReadonlyArray<readonly [number, number, number]>,
    color: string
  ): void {
    ctx.fillStyle = color;
    const baseW = Math.max(this.width, 600);
    for (const [fx, fw, fh] of list) {
      const x = fx * this.width;
      const w = fw * baseW;
      const h = fh * hy;
      ctx.beginPath();
      ctx.moveTo(x - w, hy + 1);
      ctx.bezierCurveTo(
        x - w * 0.72,
        hy - h * 0.25,
        x - w * 0.62,
        hy - h * 1.02,
        x - w * 0.2,
        hy - h * 0.9
      );
      ctx.bezierCurveTo(
        x,
        hy - h * 0.8,
        x + w * 0.05,
        hy - h * 1.18,
        x + w * 0.34,
        hy - h * 0.82
      );
      ctx.bezierCurveTo(
        x + w * 0.7,
        hy - h * 0.55,
        x + w * 0.6,
        hy - h * 0.1,
        x + w,
        hy + 1
      );
      ctx.fill();
    }
  }

  private drawBayBackdrop(
    ctx: CanvasRenderingContext2D,
    hy: number,
    beatPulse: number,
    strongBeatPulse: number
  ): void {
    // 1. Bầu trời đêm trên vịnh (#081028 -> #1b2458 -> #6a4f86)
    const sky = ctx.createLinearGradient(0, 0, 0, hy);
    sky.addColorStop(0, '#081028');
    sky.addColorStop(0.6, '#1B2458');
    sky.addColorStop(1, '#6A4F86');
    ctx.fillStyle = sky;
    ctx.fillRect(0, 0, this.width, hy + 1);

    // Sao nhấp nháy
    for (const s of this.stars) {
      ctx.globalAlpha = this.reducedMotion
        ? 0.7
        : 0.45 + 0.45 * Math.sin(this.elapsedSec * 1.4 + s.phase);
      ctx.fillStyle = '#FFFFFF';
      ctx.beginPath();
      ctx.arc(s.xFrac * this.width, s.yFrac * hy * 0.9, s.r, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.globalAlpha = 1;

    // Vầng trăng + quầng sáng nhẹ giật theo phách
    const R = Math.max(18, Math.min(this.width, this.height) * 0.075);
    const my = Math.max(R + 8, hy - R * 1.35);
    const glowR = R * (3.8 + beatPulse * 0.4 + strongBeatPulse * 0.6);
    const moonGlow = ctx.createRadialGradient(
      this.width * 0.5,
      my,
      R * 0.6,
      this.width * 0.5,
      my,
      glowR
    );
    moonGlow.addColorStop(0, '#FFE6B066');
    moonGlow.addColorStop(1, '#FFE6B000');
    ctx.fillStyle = moonGlow;
    ctx.fillRect(this.width * 0.5 - glowR, my - glowR, glowR * 2, glowR * 2);

    ctx.fillStyle = COLOR_MOON;
    ctx.beginPath();
    ctx.arc(this.width * 0.5, my, R, 0, Math.PI * 2);
    ctx.fill();

    ctx.fillStyle = '#E9D49D66';
    for (const [ox, oy, cr] of [
      [-0.3, -0.2, 0.22],
      [0.25, 0.15, 0.3],
      [-0.05, 0.45, 0.14],
    ] as const) {
      ctx.beginPath();
      ctx.arc(this.width * 0.5 + ox * R, my + oy * R, cr * R, 0, Math.PI * 2);
      ctx.fill();
    }

    // 2 lớp đảo đá vôi vịnh
    this.drawIsles(
      ctx,
      hy,
      [
        [0.04, 0.09, 0.46],
        [0.21, 0.07, 0.3],
        [0.33, 0.045, 0.17],
        [0.7, 0.06, 0.25],
        [0.83, 0.08, 0.42],
        [0.99, 0.09, 0.33],
      ],
      '#2E2E68'
    );
    this.drawIsles(
      ctx,
      hy,
      [
        [-0.01, 0.11, 0.27],
        [0.13, 0.08, 0.18],
        [0.9, 0.07, 0.2],
        [1.04, 0.1, 0.5],
      ],
      '#151B44'
    );

    // Mặt nước vịnh + gợn trăng lấp lánh
    const water = ctx.createLinearGradient(0, hy, 0, this.height);
    water.addColorStop(0, '#34366E');
    water.addColorStop(0.25, '#122050');
    water.addColorStop(1, '#060D22');
    ctx.fillStyle = water;
    ctx.fillRect(0, hy, this.width, this.height - hy);

    for (let i = 0; i < 24; i++) {
      const wy = hy + 4 + Math.pow(i / 24, 1.6) * (this.height - hy);
      const ww =
        (12 + i * 7) *
        (0.6 + 0.4 * Math.sin((this.reducedMotion ? 0 : this.elapsedSec) * 1.7 + i * 2.3));
      ctx.fillStyle = `rgba(255, 230, 176, ${0.2 * (1 - i / 28)})`;
      ctx.fillRect(
        this.width * 0.5 - ww * 0.5 + Math.sin(i * 9) * 14,
        wy,
        ww,
        1.6
      );
    }
  }

  private drawLantern(ctx: CanvasRenderingContext2D, l: SkyLantern): void {
    const s = 13 * l.z;
    ctx.save();
    ctx.translate(l.x, l.y);
    ctx.globalAlpha = Math.min(1, 0.35 + l.z);
    ctx.shadowColor = l.color;
    ctx.shadowBlur = 22 * l.z;
    ctx.fillStyle = l.color;
    ctx.beginPath();
    ctx.moveTo(-s * 0.55, s * 0.8);
    ctx.bezierCurveTo(-s * 1.25, -s * 1.25, s * 1.25, -s * 1.25, s * 0.55, s * 0.8);
    ctx.closePath();
    ctx.fill();
    ctx.shadowBlur = 0;
    ctx.fillStyle = '#FFF6D8';
    ctx.beginPath();
    ctx.ellipse(0, s * 0.45, s * 0.3, s * 0.22, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  private drawPianoKeyboard(
    ctx: CanvasRenderingContext2D,
    cfg: HighwayConfig,
    notes: RuntimeNote[],
    dtSec: number,
    windows: JudgeWindows,
    visualTimeMs: number
  ): void {
    const count = PIANO_KEY_LABELS.length;
    const totalW = cfg.bottomHalfWidth * 2;
    const keyW = totalW / count;
    const startX = cfg.width * 0.5 - cfg.bottomHalfWidth;
    const ky = cfg.hitY;
    const kh = keyboardHeight(cfg, this.height);

    // Sáng lên toàn bộ vùng bàn phím khi có nốt còn trong cửa sổ bấm được.
    const hittableNow = notes.some((n) => {
      if (n.state !== 'pending') return false;
      const delta = visualTimeMs - n.timeMs;
      return delta >= -windows.earlyMs && delta <= windows.lateMs;
    });
    if (hittableNow) {
      ctx.save();
      ctx.fillStyle = 'rgba(255, 239, 196, 0.16)';
      ctx.shadowColor = COLOR_MOON;
      ctx.shadowBlur = 20;
      ctx.fillRect(startX - 4, ky - 2, totalW + 8, kh + 4);
      ctx.strokeStyle = COLOR_AMBER;
      ctx.lineWidth = 2.5;
      ctx.strokeRect(startX - 4, ky - 2, totalW + 8, kh + 4);
      ctx.restore();
    }

    const nextPending = notes.find((n) => n.state === 'pending' || n.state === 'holding');
    const nextKeyIdx = nextPending ? pitchToKeyIndex(nextPending.pitch) : -1;
    const nextHandColor =
      nextPending && nextPending.lane === 1 ? COLOR_AMBER : COLOR_JADE;

    for (let i = 0; i < count; i++) {
      const f = this.keyFlash[i];
      this.keyFlash[i] = Math.max(0, f - dtSec * 3.0);
      const kx = startX + i * keyW;
      const keyGrad = ctx.createLinearGradient(0, ky, 0, ky + kh);
      keyGrad.addColorStop(0, '#FFFDF4');
      keyGrad.addColorStop(1, '#C9CBE4');
      ctx.fillStyle = keyGrad;
      ctx.beginPath();
      if (typeof ctx.roundRect === 'function') {
        ctx.roundRect(kx + 1.5, ky + 3 + f * 4, keyW - 3, kh, [3, 3, 10, 10]);
      } else {
        ctx.rect(kx + 1.5, ky + 3 + f * 4, keyW - 3, kh);
      }
      ctx.fill();

      if (i === nextKeyIdx) {
        ctx.fillStyle = `${nextHandColor}66`;
        ctx.fill();
      }
      if (f > 0.01) {
        ctx.fillStyle = `rgba(255, 214, 120, ${Math.min(0.85, f)})`;
        ctx.fill();
      }

      ctx.fillStyle = '#252B55';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'alphabetic';
      ctx.font = `800 ${Math.round(Math.min(15, keyW * 0.3))}px system-ui, sans-serif`;
      ctx.fillText(PIANO_KEY_LABELS[i], kx + keyW * 0.5, ky + kh - 10);
    }

    // Phím đen trang trí chuẩn vị trí piano (giữa Đô-Rê, Rê-Mi, Fa-Sol, Sol-La)
    ctx.fillStyle = '#141A3C';
    for (const bi of PIANO_BLACK_KEY_INDICES) {
      const bx = startX + bi * keyW - keyW * 0.25;
      const bw = keyW * 0.5;
      const bh = kh * 0.52;
      ctx.beginPath();
      if (typeof ctx.roundRect === 'function') {
        ctx.roundRect(bx, ky + 3, bw, bh, [0, 0, 5, 5]);
      } else {
        ctx.rect(bx, ky + 3, bw, bh);
      }
      ctx.fill();
    }
  }

  public render(opts: {
    dtSec: number;
    chart: ChartDefinition;
    notes: RuntimeNote[];
    visualTimeMs: number;
    msPerBeat: number;
    beatPulse: number;
    strongBeatPulse: number;
    countInLabel: string | null;
    isPreview: boolean;
    hitWindows: JudgeWindows;
  }): void {
    const {
      dtSec,
      chart,
      notes,
      visualTimeMs,
      msPerBeat,
      beatPulse,
      strongBeatPulse,
      countInLabel,
      hitWindows,
    } = opts;
    const ctx = this.ctx;
    const cfg = this.getHighwayConfig(chart.lanes);

    // Cập nhật hiệu ứng
    this.elapsedSec += dtSec;
    this.particles.update(dtSec);
    this.holdEmitTimer += dtSec;
    this.laneGlow[0] = Math.max(
      this.sidePressed.left ? 0.55 : 0,
      this.laneGlow[0] - dtSec * 3.8
    );
    this.laneGlow[1] = Math.max(
      this.sidePressed.right ? 0.55 : 0,
      this.laneGlow[1] - dtSec * 3.8
    );

    for (const l of this.lanterns) {
      if (!l.active) continue;
      l.phase += dtSec;
      l.y += l.vy * dtSec;
      l.x += (l.vx + (l.x < this.width * 0.5 ? -1 : 1) * 18 + Math.sin(l.phase * 1.6) * 10) * dtSec;
      l.z = Math.max(0.42, l.z - dtSec * 0.09);
      if (l.y < this.height * 0.1) l.vy *= 0.98;
      if (l.y < -30) l.active = false;
    }
    for (const r of this.ripples) {
      if (r.active) {
        r.age += dtSec;
        if (r.age >= r.maxAge) r.active = false;
      }
    }
    for (const t of this.texts) {
      if (t.active) {
        t.age += dtSec;
        if (t.age >= t.maxAge) t.active = false;
      }
    }
    for (const p of this.pops) {
      if (p.active) {
        p.age += dtSec;
        if (p.age >= p.maxAge) p.active = false;
      }
    }

    // 1. Cảnh đêm trăng trên vịnh (Bầu trời + Trăng + Đảo đá vôi + Mặt nước)
    this.drawBayBackdrop(ctx, cfg.horizonY, beatPulse, strongBeatPulse);

    // 2. Đường nhạc Highway 2.5D bán trong suốt qua project()
    const farProgress = 0;
    const endProgress = KEYBOARD_BOTTOM_PROGRESS + 0.03;
    const tl = project(-1, farProgress, cfg);
    const tr = project(1, farProgress, cfg);
    const br = project(1, endProgress, cfg);
    const bl = project(-1, endProgress, cfg);

    const roadGrad = ctx.createLinearGradient(0, cfg.horizonY, 0, cfg.hitY);
    roadGrad.addColorStop(0, '#0A123000');
    roadGrad.addColorStop(0.28, '#0A123099');
    roadGrad.addColorStop(1, '#0A1230C8');
    ctx.fillStyle = roadGrad;
    this.traceQuad(ctx, tl, tr, br, bl);
    ctx.fill();

    // Ánh sáng từng nửa khi nhấn Trái (Ngọc) / Phải (Cam)
    const renderHalves: Array<{ idx: 0 | 1; x0: number; x1: number; rgb: string }> = [
      { idx: 0, x0: -1, x1: 0, rgb: '79, 224, 192' },
      { idx: 1, x0: 0, x1: 1, rgb: '255, 180, 84' },
    ];
    for (const h of renderHalves) {
      const glow = this.laneGlow[h.idx];
      if (glow <= 0.02) continue;
      const gtl = project(h.x0, farProgress, cfg);
      const gtr = project(h.x1, farProgress, cfg);
      const gbr = project(h.x1, 1.04, cfg);
      const gbl = project(h.x0, 1.04, cfg);
      const gGrad = ctx.createLinearGradient(0, cfg.horizonY, 0, cfg.hitY);
      gGrad.addColorStop(0, `rgba(${h.rgb}, 0)`);
      gGrad.addColorStop(1, `rgba(${h.rgb}, ${glow * 0.32})`);
      ctx.fillStyle = gGrad;
      this.traceQuad(ctx, gtl, gtr, gbr, gbl);
      ctx.fill();
    }

    // 3. Vạch nhịp ngang qua project()
    const startBeat = Math.max(0, Math.floor((visualTimeMs - 250) / msPerBeat));
    const endBeat = Math.ceil((visualTimeMs + this.lookaheadMs + 250) / msPerBeat);
    const beatsPerBar = chart.timeSignature[0];

    for (let b = startBeat; b <= endBeat; b++) {
      const beatTimeMs = b * msPerBeat;
      const p = timeToProgress(beatTimeMs, visualTimeMs, this.lookaheadMs);
      if (p < 0 || p > endProgress) continue;

      const isBarLine = b % beatsPerBar === 0;
      const pL = project(-1, p, cfg);
      const pR = project(1, p, cfg);
      const pC = project(0, p, cfg);
      const alpha = Math.min(1, p * 1.5) * (isBarLine ? 0.55 : 0.2);

      ctx.strokeStyle = `rgba(205, 214, 255, ${alpha})`;
      ctx.lineWidth = Math.max(0.8, (isBarLine ? 2.1 : 1.0) * pL.scale);
      ctx.beginPath();
      ctx.moveTo(pL.x, pL.y);
      ctx.quadraticCurveTo(pC.x, pC.y, pR.x, pR.y);
      ctx.stroke();

      if (isBarLine && p > 0.14 && p < 1.05) {
        ctx.fillStyle = `rgba(255, 239, 196, ${Math.min(0.8, p)})`;
        ctx.font = `600 ${Math.round(9 + 4 * pL.scale)}px system-ui, sans-serif`;
        ctx.textAlign = 'right';
        ctx.fillText(`Ô ${Math.floor(b / beatsPerBar) + 1}`, pL.x - 8, pL.y + 4);
      }
    }

    // Đường biên trái/phải & vạch chia giữa mờ dần về chân trời
    const lineGrad = ctx.createLinearGradient(0, cfg.horizonY, 0, cfg.hitY);
    lineGrad.addColorStop(0, '#FFFFFF00');
    lineGrad.addColorStop(0.25, '#CDD6FF44');
    lineGrad.addColorStop(1, '#CDD6FF88');
    ctx.lineWidth = 2;
    ctx.strokeStyle = lineGrad;
    ctx.beginPath();
    ctx.moveTo(tl.x, tl.y);
    ctx.lineTo(bl.x, bl.y);
    ctx.moveTo(tr.x, tr.y);
    ctx.lineTo(br.x, br.y);
    ctx.stroke();

    if (chart.lanes === 2) {
      const midTop = project(0, farProgress, cfg);
      const midBot = project(0, endProgress, cfg);
      ctx.strokeStyle = lineGrad;
      ctx.lineWidth = 1.5;
      ctx.beginPath();
      ctx.moveTo(midTop.x, midTop.y);
      ctx.lineTo(midBot.x, midBot.y);
      ctx.stroke();
    }

    // 4. Vạch gõ màu vàng trăng (#ffefc4) — đèn nhịp sáng lên đúng mỗi phách
    const hitL = project(-1.03, 1, cfg);
    const hitR = project(1.03, 1, cfg);
    const hitColor =
      strongBeatPulse > 0.25
        ? COLOR_AMBER
        : beatPulse > 0.25
        ? '#FFF7DF'
        : COLOR_MOON;
    ctx.save();
    ctx.strokeStyle = hitColor;
    ctx.lineWidth = 4.5 + beatPulse * 2.5 + strongBeatPulse * 2.5;
    ctx.shadowColor = COLOR_MOON;
    ctx.shadowBlur = 16;
    ctx.beginPath();
    ctx.moveTo(hitL.x, hitL.y);
    ctx.lineTo(hitR.x, hitR.y);
    ctx.stroke();
    ctx.restore();

    // 4b. Bàn phím Piano 6 phím (Đô–La) ngay dưới vạch gõ
    this.drawPianoKeyboard(ctx, cfg, notes, dtSec, hitWindows, visualTimeMs);

    // 5. Nốt thường & nốt dài vẽ hình chữ nhật góc vuông với màu cố định của nốt trong bài
    // Nốt đã hit hoặc đã bị tính miss (260ms thường / 500ms chậm) biến mất ngay.
    for (let idx = 0; idx < notes.length; idx++) {
      const note = notes[idx];
      if (note.state === 'hit' || note.state === 'missed') continue;

      const rawHeadP = timeToProgress(note.timeMs, visualTimeMs, this.lookaheadMs);
      const rawTailP = note.isHold
        ? timeToProgress(note.timeMs + note.durationMs, visualTimeMs, this.lookaheadMs)
        : rawHeadP - Math.max(0.06, (note.durationMs / this.lookaheadMs) * 0.46);

      if (rawHeadP < 0 || rawTailP > endProgress) continue;

      const pHead =
        note.state === 'holding'
          ? Math.min(1, Math.max(0, rawHeadP))
          : Math.min(endProgress, Math.max(0, rawHeadP));
      const pTail = Math.min(endProgress, Math.max(0, rawTailP));
      if (pHead <= pTail + 0.008) continue;

      const baseColor = noteBaseColor(note, idx);
      if (note.state === 'holding' && this.holdEmitTimer >= 0.04) {
        const emitPt = project(this.laneNormalizedCenter(note.lane, chart.lanes), 1, cfg);
        this.particles.spawnBurst(emitPt.x, emitPt.y, baseColor, 3);
      }

      const [xL, xR] = this.laneNormalizedRange(note.lane, chart.lanes);
      const nTL = project(xL, pTail, cfg);
      const nBR = project(xR, pHead, cfg);
      const nBL = project(xL, pHead, cfg);
      const rectX = nBL.x;
      const rectY = nTL.y;
      const rectW = Math.max(8, nBR.x - nBL.x);
      const rectH = Math.max(6, nBL.y - nTL.y);

      const isHolding = note.state === 'holding';
      ctx.save();
      ctx.globalAlpha = Math.min(1, pHead * 3.5);
      const tileGrad = ctx.createLinearGradient(0, rectY, 0, rectY + rectH);
      tileGrad.addColorStop(0, `${baseColor}CC`);
      tileGrad.addColorStop(1, baseColor);
      ctx.fillStyle = tileGrad;
      ctx.shadowColor = isHolding ? COLOR_MOON : baseColor;
      ctx.shadowBlur = (isHolding ? 20 : 12) * nBR.scale;
      ctx.fillRect(rectX, rectY, rectW, rectH);

      ctx.shadowBlur = 0;
      ctx.strokeStyle = COLOR_NOTE_RIM;
      ctx.lineWidth = Math.max(1.5, (isHolding ? 4.8 : 3.2) * nBR.scale);
      ctx.strokeRect(rectX, rectY, rectW, rectH);

      ctx.strokeStyle = isHolding ? '#FFFFFF' : '#FFFFFFCC';
      ctx.lineWidth = Math.max(1, (isHolding ? 2.6 : 1.6) * nBR.scale);
      ctx.strokeRect(rectX, rectY, rectW, rectH);

      if (note.isHold) {
        const capTailP = Math.max(pTail, pHead - 0.085);
        const capTop = project(xL, capTailP, cfg);
        const capH = Math.max(4, nBL.y - capTop.y);
        ctx.fillStyle = baseColor;
        ctx.fillRect(rectX, capTop.y, rectW, capH);
        ctx.strokeRect(rectX, capTop.y, rectW, capH);
      }
      ctx.restore();

      if (pHead > 0.16) {
        const centerPt = project(
          this.laneNormalizedCenter(note.lane, chart.lanes),
          note.isHold ? Math.max(pTail, pHead - 0.04) : (pHead + pTail) * 0.5,
          cfg
        );
        ctx.fillStyle = '#09132D';
        ctx.font = `800 ${Math.round(9 + 6 * centerPt.scale)}px system-ui, sans-serif`;
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        const keyIdx = pitchToKeyIndex(note.pitch);
        const keyName = PIANO_KEY_LABELS[keyIdx];
        let labelText: string;
        if (note.isHold) {
          labelText =
            note.state === 'holding'
              ? 'GIỮ...'
              : `${note.label ?? keyName} (${note.duration}ph)`;
        } else if (this.noteLabelMode === 'finger') {
          const finger = note.lane === 1 ? Math.min(5, keyIdx + 1) : Math.max(1, 5 - Math.min(4, keyIdx));
          labelText = `${finger} · ${keyName}`;
        } else if (this.noteLabelMode === 'beat') {
          labelText = `${note.duration}ph`;
        } else {
          labelText = note.label ?? keyName;
        }
        ctx.fillText(labelText, centerPt.x, centerPt.y);
      }
    }

    if (this.holdEmitTimer >= 0.04) {
      this.holdEmitTimer = 0;
    }

    // 6. Đèn trời bay lên khi gõ đúng nốt
    for (const l of this.lanterns) {
      if (l.active) this.drawLantern(ctx, l);
    }

    // 7. Ô co lại khi hit (Tile Pop)
    for (const pop of this.pops) {
      if (!pop.active) continue;
      const p = pop.age / pop.maxAge;
      const scale = 1 - p * 0.7;
      ctx.save();
      ctx.globalAlpha = 1 - p;
      ctx.fillStyle = pop.color;
      ctx.fillRect(
        pop.x - (pop.w * scale) / 2,
        pop.y - (pop.h * scale) / 2,
        pop.w * scale,
        pop.h * scale
      );
      ctx.restore();
    }

    // 8. Sóng lan (Ripple)
    for (const rip of this.ripples) {
      if (!rip.active) continue;
      const p = rip.age / rip.maxAge;
      const radius = 16 + p * 64;
      ctx.save();
      ctx.globalAlpha = 1 - p;
      ctx.strokeStyle = rip.color;
      ctx.lineWidth = 3.5 * (1 - p * 0.5);
      ctx.beginPath();
      ctx.arc(rip.x, rip.y, radius, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }

    // 9. Hạt vuông/sáng bung ra
    ctx.save();
    ctx.globalCompositeOperation = 'lighter';
    for (const pt of this.particles.items) {
      if (!pt.active) continue;
      const alpha = 1 - pt.life / pt.maxLife;
      ctx.save();
      ctx.globalAlpha = alpha;
      ctx.translate(pt.x, pt.y);
      ctx.rotate(pt.rotation);
      ctx.fillStyle = pt.color;
      ctx.fillRect(-pt.size / 2, -pt.size / 2, pt.size, pt.size);
      ctx.restore();
    }
    ctx.restore();

    // 10. Chữ "Tuyệt! / Tốt!" bay lên
    for (const txt of this.texts) {
      if (!txt.active) continue;
      const p = txt.age / txt.maxAge;
      ctx.save();
      ctx.globalAlpha = 1 - p;
      ctx.fillStyle = txt.color;
      ctx.shadowColor = '#000000';
      ctx.shadowBlur = 10;
      ctx.font = '800 22px system-ui, sans-serif';
      ctx.textAlign = 'center';
      ctx.fillText(txt.text, txt.x, txt.y - p * 36);
      ctx.restore();
    }

    // 11. Đếm nhịp lớn "1, 2, 3, 4"
    if (countInLabel) {
      ctx.save();
      ctx.fillStyle = 'rgba(12, 20, 46, 0.55)';
      ctx.beginPath();
      ctx.arc(this.width / 2, cfg.hitY * 0.54, 52, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = COLOR_MOON;
      ctx.font = '900 50px system-ui, sans-serif';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(countInLabel, this.width / 2, cfg.hitY * 0.54);
      ctx.restore();
    }
  }
}
