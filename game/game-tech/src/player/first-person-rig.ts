import * as THREE from 'three';
import { getDefaultHandVoxelStep } from '../../../shared/three-kit/device';
import {
  FirstPersonRig as SharedFirstPersonRig,
  getGrabEuler,
  INSPECT_EULER,
  type FirstPersonRigOptions,
} from '../../../shared/three-kit/player/first-person-rig';
import { LabHandAdapter } from '../../../shared/three-kit/player/lab-hand';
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
    const handVoxelStep = getDefaultHandVoxelStep();

    super(camera, scene, tweens, {
      ...options,
      armStyle: {
        sleeveMaterial: mats.sleeveUniform,
        skinMaterial: mats.skinPlayer,
        handVariant: 'organic',
        handFactory: (side) =>
          new LabHandAdapter(side, {
            gloves: false,
            voxelStep: handVoxelStep,
            sleeveColor: 0xf0f4fa,
            includeSleeve: false,
          }),
        handSleeveColor: 0xf0f4fa,
        ...options.armStyle,
      },
    });
  }
}
