import { describe, expect, it } from 'vitest';
import { ORIGINAL_SAMPLES } from '../src/core/chemistry-data';
import { ChemistryStateMachine } from '../src/core/state-machine';

describe('ChemistryStateMachine', () => {
  it('preserves all 6 original samples from chemistry-mystery.html', () => {
    expect(ORIGINAL_SAMPLES.length).toBe(6);
    const formulas = ORIGINAL_SAMPLES.map((s) => s.formula);
    expect(formulas).toContain('C₆H₈O₇');
    expect(formulas).toContain('NaOH · mô phỏng');
    expect(formulas).toContain('NaCl');
    expect(formulas).toContain('H₂O');
    expect(formulas).toContain('CH₃COOH');
    expect(formulas).toContain('H₂CO₃');
  });

  it('requires selecting sample before applying lab tools', () => {
    const sm = new ChemistryStateMachine(undefined, 1000);
    const fail = sm.applyToolToSelected('litmus');
    expect(fail.accepted).toBe(false);

    sm.select('sample', 'unknown_sample');
    const ok = sm.applyToolToSelected('litmus');
    expect(ok.accepted).toBe(true);
    expect(ok.litmusColor).toBe('đỏ');
  });

  it('penalizes wrong identification and awards score on correct answer', () => {
    const sm = new ChemistryStateMachine(undefined, 1000);
    sm.select('sample', 'unknown_sample');
    sm.applyToolToSelected('litmus');
    sm.applyToolToSelected('ph');

    const wrong = sm.submitIdentification('salt');
    expect(wrong.accepted).toBe(true);
    expect(wrong.correct).toBe(false);

    const right = sm.submitIdentification('citric');
    expect(right.accepted).toBe(true);
    expect(right.correct).toBe(true);
    expect(right.outcome?.scoreEarned).toBe(85);
    expect(sm.getTotalScore()).toBe(85);
  });

  it('handles reaction pouring and burner heat requirement cleanly', () => {
    const sm = new ChemistryStateMachine(undefined, 1000);
    // Advance to m3_rx_bubbles (index 2)
    sm.nextMission();
    sm.nextMission();
    expect(sm.getCurrentMission().id).toBe('m3_rx_bubbles');

    const wrong = sm.pourReagent('cuso4');
    expect(wrong.accepted).toBe(false);
    expect(wrong.reason).toBe('wrong_reagent');

    const first = sm.pourReagent('vinegar_r');
    expect(first.accepted).toBe(true);
    expect(first.completed).toBeUndefined();

    const dup = sm.pourReagent('vinegar_r');
    expect(dup.accepted).toBe(false);
    expect(dup.reason).toBe('already_added');

    const second = sm.pourReagent('nahco3');
    expect(second.accepted).toBe(true);
    expect(second.completed?.equation).toContain('CO₂');
    expect(second.fx).toContain('bubbles');

    // Advance to m5_rx_precipitate (index 4) requiring heat
    sm.nextMission();
    sm.nextMission();
    expect(sm.getCurrentMission().id).toBe('m5_rx_precipitate');

    sm.pourReagent('cuso4');
    const bothIn = sm.pourReagent('naoh');
    expect(bothIn.needsHeat).toBe(true);
    expect(bothIn.completed).toBeUndefined();

    const heated = sm.toggleHeat();
    expect(heated.heatOn).toBe(true);
    expect(heated.completed?.equation).toContain('Cu(OH)₂');
    expect(sm.isSessionCompleted()).toBe(true);
  });

  it('prevents duplicate lesson reporting until session resets', () => {
    const sm = new ChemistryStateMachine(undefined, 1000);
    expect(sm.markLessonReported()).toBe(true);
    expect(sm.markLessonReported()).toBe(false);
    sm.resetSession(2000);
    expect(sm.markLessonReported()).toBe(true);
    expect(sm.getDurationSeconds(17000)).toBe(15);
  });

  it('derives conductivity level from ChemicalSample data for every sample', () => {
    for (const sample of ORIGINAL_SAMPLES) {
      expect(sample.conductivity).toMatch(/^(high|low|none)$/);
      const sm = new ChemistryStateMachine(
        [
          {
            id: `t_${sample.id}`,
            kind: 'identify',
            title: sample.name,
            goal: '',
            hint: '',
            targetId: sample.id,
            candidateIds: [sample.id],
            requiredTools: ['conductivity'],
            maxScore: 100,
          },
        ],
        1000
      );
      expect(sm.getConductivityLevel()).toBe(sample.conductivity);

      sm.select('sample', 'unknown_sample');
      const testRes = sm.applyToolToSelected('conductivity');
      expect(testRes.accepted).toBe(true);
      expect(testRes.conductive).toBe(sample.conductivity === 'high');
    }
  });

  it('NV5 đã có kết tủa xanh Cu(OH)₂ khi rót đủ, rồi hóa đen CuO khi bật đèn cồn với đủ 2 phương trình', () => {
    const sm = new ChemistryStateMachine(undefined, 1000);
    sm.nextMission();
    sm.nextMission();
    sm.nextMission();
    sm.nextMission();
    expect(sm.getCurrentMission().id).toBe('m5_rx_precipitate');

    expect(sm.pourReagent('cuso4').accepted).toBe(true);
    const poured = sm.pourReagent('naoh');
    expect(poured.accepted).toBe(true);
    expect(poured.needsHeat).toBe(true);
    expect(poured.completed).toBeUndefined();
    expect(poured.fx).toContain('precipitate');
    expect(poured.resultColor).toBe('#0284c7');

    const heated = sm.toggleHeat();
    expect(heated.heatOn).toBe(true);
    expect(heated.resultColor).toBe('#111827');
    expect(heated.fx).toContain('precipitate');
    expect(heated.fx).toContain('steam');
    expect(heated.completed?.equations).toEqual([
      'CuSO₄ + 2NaOH → Cu(OH)₂↓ + Na₂SO₄',
      'Cu(OH)₂ —(t°)→ CuO↓ + H₂O',
    ]);
    expect(heated.completed?.phenomenon).toContain('CuO↓');
    expect(sm.isSessionCompleted()).toBe(true);
  });

  it('distinguishes lemon juice, vinegar, and soda by pH and smell, requiring >=2 evidence', () => {
    const citric = ORIGINAL_SAMPLES.find((s) => s.id === 'citric')!;
    const vinegar = ORIGINAL_SAMPLES.find((s) => s.id === 'vinegar')!;
    const soda = ORIGINAL_SAMPLES.find((s) => s.id === 'soda')!;
    expect(citric.ph).toBe(2.2);
    expect(vinegar.ph).toBe(3.0);
    expect(soda.ph).toBe(4.2);
    expect(citric.smellText).not.toBe(vinegar.smellText);

    const sm = new ChemistryStateMachine(undefined, 1000);
    expect(sm.canShowIdentifyChoices()).toBe(false);

    const obs = sm.recordSense('observe');
    expect(obs.accepted).toBe(true);
    expect(sm.getEvidenceCount()).toBe(1);
    expect(sm.canShowIdentifyChoices()).toBe(false);

    const smell = sm.recordSense('smell');
    expect(smell.accepted).toBe(true);
    expect(sm.getEvidenceCount()).toBe(2);
    expect(sm.canShowIdentifyChoices()).toBe(true);
    expect(sm.getEvidenceLog().length).toBe(2);
  });

  it('goToMission jumps cleanly, rejects out-of-range indices, and resets previous mission state', () => {
    const sm = new ChemistryStateMachine(undefined, 1000);
    sm.recordSense('observe');
    expect(sm.getEvidenceCount()).toBe(1);

    expect(sm.goToMission(-1)).toBe(false);
    expect(sm.goToMission(99)).toBe(false);
    expect(sm.goToMission(1.5)).toBe(false);
    expect(sm.getMissionIndex()).toBe(0);

    expect(sm.goToMission(4)).toBe(true);
    expect(sm.getMissionIndex()).toBe(4);
    expect(sm.getCurrentMission().id).toBe('m5_rx_precipitate');
    expect(sm.getEvidenceCount()).toBe(0);
    expect(sm.hasSampleInBeaker()).toBe(false);
    expect(sm.isMissionCompleted()).toBe(false);
  });
});
