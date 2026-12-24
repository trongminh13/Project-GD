import { describe, expect, it } from 'vitest';
import { ORIGINAL_SAMPLES } from '../src/core/chemistry-data';
import { ChemistryStateMachine } from '../src/core/state-machine';

describe('6-sample table & two-hand NV1-2 requirements', () => {
  it('defines NaOH pH in [12, 13] and soda light pink (#f9a8d4)', () => {
    const base = ORIGINAL_SAMPLES.find((s) => s.id === 'base')!;
    const soda = ORIGINAL_SAMPLES.find((s) => s.id === 'soda')!;
    expect(base.ph).toBeGreaterThanOrEqual(12);
    expect(base.ph).toBeLessThanOrEqual(13);
    expect(soda.color.toLowerCase()).toBe('#f9a8d4');
    expect(soda.observeText.toLowerCase()).toContain('hồng nhạt');
  });

  it('tracks sample-in-beaker and resets litmus fresh on mission reset/next', () => {
    const sm = new ChemistryStateMachine(undefined, 1000);
    expect(sm.hasSampleInBeaker()).toBe(false);
    expect(sm.isLitmusFresh()).toBe(true);

    sm.select('sample', 'unknown_sample');
    sm.applyToolToSelected('litmus');
    expect(sm.isLitmusFresh()).toBe(false);

    expect(sm.pourSampleToBeaker()).toBe(true);
    expect(sm.hasSampleInBeaker()).toBe(true);

    sm.resetCurrentMission();
    expect(sm.hasSampleInBeaker()).toBe(false);
    expect(sm.isLitmusFresh()).toBe(true);

    sm.select('sample', 'unknown_sample');
    sm.applyToolToSelected('litmus');
    expect(sm.isLitmusFresh()).toBe(false);

    sm.nextMission();
    expect(sm.isLitmusFresh()).toBe(true);
    expect(sm.hasSampleInBeaker()).toBe(false);
  });

  it('computes conductivity levels for salt (high), citric (low), and water (none)', () => {
    const sm = new ChemistryStateMachine(
      [
        {
          id: 't_salt',
          kind: 'identify',
          title: 'Salt',
          goal: '',
          hint: '',
          targetId: 'salt',
          candidateIds: ['salt', 'water', 'citric'],
          requiredTools: ['conductivity'],
          maxScore: 100,
        },
        {
          id: 't_water',
          kind: 'identify',
          title: 'Water',
          goal: '',
          hint: '',
          targetId: 'water',
          candidateIds: ['salt', 'water', 'citric'],
          requiredTools: ['conductivity'],
          maxScore: 100,
        },
        {
          id: 't_citric',
          kind: 'identify',
          title: 'Citric',
          goal: '',
          hint: '',
          targetId: 'citric',
          candidateIds: ['salt', 'water', 'citric'],
          requiredTools: ['conductivity'],
          maxScore: 100,
        },
      ],
      1000
    );

    expect(sm.getConductivityLevel()).toBe('high');
    sm.nextMission();
    expect(sm.getConductivityLevel()).toBe('none');
    sm.nextMission();
    expect(sm.getConductivityLevel()).toBe('low');
  });
});
