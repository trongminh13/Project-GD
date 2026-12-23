import type * as THREE from 'three';
import {
  buildAlligatorWire,
  buildBatteryAA,
  buildBatteryHolder,
  buildBulb,
  buildBulbSocket,
  buildLedModule,
  buildMultimeter,
  buildPliers,
  buildSwitch,
} from './builders/circuit-builders';

export const CIRCUIT_BUILDERS: Record<string, () => THREE.Object3D> = {
  battery_holder: buildBatteryHolder,
  battery_aa_1: buildBatteryAA,
  battery_aa_2: buildBatteryAA,
  wire_red: () => buildAlligatorWire('red'),
  wire_yellow: () => buildAlligatorWire('yellow'),
  wire_black: () => buildAlligatorWire('black'),
  switch: buildSwitch,
  bulb_socket: buildBulbSocket,
  bulb: buildBulb,
  led_module: buildLedModule,
  multimeter: buildMultimeter,
  pliers: buildPliers,
};
