import { describe, expect, it } from 'vitest';
import { simulateCircuit } from '../src/sim/circuit-sim';

function fullCircuitLinks() {
  return [
    { partA: 'battery_holder', portA: 'cell_1', partB: 'battery_aa_1', portB: 'body' },
    { partA: 'battery_holder', portA: 'cell_2', partB: 'battery_aa_2', portB: 'body' },
    { partA: 'battery_holder', portA: 'term_pos', partB: 'wire_red', portB: 'end_a' },
    { partA: 'wire_red', portA: 'end_b', partB: 'switch', portB: 't1' },
    { partA: 'switch', portA: 't2', partB: 'wire_yellow', portB: 'end_a' },
    { partA: 'wire_yellow', portA: 'end_b', partB: 'bulb_socket', portB: 't1' },
    { partA: 'bulb_socket', portA: 'socket', partB: 'bulb', portB: 'base' },
    { partA: 'bulb_socket', portA: 't2', partB: 'wire_black', portB: 'end_a' },
    { partA: 'wire_black', portA: 'end_b', partB: 'battery_holder', portB: 'term_neg' },
  ];
}

describe('simulateCircuit', () => {
  it('lights the bulb when complete closed circuit has 2 cells and switch is ON', () => {
    const res = simulateCircuit(
      [
        { id: 'battery_holder' },
        { id: 'battery_aa_1' },
        { id: 'battery_aa_2' },
        { id: 'wire_red' },
        { id: 'switch', state: { on: true } },
        { id: 'wire_yellow' },
        { id: 'bulb_socket' },
        { id: 'bulb' },
        { id: 'wire_black' },
      ],
      fullCircuitLinks()
    );

    expect(res.status).toBe('lit');
    expect(res.litParts).toEqual(['bulb']);
    expect(res.hasPowerSource).toBe(true);
  });

  it('stays open when switch is OFF', () => {
    const res = simulateCircuit(
      [
        { id: 'battery_holder' },
        { id: 'battery_aa_1' },
        { id: 'battery_aa_2' },
        { id: 'wire_red' },
        { id: 'switch', state: { on: false } },
        { id: 'wire_yellow' },
        { id: 'bulb_socket' },
        { id: 'bulb' },
        { id: 'wire_black' },
      ],
      fullCircuitLinks()
    );

    expect(res.status).toBe('open');
    expect(res.litParts).toEqual([]);
  });

  it('detects short circuit when pos connects directly to neg via wire', () => {
    const res = simulateCircuit(
      [
        { id: 'battery_holder' },
        { id: 'battery_aa_1' },
        { id: 'battery_aa_2' },
        { id: 'wire_red' },
      ],
      [
        { partA: 'battery_holder', portA: 'cell_1', partB: 'battery_aa_1', portB: 'body' },
        { partA: 'battery_holder', portA: 'cell_2', partB: 'battery_aa_2', portB: 'body' },
        { partA: 'battery_holder', portA: 'term_pos', partB: 'wire_red', portB: 'end_a' },
        { partA: 'wire_red', portA: 'end_b', partB: 'battery_holder', portB: 'term_neg' },
      ]
    );

    expect(res.status).toBe('short');
  });

  it('stays open when only 1 battery cell is inserted', () => {
    const links = fullCircuitLinks().filter((l) => l.portA !== 'cell_2');
    const res = simulateCircuit(
      [
        { id: 'battery_holder' },
        { id: 'battery_aa_1' },
        { id: 'wire_red' },
        { id: 'switch', state: { on: true } },
        { id: 'wire_yellow' },
        { id: 'bulb_socket' },
        { id: 'bulb' },
        { id: 'wire_black' },
      ],
      links
    );

    expect(res.hasPowerSource).toBe(false);
    expect(res.status).toBe('open');
  });
});
