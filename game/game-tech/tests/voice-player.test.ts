import { describe, expect, it } from 'vitest';
import { computeRmsOpenness } from '../src/audio/voice-player';

describe('VoicePlayer RMS mouth openness', () => {
  it('returns 0 for silence (all 128 samples)', () => {
    const silence = new Uint8Array(128).fill(128);
    expect(computeRmsOpenness(silence)).toBe(0);
  });

  it('returns 0 for empty buffer', () => {
    expect(computeRmsOpenness(new Uint8Array(0))).toBe(0);
  });

  it('maps speech-level waveforms into (0, 1] and clamps loud peaks to 1', () => {
    const speech = new Uint8Array(128);
    for (let i = 0; i < speech.length; i++) {
      speech[i] = i % 2 === 0 ? 148 : 108; // ~0.156 amplitude
    }
    const open = computeRmsOpenness(speech);
    expect(open).toBeGreaterThan(0.4);
    expect(open).toBeLessThanOrEqual(1);

    const loud = new Uint8Array(128);
    for (let i = 0; i < loud.length; i++) {
      loud[i] = i % 2 === 0 ? 255 : 0;
    }
    expect(computeRmsOpenness(loud)).toBe(1);
  });
});
