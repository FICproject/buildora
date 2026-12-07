import { Logger } from '@nestjs/common';
import mongoose, { Model, Schema } from 'mongoose';

const PlatformProductSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    tenantId: { type: String, index: true },
    isActive: { type: Boolean, index: true },
    approvalStatus: { type: String, index: true },
    childCategoryId: { type: String, index: true },
  },
  { collection: 'platform_products', strict: false }
);
PlatformProductSchema.index({ tenantId: 1, isActive: 1, approvalStatus: 1 });
PlatformProductSchema.index({ tenantId: 1, childCategoryId: 1, isActive: 1 });
const PlatformOrderSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, orderNumber: { type: String, index: true } },
  { collection: 'platform_orders', strict: false }
);
const PlatformPaymentSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    tenantId: { type: String, index: true },
    customerId: { type: String, index: true },
    orderId: { type: String, index: true },
    orderNumber: { type: String, index: true },
    razorpayOrderId: { type: String, index: true, sparse: true },
    razorpayPaymentId: { type: String, index: true, sparse: true },
    paymentMethod: { type: String, index: true },
    status: { type: String, index: true },
  },
  { collection: 'platform_payments', strict: false }
);
const PlatformReturnSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, orderId: { type: String, index: true } },
  { collection: 'platform_returns', strict: false }
);
const PlatformNotificationSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    recipientRole: { type: String, index: true },
    recipientId: { type: String, index: true },
    tenantId: { type: String, index: true },
  },
  { collection: 'platform_notifications', strict: false }
);
const PlatformNotificationPrefSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true } },
  { collection: 'platform_notification_prefs', strict: false }
);
const PlatformDeviceTokenSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    token: { type: String, required: true, index: true },
    recipientRole: { type: String, index: true },
    recipientId: { type: String, index: true },
    tenantId: { type: String, index: true },
  },
  { collection: 'platform_device_tokens', strict: false }
);
const PlatformSupportTicketSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true } },
  { collection: 'platform_support_tickets', strict: false }
);
PlatformSupportTicketSchema.index({ tenantId: 1, sourceType: 1, status: 1, updatedAt: -1 });
PlatformSupportTicketSchema.index({ customerId: 1, updatedAt: -1 });
PlatformSupportTicketSchema.index({ vendorId: 1, updatedAt: -1 });
const PlatformSupportCategorySchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    tenantId: { type: String, index: true },
    sourceType: { type: String, index: true },
  },
  { collection: 'platform_support_categories', strict: false }
);
const PlatformSupportSlaConfigSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    tenantId: { type: String, index: true },
  },
  { collection: 'platform_support_sla_configs', strict: false }
);
const PlatformReviewSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, productId: { type: String, index: true } },
  { collection: 'platform_reviews', strict: false }
);
const PlatformSettlementSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, vendorId: { type: String, index: true } },
  { collection: 'platform_settlements', strict: false }
);
const PlatformStockMovementSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    productId: { type: String, index: true },
    warehouseId: { type: String, index: true },
    vendorId: { type: String, index: true },
    createdAt: { type: String, index: true },
  },
  { collection: 'platform_stock_movements', strict: false }
);
const PlatformWarehouseSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    code: { type: String, index: true },
    tenantId: { type: String, index: true },
    vendorId: { type: String, index: true },
    assignedVendorIds: [{ type: String, index: true }],
  },
  { collection: 'platform_warehouses', strict: false }
);
const PlatformWalletTxnSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, customerId: { type: String, index: true } },
  { collection: 'platform_wallet_txns', strict: false }
);
const PlatformRewardCreditSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    tenantId: { type: String, index: true },
    customerId: { type: String, index: true },
    orderId: { type: String, index: true },
    orderNumber: { type: String, index: true },
    vendorOrderId: { type: String, index: true },
    status: { type: String, index: true },
    creditEligibleAt: { type: String, index: true },
  },
  { collection: 'platform_reward_credits', strict: false }
);
PlatformRewardCreditSchema.index({ status: 1, creditEligibleAt: 1 });
PlatformRewardCreditSchema.index({ customerId: 1, status: 1 });
PlatformRewardCreditSchema.index({ orderNumber: 1, vendorOrderId: 1 });
const PlatformCustomerCartSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, customerId: { type: String, index: true } },
  { collection: 'platform_customer_carts', strict: false }
);
const PlatformCustomerWishlistSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, customerId: { type: String, index: true } },
  { collection: 'platform_customer_wishlists', strict: false }
);
const PlatformCustomerAddressSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, customerId: { type: String, index: true } },
  { collection: 'platform_customer_addresses', strict: false }
);
const MainCategorySchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, slug: { type: String, index: true }, tenantId: { type: String, index: true } },
  { collection: 'main_categories', strict: false }
);
MainCategorySchema.index({ tenantId: 1, isActive: 1, sortOrder: 1 });
const ChildCategorySchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, mainCategoryId: { type: String, index: true }, slug: { type: String, index: true }, tenantId: { type: String, index: true } },
  { collection: 'child_categories', strict: false }
);
ChildCategorySchema.index({ tenantId: 1, mainCategoryId: 1, isActive: 1, sortOrder: 1 });
const ProductTypeSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, mainCategoryId: { type: String, index: true }, childCategoryId: { type: String, index: true }, slug: { type: String, index: true }, tenantId: { type: String, index: true } },
  { collection: 'product_types', strict: false }
);
ProductTypeSchema.index({ tenantId: 1, childCategoryId: 1, isActive: 1, sortOrder: 1 });
const NewLaunchCollectionSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, slug: { type: String, index: true }, tenantId: { type: String, index: true } },
  { collection: 'new_launch_collections', strict: false }
);
NewLaunchCollectionSchema.index({ tenantId: 1, isActive: 1, displayOrder: 1 });
const CategoryFieldSchemaDef = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    childCategoryId: { type: String, index: true },
    childCategorySlug: { type: String, index: true },
    fieldKey: { type: String, index: true },
    tenantId: { type: String, index: true },
  },
  { collection: 'category_field_schemas', strict: false }
);
const CategoryFilterConfigSchemaDef = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    mainCategoryId: { type: String, index: true },
    childCategoryId: { type: String, index: true },
    childCategorySlug: { type: String, index: true },
    fieldKey: { type: String, index: true },
    publishedStatus: { type: String, index: true },
    tenantId: { type: String, index: true },
  },
  { collection: 'category_filter_configs', strict: false }
);
const DesktopNavItemSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    slug: { type: String, index: true },
    tenantId: { type: String, index: true },
  },
  { collection: 'desktop_navigation_items', strict: false }
);
const CatalogPublishSnapshotSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    tenantId: { type: String, index: true },
  },
  { collection: 'catalog_publish_snapshots', strict: false }
);
const CatalogBrandSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, slug: { type: String, index: true }, tenantId: { type: String, index: true } },
  { collection: 'catalog_brands', strict: false }
);
const CatalogAttributeSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, tenantId: { type: String, index: true } },
  { collection: 'catalog_attributes', strict: false }
);
const PlatformCouponSchema = new Schema(
  { code: { type: String, required: true, unique: true, index: true }, tenantId: { type: String, index: true } },
  { collection: 'platform_coupons', strict: false }
);
const PlatformPromotionSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, vendorId: { type: String, index: true }, tenantId: { type: String, index: true } },
  { collection: 'platform_promotions', strict: false }
);
const KnowledgeArticleSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, slug: { type: String, index: true }, tenantId: { type: String, index: true } },
  { collection: 'knowledge_articles', strict: false }
);
const FaqItemSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, tenantId: { type: String, index: true } },
  { collection: 'faq_items', strict: false }
);
const ServiceableZoneSchema = new Schema(
  { pincode: { type: String, required: true, index: true }, tenantId: { type: String, index: true } },
  { collection: 'serviceable_zones', strict: false }
);
const NotificationTemplateSchema = new Schema(
  { id: { type: String, required: true, unique: true, index: true }, tenantId: { type: String, index: true } },
  { collection: 'notification_templates', strict: false }
);
const DispatchAssignmentSchema = new Schema(
  { orderId: { type: String, required: true, unique: true, index: true }, tenantId: { type: String, index: true } },
  { collection: 'dispatch_assignments', strict: false }
);
const PlatformShipmentSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    orderId: { type: String, index: true },
    orderNumber: { type: String, index: true },
    vendorOrderId: { type: String, index: true },
    vendorId: { type: String, index: true },
    tenantId: { type: String, index: true },
    status: { type: String, index: true },
  },
  { collection: 'platform_shipments', strict: false }
);
const VendorInvoiceSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    invoiceNumber: { type: String, index: true },
    orderNumber: { type: String, index: true },
    vendorOrderId: { type: String, index: true },
    vendorId: { type: String, index: true },
  },
  { collection: 'vendor_invoices', strict: false }
);
const CompanySystemAlertSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    tenantId: { type: String, index: true },
    isRead: { type: Boolean, default: false },
  },
  { collection: 'company_system_alerts', strict: false }
);

export const PlatformProductModel: Model<any> =
  mongoose.models.PlatformProduct || mongoose.model('PlatformProduct', PlatformProductSchema);
export const PlatformOrderModel: Model<any> =
  mongoose.models.PlatformOrder || mongoose.model('PlatformOrder', PlatformOrderSchema);
export const PlatformPaymentModel: Model<any> =
  mongoose.models.PlatformPayment || mongoose.model('PlatformPayment', PlatformPaymentSchema);
export const PlatformReturnModel: Model<any> =
  mongoose.models.PlatformReturn || mongoose.model('PlatformReturn', PlatformReturnSchema);
export const PlatformNotificationModel: Model<any> =
  mongoose.models.PlatformNotification ||
  mongoose.model('PlatformNotification', PlatformNotificationSchema);
export const PlatformNotificationPrefModel: Model<any> =
  mongoose.models.PlatformNotificationPref ||
  mongoose.model('PlatformNotificationPref', PlatformNotificationPrefSchema);
export const PlatformDeviceTokenModel: Model<any> =
  mongoose.models.PlatformDeviceToken ||
  mongoose.model('PlatformDeviceToken', PlatformDeviceTokenSchema);
export const PlatformSupportTicketModel: Model<any> =
  mongoose.models.PlatformSupportTicket ||
  mongoose.model('PlatformSupportTicket', PlatformSupportTicketSchema);
export const PlatformSupportCategoryModel: Model<any> =
  mongoose.models.PlatformSupportCategory ||
  mongoose.model('PlatformSupportCategory', PlatformSupportCategorySchema);
export const PlatformSupportSlaConfigModel: Model<any> =
  mongoose.models.PlatformSupportSlaConfig ||
  mongoose.model('PlatformSupportSlaConfig', PlatformSupportSlaConfigSchema);
export const PlatformReviewModel: Model<any> =
  mongoose.models.PlatformReview || mongoose.model('PlatformReview', PlatformReviewSchema);
export const PlatformSettlementModel: Model<any> =
  mongoose.models.PlatformSettlement ||
  mongoose.model('PlatformSettlement', PlatformSettlementSchema);
export const PlatformStockMovementModel: Model<any> =
  mongoose.models.PlatformStockMovement ||
  mongoose.model('PlatformStockMovement', PlatformStockMovementSchema);
export const PlatformWarehouseModel: Model<any> =
  mongoose.models.PlatformWarehouse || mongoose.model('PlatformWarehouse', PlatformWarehouseSchema);
export const PlatformWalletTxnModel: Model<any> =
  mongoose.models.PlatformWalletTxn || mongoose.model('PlatformWalletTxn', PlatformWalletTxnSchema);
export const PlatformRewardCreditModel: Model<any> =
  mongoose.models.PlatformRewardCredit ||
  mongoose.model('PlatformRewardCredit', PlatformRewardCreditSchema);
export const MainCategoryModel: Model<any> =
  mongoose.models.MainCategory || mongoose.model('MainCategory', MainCategorySchema);
export const ChildCategoryModel: Model<any> =
  mongoose.models.ChildCategory || mongoose.model('ChildCategory', ChildCategorySchema);
export const ProductTypeModel: Model<any> =
  mongoose.models.ProductType || mongoose.model('ProductType', ProductTypeSchema);
export const NewLaunchCollectionModel: Model<any> =
  mongoose.models.NewLaunchCollection || mongoose.model('NewLaunchCollection', NewLaunchCollectionSchema);
export const CategoryFieldSchemaModel: Model<any> =
  mongoose.models.CategoryFieldSchema || mongoose.model('CategoryFieldSchema', CategoryFieldSchemaDef);
export const CategoryFilterConfigModel: Model<any> =
  mongoose.models.CategoryFilterConfig || mongoose.model('CategoryFilterConfig', CategoryFilterConfigSchemaDef);
export const DesktopNavItemModel: Model<any> =
  mongoose.models.DesktopNavItem || mongoose.model('DesktopNavItem', DesktopNavItemSchema);
export const CatalogPublishSnapshotModel: Model<any> =
  mongoose.models.CatalogPublishSnapshot || mongoose.model('CatalogPublishSnapshot', CatalogPublishSnapshotSchema);
export const CatalogBrandModel: Model<any> =
  mongoose.models.CatalogBrand || mongoose.model('CatalogBrand', CatalogBrandSchema);
export const CatalogAttributeModel: Model<any> =
  mongoose.models.CatalogAttribute || mongoose.model('CatalogAttribute', CatalogAttributeSchema);
export const PlatformCouponModel: Model<any> =
  mongoose.models.PlatformCoupon || mongoose.model('PlatformCoupon', PlatformCouponSchema);
export const PlatformPromotionModel: Model<any> =
  mongoose.models.PlatformPromotion || mongoose.model('PlatformPromotion', PlatformPromotionSchema);
export const KnowledgeArticleModel: Model<any> =
  mongoose.models.KnowledgeArticle || mongoose.model('KnowledgeArticle', KnowledgeArticleSchema);
export const FaqModel: Model<any> =
  mongoose.models.FaqItem || mongoose.model('FaqItem', FaqItemSchema);
export const ServiceableZoneModel: Model<any> =
  mongoose.models.ServiceableZone || mongoose.model('ServiceableZone', ServiceableZoneSchema);
export const NotificationTemplateModel: Model<any> =
  mongoose.models.NotificationTemplate || mongoose.model('NotificationTemplate', NotificationTemplateSchema);
export const DispatchAssignmentModel: Model<any> =
  mongoose.models.DispatchAssignment || mongoose.model('DispatchAssignment', DispatchAssignmentSchema);
export const PlatformShipmentModel: Model<any> =
  mongoose.models.PlatformShipment || mongoose.model('PlatformShipment', PlatformShipmentSchema);
export const VendorInvoiceModel: Model<any> =
  mongoose.models.VendorInvoice || mongoose.model('VendorInvoice', VendorInvoiceSchema);
export const CompanySystemAlertModel: Model<any> =
  mongoose.models.CompanySystemAlert || mongoose.model('CompanySystemAlert', CompanySystemAlertSchema);
export const PlatformCustomerCartModel: Model<any> =
  mongoose.models.PlatformCustomerCart || mongoose.model('PlatformCustomerCart', PlatformCustomerCartSchema);
const MembershipPlanSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    code: { type: String, required: true, index: true },
    tenantId: { type: String, index: true },
  },
  { collection: 'membership_plans', strict: false }
);
const CustomerMembershipSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    customerId: { type: String, required: true, index: true },
    tenantId: { type: String, index: true },
    planCode: { type: String, index: true },
    status: { type: String, index: true },
  },
  { collection: 'customer_memberships', strict: false }
);
const MembershipTransactionSchema = new Schema(
  {
    id: { type: String, required: true, unique: true, index: true },
    customerId: { type: String, required: true, index: true },
    tenantId: { type: String, index: true },
    razorpayOrderId: { type: String, index: true },
    razorpayPaymentId: { type: String, index: true },
  },
  { collection: 'membership_transactions', strict: false }
);

export const MembershipPlanModel: Model<any> =
  mongoose.models.MembershipPlan || mongoose.model('MembershipPlan', MembershipPlanSchema);
export const CustomerMembershipModel: Model<any> =
  mongoose.models.CustomerMembership ||
  mongoose.model('CustomerMembership', CustomerMembershipSchema);
export const MembershipTransactionModel: Model<any> =
  mongoose.models.MembershipTransaction ||
  mongoose.model('MembershipTransaction', MembershipTransactionSchema);
export const PlatformCustomerWishlistModel: Model<any> =
  mongoose.models.PlatformCustomerWishlist || mongoose.model('PlatformCustomerWishlist', PlatformCustomerWishlistSchema);
export const PlatformCustomerAddressModel: Model<any> =
  mongoose.models.PlatformCustomerAddress || mongoose.model('PlatformCustomerAddress', PlatformCustomerAddressSchema);

class PlatformPersistenceService {
  private readonly logger = new Logger(PlatformPersistenceService.name);

  isDbConnected(): boolean {
    return mongoose.connection.readyState === 1;
  }

  async upsert(
    model: Model<any>,
    record: any,
    idField = 'id',
    options: { throwOnError?: boolean; retries?: number } = {}
  ): Promise<void> {
    if (!this.isDbConnected() || !record || !record[idField]) return;
    const maxAttempts = Math.max(1, (options.retries ?? 2) + 1);
    const clean = { ...record };
    delete clean._id;
    delete clean.__v;
    let lastErr: any;
    for (let attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        await model
          .findOneAndUpdate({ [idField]: record[idField] }, { $set: clean }, { upsert: true, new: true })
          .exec();
        return;
      } catch (err: any) {
        lastErr = err;
        this.logger.warn(`MongoDB upsert attempt ${attempt}/${maxAttempts} failed (${model.modelName}): ${err.message}`);
        if (attempt < maxAttempts) {
          await new Promise((r) => setTimeout(r, 150 * attempt));
        }
      }
    }
    if (options.throwOnError) {
      throw new Error(`Database save failed for ${model.modelName}: ${lastErr?.message || 'Unknown error'}`);
    }
  }

  async remove(
    model: Model<any>,
    idValue: string,
    idField = 'id',
    options: { throwOnError?: boolean; retries?: number } = {}
  ): Promise<void> {
    if (!this.isDbConnected() || !idValue) return;
    const maxAttempts = Math.max(1, (options.retries ?? 2) + 1);
    let lastErr: any;
    for (let attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        await model.deleteOne({ [idField]: idValue }).exec();
        return;
      } catch (err: any) {
        lastErr = err;
        this.logger.warn(`MongoDB remove attempt ${attempt}/${maxAttempts} failed (${model.modelName}): ${err.message}`);
        if (attempt < maxAttempts) {
          await new Promise((r) => setTimeout(r, 150 * attempt));
        }
      }
    }
    if (options.throwOnError) {
      throw new Error(`Database delete failed for ${model.modelName}: ${lastErr?.message || 'Unknown error'}`);
    }
  }

  async loadAll<T>(model: Model<any>): Promise<T[]> {
    if (!this.isDbConnected()) return [];
    try {
      const docs = await model.find({}).lean().exec();
      return docs.map((d: any) => {
        const clean = { ...d };
        delete clean._id;
        delete clean.__v;
        return clean as T;
      });
    } catch (err: any) {
      this.logger.warn(`MongoDB loadAll failed (${model.modelName}): ${err.message}`);
      return [];
    }
  }
}

export const platformPersistenceService = new PlatformPersistenceService();
