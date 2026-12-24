import * as THREE from 'three';
import {
  FirstPersonRig as SharedFirstPersonRig,
  getGrabEuler,
  INSPECT_EULER,
  type FirstPersonRigOptions,
} from '../../../shared/three-kit/player/first-person-rig';
import type { TweenManager } from '../core/tween';
import { getMaterials } from '../materials/materials';

export { getGrabEuler, INSPECT_EULER };
export type { FirstPersonRigOptions };

export class FirstPersonRig extends SharedFirstPersonRig {
  constructor(
    camera: THREE.PerspectiveCamera,
    scene: THREE.Scene,
    tweens: TweenManager,
    options: FirstPersonRigOptions = {}
  ) {
    const mats = getMaterials();
    super(camera, scene, tweens, {
      ...options,
      armStyle: {
        sleeveMaterial: mats.sleeveUniform,
        skinMaterial: mats.skinPlayer,
        ...options.armStyle,
      },
    });
  }
}
