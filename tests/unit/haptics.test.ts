import { afterEach, describe, expect, it, vi } from 'vitest';
import { Haptics } from '../../src/game/haptics';

describe('optional haptics', () => {
  afterEach(() => vi.unstubAllGlobals());

  it('defaults off, persists the toggle, and emits no pulse until enabled', () => {
    const values = new Map<string, string>();
    const vibrate = vi.fn();
    vi.stubGlobal('localStorage', { getItem: (key: string) => values.get(key) ?? null, setItem: (key: string, value: string) => values.set(key, value) });
    vi.stubGlobal('navigator', { vibrate });
    const haptics = new Haptics();
    expect(haptics.isEnabled).toBe(false);
    haptics.pulse('duel', true);
    expect(vibrate).not.toHaveBeenCalled();
    haptics.toggle();
    expect(values.get('neon-outlaw-haptics')).toBe('on');
    haptics.pulse('duel', true);
    expect(vibrate).toHaveBeenCalledWith([35, 25, 55]);
  });

  it('limits pellet vibrations and gives damage priority over weapon feedback', () => {
    const vibrate = vi.fn();
    vi.stubGlobal('localStorage', { getItem: () => 'on' });
    vi.stubGlobal('navigator', { vibrate });
    vi.stubGlobal('performance', { now: () => 2000 });
    const haptics = new Haptics();
    haptics.shot('shotgun', false);
    haptics.shot('shotgun', true);
    haptics.shot('shotgun', true);
    haptics.pulse('damage', true);
    haptics.shot('carbine', true);
    expect(vibrate.mock.calls).toEqual([[24], [70]]);
  });

  it('ignores background events and rate limits pulses', () => {
    const vibrate = vi.fn();
    const values = new Map([['neon-outlaw-haptics', 'on']]);
    let time = 1000;
    vi.stubGlobal('localStorage', { getItem: (key: string) => values.get(key) ?? null, setItem: vi.fn() });
    vi.stubGlobal('navigator', { vibrate });
    vi.stubGlobal('performance', { now: () => time });
    const haptics = new Haptics();
    haptics.setForeground(false);
    haptics.pulse('damage', true);
    expect(vibrate).toHaveBeenCalledWith(0);
    expect(vibrate).toHaveBeenCalledTimes(1);
    haptics.setForeground(true);
    haptics.pulse('damage', true);
    time += 100;
    haptics.pulse('duel', true);
    expect(vibrate).toHaveBeenCalledTimes(2);
    expect(vibrate).toHaveBeenLastCalledWith(70);
  });
});
