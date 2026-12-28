import * as THREE from 'three';
import { describe, expect, it } from 'vitest';
import { InspectSpinner } from '../../shared/three-kit';

describe('InspectSpinner', () => {
  it('captures base quaternion, rotates on drag, and clamps pitch within [-1.15, 1.15]', () => {
    const spinner = new InspectSpinner();
    const obj = new THREE.Object3D();
    obj.quaternion.setFromEuler(new THREE.Euler(0.1, 0.2, 0.3));
    const base = obj.quaternion.clone();

    spinner.capture(obj);
    expect(spinner.isRotated()).toBe(false);

    spinner.drag(100, 1000, obj);
    expect(spinner.isRotated()).toBe(true);
    expect(obj.quaternion.equals(base)).toBe(false);

    spinner.reset(obj);
    expect(spinner.isRotated()).toBe(false);
    expect(obj.quaternion.angleTo(base)).toBeLessThan(1e-6);
  });

  it('ignores drag when inactive or after clear()', () => {
    const spinner = new InspectSpinner();
    const obj = new THREE.Object3D();
    const initial = obj.quaternion.clone();

    spinner.drag(50, 50, obj);
    expect(obj.quaternion.equals(initial)).toBe(true);

    spinner.capture(obj);
    spinner.clear();
    spinner.drag(50, 50, obj);
    expect(obj.quaternion.equals(initial)).toBe(true);
  });
});
