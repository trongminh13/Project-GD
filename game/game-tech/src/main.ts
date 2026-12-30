import '../../shared/game-core/src/intro-menu.css';
import '../../shared/game-core/src/intro-sequence.css';
import {
  createIntroMenu,
  createIntroSequence,
  createLogoIntro,
  createOrientationGate,
  type IntroMenuHandle,
} from '../../shared/game-core/src';
import { Sfx } from './audio/sfx';
import { VoicePlayer } from './audio/voice-player';
import { Bridge, type KitId } from './core/bridge';
import { DebugOverlay } from './core/debug';
import { Engine } from './core/engine';
import { preloadAllOverrides } from './parts/registry';
import { FirstPersonRig } from './player/first-person-rig';
import { buildClassroom } from './scene/classroom';
import { Desk } from './scene/desk';
import { Teacher } from './teacher/teacher';
import { Hud } from './ui/hud';
import {
  attachLoadingView,
  createLoadingController,
  normalizeErrorMessage,
  sendBridgeEvent,
} from './ui/loading-overlay';
import { Game } from './game/game';

let bridge: Bridge | undefined;

async function bootstrap(): Promise<void> {
  const loadingEl = document.getElementById('loading');
  const loading = createLoadingController('Đang chuẩn bị dụng cụ…');
  if (loadingEl) attachLoadingView(loading, loadingEl);
  const setProgress = (pct: number, msg: string) => loading.setProgress(pct, msg);

  const orientationGate = createOrientationGate({ rotateEl: document.getElementById('rotate') as HTMLElement });
  const introSequence = createIntroSequence({
    gate: orientationGate,
    logo: createLogoIntro({
      logoEl: document.getElementById('logo') as HTMLElement,
      inMs: 500,
      holdMs: 500,
      outMs: 350,
      settleMs: 150,
      skipLabel: 'Bỏ qua',
    }),
    oncePerSessionKey: 'gm_tech_intro_seen',
  });
  void introSequence.playEntryOnce();

  try {
  setProgress(25, 'Khởi tạo không gian 3D...');
  const appEl = document.getElementById('app')!;
  const hudEl = document.getElementById('hud')!;

  const engine = new Engine(appEl);
  const debugOverlay = new DebugOverlay(engine);
  engine.onUpdate((dt) => debugOverlay.update(dt));

  setProgress(45, 'Nạp tài nguyên mô hình...');
  await preloadAllOverrides();

  setProgress(65, 'Dựng phòng học và bàn thực hành...');
  engine.scene.add(buildClassroom());
  const desk = new Desk();
  engine.scene.add(desk.root);

  const rig = new FirstPersonRig(engine.camera, engine.scene, engine.tweens);
  const teacher = new Teacher(engine.scene);
  await teacher.loadOptionalVrm();
  engine.registerTeacherShadows(teacher.root);

  setProgress(85, 'Chuẩn bị dụng cụ & giao diện...');
  const activeBridge = (bridge = new Bridge());

  let game!: Game;
  let introMenu: IntroMenuHandle | null = null;
  const hud = new Hud(hudEl, engine.renderer.domElement, {
    onSelectKit: (kit) => void game.switchKit(kit),
    onHint: () => game.handleHint(),
    onResetView: () => game.handleResetView(),
    onResetAll: () => void game.resetCurrentKit(),
    onToggleMute: () => {
      game.handleToggleMute();
      introMenu?.setToggleState('sound', !Sfx.isMuted());
    },
    onPutDown: () => void game.putDownRight(),
    onToggleSwitch: () => game.handleToggleSwitch(),
    onLabelTap: (partId) => game.handleLabelTap(partId),
    onOpenMenu: () => {
      if (!introMenu) return;
      introMenu.setSelectedItem(hud.getCurrentKit());
      introMenu.setToggleState('sound', !Sfx.isMuted());
      introMenu.setToggleState('labels', hud.areLabelsVisible());
      introMenu.show();
    },
  });

  game = new Game({
    engine,
    desk,
    rig,
    teacher,
    hud,
    bridge,
  });

  activeBridge.attach((cmd) => game.handleCommand(cmd));

  const isDebug = new URLSearchParams(window.location.search).get('debug') === '1';
  if (isDebug) {
    const win = window as unknown as { RophimGame?: Record<string, unknown> };
    win.RophimGame = {
      ...(win.RophimGame ?? {}),
      debug: game.getDebugApi(),
    };
  }

  await game.init();
  engine.start();

  introMenu = createIntroMenu(document.body, {
    id: 'tech-intro-menu',
    title: 'Bàn thực hành Công nghệ 3D',
    tagline: 'Lắp mạch điện cơ bản hoặc khám phá mô hình cơ khí cùng giáo viên.',
    listTitle: 'Chọn bộ thực hành',
    optionsTitle: 'Tùy chỉnh nhanh',
    startLabel: '▶ Bắt đầu thực hành',
    backLabel: 'Thoát',
    theme: 'royal',
    iconSvg:
      '<svg width="30" height="30" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polygon points="13 2 3 14 12 14 11 22 21 10 12 10 13 2"></polygon></svg>',
    items: [
      {
        id: 'circuit',
        title: 'Mạch điện cơ bản',
        subtitle: 'Lắp 2 pin, công tắc, dây dẫn và đèn sợi đốt/LED trên bàn thực hành.',
      },
      {
        id: 'mechanics',
        title: 'Mô hình cơ khí',
        subtitle: 'Lắp ráp bánh răng, trục truyền và quan sát chuyển động cơ học.',
      },
    ],
    selectedItemId: hud.getCurrentKit(),
    toggles: [
      {
        id: 'sound',
        label: 'Âm thanh & giọng đọc',
        subtitle: 'Bật hiệu ứng và hướng dẫn của giáo viên',
        pressed: !Sfx.isMuted(),
        onToggle: (on) => {
          Sfx.setMuted(!on);
          VoicePlayer.setMuted(!on);
          hud.setMuted(!on);
        },
      },
      {
        id: 'labels',
        label: 'Nhãn bộ phận',
        subtitle: 'Hiện tên từng dụng cụ trên bàn',
        pressed: hud.areLabelsVisible(),
        onToggle: (on) => hud.setLabelsVisible(on),
      },
    ],
    onStart: (selectedId) => {
      const nextKit = (selectedId === 'mechanics' ? 'mechanics' : 'circuit') as KitId;
      introMenu?.hide();
      if (hud.getCurrentKit() !== nextKit) {
        void game.switchKit(nextKit);
      }
    },
    onBack: () => sendBridgeEvent({ type: 'exit' }),
  });

  setProgress(100, 'Sẵn sàng!');
  loading.hide();
  activeBridge.send({ type: 'ready', version: '1.0.0' });
  } catch (err) {
    const message = normalizeErrorMessage(err);
    loading.showError(message);
    if (bridge) {
      bridge.send({ type: 'error', message });
    } else {
      sendBridgeEvent({ type: 'error', message });
    }
  }
}

void bootstrap();
