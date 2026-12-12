// Время «моментов» для Perkly Now: когда событие идёт, попадает ли оно в окно
// «Сейчас / Сегодня / Вечером / Выходные» и как далеко оно от пользователя.
// Даты событий хранятся как день (полночь UTC) плюс местное время "19:00",
// поэтому всё считаем в часовом поясе города. Ташкент: UTC+5 без перехода на летнее время.

export const CITY_UTC_OFFSET_HOURS = 5;
const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;

export const MOMENT_WINDOWS = ['now', 'today', 'tonight', 'weekend'] as const;
export type MomentWindow = (typeof MOMENT_WINDOWS)[number];

/** Без времени окончания считаем, что событие длится 3 часа. */
export const DEFAULT_DURATION_MS = 3 * HOUR;
/** «Сейчас» = идёт или начнётся в ближайшие 3 часа. */
export const NOW_HORIZON_MS = 3 * HOUR;

export type MomentTiming = {
  startsAt: Date;
  endsAt: Date;
  /** false, если у события не указано время начала (парсер отдаёт "00:00"). */
  timeKnown: boolean;
};

export type TimeRange = { from: Date; to: Date };

export function parseMomentWindow(value: unknown): MomentWindow {
  return typeof value === 'string' &&
    (MOMENT_WINDOWS as readonly string[]).includes(value)
    ? (value as MomentWindow)
    : 'now';
}

/** Полночь местного дня, в который попадает момент `at`. */
export function cityDayStart(at: Date): Date {
  const offset = CITY_UTC_OFFSET_HOURS * HOUR;
  const local = at.getTime() + offset;
  return new Date(Math.floor(local / DAY) * DAY - offset);
}

/** 0 = воскресенье … 6 = суббота, по местному времени. */
export function cityWeekday(at: Date): number {
  return new Date(at.getTime() + CITY_UTC_OFFSET_HOURS * HOUR).getUTCDay();
}

function parseClock(value?: string | null): number | null {
  const match = value?.match(/^\s*(\d{1,2}):(\d{2})/);
  if (!match) return null;
  const hours = Number(match[1]);
  const minutes = Number(match[2]);
  if (hours > 23 || minutes > 59) return null;
  return hours * HOUR + minutes * 60 * 1000;
}

/** Начало и конец события из даты дня и местного времени "HH:mm". */
export function eventTiming(
  date: Date,
  startTime?: string | null,
  endTime?: string | null,
): MomentTiming {
  // День берём из UTC-части даты: так её сохраняют админка, вендоры и парсер.
  const dayKey = date.toISOString().slice(0, 10);
  const localMidnight = new Date(
    Date.parse(`${dayKey}T00:00:00Z`) - CITY_UTC_OFFSET_HOURS * HOUR,
  );
  const start = parseClock(startTime);

  if (start === null || start === 0) {
    // Время неизвестно: показываем событие весь его день.
    return {
      startsAt: localMidnight,
      endsAt: new Date(localMidnight.getTime() + DAY),
      timeKnown: false,
    };
  }

  const startsAt = new Date(localMidnight.getTime() + start);
  const end = parseClock(endTime);
  let endsAt =
    end === null
      ? new Date(startsAt.getTime() + DEFAULT_DURATION_MS)
      : new Date(localMidnight.getTime() + end);
  if (endsAt <= startsAt) {
    // Вечеринка до утра: окончание на следующий день.
    endsAt = new Date(endsAt.getTime() + DAY);
  }
  return { startsAt, endsAt, timeKnown: true };
}

export function windowRange(window: MomentWindow, now: Date): TimeRange {
  const today = cityDayStart(now);
  switch (window) {
    case 'now':
      return { from: now, to: new Date(now.getTime() + NOW_HORIZON_MS) };
    case 'today':
      return { from: now, to: new Date(today.getTime() + DAY) };
    case 'tonight': {
      // 18:00–05:00. После полуночи «вечер» ещё продолжается до 05:00.
      const beforeDawn = now.getTime() < today.getTime() + 5 * HOUR;
      const eveningStart = new Date(
        today.getTime() + 18 * HOUR - (beforeDawn ? DAY : 0),
      );
      const nightEnd = new Date(eveningStart.getTime() + 11 * HOUR);
      return {
        from: eveningStart > now ? eveningStart : now,
        to: nightEnd,
      };
    }
    case 'weekend': {
      const weekday = cityWeekday(now);
      if (weekday === 6 || weekday === 0) {
        const daysToMonday = weekday === 6 ? 2 : 1;
        return {
          from: now,
          to: new Date(today.getTime() + daysToMonday * DAY),
        };
      }
      const saturday = new Date(today.getTime() + (6 - weekday) * DAY);
      return { from: saturday, to: new Date(saturday.getTime() + 2 * DAY) };
    }
  }
}

export function isLive(
  timing: Pick<MomentTiming, 'startsAt' | 'endsAt'>,
  now: Date,
) {
  return timing.startsAt <= now && now < timing.endsAt;
}

/** Момент ещё не закончился и пересекается с окном. */
export function overlaps(
  timing: Pick<MomentTiming, 'startsAt' | 'endsAt'>,
  range: TimeRange,
  now: Date,
): boolean {
  return (
    timing.endsAt > now &&
    timing.startsAt < range.to &&
    timing.endsAt > range.from
  );
}

/** Расстояние по прямой в метрах (формула гаверсинусов). */
export function distanceMeters(
  fromLat: number,
  fromLng: number,
  toLat: number,
  toLng: number,
): number {
  const radius = 6_371_000;
  const toRad = (value: number) => (value * Math.PI) / 180;
  const dLat = toRad(toLat - fromLat);
  const dLng = toRad(toLng - fromLng);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(fromLat)) * Math.cos(toRad(toLat)) * Math.sin(dLng / 2) ** 2;
  return 2 * radius * Math.asin(Math.sqrt(a));
}
