import type * as THREE from 'three';
import {
  buildAxle,
  buildBasePlate,
  buildBracket,
  buildGear,
  buildMotor,
  buildScrewdriver,
  buildWheel,
  buildWrench,
} from './builders/mechanic-builders';

export const MECHANIC_BUILDERS: Record<string, () => THREE.Object3D> = {
  base_plate: buildBasePlate,
  motor: buildMotor,
  bracket_1: buildBracket,
  axle: buildAxle,
  gear_small: () => buildGear(20, 0.016, false),
  gear_big: () => buildGear(40, 0.032, true),
  wheel_1: buildWheel,
  screwdriver: buildScrewdriver,
  wrench: buildWrench,
};
