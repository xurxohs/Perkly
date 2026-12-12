import {
  cityDayStart,
  distanceMeters,
  eventTiming,
  overlaps,
  parseMomentWindow,
  windowRange,
} from './moment-time';

// Ташкент = UTC+5. 2026-12-16 — среда, 2026-12-19 — суббота.
const at = (iso: string) => new Date(iso);

describe('moment-time', () => {
  it('builds start and end in Tashkent time from day + local clock', () => {
    const timing = eventTiming(at('2026-12-16T00:00:00Z'), '19:00', '22:30');
    expect(timing.startsAt.toISOString()).toBe('2026-12-16T14:00:00.000Z');
    expect(timing.endsAt.toISOString()).toBe('2026-12-16T17:30:00.000Z');
    expect(timing.timeKnown).toBe(true);
  });

  it('defaults to 3 hours and rolls a past-midnight end to the next day', () => {
    expect(
      eventTiming(at('2026-12-16T00:00:00Z'), '20:00').endsAt.toISOString(),
    ).toBe('2026-12-16T18:00:00.000Z');
    expect(
      eventTiming(
        at('2026-12-16T00:00:00Z'),
        '23:00',
        '04:00',
      ).endsAt.toISOString(),
    ).toBe('2026-12-16T23:00:00.000Z');
  });

  it('treats an unknown time as the whole local day', () => {
    const timing = eventTiming(at('2026-12-16T00:00:00Z'), '00:00');
    expect(timing.timeKnown).toBe(false);
    expect(timing.startsAt.toISOString()).toBe('2026-12-15T19:00:00.000Z');
    expect(timing.endsAt.toISOString()).toBe('2026-12-16T19:00:00.000Z');
  });

  it('finds the local day start', () => {
    // 01:00 по Ташкенту 17-го = 20:00 UTC 16-го.
    expect(cityDayStart(at('2026-12-16T20:00:00Z')).toISOString()).toBe(
      '2026-12-16T19:00:00.000Z',
    );
  });

  it('computes windows', () => {
    const wednesdayNoon = at('2026-12-16T07:00:00Z'); // 12:00 local
    expect(windowRange('now', wednesdayNoon).to.toISOString()).toBe(
      '2026-12-16T10:00:00.000Z',
    );
    expect(windowRange('today', wednesdayNoon).to.toISOString()).toBe(
      '2026-12-16T19:00:00.000Z',
    );
    const tonight = windowRange('tonight', wednesdayNoon);
    expect(tonight.from.toISOString()).toBe('2026-12-16T13:00:00.000Z');
    expect(tonight.to.toISOString()).toBe('2026-12-17T00:00:00.000Z');
    const weekend = windowRange('weekend', wednesdayNoon);
    expect(weekend.from.toISOString()).toBe('2026-12-18T19:00:00.000Z');
    expect(weekend.to.toISOString()).toBe('2026-12-20T19:00:00.000Z');

    const saturdayEvening = at('2026-12-19T15:00:00Z');
    expect(windowRange('weekend', saturdayEvening).from).toEqual(
      saturdayEvening,
    );
    expect(windowRange('weekend', saturdayEvening).to.toISOString()).toBe(
      '2026-12-20T19:00:00.000Z',
    );

    // 02:00 по Ташкенту — ещё «вечер» прошлого дня.
    const lateNight = at('2026-12-16T21:00:00Z');
    expect(windowRange('tonight', lateNight).to.toISOString()).toBe(
      '2026-12-17T00:00:00.000Z',
    );
  });

  it('matches only moments that overlap the window and are not over', () => {
    const now = at('2026-12-16T07:00:00Z');
    const range = windowRange('now', now);
    const live = {
      startsAt: at('2026-12-16T06:00:00Z'),
      endsAt: at('2026-12-16T08:00:00Z'),
    };
    const soon = {
      startsAt: at('2026-12-16T09:00:00Z'),
      endsAt: at('2026-12-16T11:00:00Z'),
    };
    const later = {
      startsAt: at('2026-12-16T14:00:00Z'),
      endsAt: at('2026-12-16T17:00:00Z'),
    };
    const over = {
      startsAt: at('2026-12-16T03:00:00Z'),
      endsAt: at('2026-12-16T06:00:00Z'),
    };
    expect(overlaps(live, range, now)).toBe(true);
    expect(overlaps(soon, range, now)).toBe(true);
    expect(overlaps(later, range, now)).toBe(false);
    expect(overlaps(over, range, now)).toBe(false);
  });

  it('falls back to the now window and measures distance', () => {
    expect(parseMomentWindow('weekend')).toBe('weekend');
    expect(parseMomentWindow('soon')).toBe('now');
    // Амир Темур сквер → Chorsu, около 3.4 км.
    const meters = distanceMeters(41.3111, 69.2797, 41.3264, 69.2353);
    expect(meters).toBeGreaterThan(3500);
    expect(meters).toBeLessThan(4200);
  });
});
