import { describe, expect, it } from 'vitest';
import { getAllPartDefs, getKitDefs } from '../src/parts/registry';

describe('parts.config.json registry', () => {
  it('loads all circuit and mechanic parts with unique IDs and valid metadata', () => {
    const all = getAllPartDefs();
    expect(all.length).toBeGreaterThanOrEqual(21);

    const ids = new Set<string>();
    for (const part of all) {
      expect(ids.has(part.id)).toBe(false);
      ids.add(part.id);

      expect(part.name.trim().length).toBeGreaterThan(0);
      expect(part.shortName.trim().length).toBeGreaterThan(0);
      expect(part.description.trim().length).toBeGreaterThan(0);
      expect(['circuit', 'mechanic']).toContain(part.kit);
      expect(typeof part.build).toBe('function');
      expect(part.grip.point).toHaveLength(3);
      expect(part.grip.euler).toHaveLength(3);
      expect(['power', 'pinch', 'tripod']).toContain(part.grip.pose);
    }
  });

  it('splits kits cleanly into circuit and mechanic groups', () => {
    const circuit = getKitDefs('circuit');
    const mechanic = getKitDefs('mechanic');

    expect(circuit.some((p) => p.id === 'battery_holder')).toBe(true);
    expect(circuit.some((p) => p.id === 'multimeter')).toBe(true);
    expect(mechanic.some((p) => p.id === 'base_plate')).toBe(true);
    expect(mechanic.some((p) => p.id === 'gear_big')).toBe(true);
  });
});
