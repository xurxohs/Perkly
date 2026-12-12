// Модуль ленты моментов для приложения Perkly Now (apps/mobile/NowApp).
// Использует события и офферы Perkly, своих таблиц не имеет.
import { Module } from '@nestjs/common';
import { PrismaModule } from '../prisma/prisma.module';
import { EventsModule } from '../events/events.module';
import { MomentsController } from './moments.controller';
import { MomentsService } from './moments.service';

@Module({
  imports: [PrismaModule, EventsModule],
  controllers: [MomentsController],
  providers: [MomentsService],
})
export class MomentsModule {}
