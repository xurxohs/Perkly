import { MomentsService } from './moments.service';
import { PrismaService } from '../prisma/prisma.service';
import { EventsService } from '../events/events.service';

describe('MomentsService', () => {
  const now = new Date('2026-12-16T13:30:00Z'); // 18:30 по Ташкенту, среда
  let findAll: jest.Mock;
  let findOffers: jest.Mock;
  let service: MomentsService;

  const event = (id: string, overrides: Record<string, unknown> = {}) => ({
    id,
    title: `Event ${id}`,
    category: 'Party',
    description: 'desc',
    date: new Date('2026-12-16T00:00:00Z'),
    startTime: '19:00',
    location: 'Venue',
    address: 'Street 1',
    latitude: null,
    longitude: null,
    imageUrl: 'https://perkly.uz/a.jpg',
    ...overrides,
  });

  beforeEach(() => {
    findAll = jest.fn().mockResolvedValue({
      data: [
        event('live', {
          startTime: '18:00',
          endTime: '20:00',
          latitude: 41.3111,
          longitude: 69.2797,
        }),
        event('soon', { startTime: '19:00' }),
        event('tomorrow', { date: new Date('2026-12-17T00:00:00Z') }),
        event('far', { startTime: '18:00', latitude: 41.0, longitude: 70.5 }),
        event('over', { startTime: '10:00', endTime: '12:00' }),
      ],
      total: 5,
    });
    findOffers = jest.fn().mockResolvedValue([
      {
        id: 'offer-1',
        title: 'Кофе −30%',
        description: 'Скидка',
        category: 'RESTAURANTS',
        imageUrl: null,
        thumbnailUrl: 'https://perkly.uz/t.jpg',
        createdAt: new Date('2026-12-10T00:00:00Z'),
        expiresAt: null,
        discountPercent: 30,
        isFlashDrop: false,
        latitude: 41.312,
        longitude: 69.28,
        company: { brandName: 'Coffee' },
      },
    ]);
    service = new MomentsService(
      { offer: { findMany: findOffers } } as unknown as PrismaService,
      { findAll } as unknown as EventsService,
    );
  });

  it('returns live moments first, then upcoming, and drops finished ones', async () => {
    const result = await service.list({ window: 'now', take: 50 }, now);
    const ids = result.data.map((moment) => moment.id);
    expect(ids).not.toContain('event:over');
    expect(ids).not.toContain('event:tomorrow');
    expect(ids.slice(-1)).toEqual(['event:soon']);
    expect(
      result.data
        .filter((moment) => moment.isLive)
        .map((m) => m.id)
        .sort(),
    ).toEqual(['deal:offer-1', 'event:far', 'event:live']);
  });

  it('filters by radius but keeps moments without coordinates', async () => {
    const result = await service.list(
      { window: 'now', lat: 41.3111, lng: 69.2797, radiusKm: 5, take: 50 },
      now,
    );
    const ids = result.data.map((moment) => moment.id);
    expect(ids).toContain('event:live');
    expect(ids).toContain('event:soon');
    expect(ids).not.toContain('event:far');
    const deal = result.data.find((moment) => moment.kind === 'deal');
    expect(deal?.distanceMeters).toBeGreaterThan(0);
    expect(deal?.priceText).toBe('−30%');
  });

  it('respects kind and category filters', async () => {
    const deals = await service.list(
      { window: 'today', kinds: ['deal'], take: 50 },
      now,
    );
    expect(findAll).not.toHaveBeenCalled();
    expect(deals.data.map((m) => m.kind)).toEqual(['deal']);

    const parties = await service.list(
      { window: 'today', categories: ['party'], take: 50 },
      now,
    );
    expect(parties.data.every((m) => m.category === 'Party')).toBe(true);
  });
});
