import * as THREE from 'three';
import {
  Hand as SharedHand,
  type HandSide,
} from '../../../shared/three-kit/player/hand';
import { getMaterials } from '../materials/materials';

export type { HandSide };

export class Hand extends SharedHand {
  constructor(side: HandSide, skinMaterial?: THREE.Material) {
    super(side, skinMaterial ?? getMaterials().skinPlayer);
  }
}
