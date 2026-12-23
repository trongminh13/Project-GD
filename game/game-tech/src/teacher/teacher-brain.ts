import type * as THREE from 'three';
import { VoicePlayer } from '../audio/voice-player';
import type { Bridge, KitId } from '../core/bridge';
import {
  CONNECT_SUCCESS_LINES,
  IDLE_HINT_PREFIX,
  KIT_INTRO,
  LESSON_COMPLETE_LINES,
  PART_PICK_DIALOGUE,
} from './dialogue-vi';
import type { Teacher, TeacherGesture } from './teacher';

export interface TeacherHudSink {
  showTeacherSpeech: (text: string, onDoneTyping?: () => void) => void;
}

export class TeacherBrain {
  private teacher: Teacher;
  private bridge: Bridge;
  private hud: TeacherHudSink;
  private idleTimer = 0;
  private successIdx = 0;
  private onIdleHint?: () => void;

  constructor(teacher: Teacher, bridge: Bridge, hud: TeacherHudSink) {
    this.teacher = teacher;
    this.bridge = bridge;
    this.hud = hud;
  }

  public setIdleHintCallback(cb: () => void): void {
    this.onIdleHint = cb;
  }

  public notifyActivity(): void {
    this.idleTimer = 0;
  }

  public say(
    text: string,
    gesture?: TeacherGesture,
    targetWorld?: THREE.Vector3,
    voiceKey?: string
  ): void {
    this.idleTimer = 0;
    if (targetWorld) {
      this.teacher.setLookTarget(targetWorld);
    }
    if (gesture) {
      this.teacher.gesture(gesture, targetWorld);
    }

    // Immediately interrupt any previous voice line before starting the new one
    if (voiceKey) {
      void VoicePlayer.play(voiceKey);
    } else {
      VoicePlayer.stop();
    }

    this.teacher.setSpeaking(true);
    this.hud.showTeacherSpeech(text, () => {
      this.teacher.setSpeaking(false);
    });
    this.bridge.send({ type: 'teacherSpeak', text });
  }

  public greetKit(kit: KitId): void {
    const voiceKey = kit === 'circuit' ? 'intro_circuit' : 'intro_mechanic';
    this.say(KIT_INTRO[kit], 'wave', undefined, voiceKey);
  }

  public onItemPicked(
    partId: string,
    name: string,
    worldPos: THREE.Vector3,
    subtitle?: string,
    voiceKey?: string
  ): void {
    const line =
      subtitle ??
      PART_PICK_DIALOGUE[partId] ??
      `Đây là ${name}. Em thử ghép với món khác xem sao nhé.`;
    this.say(line, 'nod', worldPos, voiceKey ?? partId);
  }

  public onPartsConnected(worldPos: THREE.Vector3): void {
    const line = CONNECT_SUCCESS_LINES[this.successIdx % CONNECT_SUCCESS_LINES.length];
    this.successIdx++;
    this.say(line, 'nod', worldPos);
  }

  public onConnectFailed(reason: string, worldPos: THREE.Vector3): void {
    this.say(reason, undefined, worldPos);
  }

  public onLessonComplete(kit: KitId, worldPos: THREE.Vector3): void {
    const voiceKey = kit === 'circuit' ? 'complete_circuit' : 'complete_mechanic';
    this.say(LESSON_COMPLETE_LINES[kit], 'clap', worldPos, voiceKey);
  }

  public suggestPart(partName: string, worldPos: THREE.Vector3): void {
    this.say(
      `${IDLE_HINT_PREFIX}Em thử chạm vào «${partName}» nhé!`,
      'point',
      worldPos
    );
  }

  public update(dt: number, isBusy: boolean): void {
    if (isBusy) {
      this.idleTimer = 0;
      return;
    }
    this.idleTimer += dt;
    if (this.idleTimer >= 22) {
      this.idleTimer = 0;
      this.onIdleHint?.();
    }
  }
}
