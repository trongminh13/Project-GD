import * as THREE from 'three';
import { Assembly } from '../assembly/assembly';
import { computeAlignedRoot } from '../assembly/align';
import { tryAutoCloseCircuit } from '../assembly/auto-close';
import { explainIncompatible } from '../assembly/reasons';
import { Sfx } from '../audio/sfx';
import { VoicePlayer } from '../audio/voice-player';
import type { Bridge, InCommand, KitId } from '../core/bridge';
import type { DebugApi } from '../core/debug';
import type { Engine } from '../core/engine';
import { InputController } from '../core/input';
import { Easing } from '../core/tween';
import { ITEM_SCALE } from '../parts/builders/circuit-builders';
import { createPartInstance, getKitDefs } from '../parts/registry';
import type { PartRuntime } from '../parts/types';
import { FirstPersonRig } from '../player/first-person-rig';
import type { HandSide } from '../player/hand';
import { DESK_TOP_Y, type Desk } from '../scene/desk';
import { EffectsManager } from '../sim/effects';
import {
  evaluateKitProgress,
  getNextHintPartId,
} from '../sim/recipes';
import { tryToolAction } from '../sim/tools';
import {
  CONNECT_SUCCESS_LINES,
  LOOSE_MOUNT_REMINDER,
} from '../teacher/dialogue-vi';
import { Teacher } from '../teacher/teacher';
import { TeacherBrain } from '../teacher/teacher-brain';
import type { Hud } from '../ui/hud';
import { decideTap } from './decide';
import { InteractionManager } from './interaction';

export class Game {
  private engine: Engine;
  private desk: Desk;
  private rig: FirstPersonRig;
  private teacher: Teacher;
  private brain: TeacherBrain;
  private hud: Hud;
  private bridge: Bridge;
  private interaction = new InteractionManager();
  private effects: EffectsManager;
  private input: InputController;

  private itemsLayer = new THREE.Group();
  private kit: KitId = 'circuit';
  private assemblies: Assembly[] = [];
  private rightAsm: Assembly | null = null;
  private leftAsm: Assembly | null = null;
  private busy = false;
  private queuedTapId: string | undefined;
  private completedRecipes = new Set<string>();
  private _headWorldTmp = new THREE.Vector3();
  private _hiddenLabelIds = new Set<string>();
  private inspectBaseQuat = new THREE.Quaternion();
  private inspectYaw = 0;
  private inspectPitch = 0;

  constructor(opts: {
    engine: Engine;
    desk: Desk;
    rig: FirstPersonRig;
    teacher: Teacher;
    hud: Hud;
    bridge: Bridge;
  }) {
    this.engine = opts.engine;
    this.desk = opts.desk;
    this.rig = opts.rig;
    this.teacher = opts.teacher;
    this.hud = opts.hud;
    this.bridge = opts.bridge;

    this.effects = new EffectsManager(this.engine.scene);
    this.brain = new TeacherBrain(this.teacher, this.bridge, this.hud);
    this.brain.setIdleHintCallback(() => this.handleHint());

    this.engine.scene.add(this.itemsLayer);

    this.input = new InputController(this.engine.renderer.domElement, {
      onTap: (x, y) => this.handleScreenTap(x, y),
      onLookDelta: (dx, dy) => this.handleDrag(dx, dy),
      onLookEnd: () => this.rig.endLook(),
      onFirstInteraction: () => {
        Sfx.unlock();
        VoicePlayer.unlock();
      },
    });

    VoicePlayer.setMuted(Sfx.isMuted());
    this.hud.setMuted(Sfx.isMuted());

    this.engine.onUpdate((dt) => {
      this.rig.update(dt);
      this.teacher.update(dt);
      this.effects.update(dt);
      this.brain.update(dt, this.busy);

      this._hiddenLabelIds.clear();
      if (this.rightAsm) {
        for (const p of this.rightAsm.parts) this._hiddenLabelIds.add(p.def.id);
      }
      if (this.leftAsm) {
        for (const p of this.leftAsm.parts) this._hiddenLabelIds.add(p.def.id);
      }
      this.hud.updateOverlays(
        this.engine.camera,
        this.teacher.getHeadWorld(this._headWorldTmp),
        Teacher.HEAD_RADIUS,
        this._hiddenLabelIds
      );
    });
  }

  public async init(): Promise<void> {
    await this.spawnKit('circuit', false);
    this.brain.greetKit('circuit');
  }

  public getDebugApi(): DebugApi {
    return {
      tap: (partId: string) => {
        const asm = this.assemblies.find((a) =>
          a.parts.some((p) => p.def.id === partId)
        );
        if (asm) void this.handleAssemblyTap(asm);
      },
      state: () => ({
        kit: this.kit,
        busy: this.busy,
        rightHeld: this.rightAsm?.parts.map((p) => p.def.id) ?? [],
        leftHeld: this.leftAsm?.parts.map((p) => p.def.id) ?? [],
        assemblyCount: this.assemblies.length,
        completedRecipes: Array.from(this.completedRecipes),
        lastSpeech: this.hud.lastSpeechText,
        lastToast: this.hud.lastToastText,
      }),
      putDown: () => void this.putDownRight(),
      reset: () => void this.resetCurrentKit(),
    };
  }

  public handleCommand(cmd: InCommand): void {
    switch (cmd.type) {
      case 'setKit':
        void this.switchKit(cmd.kit);
        break;
      case 'reset':
        void this.resetCurrentKit();
        break;
      case 'pause':
        VoicePlayer.stop();
        this.engine.pause();
        break;
      case 'resume':
        this.engine.resume();
        break;
      case 'teacherSay':
        this.brain.say(cmd.text);
        break;
      case 'setQuality':
        this.engine.setQuality(cmd.level);
        break;
      case 'setMuted':
        Sfx.setMuted(cmd.muted);
        VoicePlayer.setMuted(cmd.muted);
        this.hud.setMuted(cmd.muted);
        break;
      case 'setLabels':
        this.hud.setLabelsVisible(cmd.visible);
        break;
    }
  }

  public handleHint(): void {
    this.brain.notifyActivity();
    const nextId = getNextHintPartId(this.kit, this.assemblies);
    if (!nextId) {
      this.brain.say('Em đã lắp đủ các bộ phận rồi, kiểm tra công tắc hoặc dùng thử nhé!', 'nod');
      return;
    }
    const asm = this.assemblies.find((a) => a.parts.some((p) => p.def.id === nextId));
    const part = asm?.parts.find((p) => p.def.id === nextId);
    if (asm && part) {
      const pos = new THREE.Vector3();
      part.root.getWorldPosition(pos);
      this.interaction.setHighlight(asm);
      this.hud.pulseLabel(nextId);
      this.brain.suggestPart(part.def.name, pos);
    }
  }

  public handleLabelTap(partId: string): void {
    Sfx.unlock();
    this.brain.notifyActivity();
    const asm = this.assemblies.find((a) =>
      a.parts.some((p) => p.def.id === partId)
    );
    if (!asm) return;
    if (asm === this.rightAsm || asm === this.leftAsm) return;
    void this.handleAssemblyTap(asm);
  }

  private refreshLabels(): void {
    const items = this.assemblies.flatMap((asm) =>
      asm.parts.map((part) => ({
        partId: part.def.id,
        text: part.def.shortName,
        isTool: Boolean(part.def.isTool),
        anchor: part.labelAnchor,
      }))
    );
    this.hud.setLabelItems(items);
  }

  private handleDrag(dx: number, dy: number): void {
    if (this.rightAsm && !this.leftAsm && !this.busy) {
      this.inspectYaw += dx * 0.012;
      this.inspectPitch = THREE.MathUtils.clamp(
        this.inspectPitch + dy * 0.009,
        -1.15,
        1.15
      );
      const spin = new THREE.Quaternion().setFromEuler(
        new THREE.Euler(this.inspectPitch, this.inspectYaw, 0, 'YXZ')
      );
      this.rightAsm.root.quaternion.copy(spin).multiply(this.inspectBaseQuat);
      return;
    }
    this.rig.addLookDelta(dx, dy);
  }

  public handleResetView(): void {
    this.rig.resetView();
    if (this.rightAsm && !this.leftAsm && !this.busy) {
      this.inspectYaw = 0;
      this.inspectPitch = 0;
      this.rightAsm.root.quaternion.copy(this.inspectBaseQuat);
    }
  }

  public handleToggleMute(): void {
    const next = !Sfx.isMuted();
    Sfx.setMuted(next);
    VoicePlayer.setMuted(next);
    this.hud.setMuted(next);
  }

  public async resetCurrentKit(): Promise<void> {
    if (this.busy) return;
    await this.switchKit(this.kit);
  }

  public async switchKit(nextKit: KitId): Promise<void> {
    if (this.busy) return;
    this.busy = true;
    this.queuedTapId = undefined;
    this.interaction.clearHighlight();
    this.effects.clearMechanicSpin();
    this.completedRecipes.clear();

    // Release hands smoothly
    const releases: Promise<void>[] = [];
    if (this.rightAsm) {
      this.rightAsm = null;
      this.hud.setHeldItem('right');
      releases.push(this.rig.returnToRest('right'));
    }
    if (this.leftAsm) {
      this.leftAsm = null;
      this.hud.setHeldItem('left');
      releases.push(this.rig.returnToRest('left'));
    }
    this.hud.setPutDownVisible(false);
    this.hud.setSwitchControl(false, true);

    // Shrink old assemblies away
    if (this.assemblies.length > 0) {
      await this.engine.tweens.to(
        0.22,
        (t) => {
          const s = 1 - t;
          for (const a of this.assemblies) a.root.scale.setScalar(s);
        },
        Easing.easeOutCubic
      );
      for (const a of this.assemblies) {
        this.itemsLayer.remove(a.root);
      }
      this.assemblies = [];
    }
    await Promise.all(releases);

    this.kit = nextKit;
    this.hud.setKit(nextKit);
    await this.spawnKit(nextKit, true);
    this.busy = false;
    this.brain.greetKit(nextKit);
  }

  private async spawnKit(kit: KitId, animateIn: boolean): Promise<void> {
    const defs = getKitDefs(kit);
    for (const def of defs) {
      const part = createPartInstance(def);
      const asm = new Assembly(part);
      asm.location = 'home';
      asm.root.position.set(def.home.x, DESK_TOP_Y + 0.002, def.home.z);
      asm.root.rotation.set(0, def.home.rotY, 0);
      if (animateIn) {
        asm.root.scale.setScalar(0.01);
      }
      this.itemsLayer.add(asm.root);
      this.assemblies.push(asm);
    }

    if (animateIn) {
      await this.engine.tweens.to(
        0.28,
        (t) => {
          for (let i = 0; i < this.assemblies.length; i++) {
            const localT = THREE.MathUtils.clamp((t - i * 0.025) / 0.7, 0, 1);
            const s = Easing.easeOutBack(localT);
            this.assemblies[i].root.scale.setScalar(Math.max(0.01, s));
          }
        },
        Easing.linear
      );
      for (const a of this.assemblies) a.root.scale.setScalar(1);
    }

    this.refreshLabels();
    this.refreshSimulationAndHud();
  }

  private handleScreenTap(clientX: number, clientY: number): void {
    this.brain.notifyActivity();
    const ignored = new Set<string>();
    if (this.rightAsm) ignored.add(this.rightAsm.id);
    if (this.leftAsm) ignored.add(this.leftAsm.id);

    const hit = this.interaction.pickAssemblyAt(
      clientX,
      clientY,
      this.engine.camera,
      this.assemblies,
      ignored
    );
    if (!hit) return;
    void this.handleAssemblyTap(hit);
  }

  private async handleAssemblyTap(asm: Assembly): Promise<void> {
    const decision = decideTap(
      {
        right: this.rightAsm?.id,
        left: this.leftAsm?.id,
        busy: this.busy,
        queued: this.queuedTapId,
      },
      asm.id
    );

    if (decision.action === 'none') return;
    if (decision.action === 'queue') {
      this.queuedTapId = decision.assemblyId;
      return;
    }

    this.busy = true;
    this.interaction.setHighlight(asm);

    try {
      if (decision.action === 'grabRight') {
        await this.grabToHand(asm, 'right');
      } else if (decision.action === 'grabLeftThenCombine') {
        await this.grabLeftAndCombine(asm);
      }
    } finally {
      this.interaction.clearHighlight();
      this.busy = false;
      this.refreshSimulationAndHud();
    }

    if (this.queuedTapId) {
      const nextId = this.queuedTapId;
      this.queuedTapId = undefined;
      const nextAsm = this.assemblies.find((a) => a.id === nextId);
      if (nextAsm) {
        void this.handleAssemblyTap(nextAsm);
      }
    }
  }

  private getGripWorldPoint(asm: Assembly): THREE.Vector3 {
    asm.root.updateMatrixWorld(true);
    if (asm.parts.length === 1) {
      const p = asm.primaryPart;
      const gp = p.def.grip.point;
      return new THREE.Vector3(gp[0], gp[1], gp[2]).applyMatrix4(p.root.matrixWorld);
    }
    const box = new THREE.Box3().setFromObject(asm.root);
    return box.getCenter(new THREE.Vector3());
  }

  private async grabToHand(asm: Assembly, side: HandSide): Promise<void> {
    const prevLocation = asm.location;
    const prevMatSlot = asm.matSlot;
    asm.root.userData.prevLocation = prevLocation;
    asm.root.userData.prevMatSlot = prevMatSlot;

    const primary = asm.primaryPart;
    const gripWorld = this.getGripWorldPoint(asm);
    const arm = this.rig.getArm(side);

    Sfx.play('whoosh');
    await this.rig.reachTo(side, gripWorld, primary.def.grip.pose);

    // Attach assembly into hand gripSocket
    arm.hand.gripSocket.attach(asm.root);
    asm.location = side;
    if (side === 'right') this.rightAsm = asm;
    else this.leftAsm = asm;

    Sfx.play('pop');

    // Center the grip point smoothly in palm during lift
    const startPos = asm.root.position.clone();
    const startQuat = asm.root.quaternion.clone();
    const targetPos = new THREE.Vector3();
    const targetQuat = new THREE.Quaternion();
    if (asm.parts.length === 1) {
      const gp = primary.def.grip.point;
      const ge = primary.def.grip.euler;
      targetQuat.setFromEuler(new THREE.Euler(ge[0], ge[1], ge[2]));
      targetPos
        .set(-gp[0] * ITEM_SCALE, -gp[1] * ITEM_SCALE, -gp[2] * ITEM_SCALE)
        .applyQuaternion(targetQuat);
    }

    const centerTween = this.engine.tweens.to(
      0.26,
      (t) => {
        asm.root.position.lerpVectors(startPos, targetPos, t);
        asm.root.quaternion.slerpQuaternions(startQuat, targetQuat, t);
      },
      Easing.easeOutCubic
    );

    await Promise.all([centerTween, this.rig.liftToInspect(side)]);

    this.hud.setHeldItem(side, asm.displayName, primary.def.description);
    if (side === 'right') {
      this.inspectBaseQuat.copy(asm.root.quaternion);
      this.inspectYaw = 0;
      this.inspectPitch = 0;
      this.hud.setPutDownVisible(true);
      this.bridge.send({
        type: 'itemPicked',
        id: primary.def.id,
        name: asm.displayName,
        kit: this.kit,
        hand: 'right',
      });
      const inspectPos = new THREE.Vector3();
      asm.root.getWorldPosition(inspectPos);
      this.brain.onItemPicked(
        primary.def.id,
        asm.displayName,
        inspectPos,
        primary.def.subtitle,
        primary.def.voiceKey
      );
    }
  }

  private async grabLeftAndCombine(asm: Assembly): Promise<void> {
    if (!this.rightAsm) return;
    if (this.inspectYaw !== 0 || this.inspectPitch !== 0) {
      this.inspectYaw = 0;
      this.inspectPitch = 0;
      this.rightAsm.root.quaternion.copy(this.inspectBaseQuat);
    }
    await this.grabToHand(asm, 'left');
    await this.rig.bringTogether();

    const rightAsm = this.rightAsm;
    const leftAsm = this.leftAsm!;

    // 1) Check tool action first
    const toolOutcome = await tryToolAction(rightAsm, leftAsm, this.engine.tweens);
    if (toolOutcome.handled) {
      const targetPos = new THREE.Vector3();
      rightAsm.root.getWorldPosition(targetPos);
      this.hud.showToast(toolOutcome.message, toolOutcome.success ? 'success' : 'error');
      this.brain.say(toolOutcome.message, toolOutcome.success ? 'nod' : undefined, targetPos);
      if (toolOutcome.toolId && toolOutcome.targetId) {
        this.bridge.send({
          type: 'toolUsed',
          tool: toolOutcome.toolId,
          target: toolOutcome.targetId,
        });
      }
      await this.returnAssemblyToPrevious(leftAsm, 'left');
      return;
    }

    // 2) Check port compatibility
    const conn = rightAsm.findConnection(leftAsm);
    if (!conn) {
      const reason = explainIncompatible(
        rightAsm.parts.map((p) => ({
          id: p.def.id,
          name: p.def.name,
          isTool: p.def.isTool,
          freeKinds: rightAsm
            .freePorts()
            .filter((fp) => fp.partId === p.def.id)
            .map((fp) => fp.port.kind),
        })),
        leftAsm.parts.map((p) => ({
          id: p.def.id,
          name: p.def.name,
          isTool: p.def.isTool,
          freeKinds: leftAsm
            .freePorts()
            .filter((fp) => fp.partId === p.def.id)
            .map((fp) => fp.port.kind),
        }))
      );

      Sfx.play('buzz');
      await this.rig.shakeBothHands();

      const pos = new THREE.Vector3();
      rightAsm.root.getWorldPosition(pos);
      this.hud.showToast(reason, 'error');
      this.brain.onConnectFailed(reason, pos);
      this.bridge.send({
        type: 'connectFailed',
        a: rightAsm.primaryPart.def.id,
        b: leftAsm.primaryPart.def.id,
        reason,
      });

      await this.returnAssemblyToPrevious(leftAsm, 'left');
      return;
    }

    // 3) Compatible! Align leftAsm onto rightAsm and merge
    const alignedMat = computeAlignedRoot(
      rightAsm.root,
      conn.a.node,
      leftAsm.root,
      conn.b.node
    );
    const endPos = new THREE.Vector3();
    const endQuat = new THREE.Quaternion();
    const endScale = new THREE.Vector3();
    alignedMat.decompose(endPos, endQuat, endScale);

    rightAsm.root.attach(leftAsm.root);
    const startPos = leftAsm.root.position.clone();
    const startQuat = leftAsm.root.quaternion.clone();

    this.rig.leftArm.hand.setPose('open', 0.16);
    await this.engine.tweens.to(
      0.32,
      (t) => {
        leftAsm.root.position.lerpVectors(startPos, endPos, t);
        leftAsm.root.quaternion.slerpQuaternions(startQuat, endQuat, t);
      },
      Easing.easeOutCubic
    );

    const sparkPos = new THREE.Vector3();
    conn.a.node.getWorldPosition(sparkPos);
    Sfx.play('snap');
    this.effects.spawnSnapSparks(sparkPos);

    rightAsm.merge(leftAsm, {
      a: { partId: conn.a.partId, portId: conn.a.port.id },
      b: { partId: conn.b.partId, portId: conn.b.port.id },
      loose: conn.looseDefault,
    });
    this.itemsLayer.remove(leftAsm.root);
    this.assemblies = this.assemblies.filter((a) => a !== leftAsm);
    this.leftAsm = null;
    this.hud.setHeldItem('left');
    this.hud.setHeldItem('right', rightAsm.displayName, rightAsm.primaryPart.def.description);
    this.refreshLabels();

    this.bridge.send({
      type: 'partsConnected',
      a: conn.a.partId,
      b: conn.b.partId,
    });

    const leftReturn = this.rig.returnToRest('left');

    // Auto-close second wire clip if unambiguous
    const autoClosed = await tryAutoCloseCircuit(rightAsm, this.engine.tweens);
    if (autoClosed) {
      Sfx.play('snap');
      this.effects.spawnSnapSparks(autoClosed.worldPos);
      this.bridge.send({
        type: 'partsConnected',
        a: autoClosed.wireId,
        b: autoClosed.targetPartId,
      });
    }

    await leftReturn;

    // Feedback from teacher (prioritize loose screw reminder if mount was loose)
    const rightWorld = new THREE.Vector3();
    rightAsm.root.getWorldPosition(rightWorld);
    if (conn.looseDefault) {
      this.brain.say(LOOSE_MOUNT_REMINDER, 'nod', rightWorld);
    } else if (!autoClosed) {
      this.brain.onPartsConnected(rightWorld);
    } else {
      this.brain.say(CONNECT_SUCCESS_LINES[0], 'nod', rightWorld);
    }
  }

  public async putDownRight(): Promise<void> {
    if (this.busy || !this.rightAsm) return;
    this.busy = true;
    try {
      const asm = this.rightAsm;
      await this.placeAssemblyOnDesk(asm, 'right');
      this.bridge.send({ type: 'itemPlaced', id: asm.primaryPart.def.id });
    } finally {
      this.busy = false;
      this.refreshSimulationAndHud();
    }
  }

  private async returnAssemblyToPrevious(asm: Assembly, side: HandSide): Promise<void> {
    const prevLoc = (asm.root.userData.prevLocation as Assembly['location']) ?? 'home';
    const prevSlot = asm.root.userData.prevMatSlot as number | undefined;
    await this.placeAssemblyOnDesk(asm, side, prevLoc, prevSlot);
  }

  private async placeAssemblyOnDesk(
    asm: Assembly,
    side: HandSide,
    preferredLoc?: Assembly['location'],
    preferredSlot?: number
  ): Promise<void> {
    let destPos: THREE.Vector3;
    let destRotY = 0;
    let nextLoc: Assembly['location'] = 'home';
    let nextSlot: number | undefined;

    if (asm.parts.length === 1 && preferredLoc !== 'mat') {
      const home = asm.primaryPart.def.home;
      destPos = new THREE.Vector3(home.x, DESK_TOP_Y + 0.002, home.z);
      destRotY = home.rotY;
      nextLoc = 'home';
    } else {
      const usedSlots = new Set(
        this.assemblies
          .filter((a) => a !== asm && a.location === 'mat' && a.matSlot !== undefined)
          .map((a) => a.matSlot!)
      );
      let slotIdx =
        preferredSlot !== undefined && !usedSlots.has(preferredSlot)
          ? preferredSlot
          : this.desk.matSlots.findIndex((_, idx) => !usedSlots.has(idx));

      if (slotIdx === -1) {
        // Fallback center spot on mat if both main slots occupied
        destPos = new THREE.Vector3(0.01, DESK_TOP_Y + 0.004, -0.02);
        nextLoc = 'mat';
      } else {
        const slot = this.desk.matSlots[slotIdx];
        destPos = new THREE.Vector3(slot.x, slot.y, slot.z);
        destRotY = slot.rotY;
        nextLoc = 'mat';
        nextSlot = slotIdx;
      }
    }

    this.itemsLayer.attach(asm.root);
    const startPos = asm.root.position.clone();
    const startQuat = asm.root.quaternion.clone();
    const endQuat = new THREE.Quaternion().setFromEuler(new THREE.Euler(0, destRotY, 0));

    if (side === 'right') {
      this.rightAsm = null;
      this.hud.setPutDownVisible(false);
    } else {
      this.leftAsm = null;
    }
    this.hud.setHeldItem(side);

    const arm = this.rig.getArm(side);
    arm.hand.setPose('open', 0.16);
    Sfx.play('pop');

    const moveItem = this.engine.tweens.to(
      0.32,
      (t) => {
        asm.root.position.lerpVectors(startPos, destPos, t);
        asm.root.quaternion.slerpQuaternions(startQuat, endQuat, t);
      },
      Easing.easeOutCubic
    );

    await Promise.all([moveItem, this.rig.returnToRest(side)]);
    asm.location = nextLoc;
    asm.matSlot = nextSlot;
  }

  public handleToggleSwitch(): void {
    const swAsm = this.assemblies.find((a) => a.parts.some((p) => p.def.id === 'switch'));
    const swPart = swAsm?.parts.find((p) => p.def.id === 'switch');
    if (!swPart) return;

    const nextOn = swPart.state.on === false;
    swPart.state.on = nextOn;
    Sfx.play('pop');

    const lever = swPart.root.getObjectByName('switch_lever');
    if (lever) {
      const startZ = lever.rotation.z;
      const targetZ = nextOn ? 0 : 0.65;
      void this.engine.tweens.to(
        0.16,
        (t) => {
          lever.rotation.z = THREE.MathUtils.lerp(startZ, targetZ, t);
        },
        Easing.easeOutCubic
      );
    }

    this.refreshLabels();
    this.refreshSimulationAndHud();
  }

  private refreshSimulationAndHud(): void {
    const evalRes = evaluateKitProgress(this.kit, this.assemblies);
    this.hud.setChecklist(evalRes.checklist);

    // Switch control visibility
    const swPart = this.assemblies
      .flatMap((a) => a.parts)
      .find((p) => p.def.id === 'switch');
    const swInMulti = this.assemblies.some(
      (a) => a.parts.length > 1 && a.parts.some((p) => p.def.id === 'switch')
    );
    this.hud.setSwitchControl(Boolean(swPart && swInMulti), swPart?.state.on !== false);

    // Circuit visuals
    const litMap = new Map<Assembly, string[]>();
    let hasShort = false;
    if (this.kit === 'circuit') {
      for (const asm of this.assemblies) {
        if (asm.parts.length < 2) continue;
        const sim = evaluateKitProgress('circuit', [asm]).circuitSim;
        if (sim) {
          if (sim.status === 'short') hasShort = true;
          if (sim.litParts.length > 0) litMap.set(asm, sim.litParts);
        }
      }
      if (hasShort) {
        Sfx.play('buzz');
        this.hud.showToast('Đoản mạch! Cực dương đang nối thẳng sang cực âm không qua đèn!', 'error');
        this.brain.say('Cẩn thận! Em đang nối đoản mạch rồi, cần nối qua bóng đèn hoặc LED nhé.');
      }
    }
    this.effects.applyCircuitVisuals(
      this.assemblies,
      litMap,
      this.engine.quality.tier === 'high'
    );

    // Mechanic spinning
    this.effects.clearMechanicSpin();
    if (this.kit === 'mechanic' && evalRes.mechanicSpinning) {
      const mainMech = this.assemblies.reduce<Assembly | null>(
        (best, cur) => (!best || cur.parts.length > best.parts.length ? cur : best),
        null
      );
      if (mainMech) this.effects.setMechanicSpin(mainMech, true);
    }

    // Lesson completion notification (once per recipe until reset)
    if (evalRes.completedRecipe && !this.completedRecipes.has(evalRes.completedRecipe)) {
      this.completedRecipes.add(evalRes.completedRecipe);
      const centerPos = new THREE.Vector3(0, DESK_TOP_Y + 0.15, -0.14);
      if (this.rightAsm) this.rightAsm.root.getWorldPosition(centerPos);
      Sfx.play('chime');
      this.effects.spawnConfetti(centerPos);
      this.hud.showToast(`Hoàn thành: ${evalRes.completedRecipe}!`, 'success');
      this.brain.onLessonComplete(this.kit, centerPos);
      this.bridge.send({
        type: 'lessonComplete',
        kit: this.kit,
        recipe: evalRes.completedRecipe,
      });
    }
  }

  public dispose(): void {
    this.input.dispose();
  }
}

export type { PartRuntime };
