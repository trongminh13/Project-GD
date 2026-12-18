import type * as THREE from 'three';
import type { KitId } from '../core/Bridge';

export type PortKind =
  | 'cell'
  | 'cell-slot'
  | 'clip'
  | 'terminal'
  | 'socket'
  | 'bulb-base'
  | 'plate-mount'
  | 'mount-foot'
  | 'bearing'
  | 'axle-mid'
  | 'axle-end'
  | 'bore';

export interface PortDef {
  id: string;
  kind: PortKind;
  pos: [number, number, number];
  normal: [number, number, number];
  up: [number, number, number];
  onlyTags?: string[];
}

export type GripPose = 'power' | 'pinch' | 'tripod';

export interface GripDef {
  point: [number, number, number];
  euler: [number, number, number];
  pose: GripPose;
}

export interface PartJsonEntry {
  id: string;
  name: string;
  shortName: string;
  kit: KitId;
  tags: string[];
  description: string;
  isTool?: boolean;
  hand?: 'left' | 'right';
  voiceKey?: string;
  subtitle?: string;
  ports: PortDef[];
  grip: GripDef;
  home: { x: number; z: number; rotY: number };
}

export interface PartDef extends PartJsonEntry {
  build: () => THREE.Object3D;
}

export interface PartRuntime {
  def: PartDef;
  root: THREE.Object3D;
  hitboxes: THREE.Object3D[];
  portNodes: Map<string, THREE.Object3D>;
  labelAnchor: THREE.Object3D;
  state: Record<string, unknown>;
}
