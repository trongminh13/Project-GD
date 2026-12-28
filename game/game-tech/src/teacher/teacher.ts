import * as THREE from 'three';
import { VRM, VRMLoaderPlugin, VRMUtils } from '@pixiv/three-vrm';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { getTeacherVrmUrl } from '../assets/overrides';
import { VoicePlayer } from '../audio/voice-player';
import { getMaterials } from '../materials/materials';
import { Arm } from '../player/arm';

export type TeacherGesture = 'point' | 'nod' | 'wave' | 'clap';

function makeHandQuat(fingerDir: THREE.Vector3, palmHint: THREE.Vector3): THREE.Quaternion {
  const y = fingerDir.clone().normalize();
  const z = palmHint.clone().addScaledVector(y, -palmHint.dot(y)).normalize();
  const x = new THREE.Vector3().crossVectors(y, z).normalize();
  z.crossVectors(x, y).normalize();
  return new THREE.Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, y, z));
}

export class Teacher {
  public static readonly HEAD_RADIUS = 0.115;
  public readonly root = new THREE.Group();

  private vrm: VRM | null = null;
  private vrmLookTarget = new THREE.Object3D();

  private torso = new THREE.Group();
  private headPivot = new THREE.Group();
  private leftEyelid!: THREE.Mesh;
  private rightEyelid!: THREE.Mesh;
  private mouth!: THREE.Mesh;
  private leftArm!: Arm;
  private rightArm!: Arm;

  private lookTargetWorld = new THREE.Vector3(0, 0.9, -0.15);
  private currentYaw = 0;
  private currentPitch = 0;
  private blinkTimer = 2.4;
  private blinkProgress = 0;
  private isBlinking = false;
  private speaking = false;
  private breathTime = 0;

  private activeGesture: TeacherGesture | null = null;
  private gestureTimer = 0;
  private gesturePointTarget = new THREE.Vector3(0, 0.78, -0.1);

  // Crossed-arms resting pose: wrists tucked behind opposite upper arms so hands stay hidden
  private restLeftWorld = new THREE.Vector3(0.135, 0.81, -1.09);
  private restRightWorld = new THREE.Vector3(-0.135, 0.785, -1.115);
  private restOrientL = makeHandQuat(
    new THREE.Vector3(0.28, -0.05, -0.96),
    new THREE.Vector3(-0.95, -0.15, -0.25)
  );
  private restOrientR = makeHandQuat(
    new THREE.Vector3(-0.28, -0.05, -0.96),
    new THREE.Vector3(0.95, -0.15, -0.25)
  );

  constructor(scene: THREE.Scene) {
    const mats = getMaterials();

    this.vrmLookTarget.position.copy(this.lookTargetWorld);
    scene.add(this.vrmLookTarget);

    // Seat teacher behind her desk facing +Z toward the student
    this.root.position.set(0, 0.39, -1.24);
    scene.add(this.root);

    // Chair backrest behind teacher
    const chairBack = new THREE.Mesh(
      new THREE.BoxGeometry(0.42, 0.48, 0.04),
      mats.woodDesk
    );
    chairBack.position.set(0, 0.48, -0.16);
    this.root.add(chairBack);

    // Torso (ao dai stylized silhouette via Lathe)
    const lathePts = [
      new THREE.Vector2(0.17, 0.0),
      new THREE.Vector2(0.155, 0.18),
      new THREE.Vector2(0.115, 0.34),
      new THREE.Vector2(0.138, 0.52),
      new THREE.Vector2(0.145, 0.58),
      new THREE.Vector2(0.058, 0.63),
      new THREE.Vector2(0.042, 0.65),
    ];
    const bodyGeo = new THREE.LatheGeometry(lathePts, 20);
    const bodyMesh = new THREE.Mesh(bodyGeo, mats.aoDaiBlue);
    bodyMesh.scale.set(1.08, 1, 0.72);
    bodyMesh.castShadow = true;
    bodyMesh.receiveShadow = true;
    this.torso.add(bodyMesh);

    const collar = new THREE.Mesh(
      new THREE.CylinderGeometry(0.056, 0.06, 0.036, 18),
      mats.plasticWhite
    );
    collar.position.set(0, 0.645, 0.005);
    this.torso.add(collar);

    const brooch = new THREE.Mesh(
      new THREE.SphereGeometry(0.012, 10, 8),
      mats.metalBrass
    );
    brooch.position.set(0.055, 0.53, 0.095);
    this.torso.add(brooch);

    this.root.add(this.torso);

    // Neck + Head Pivot
    const neck = new THREE.Mesh(
      new THREE.CylinderGeometry(0.042, 0.048, 0.075, 14),
      mats.skinTeacher
    );
    neck.position.set(0, 0.68, 0.005);
    this.torso.add(neck);

    this.headPivot.position.set(0, 0.79, 0.015);
    this.torso.add(this.headPivot);

    const headMesh = new THREE.Mesh(
      new THREE.SphereGeometry(0.112, 24, 18),
      mats.skinTeacher
    );
    headMesh.scale.set(0.92, 1.06, 0.96);
    headMesh.castShadow = true;
    this.headPivot.add(headMesh);

    const hairCap = new THREE.Mesh(
      new THREE.SphereGeometry(0.116, 22, 16, 0, Math.PI * 2, 0, Math.PI * 0.5),
      mats.hairBlack
    );
    hairCap.scale.set(0.95, 1.07, 0.99);
    hairCap.rotation.x = -0.34;
    hairCap.position.set(0, 0.015, -0.012);
    this.headPivot.add(hairCap);

    const hairBack = new THREE.Mesh(
      new THREE.SphereGeometry(0.114, 18, 14),
      mats.hairBlack
    );
    hairBack.scale.set(0.92, 1.0, 0.72);
    hairBack.position.set(0, -0.015, -0.042);
    this.headPivot.add(hairBack);

    const bun = new THREE.Mesh(new THREE.SphereGeometry(0.056, 16, 12), mats.hairBlack);
    bun.position.set(0, -0.01, -0.125);
    this.headPivot.add(bun);

    for (const side of [-1, 1]) {
      const bang = new THREE.Mesh(
        new THREE.CapsuleGeometry(0.017, 0.055, 4, 10),
        mats.hairBlack
      );
      bang.position.set(side * 0.072, 0.066, 0.055);
      bang.rotation.z = side * 0.75;
      bang.rotation.x = 0.2;
      this.headPivot.add(bang);
    }

    const scleraMat = new THREE.MeshBasicMaterial({ color: 0xffffff });
    const irisMat = new THREE.MeshBasicMaterial({ color: 0x3b2416 });
    const catchMat = new THREE.MeshBasicMaterial({ color: 0xffffff });
    const browMat = mats.hairBlack;

    for (const side of [-1, 1]) {
      const eyeGroup = new THREE.Group();
      eyeGroup.position.set(side * 0.036, 0.012, 0.095);

      const sclera = new THREE.Mesh(new THREE.SphereGeometry(0.016, 12, 10), scleraMat);
      sclera.scale.set(1.05, 0.88, 0.55);
      eyeGroup.add(sclera);

      const iris = new THREE.Mesh(new THREE.SphereGeometry(0.0098, 12, 10), irisMat);
      iris.position.z = 0.0055;
      iris.scale.set(1, 1, 0.55);
      eyeGroup.add(iris);

      const catchlight = new THREE.Mesh(new THREE.SphereGeometry(0.003, 6, 6), catchMat);
      catchlight.position.set(0.003, 0.0035, 0.0095);
      eyeGroup.add(catchlight);

      const lid = new THREE.Mesh(
        new THREE.SphereGeometry(0.017, 12, 8),
        mats.skinTeacher
      );
      lid.scale.set(1.1, 0.1, 0.65);
      lid.position.set(0, 0.012, 0.003);
      eyeGroup.add(lid);
      if (side < 0) this.leftEyelid = lid;
      else this.rightEyelid = lid;

      this.headPivot.add(eyeGroup);

      const brow = new THREE.Mesh(new THREE.BoxGeometry(0.03, 0.005, 0.006), browMat);
      brow.position.set(side * 0.036, 0.037, 0.1);
      brow.rotation.z = -side * 0.08;
      this.headPivot.add(brow);

      const cheek = new THREE.Mesh(
        new THREE.CircleGeometry(0.016, 12),
        new THREE.MeshBasicMaterial({
          color: 0xf49797,
          transparent: true,
          opacity: 0.32,
        })
      );
      cheek.position.set(side * 0.056, -0.02, 0.092);
      cheek.rotation.y = side * 0.42;
      this.headPivot.add(cheek);
    }

    for (const side of [-1, 1]) {
      const rim = new THREE.Mesh(
        new THREE.TorusGeometry(0.022, 0.0022, 6, 18),
        mats.metalDark
      );
      rim.position.set(side * 0.036, 0.012, 0.109);
      this.headPivot.add(rim);
    }
    const bridge = new THREE.Mesh(new THREE.BoxGeometry(0.028, 0.003, 0.003), mats.metalDark);
    bridge.position.set(0, 0.014, 0.11);
    this.headPivot.add(bridge);

    const nose = new THREE.Mesh(new THREE.ConeGeometry(0.009, 0.022, 8), mats.skinTeacher);
    nose.rotation.x = Math.PI * 0.35;
    nose.position.set(0, -0.006, 0.11);
    this.headPivot.add(nose);

    this.mouth = new THREE.Mesh(
      new THREE.CapsuleGeometry(0.0042, 0.018, 4, 8),
      new THREE.MeshStandardMaterial({ color: 0xd96b70, roughness: 0.45 })
    );
    this.mouth.rotation.z = Math.PI / 2;
    this.mouth.position.set(0, -0.044, 0.102);
    this.headPivot.add(this.mouth);

    // Teacher faces +Z toward student: screen-left (-X) is teacher's right arm;
    // screen-right (+X) is teacher's left arm.
    this.leftArm = new Arm('right', {
      upperLength: 0.28,
      foreLength: 0.25,
      sleeveMaterial: mats.aoDaiBlue,
      skinMaterial: mats.skinTeacher,
      scale: 0.9,
    });
    this.rightArm = new Arm('left', {
      upperLength: 0.28,
      foreLength: 0.25,
      sleeveMaterial: mats.aoDaiBlue,
      skinMaterial: mats.skinTeacher,
      scale: 0.9,
    });

    this.leftArm.shoulderAnchor.position.set(-0.165, 0.56, 0.0);
    this.rightArm.shoulderAnchor.position.set(0.165, 0.56, 0.0);
    this.leftArm.poleOffset.set(-0.26, -0.2, 0.06);
    this.rightArm.poleOffset.set(0.26, -0.2, 0.06);

    this.torso.add(this.leftArm.shoulderAnchor, this.rightArm.shoulderAnchor);
    scene.add(this.leftArm.root, this.rightArm.root);

    this.leftArm.wristTarget.copy(this.restLeftWorld);
    this.rightArm.wristTarget.copy(this.restRightWorld);
    this.leftArm.wristOrientTarget.copy(this.restOrientL);
    this.rightArm.wristOrientTarget.copy(this.restOrientR);
    this.leftArm.hand.setPose('power', 0);
    this.rightArm.hand.setPose('power', 0);
  }

  /**
   * Loads `src/assets/vrm/teacher.vrm` via `@pixiv/three-vrm` if provided.
   * Disables SpringBone physics immediately for mobile performance and swaps out
   * the procedural teacher body while keeping the same lookAt / lip-sync / gesture API.
   */
  public async loadOptionalVrm(): Promise<boolean> {
    const url = getTeacherVrmUrl();
    if (!url) return false;

    const loader = new GLTFLoader();
    loader.register((parser) => new VRMLoaderPlugin(parser));

    return new Promise<boolean>((resolve) => {
      loader.load(
        url,
        (gltf) => {
          const vrm = gltf.userData.vrm as VRM | undefined;
          if (!vrm) {
            resolve(false);
            return;
          }

          VRMUtils.removeUnnecessaryVertices(gltf.scene);
          VRMUtils.combineSkeletons(gltf.scene);
          VRMUtils.rotateVRM0(vrm);

          // Disable SpringBone physics on mobile WebView for steady 30-60 FPS
          vrm.springBoneManager?.joints.clear();

          vrm.scene.traverse((obj) => {
            if ((obj as THREE.Mesh).isMesh) {
              obj.castShadow = true;
              obj.receiveShadow = true;
              obj.frustumCulled = false;
            }
          });

          // Seat VRM behind the teacher's desk facing +Z
          vrm.scene.position.set(0, -0.39, 0.02);
          this.root.add(vrm.scene);

          const hips = vrm.humanoid?.getNormalizedBoneNode('hips');
          if (hips) hips.position.y = 0.62;
          const lThigh = vrm.humanoid?.getNormalizedBoneNode('leftUpperLeg');
          const rThigh = vrm.humanoid?.getNormalizedBoneNode('rightUpperLeg');
          if (lThigh) lThigh.rotation.x = -1.45;
          if (rThigh) rThigh.rotation.x = -1.45;

          if (vrm.lookAt) {
            vrm.lookAt.target = this.vrmLookTarget;
          }

          // Hide procedural mesh & arms once VRM is ready
          this.torso.visible = false;
          this.leftArm.root.visible = false;
          this.rightArm.root.visible = false;
          this.vrm = vrm;
          this.applyVrmCrossedArms();
          resolve(true);
        },
        undefined,
        () => resolve(false)
      );
    });
  }

  public getHeadWorld(out: THREE.Vector3): THREE.Vector3 {
    if (this.vrm) {
      const head = this.vrm.humanoid?.getNormalizedBoneNode('head');
      if (head) return head.getWorldPosition(out);
    }
    return this.headPivot.getWorldPosition(out);
  }

  public setLookTarget(worldPos: THREE.Vector3): void {
    this.lookTargetWorld.copy(worldPos);
  }

  public setSpeaking(speaking: boolean): void {
    this.speaking = speaking;
  }

  public gesture(kind: TeacherGesture, targetWorld?: THREE.Vector3): void {
    this.activeGesture = kind;
    this.gestureTimer = 0;
    if (targetWorld) {
      this.gesturePointTarget.copy(targetWorld);
    }
    if (!this.vrm) {
      if (kind === 'point') {
        this.rightArm.hand.setPose('point', 0.2);
      } else if (kind === 'wave' || kind === 'clap') {
        this.rightArm.hand.setPose('open', 0.2);
        this.leftArm.hand.setPose('open', 0.2);
      }
    }
  }

  public update(dt: number): void {
    this.breathTime += dt;

    // Blinking every 2.2 - 4.8 seconds
    let blinkAmount = 0;
    if (!this.isBlinking) {
      this.blinkTimer -= dt;
      if (this.blinkTimer <= 0) {
        this.isBlinking = true;
        this.blinkProgress = 0;
        this.blinkTimer = 2.2 + Math.random() * 2.6;
      }
    } else {
      this.blinkProgress += dt / 0.14;
      blinkAmount = Math.sin(Math.min(1, this.blinkProgress) * Math.PI);
      if (this.blinkProgress >= 1) {
        this.isBlinking = false;
        blinkAmount = 0;
      }
    }

    // Mouth openness: prefer live WebAudio RMS when voice clip is playing
    const voiceRms = VoicePlayer.getMouthOpenness(dt);
    const mouthOpen = VoicePlayer.isPlaying()
      ? voiceRms
      : this.speaking
        ? 0.2 + Math.abs(Math.sin(this.breathTime * 15.5)) * 0.65
        : 0;

    // Head look-at clamped to yaw ±35°, pitch ±20°
    const headWorld = this.getHeadWorld(new THREE.Vector3());
    const dir = this.lookTargetWorld.clone().sub(headWorld);
    const rawYaw = THREE.MathUtils.clamp(Math.atan2(dir.x, Math.max(0.2, dir.z)), -0.61, 0.61);
    const horiz = Math.hypot(dir.x, dir.z);
    const rawPitch = THREE.MathUtils.clamp(-Math.atan2(dir.y, Math.max(0.2, horiz)), -0.35, 0.35);

    const k = 1 - Math.exp(-5.0 * dt);
    this.currentYaw = THREE.MathUtils.lerp(this.currentYaw, rawYaw, k);
    this.currentPitch = THREE.MathUtils.lerp(this.currentPitch, rawPitch, k);

    let nodOffset = 0;
    if (this.activeGesture === 'nod') {
      this.gestureTimer += dt;
      nodOffset = Math.sin(this.gestureTimer * 10) * 0.12;
      if (this.gestureTimer > 0.9) this.activeGesture = null;
    }

    if (this.vrm) {
      this.updateVrm(dt, blinkAmount, mouthOpen, nodOffset);
      return;
    }

    // Procedural fallback updates
    const breath = 1 + Math.sin(this.breathTime * 1.7) * 0.012;
    this.torso.scale.set(breath, 1, breath);

    const lidSy = 0.1 + blinkAmount * 1.05;
    this.leftEyelid.scale.y = lidSy;
    this.rightEyelid.scale.y = lidSy;

    this.mouth.scale.set(1, 0.72 + mouthOpen * 1.55, 1);
    this.headPivot.rotation.set(this.currentPitch + nodOffset, this.currentYaw, 0);

    // Arm gestures (default: crossed arms resting pose)
    const desiredL = this.restLeftWorld.clone();
    const desiredR = this.restRightWorld.clone();
    const orientL = this.restOrientL.clone();
    const orientR = this.restOrientR.clone();

    if (this.activeGesture === 'wave') {
      this.gestureTimer += dt;
      desiredR.set(0.25, 1.05, -0.78);
      orientR.setFromEuler(
        new THREE.Euler(0.15, 0, Math.sin(this.gestureTimer * 9) * 0.35)
      );
      if (this.gestureTimer > 1.4) {
        this.activeGesture = null;
        this.rightArm.hand.setPose('power', 0.25);
      }
    } else if (this.activeGesture === 'point') {
      this.gestureTimer += dt;
      const pointOrigin = new THREE.Vector3(0.18, 0.82, -0.94);
      const towardItem = this.gesturePointTarget.clone().sub(pointOrigin).normalize();
      desiredR.copy(pointOrigin).addScaledVector(towardItem, 0.22);
      desiredR.y = Math.max(0.86, desiredR.y + 0.08);
      orientR.copy(makeHandQuat(towardItem, new THREE.Vector3(0, -1, 0)));
      if (this.gestureTimer > 2.1) {
        this.activeGesture = null;
        this.rightArm.hand.setPose('power', 0.25);
      }
    } else if (this.activeGesture === 'clap') {
      this.gestureTimer += dt;
      const gap = 0.025 + Math.abs(Math.sin(this.gestureTimer * 11)) * 0.065;
      desiredL.set(-gap, 0.96, -0.76);
      desiredR.set(gap, 0.96, -0.76);
      orientL.copy(makeHandQuat(new THREE.Vector3(0, 0.95, 0.3), new THREE.Vector3(1, 0, 0)));
      orientR.copy(makeHandQuat(new THREE.Vector3(0, 0.95, 0.3), new THREE.Vector3(-1, 0, 0)));
      if (this.gestureTimer > 1.6) {
        this.activeGesture = null;
        this.leftArm.hand.setPose('power', 0.25);
        this.rightArm.hand.setPose('power', 0.25);
      }
    }

    const armK = 1 - Math.exp(-7.5 * dt);
    this.leftArm.wristTarget.lerp(desiredL, armK);
    this.rightArm.wristTarget.lerp(desiredR, armK);
    this.leftArm.wristOrientTarget.slerp(orientL, armK);
    this.rightArm.wristOrientTarget.slerp(orientR, armK);

    this.leftArm.solve(dt);
    this.rightArm.solve(dt);
  }

  private updateVrm(
    dt: number,
    blinkAmount: number,
    mouthOpen: number,
    nodOffset: number
  ): void {
    const vrm = this.vrm!;
    this.vrmLookTarget.position.copy(this.lookTargetWorld);

    vrm.expressionManager?.setValue('blink', blinkAmount);
    vrm.expressionManager?.setValue('aa', mouthOpen);

    const head = vrm.humanoid?.getNormalizedBoneNode('head');
    if (head) {
      head.rotation.set(this.currentPitch + nodOffset, this.currentYaw, 0);
    }

    if (this.activeGesture === 'wave') {
      this.gestureTimer += dt;
      const lUpper = vrm.humanoid?.getNormalizedBoneNode('leftUpperArm');
      const lLower = vrm.humanoid?.getNormalizedBoneNode('leftLowerArm');
      if (lUpper) lUpper.rotation.set(0.15, 0, -0.5 + Math.sin(this.gestureTimer * 8) * 0.14);
      if (lLower) lLower.rotation.set(0, 0, -1.6);
      if (this.gestureTimer > 1.4) {
        this.activeGesture = null;
        this.applyVrmCrossedArms();
      }
    } else if (this.activeGesture === 'point') {
      this.gestureTimer += dt;
      const lUpper = vrm.humanoid?.getNormalizedBoneNode('leftUpperArm');
      const lLower = vrm.humanoid?.getNormalizedBoneNode('leftLowerArm');
      if (lUpper) lUpper.rotation.set(0.65, 0.2, -0.8);
      if (lLower) lLower.rotation.set(0.2, 0, -0.15);
      if (this.gestureTimer > 2.1) {
        this.activeGesture = null;
        this.applyVrmCrossedArms();
      }
    } else if (this.activeGesture === 'clap') {
      this.gestureTimer += dt;
      const lUpper = vrm.humanoid?.getNormalizedBoneNode('leftUpperArm');
      const rUpper = vrm.humanoid?.getNormalizedBoneNode('rightUpperArm');
      const osc = Math.abs(Math.sin(this.gestureTimer * 10)) * 0.12;
      if (lUpper) lUpper.rotation.set(0.55, 0.45 - osc, -0.9);
      if (rUpper) rUpper.rotation.set(0.55, -0.45 + osc, 0.9);
      if (this.gestureTimer > 1.6) {
        this.activeGesture = null;
        this.applyVrmCrossedArms();
      }
    } else {
      this.applyVrmCrossedArms();
    }

    vrm.update(dt);
  }

  private applyVrmCrossedArms(): void {
    const h = this.vrm?.humanoid;
    if (!h) return;
    const lU = h.getNormalizedBoneNode('leftUpperArm');
    const lL = h.getNormalizedBoneNode('leftLowerArm');
    const rU = h.getNormalizedBoneNode('rightUpperArm');
    const rL = h.getNormalizedBoneNode('rightLowerArm');
    if (lU) lU.rotation.set(0.32, 0.18, -1.05);
    if (lL) lL.rotation.set(0, 1.35, -0.18);
    if (rU) rU.rotation.set(0.36, -0.22, 1.05);
    if (rL) rL.rotation.set(0, -1.35, 0.18);
  }
}
