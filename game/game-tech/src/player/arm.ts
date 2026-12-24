import {
  Arm as SharedArm,
  type ArmStyle,
} from '../../../shared/three-kit/player/arm';
import { getMaterials } from '../materials/materials';
import type { HandSide } from './hand';

export type { ArmStyle };

export class Arm extends SharedArm {
  constructor(side: HandSide, style: ArmStyle = {}) {
    const mats = getMaterials();
    super(side, {
      ...style,
      sleeveMaterial: style.sleeveMaterial ?? mats.sleeveUniform,
      skinMaterial: style.skinMaterial ?? mats.skinPlayer,
    });
  }
}
