import { describe, expect, it } from 'vitest';
import * as THREE from 'three';
import { cancelActiveAction } from '../src/core/action-cancellation';
import { isPourAngleReady, runContactSequence } from '../src/core/contact-sequence';
import { getSocketLocalPosition } from '../src/scene/grip-transform';
import { ChemistryStateMachine } from '../src/core/state-machine';

describe('chemistry contact sequence', () => {
  it('commits a test only after the tool physically reaches the sample', async () => {
    const order: string[] = [];
    const result = await runContactSequence(
      async () => { order.push('approach'); },
      async () => { order.push('contact'); return true; },
      () => { order.push('commit'); return 'tested'; }
    );

    expect(order).toEqual(['approach', 'contact', 'commit']);
    expect(result).toBe('tested');
  });

  it('does not add chemistry evidence before droplet contact and adds it after', async () => {
    const sm = new ChemistryStateMachine(undefined, 1000);
    sm.select('sample', 'unknown_sample');
    expect(sm.getEvidenceCount()).toBe(0);

    const result = await runContactSequence(
      async () => {},
      async () => true,
      () => sm.applyToolToSelected('litmus')
    );

    expect(result?.accepted).toBe(true);
    expect(sm.getEvidenceCount()).toBe(1);
  });

  it('does not record evidence when the contact animation is interrupted', async () => {
    const order: string[] = [];
    await expect(runContactSequence(
      async () => { order.push('approach'); },
      async () => { throw new Error('cancelled'); },
      () => { order.push('commit'); }
    )).rejects.toThrow('cancelled');

    expect(order).toEqual(['approach']);
  });

  it('Drop during contact invalidates the action, clears stream/audio, and skips evidence', async () => {
    const sm = new ChemistryStateMachine(undefined, 1000);
    sm.select('sample', 'unknown_sample');
    let epoch = 0;
    const cleanup: string[] = [];
    const drop = () => cancelActiveAction({
      invalidate: () => { epoch += 1; },
      clearPending: () => cleanup.push('pending'),
      stopVisuals: () => cleanup.push('visuals'),
      stopAudio: () => cleanup.push('audio'),
    });

    const result = await runContactSequence(
      async () => {},
      async () => { drop(); return true; },
      () => sm.applyToolToSelected('litmus'),
      () => epoch === 0
    );

    expect(result).toBeUndefined();
    expect(sm.getEvidenceCount()).toBe(0);
    expect(cleanup).toEqual(['pending', 'visuals', 'audio']);
  });

  it('Reset during approach invalidates the action before contact or evidence', async () => {
    const sm = new ChemistryStateMachine(undefined, 1000);
    sm.select('sample', 'unknown_sample');
    let epoch = 0;
    let contacted = false;
    const reset = () => cancelActiveAction({
      invalidate: () => { epoch += 1; },
      clearPending: () => {},
      stopVisuals: () => {},
      stopAudio: () => {},
    });

    const result = await runContactSequence(
      async () => { reset(); },
      async () => { contacted = true; return true; },
      () => sm.applyToolToSelected('litmus'),
      () => epoch === 0
    );

    expect(result).toBeUndefined();
    expect(contacted).toBe(false);
    expect(sm.getEvidenceCount()).toBe(0);
  });

  it('shows answer choices only after two distinct pieces of evidence', () => {
    const sm = new ChemistryStateMachine(undefined, 1000);
    sm.select('sample', 'unknown_sample');
    sm.recordSense('observe');
    expect(sm.getEvidenceCount()).toBe(1);
    expect(sm.canShowIdentifyChoices()).toBe(false);

    sm.applyToolToSelected('litmus');
    expect(sm.getEvidenceCount()).toBe(2);
    expect(sm.canShowIdentifyChoices()).toBe(true);
  });

  it('does not start a pour before the bottle reaches the pour angle', () => {
    expect(isPourAngleReady(0.65)).toBe(false);
    expect(isPourAngleReady(-0.89)).toBe(false);
    expect(isPourAngleReady(0.9)).toBe(true);
  });

  it('keeps the configured grip point at the socket after reparenting', () => {
    const grip = new THREE.Vector3(0.045, 0.056, 0);
    const rotation = new THREE.Quaternion().setFromEuler(new THREE.Euler(0.2, -0.5, 0.1));
    const position = getSocketLocalPosition(grip, rotation);
    const socketContact = position.clone().add(grip.clone().applyQuaternion(rotation));
    expect(socketContact.length()).toBeLessThan(1e-10);
  });
});
