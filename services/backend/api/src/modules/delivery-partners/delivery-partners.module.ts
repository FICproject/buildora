import { Module } from '@nestjs/common';
import { CompanyAdminDeliveryPartnersController } from './controllers/company-admin-delivery-partners.controller';
import { DeliveryPartnerAuthController } from './controllers/delivery-partner-auth.controller';
import { DeliveryPartnerDashboardController } from './controllers/delivery-partner-dashboard.controller';
import { DeliveryPartnerEarningsController } from './controllers/delivery-partner-earnings.controller';
import { DeliveryPartnerKycController } from './controllers/delivery-partner-kyc.controller';
import { DeliveryPartnerLocationController } from './controllers/delivery-partner-location.controller';
import { DeliveryPartnerProfileController } from './controllers/delivery-partner-profile.controller';
import { DeliveryPartnerSupportController } from './controllers/delivery-partner-support.controller';

@Module({
  controllers: [
    DeliveryPartnerAuthController,
    DeliveryPartnerKycController,
    DeliveryPartnerDashboardController,
    DeliveryPartnerEarningsController,
    DeliveryPartnerLocationController,
    DeliveryPartnerProfileController,
    DeliveryPartnerSupportController,
    CompanyAdminDeliveryPartnersController
  ]
})
export class DeliveryPartnersModule {}
