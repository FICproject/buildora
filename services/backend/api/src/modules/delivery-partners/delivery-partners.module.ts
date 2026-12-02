import { Module } from '@nestjs/common';
import { CompanyAdminDeliveryPartnersController } from './controllers/company-admin-delivery-partners.controller';
import { DeliveryPartnerAuthController } from './controllers/delivery-partner-auth.controller';
import { DeliveryPartnerDashboardController } from './controllers/delivery-partner-dashboard.controller';
import { DeliveryPartnerKycController } from './controllers/delivery-partner-kyc.controller';

@Module({
  controllers: [
    DeliveryPartnerAuthController,
    DeliveryPartnerKycController,
    DeliveryPartnerDashboardController,
    CompanyAdminDeliveryPartnersController
  ]
})
export class DeliveryPartnersModule {}
