// Публичный API ленты моментов для Perkly Now. Вход не нужен.
import { Controller, Get, Query } from '@nestjs/common';
import { parseFiniteNumber } from '../common/pagination';
import { MomentKind, MomentsService } from './moments.service';
import { parseMomentWindow } from './moment-time';

const DEFAULT_TAKE = 50;
const MAX_TAKE = 100;
const MAX_RADIUS_KM = 100;

@Controller('moments')
export class MomentsController {
  constructor(private readonly moments: MomentsService) {}

  /**
   * GET /moments?window=now|today|tonight|weekend&lat=&lng=&radiusKm=&category=a,b&kind=event,deal&take=
   */
  @Get()
  list(
    @Query('window') window?: string,
    @Query('lat') lat?: string,
    @Query('lng') lng?: string,
    @Query('radiusKm') radiusKm?: string,
    @Query('category') category?: string,
    @Query('kind') kind?: string,
    @Query('take') take?: string,
  ) {
    const latitude = parseFiniteNumber(lat);
    const longitude = parseFiniteNumber(lng);
    const hasOrigin =
      latitude !== undefined &&
      longitude !== undefined &&
      Math.abs(latitude) <= 90 &&
      Math.abs(longitude) <= 180;
    const radius = parseFiniteNumber(radiusKm);
    const parsedTake = parseFiniteNumber(take);
    const kinds = splitList(kind).filter(
      (value): value is MomentKind => value === 'event' || value === 'deal',
    );

    return this.moments.list({
      window: parseMomentWindow(window),
      lat: hasOrigin ? latitude : undefined,
      lng: hasOrigin ? longitude : undefined,
      radiusKm:
        hasOrigin && radius !== undefined && radius > 0
          ? Math.min(radius, MAX_RADIUS_KM)
          : undefined,
      categories: splitList(category),
      kinds: kinds.length ? kinds : undefined,
      take:
        parsedTake !== undefined
          ? Math.min(Math.max(Math.floor(parsedTake), 1), MAX_TAKE)
          : DEFAULT_TAKE,
    });
  }
}

function splitList(value?: string): string[] {
  return (value ?? '')
    .split(',')
    .map((item) => item.trim())
    .filter(Boolean)
    .slice(0, 20);
}
