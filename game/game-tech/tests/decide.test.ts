import { describe, expect, it } from 'vitest';
import { decideTap } from '../src/game/decide';

describe('decideTap', () => {
  it('picks up into right hand when hands are empty', () => {
    expect(decideTap({ busy: false }, 'asm_1')).toEqual({
      action: 'grabRight',
      assemblyId: 'asm_1',
    });
  });

  it('ignores tapping an item already held in right or left hand', () => {
    expect(decideTap({ busy: false, right: 'asm_1' }, 'asm_1')).toEqual({
      action: 'none',
    });
    expect(decideTap({ busy: false, right: 'asm_1', left: 'asm_2' }, 'asm_2')).toEqual({
      action: 'none',
    });
  });

  it('picks second item with left hand to combine when right hand holds an item', () => {
    expect(decideTap({ busy: false, right: 'asm_1' }, 'asm_2')).toEqual({
      action: 'grabLeftThenCombine',
      assemblyId: 'asm_2',
    });
  });

  it('queues latest tap when busy, ignoring held items', () => {
    expect(decideTap({ busy: true, right: 'asm_1' }, 'asm_3')).toEqual({
      action: 'queue',
      assemblyId: 'asm_3',
    });
    expect(decideTap({ busy: true, right: 'asm_1' }, 'asm_1')).toEqual({
      action: 'none',
    });
  });
});
