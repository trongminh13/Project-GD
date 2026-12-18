import { describe, expect, it } from 'vitest';
import {
  arePortKindsCompatible,
  findConnectionInFreePorts,
  type CompatPortRef,
} from '../src/assembly/compat';

describe('compat rules', () => {
  it('checks symmetric compatibility between port kinds', () => {
    expect(arePortKindsCompatible('cell', 'cell-slot')).toBe(true);
    expect(arePortKindsCompatible('cell-slot', 'cell')).toBe(true);
    expect(arePortKindsCompatible('clip', 'terminal')).toBe(true);
    expect(arePortKindsCompatible('bulb-base', 'socket')).toBe(true);
    expect(arePortKindsCompatible('cell', 'bulb-base')).toBe(false);
  });

  it('respects onlyTags constraints and skips incompatible pairs', () => {
    const plateMount: CompatPortRef = {
      partId: 'base_plate',
      partTags: ['base'],
      port: {
        id: 'mount_motor',
        kind: 'plate-mount',
        pos: [0, 0, 0],
        normal: [0, 1, 0],
        up: [0, 0, 1],
        onlyTags: ['motor'],
      },
    };
    const bracketFoot: CompatPortRef = {
      partId: 'bracket_1',
      partTags: ['bracket'],
      port: {
        id: 'foot',
        kind: 'mount-foot',
        pos: [0, 0, 0],
        normal: [0, -1, 0],
        up: [0, 0, 1],
      },
    };
    const motorFoot: CompatPortRef = {
      partId: 'motor',
      partTags: ['motor'],
      port: {
        id: 'foot',
        kind: 'mount-foot',
        pos: [0, 0, 0],
        normal: [0, -1, 0],
        up: [0, 0, 1],
      },
    };

    expect(findConnectionInFreePorts([plateMount], [bracketFoot])).toBeNull();
    const match = findConnectionInFreePorts([plateMount], [motorFoot]);
    expect(match).not.toBeNull();
    expect(match!.looseDefault).toBe(true);
  });

  it('does not connect bulb directly to battery', () => {
    const cell: CompatPortRef = {
      partId: 'battery_aa_1',
      partTags: ['cell'],
      port: { id: 'body', kind: 'cell', pos: [0, 0, 0], normal: [0, -1, 0], up: [0, 0, 1] },
    };
    const bulb: CompatPortRef = {
      partId: 'bulb',
      partTags: ['bulb'],
      port: { id: 'base', kind: 'bulb-base', pos: [0, 0, 0], normal: [0, -1, 0], up: [0, 0, 1] },
    };
    expect(findConnectionInFreePorts([cell], [bulb])).toBeNull();
  });
});
