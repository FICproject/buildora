import { Module } from '@nestjs/common';
import { SubscriptionsController } from './subscriptions.controller';
import { MembershipService, membershipService } from './membership.service';

@Module({
  controllers: [SubscriptionsController],
  providers: [{ provide: MembershipService, useValue: membershipService }],
  exports: [MembershipService],
})
export class SubscriptionsModule {}
