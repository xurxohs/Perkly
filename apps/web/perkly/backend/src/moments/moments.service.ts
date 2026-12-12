// Лента «моментов» для Perkly Now: события (свои, Topka-админка, парсер Topka)
// и активные скидки с адресом в одном формате, отфильтрованные по времени и расстоянию.
import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { EventsService } from '../events/events.service';
import {
  MomentWindow,
  cityDayStart,
  distanceMeters,
  eventTiming,
  isLive,
  overlaps,
  windowRange,
} from './moment-time';

export type MomentKind = 'event' | 'deal';

export type Moment = {
  id: string;
  kind: MomentKind;
  /** id исходной записи: события (как в /events/:id) или оффера (/offers/:id). */
  refId: string;
  title: string;
  subtitle: string | null;
  description: string;
  category: string;
  imageUrl: string | null;
  startsAt: string;
  endsAt: string;
  timeKnown: boolean;
  isLive: boolean;
  location: string | null;
  address: string | null;
  latitude: number | null;
  longitude: number | null;
  distanceMeters: number | null;
  priceText: string | null;
  discountPercent: number | null;
  ctaText: string | null;
  ctaUrl: string | null;
  isFeatured: boolean;
};

export type MomentsQuery = {
  window: MomentWindow;
  lat?: number;
  lng?: number;
  radiusKm?: number;
  categories?: string[];
  kinds?: MomentKind[];
  take: number;
};

/** Сколько записей берём из каждого источника до фильтрации по времени. */
const SOURCE_LIMIT = 100;

@Injectable()
export class MomentsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly events: EventsService,
  ) {}

  async list(query: MomentsQuery, now = new Date()) {
    const wantsEvents = !query.kinds || query.kinds.includes('event');
    const wantsDeals = !query.kinds || query.kinds.includes('deal');

    const [eventMoments, dealMoments] = await Promise.all([
      wantsEvents ? this.loadEventMoments(now) : Promise.resolve([]),
      wantsDeals ? this.loadDealMoments(now) : Promise.resolve([]),
    ]);

    const range = windowRange(query.window, now);
    const categories = query.categories?.map((value) => value.toLowerCase());
    const hasOrigin = query.lat !== undefined && query.lng !== undefined;
    const radiusMeters =
      query.radiusKm !== undefined ? query.radiusKm * 1000 : undefined;

    const filtered = [...eventMoments, ...dealMoments]
      .filter((moment) =>
        overlaps(
          {
            startsAt: new Date(moment.startsAt),
            endsAt: new Date(moment.endsAt),
          },
          range,
          now,
        ),
      )
      .filter(
        (moment) =>
          !categories?.length ||
          categories.includes(moment.category.toLowerCase()),
      )
      .map((moment) => {
        if (
          !hasOrigin ||
          moment.latitude === null ||
          moment.longitude === null
        ) {
          return moment;
        }
        return {
          ...moment,
          distanceMeters: Math.round(
            distanceMeters(
              query.lat!,
              query.lng!,
              moment.latitude,
              moment.longitude,
            ),
          ),
        };
      })
      // Моменты без координат оставляем: у событий из парсера их пока нет.
      .filter(
        (moment) =>
          radiusMeters === undefined ||
          moment.distanceMeters === null ||
          moment.distanceMeters <= radiusMeters,
      )
      .sort((left, right) => this.compare(left, right));

    return {
      window: query.window,
      generatedAt: now.toISOString(),
      total: filtered.length,
      data: filtered.slice(0, query.take),
    };
  }

  private compare(left: Moment, right: Moment): number {
    if (left.isLive !== right.isLive) return left.isLive ? -1 : 1;
    if (left.isFeatured !== right.isFeatured) return left.isFeatured ? -1 : 1;
    // Идущие сейчас: сначала те, что раньше закончатся. Будущие: те, что раньше начнутся.
    const leftTime = Date.parse(left.isLive ? left.endsAt : left.startsAt);
    const rightTime = Date.parse(right.isLive ? right.endsAt : right.startsAt);
    if (leftTime !== rightTime) return leftTime - rightTime;
    return (
      (left.distanceMeters ?? Number.MAX_SAFE_INTEGER) -
      (right.distanceMeters ?? Number.MAX_SAFE_INTEGER)
    );
  }

  private async loadEventMoments(now: Date): Promise<Moment[]> {
    const { data } = await this.events.findAll({
      skip: 0,
      take: SOURCE_LIMIT,
      where: { moderationStatus: 'APPROVED' },
    });

    return data.map((event) => {
      const timing = eventTiming(event.date, event.startTime, event.endTime);
      return {
        id: `event:${event.id}`,
        kind: 'event' as const,
        refId: event.id,
        title: event.title,
        subtitle: event.subtitle ?? null,
        description: event.description,
        category: event.category,
        imageUrl:
          event.media?.preview16x9Url ||
          event.media?.poster3x4Url ||
          event.imageUrl ||
          null,
        startsAt: timing.startsAt.toISOString(),
        endsAt: timing.endsAt.toISOString(),
        timeKnown: timing.timeKnown,
        isLive: isLive(timing, now),
        location: event.location || null,
        address: event.address || null,
        latitude: event.latitude ?? null,
        longitude: event.longitude ?? null,
        distanceMeters: null,
        priceText: event.priceText ?? null,
        discountPercent: null,
        ctaText: event.ctaText ?? null,
        ctaUrl: event.ctaUrl ?? null,
        isFeatured: Boolean(event.isFeatured),
      };
    });
  }

  /**
   * Скидки = активные одобренные офферы с координатами. Оффер «идёт» с момента создания
   * до expiresAt, а без срока считается действующим до конца сегодняшнего дня.
   */
  private async loadDealMoments(now: Date): Promise<Moment[]> {
    const offers = await this.prisma.offer.findMany({
      where: {
        isActive: true,
        // Демо-скидки (scripts/seed-now-demo.ts) видны только локально.
        ...(process.env.MOMENTS_INCLUDE_DEMO === 'true'
          ? {}
          : { isDemo: false }),
        moderationStatus: 'APPROVED',
        latitude: { not: null },
        longitude: { not: null },
        OR: [{ expiresAt: null }, { expiresAt: { gt: now } }],
      },
      include: { company: { select: { brandName: true } } },
      orderBy: [{ isFlashDrop: 'desc' }, { createdAt: 'desc' }],
      take: SOURCE_LIMIT,
    });

    const endOfToday = new Date(
      cityDayStart(now).getTime() + 24 * 60 * 60 * 1000,
    );

    return offers.map((offer) => {
      const startsAt = offer.createdAt;
      const endsAt = offer.expiresAt ?? endOfToday;
      const discount =
        offer.discountPercent && offer.discountPercent > 0
          ? offer.discountPercent
          : null;
      return {
        id: `deal:${offer.id}`,
        kind: 'deal' as const,
        refId: offer.id,
        title: offer.title,
        subtitle: offer.company?.brandName ?? null,
        description: offer.description,
        category: offer.category,
        imageUrl: offer.thumbnailUrl || offer.imageUrl || null,
        startsAt: startsAt.toISOString(),
        endsAt: endsAt.toISOString(),
        timeKnown: offer.expiresAt !== null,
        isLive: isLive({ startsAt, endsAt }, now),
        location: offer.company?.brandName ?? null,
        address: null,
        latitude: offer.latitude,
        longitude: offer.longitude,
        distanceMeters: null,
        priceText: discount ? `−${discount}%` : null,
        discountPercent: discount,
        ctaText: 'Забрать скидку',
        ctaUrl: null,
        isFeatured: offer.isFlashDrop,
      };
    });
  }
}
