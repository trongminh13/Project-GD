import { Bridge } from './core/bridge';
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
  const hud = new Hud(hudEl, engine.renderer.domElement, {
    onSelectKit: (kit) => void game.switchKit(kit),
    onHint: () => game.handleHint(),
    onResetView: () => game.handleResetView(),
    onResetAll: () => void game.resetCurrentKit(),
    onToggleMute: () => game.handleToggleMute(),
    onPutDown: () => void game.putDownRight(),
    onToggleSwitch: () => game.handleToggleSwitch(),
    onLabelTap: (partId) => game.handleLabelTap(partId),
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
