/**
 * Демо-данные для Perkly Now на ЛОКАЛЬНОЙ базе: события, вечеринки и скидки в Ташкенте,
 * разложенные по времени относительно «сейчас», чтобы заполнить все окна ленты
 * (Сейчас, Сегодня, Вечером, Выходные).
 *
 *   NODE_ENV=development ALLOW_LOCAL_SEED=true npm run now:demo
 *   NODE_ENV=development ALLOW_LOCAL_SEED=true npm run now:demo -- --remove
 *
 * Скидки создаются с isDemo=true. В ленту /moments они попадают, только если
 * backend запущен с MOMENTS_INCLUDE_DEMO=true. Повторный запуск обновляет записи.
 */
import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();
const IMAGE_BASE = 'https://perkly.uz/demo-events';
const CITY_OFFSET_MS = 5 * 60 * 60 * 1000; // Ташкент, UTC+5
const DEMO_PREFIX = '00000000-0000-4000-9000-';
const demoId = (n: number) =>
  `${DEMO_PREFIX}${n.toString(16).padStart(12, '0')}`;

const ORGANIZER_ID = demoId(1);

function assertLocalDatabase() {
  const url = process.env.DATABASE_URL ?? '';
  const host = (() => {
    try {
      return new URL(url).hostname;
    } catch {
      return '';
    }
  })();
  if (
    process.env.NODE_ENV !== 'development' ||
    process.env.ALLOW_LOCAL_SEED !== 'true' ||
    !['localhost', '127.0.0.1', '::1'].includes(host)
  ) {
    throw new Error(
      'Демо-данные пишутся только в локальную базу: нужны NODE_ENV=development, ALLOW_LOCAL_SEED=true и DATABASE_URL на localhost.',
    );
  }
}

/** Местная (ташкентская) дата через `days` дней, как её хранит Event.date: полночь UTC. */
function cityDay(days: number): Date {
  const local = new Date(Date.now() + CITY_OFFSET_MS + days * 86_400_000);
  return new Date(`${local.toISOString().slice(0, 10)}T00:00:00Z`);
}

/**
 * Местные день и время "HH:mm" со сдвигом от текущего момента, округлённые до 15 минут.
 * Если сдвиг переходит через полночь, день тоже сдвигается.
 */
function cityMoment(offsetMinutes: number): { day: number; startTime: string } {
  const nowLocal = Date.now() + CITY_OFFSET_MS;
  const local = new Date(nowLocal + offsetMinutes * 60_000);
  const day = Math.round(
    (Date.parse(local.toISOString().slice(0, 10)) -
      Date.parse(new Date(nowLocal).toISOString().slice(0, 10))) /
      86_400_000,
  );
  let minutes = Math.floor(local.getUTCMinutes() / 15) * 15;
  const hours = local.getUTCHours();
  if (hours === 0 && minutes === 0) {
    // "00:00" означает «время неизвестно», сдвигаем на 00:15.
    minutes = 15;
  }
  return {
    day,
    startTime: `${String(hours).padStart(2, '0')}:${String(minutes).padStart(2, '0')}`,
  };
}

function daysUntilSaturday(): number {
  const weekday = new Date(Date.now() + CITY_OFFSET_MS).getUTCDay();
  return weekday === 6 ? 0 : weekday === 0 ? 6 : 6 - weekday;
}

type DemoEvent = {
  title: string;
  category: string;
  description: string;
  day: number;
  startTime: string;
  location: string;
  address: string;
  lat: number;
  lng: number;
  image: string;
  ageLimit?: string;
};

function demoEvents(): DemoEvent[] {
  const sat = daysUntilSaturday();
  return [
    {
      title: 'Джаз на летней веранде',
      category: 'Concert',
      description: 'Живой джаз-бэнд, коктейли и вид на город. Вход свободный.',
      ...cityMoment(-60),
      location: 'Hyatt Regency Terrace',
      address: 'пр. Амира Темура, 1A',
      lat: 41.3149,
      lng: 69.2818,
      image: 'festival.png',
    },
    {
      title: 'Стендап: открытый микрофон',
      category: 'Comedy',
      description:
        'Новые комики пробуют материал. Можно записаться и выступить.',
      ...cityMoment(45),
      location: 'Stand Up Club Tashkent',
      address: 'ул. Шота Руставели, 12',
      lat: 41.2995,
      lng: 69.2701,
      image: 'comedy.png',
      ageLimit: '18+',
    },
    {
      title: 'Фуд-маркет на Бродвее',
      category: 'Food',
      description: 'Уличная еда, локальные бренды и музыка. Весь день.',
      day: 0,
      startTime: '00:00',
      location: 'Сквер Амира Темура',
      address: 'ул. Сайилгох',
      lat: 41.3111,
      lng: 69.2797,
      image: 'food.png',
    },
    {
      title: 'Techno Night: Underground',
      category: 'Party',
      description: 'Резиденты и гость из Алматы. Дресс-код: чёрный.',
      day: 0,
      startTime: '22:00',
      location: 'Bar 1991',
      address: 'ул. Мирабад, 21',
      lat: 41.2969,
      lng: 69.2763,
      image: 'party.png',
      ageLimit: '18+',
    },
    {
      title: 'Выставка современного узбекского искусства',
      category: 'Exhibition',
      description:
        '40 художников, инсталляции и видеоарт. Экскурсии каждый час.',
      ...cityMoment(150),
      location: 'Центр современного искусства',
      address: 'ул. Ахунбабаева, 6',
      lat: 41.3207,
      lng: 69.2414,
      image: 'exhibition.png',
    },
    {
      title: 'Кино под звёздами',
      category: 'Cinema',
      description:
        'Классика на большом экране под открытым небом. Пледы выдают.',
      day: 0,
      startTime: '20:30',
      location: 'Парк Magic City',
      address: 'ул. Бабура, 174',
      lat: 41.3003,
      lng: 69.2453,
      image: 'festival.png',
    },
    {
      title: 'Утренняя пробежка Tashkent Run Club',
      category: 'Sport',
      description: '5 км в спокойном темпе, потом кофе. Для любого уровня.',
      day: 1,
      startTime: '07:30',
      location: 'Парк Навруз',
      address: 'ул. Алмазар',
      lat: 41.3392,
      lng: 69.2287,
      image: 'festival.png',
    },
    {
      title: 'Фестиваль плова',
      category: 'Festival',
      description: 'Повара из всех регионов, дегустации и мастер-классы.',
      day: sat,
      startTime: '12:00',
      location: 'Центр плова',
      address: 'ул. Ираклия Тоидзе, 1',
      lat: 41.3354,
      lng: 69.2869,
      image: 'food.png',
    },
    {
      title: 'Rooftop Party: Sunset Sessions',
      category: 'Party',
      description:
        'Хаус и диско на крыше на закате. Первые 50 гостей без входа.',
      day: sat,
      startTime: '19:00',
      location: 'Sky Lounge',
      address: 'ул. Ислама Каримова, 49',
      lat: 41.3072,
      lng: 69.2694,
      image: 'party.png',
      ageLimit: '18+',
    },
    {
      title: 'Блошиный рынок и винил',
      category: 'Market',
      description: 'Винтаж, пластинки, книги и кофе от локальных обжарщиков.',
      day: sat + 1,
      startTime: '11:00',
      location: 'Голубые купола',
      address: 'ул. Мустакиллик',
      lat: 41.3123,
      lng: 69.2737,
      image: 'exhibition.png',
    },
  ];
}

type DemoDeal = {
  brand: string;
  title: string;
  description: string;
  category: string;
  discount: number;
  flash: boolean;
  hoursLeft: number;
  lat: number;
  lng: number;
  image: string;
};

const deals: DemoDeal[] = [
  {
    brand: 'Safia',
    title: 'Кофе + круассан −30%',
    description: 'Только до закрытия, в любой кофейне сети.',
    category: 'RESTAURANTS',
    discount: 30,
    flash: true,
    hoursLeft: 2,
    lat: 41.3111,
    lng: 69.2768,
    image: 'food.png',
  },
  {
    brand: 'Evos',
    title: 'Комбо на двоих −25%',
    description: 'Два бургера, картошка и напитки.',
    category: 'RESTAURANTS',
    discount: 25,
    flash: false,
    hoursLeft: 72,
    lat: 41.3046,
    lng: 69.2811,
    image: 'food.png',
  },
  {
    brand: 'Bar 1991',
    title: 'Happy hour: коктейли 1+1',
    description: 'Каждый день с 18:00 до 20:00.',
    category: 'RESTAURANTS',
    discount: 50,
    flash: true,
    hoursLeft: 4,
    lat: 41.2969,
    lng: 69.2763,
    image: 'party.png',
  },
  {
    brand: 'Befit',
    title: 'Разовое посещение −40%',
    description: 'Зал, бассейн и групповые тренировки.',
    category: 'FITNESS',
    discount: 40,
    flash: false,
    hoursLeft: 120,
    lat: 41.3265,
    lng: 69.2851,
    image: 'festival.png',
  },
];

async function remove() {
  const events = await prisma.event.deleteMany({
    where: { organizerId: ORGANIZER_ID },
  });
  const offers = await prisma.offer.deleteMany({
    where: { id: { startsWith: DEMO_PREFIX } },
  });
  await prisma.company.deleteMany({
    where: { id: { startsWith: DEMO_PREFIX } },
  });
  await prisma.user.deleteMany({ where: { id: { startsWith: DEMO_PREFIX } } });
  console.log(`Удалено: событий ${events.count}, скидок ${offers.count}.`);
}

async function seed() {
  await prisma.user.upsert({
    where: { id: ORGANIZER_ID },
    update: {},
    create: {
      id: ORGANIZER_ID,
      email: 'now-demo-organizer@perkly.local',
      displayName: 'Perkly Now Demo',
    },
  });

  const events = demoEvents();
  for (const [index, event] of events.entries()) {
    const id = demoId(0x100 + index);
    const data = {
      title: event.title,
      category: event.category,
      description: event.description,
      fullDescription: event.description,
      date: cityDay(event.day),
      startTime: event.startTime,
      ageLimit: event.ageLimit ?? '0+',
      location: event.location,
      address: event.address,
      latitude: event.lat,
      longitude: event.lng,
      imageUrl: `${IMAGE_BASE}/${event.image}`,
      organizerId: ORGANIZER_ID,
      moderationStatus: 'APPROVED',
      publishedAt: new Date(),
    };
    await prisma.event.upsert({
      where: { id },
      update: data,
      create: { id, ...data },
    });
  }

  for (const [index, deal] of deals.entries()) {
    const sellerId = demoId(0x200 + index);
    const companyId = demoId(0x300 + index);
    const offerId = demoId(0x400 + index);
    await prisma.user.upsert({
      where: { id: sellerId },
      update: {},
      create: {
        id: sellerId,
        email: `now-demo-seller-${index}@perkly.local`,
        displayName: deal.brand,
      },
    });
    await prisma.company.upsert({
      where: { id: companyId },
      update: { brandName: deal.brand },
      create: {
        id: companyId,
        ownerUserId: sellerId,
        legalName: `${deal.brand} (demo)`,
        brandName: deal.brand,
        inn: `9${String(index).padStart(8, '0')}`,
        status: 'APPROVED',
      },
    });
    const data = {
      title: deal.title,
      description: deal.description,
      category: deal.category,
      discountPercent: deal.discount,
      imageUrl: `${IMAGE_BASE}/${deal.image}`,
      hiddenData: 'demo',
      isActive: true,
      isFlashDrop: deal.flash,
      isDemo: true,
      expiresAt: new Date(Date.now() + deal.hoursLeft * 3_600_000),
      latitude: deal.lat,
      longitude: deal.lng,
      sellerId,
      companyId,
      moderationStatus: 'APPROVED',
    };
    await prisma.offer.upsert({
      where: { id: offerId },
      update: data,
      create: { id: offerId, ...data },
    });
  }

  console.log(
    `Готово: событий ${events.length}, скидок ${deals.length}. Запускайте backend с MOMENTS_INCLUDE_DEMO=true.`,
  );
}

assertLocalDatabase();
void (process.argv.includes('--remove') ? remove() : seed())
  .catch((error: unknown) => {
    console.error(error instanceof Error ? error.message : String(error));
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
