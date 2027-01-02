import { describe, expect, it } from 'bun:test';
import { render } from '@testing-library/react';
import { gameDataAtom, store } from '../../events/store';
import { AlertPane } from './AlertPane';
import { percentText } from './DamageMap';

describe('Mecha diagnostics', () => {
  for (const sealed of [true, false]) {
    it(`prioritizes pilot exposure when cabin_sealed is ${sealed}`, () => {
      const previous = store.get(gameDataAtom);
      store.set(gameDataAtom, {
        scanmod_rating: 1,
        enclosed: true,
        cabin_breach: true,
        cabin_sealed: sealed,
        parts: [{ zone: 'chest', severity: 2 }],
      });
      const pane = render(<AlertPane />);
      try {
        expect(pane.getByText('Пилот уязвим')).toBeDefined();
      } finally {
        pane.unmount();
        store.set(gameDataAtom, previous);
      }
    });
  }

  it('distinguishes the last tenth of a hull HP from zero', () => {
    expect(percentText((100 * 0.1) / 260)).toBe('<1%');
    expect(percentText(0)).toBe('0%');
    expect(percentText(50)).toBe('50%');
    expect(percentText(99.99)).toBe('>99%');
    expect(percentText(100)).toBe('100%');
  });
});
