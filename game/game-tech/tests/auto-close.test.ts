import * as THREE from 'three';
import { describe, expect, it } from 'vitest';
import { Assembly } from '../src/assembly/assembly';
import { selectAutoCloseCandidate } from '../src/assembly/auto-close';
import type { PartRuntime } from '../src/parts/types';

function makeDummyPart(id: string, ports: PartRuntime['def']['ports']): PartRuntime {
  const root = new THREE.Group();
  const portNodes = new Map<string, THREE.Object3D>();
  for (const p of ports) {
    const n = new THREE.Object3D();
    root.add(n);
    portNodes.set(p.id, n);
  }
  return {
    def: {
      id,
      name: id,
      shortName: id,
      kit: 'circuit',
      tags: [],
      description: '',
      build: () => new THREE.Group(),
      ports,
      grip: { point: [0, 0, 0], euler: [0, 0, 0], pose: 'power' },
      home: { x: 0, z: 0, rotY: 0 },
    },
    root,
    hitboxes: [],
    portNodes,
    labelAnchor: new THREE.Object3D(),
    state: {},
  };
}

describe('Assembly chaining order', () => {
  it('connects wire_yellow to switch.t2 rather than jumping back to battery_holder.term_neg', () => {
    const holder = new Assembly(
      makeDummyPart('battery_holder', [
        { id: 'term_pos', kind: 'terminal', pos: [0, 0, 0], normal: [0, 0, 1], up: [0, 1, 0] },
        { id: 'term_neg', kind: 'terminal', pos: [0, 0, 0], normal: [0, 0, 1], up: [0, 1, 0] },
      ])
    );
    const wireRed = new Assembly(
      makeDummyPart('wire_red', [
        { id: 'end_a', kind: 'clip', pos: [0, 0, 0], normal: [-1, 0, 0], up: [0, 1, 0] },
        { id: 'end_b', kind: 'clip', pos: [0, 0, 0], normal: [1, 0, 0], up: [0, 1, 0] },
      ])
    );
    const sw = new Assembly(
      makeDummyPart('switch', [
        { id: 't1', kind: 'terminal', pos: [0, 0, 0], normal: [-1, 0, 0], up: [0, 1, 0] },
        { id: 't2', kind: 'terminal', pos: [0, 0, 0], normal: [1, 0, 0], up: [0, 1, 0] },
      ])
    );
    const wireYellow = new Assembly(
      makeDummyPart('wire_yellow', [
        { id: 'end_a', kind: 'clip', pos: [0, 0, 0], normal: [-1, 0, 0], up: [0, 1, 0] },
        { id: 'end_b', kind: 'clip', pos: [0, 0, 0], normal: [1, 0, 0], up: [0, 1, 0] },
      ])
    );

    holder.merge(wireRed, {
      a: { partId: 'battery_holder', portId: 'term_pos' },
      b: { partId: 'wire_red', portId: 'end_a' },
    });
    holder.merge(sw, {
      a: { partId: 'wire_red', portId: 'end_b' },
      b: { partId: 'switch', portId: 't1' },
    });

    const match = holder.findConnection(wireYellow);
    expect(match).not.toBeNull();
    expect(match!.a.partId).toBe('switch');
    expect(match!.a.port.id).toBe('t2');
  });
});

describe('selectAutoCloseCandidate', () => {
  it('does NOT auto-close wire_yellow onto battery_holder before a load is attached', () => {
    const parts = [
      { id: 'battery_holder' },
      { id: 'battery_aa_1' },
      { id: 'battery_aa_2' },
      { id: 'wire_red' },
      { id: 'switch' },
      { id: 'wire_yellow' },
    ];
    const links = [
      { a: { partId: 'battery_holder', portId: 'cell_1' }, b: { partId: 'battery_aa_1', portId: 'body' } },
      { a: { partId: 'battery_holder', portId: 'cell_2' }, b: { partId: 'battery_aa_2', portId: 'body' } },
      { a: { partId: 'battery_holder', portId: 'term_pos' }, b: { partId: 'wire_red', portId: 'end_a' } },
      { a: { partId: 'wire_red', portId: 'end_b' }, b: { partId: 'switch', portId: 't1' } },
      { a: { partId: 'switch', portId: 't2' }, b: { partId: 'wire_yellow', portId: 'end_a' } },
    ];
    const freeClips = [{ partId: 'wire_yellow', portId: 'end_b' }];
    const freeTerms = [{ partId: 'battery_holder', portId: 'term_neg' }];

    expect(selectAutoCloseCandidate(parts, links, freeClips, freeTerms)).toBeNull();
  });

  it('auto-closes wire_black onto battery_holder.term_neg once bulb_socket is connected', () => {
    const parts = [
      { id: 'battery_holder' },
      { id: 'wire_red' },
      { id: 'switch' },
      { id: 'wire_yellow' },
      { id: 'bulb_socket' },
      { id: 'bulb' },
      { id: 'wire_black' },
    ];
    const links = [
      { a: { partId: 'battery_holder', portId: 'term_pos' }, b: { partId: 'wire_red', portId: 'end_a' } },
      { a: { partId: 'wire_red', portId: 'end_b' }, b: { partId: 'switch', portId: 't1' } },
      { a: { partId: 'switch', portId: 't2' }, b: { partId: 'wire_yellow', portId: 'end_a' } },
      { a: { partId: 'wire_yellow', portId: 'end_b' }, b: { partId: 'bulb_socket', portId: 't1' } },
      { a: { partId: 'bulb_socket', portId: 'socket' }, b: { partId: 'bulb', portId: 'base' } },
      { a: { partId: 'bulb_socket', portId: 't2' }, b: { partId: 'wire_black', portId: 'end_a' } },
    ];
    const freeClips = [{ partId: 'wire_black', portId: 'end_b' }];
    const freeTerms = [{ partId: 'battery_holder', portId: 'term_neg' }];

    expect(selectAutoCloseCandidate(parts, links, freeClips, freeTerms)).toEqual({
      clip: { partId: 'wire_black', portId: 'end_b' },
      term: { partId: 'battery_holder', portId: 'term_neg' },
    });
  });
});
