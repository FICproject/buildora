// Shared TypeScript definitions for BUILDORA 60

export type DeliverySpeed = 'ASAP_60' | 'EXPRESS_90' | 'SCHEDULED' | 'NEXT_DAY' | 'STANDARD';

export type OrderStatus =
  | 'ORDER_PLACED'
  | 'PAYMENT_PENDING'
  | 'PAYMENT_VERIFIED'
  | 'PARTIALLY_ACCEPTED'
  | 'VENDOR_ACCEPTED'
  | 'ACCEPTED'
  | 'PREPARING'
  | 'PICKING_IN_PROGRESS'
  | 'PACKING_IN_PROGRESS'
  | 'PROCESSING'
  | 'CONFIRMED'
  | 'WAREHOUSE_ASSIGNED'
  | 'PICKING'
  | 'PACKED'
  | 'READY_FOR_PICKUP'
  | 'READY_FOR_DISPATCH'
  | 'PARTIALLY_DISPATCHED'
  | 'PICKED_UP'
  | 'DISPATCHED'
  | 'IN_TRANSIT'
  | 'OUT_FOR_DELIVERY'
  | 'PARTIALLY_DELIVERED'
  | 'DELIVERED'
  | 'COMPLETED'
  | 'CANCELLED'
  | 'RETURN_REQUESTED'
  | 'RETURNED'
  | 'REFUND_PROCESSING'
  | 'REFUNDED'
  | 'FAILED';

export type PaymentMethod =
  | 'UPI'
  | 'CARD'
  | 'NETBANKING'
  | 'WALLET'
  | 'PAY_LATER'
  | 'COD'
  | 'RAZORPAY'
  | 'RAZORPAY_UPI'
  | 'RAZORPAY_CARD'
  | 'RAZORPAY_NETBANKING';

export type PaymentStatus = 'PENDING' | 'AUTHORIZED' | 'CAPTURED' | 'PAID' | 'FAILED' | 'CANCELLED' | 'REFUNDED';

export type AddressType = 'HOME' | 'WORK' | 'CONSTRUCTION_SITE' | 'OTHER';

export type ProjectType =
  | 'NEW_HOUSE_CONSTRUCTION'
  | 'HOME_RENOVATION'
  | 'BATHROOM_RENOVATION'
  | 'KITCHEN_RENOVATION'
  | 'PAINTING'
  | 'ELECTRICAL_WORK'
  | 'PLUMBING'
  | 'FLOORING'
  | 'OTHER';

export interface Category {
  id: string;
  name: string;
  slug: string;
  icon: string;
  image: string;
  banner?: string;
  description: string;
  itemCount?: number;
  featured?: boolean;
  subcategories: Subcategory[];
}

export interface Subcategory {
  id: string;
  name: string;
  slug: string;
  categorySlug: string;
  mainCategoryId?: string;
  childCategoryId?: string;
  description?: string;
  image?: string;
  itemCount?: number;
  productCount?: number;
  sortOrder?: number;
  isActive?: boolean;
}

export interface MainCategory {
  id: string;
  tenantId?: string;
  name: string;
  slug: string;
  icon?: string;
  description: string;
  image: string;
  sortOrder: number;
  isActive: boolean;
  showInNavigation: boolean;
  childCount?: number;
  groupCount?: number;
  childCategoryCount?: number;
  productCount?: number;
  publishStatus?: 'PUBLISHED' | 'DRAFT';
  createdAt?: string;
  updatedAt?: string;
}

export interface ChildCategory {
  id: string;
  tenantId?: string;
  mainCategoryId: string;
  mainCategorySlug?: string;
  name: string;
  slug: string;
  icon?: string;
  description: string;
  image: string;
  sortOrder: number;
  isActive: boolean;
  productCount?: number;
  createdAt?: string;
  updatedAt?: string;
}

export interface ProductTypeNode {
  id: string;
  tenantId?: string;
  mainCategoryId: string;
  childCategoryId: string;
  childCategorySlug?: string;
  name: string;
  slug: string;
  sortOrder: number;
  isActive: boolean;
  productCount?: number;
  createdAt?: string;
  updatedAt?: string;
}

export interface NewLaunchCategoryMapping {
  id: string;
  displayLabel: string;
  mainCategoryId?: string;
  mainCategorySlug?: string;
  mainCategoryName?: string;
  categoryGroupId?: string;
  categoryGroupSlug?: string;
  categoryGroupName?: string;
  childCategoryId?: string;
  childCategorySlug?: string;
  childCategoryName?: string;
  mappingStatus: 'MAPPED' | 'UNMAPPED' | 'GROUP_MATCH';
  suggestedPermanentCategoryIds?: string[];
  sortOrder: number;
  isActive: boolean;
}

export interface NewLaunchCollection {
  id: string;
  tenantId: string;
  title: string;
  name?: string;
  slug: string;
  description?: string;
  image?: string;
  bannerImage?: string;
  badge?: string;
  mainCategoryId?: string;
  mainCategoryName?: string;
  categoryGroupId?: string;
  categoryGroupSlug?: string;
  categoryGroupName?: string;
  categoryMappings?: NewLaunchCategoryMapping[];
  productIds: string[];
  displayOrder: number;
  startDate?: string;
  endDate?: string;
  isActive: boolean;
  publishStatus?: 'DRAFT' | 'PUBLISHED';
  createdBy?: string;
  updatedBy?: string;
  createdAt?: string;
  updatedAt?: string;
}

export interface Brand {
  id: string;
  name: string;
  slug: string;
  logo: string;
  banner?: string;
  description: string;
  featured?: boolean;
  categories: string[]; // category slugs
  productCount?: number;
}

export interface BulkPriceTier {
  minQuantity: number;
  discountPercentage: number;
  unitPrice: number;
}

export type AttributeSelectorType = 'cards' | 'pills' | 'dropdown' | 'color_swatches' | 'radio';

export type CategoryFieldType =
  | 'text'
  | 'number'
  | 'dropdown'
  | 'multiselect'
  | 'checkbox'
  | 'textarea';

export interface CategoryFieldValidation {
  min?: number;
  max?: number;
  minLength?: number;
  maxLength?: number;
  pattern?: string;
  patternMessage?: string;
}

export interface CategoryFieldSchema {
  id: string;
  tenantId?: string;
  childCategoryId: string;
  childCategorySlug: string;
  newLaunchCollectionId?: string;
  fieldKey: string;
  label: string;
  fieldType: CategoryFieldType;
  options?: string[];
  required: boolean;
  placeholder?: string;
  helpText?: string;
  unitSuffix?: string;
  group?: string;
  validation?: CategoryFieldValidation;
  displayOrder: number;
  isActive: boolean;
  showInVendor?: boolean;
  showInCustomer?: boolean;
  selectionMode?: 'SINGLE' | 'MULTI';
  allowCustomOption?: boolean;
  productTypeId?: string;
  createdAt?: string;
  updatedAt?: string;
}

export type FilterFieldType =
  | 'CHECKBOX'
  | 'MULTISELECT'
  | 'DROPDOWN'
  | 'RANGE'
  | 'TEXT'
  | 'NUMBER'
  | 'BOOLEAN';

export type FilterSelectionMode = 'SINGLE' | 'MULTI';

export interface CategoryFilterConfiguration {
  id: string;
  tenantId?: string;
  mainCategoryId: string;
  mainCategoryName?: string;
  childCategoryId: string;
  childCategorySlug?: string;
  childCategoryName?: string;
  newLaunchCollectionId?: string;
  newLaunchCollectionSlug?: string;
  newLaunchCollectionTitle?: string;
  productTypeId?: string;
  productTypeSlug?: string;
  filterName: string;
  fieldKey: string;
  fieldType: FilterFieldType;
  options: string[];
  specKeys?: string[];
  catAttrKeys?: string[];
  isStandardField?:
    | 'category'
    | 'brand'
    | 'subcategory'
    | 'price'
    | 'packSize'
    | 'rating'
    | 'inStock'
    | 'asap';
  selectionMode: FilterSelectionMode;
  isRequired: boolean;
  showInVendor: boolean;
  showInCustomer: boolean;
  hideEmptyOptions?: boolean;
  allowCustomOption?: boolean;
  sortOrder: number;
  isActive: boolean;
  publishedStatus: 'DRAFT' | 'PUBLISHED';
  createdAt?: string;
  updatedAt?: string;
}

export type DesktopNavItemType = 'HOME' | 'MAIN_CATEGORY' | 'NEW_LAUNCHES' | 'DEALS' | 'CUSTOM_LINK';

export interface DesktopNavItem {
  id: string;
  tenantId?: string;
  label: string;
  slug: string;
  itemType: DesktopNavItemType;
  mainCategoryId?: string;
  mainCategorySlug?: string;
  childCategoryId?: string;
  productTypeId?: string;
  route: string;
  icon?: string;
  hasDropdown: boolean;
  highlight?: boolean;
  displayOrder: number;
  isVisible: boolean;
  isActive: boolean;
  createdAt?: string;
  updatedAt?: string;
}

export interface CatalogPublishMetadata {
  tenantId: string;
  hasUnpublishedChanges: boolean;
  publishedVersion: number;
  draftVersion: number;
  lastPublishedAt?: string;
  lastPublishedBy?: string;
  lastDraftSavedAt?: string;
}

export interface CategoryAttributeTemplate {
  id: string;
  categorySlug: string;
  categoryName: string;
  name: string; // e.g. "Thickness", "Size", "Colour", "Module", "Grade"
  suggestedUiType: AttributeSelectorType;
  suggestedOptions: string[];
  description?: string;
  isRequired?: boolean;
}

export interface ProductAttributeOption {
  value: string;
  label?: string;
  colorHex?: string;
  image?: string;
  priceOffset?: number;
}

export interface ProductAttribute {
  id: string;
  name: string; // e.g., "Thickness", "Size", "Colour", "Pack Size"
  uiType: AttributeSelectorType;
  options: (string | ProductAttributeOption)[];
  required?: boolean;
  defaultValue?: string;
}

export interface ProductVariant {
  id: string;
  sku: string;
  name: string;
  attributes: Record<string, string>; // e.g., { "Thickness": "6mm", "Size": "8' X 4'" }
  price: number;
  mrp: number;
  discount?: number;
  stock: number;
  inStock: boolean;
  image?: string;
  bulkPricing?: BulkPriceTier[];
  unit?: string;
  barcode?: string;
  weight?: string;
  dimensions?: string;
  warehouseId?: string;
  status?: 'ACTIVE' | 'INACTIVE';
  isAvailable?: boolean;
  rewardPointsPerUnit?: number;
  rewardPoints?: number;
}

export interface ProductFaq {
  id?: string;
  question: string;
  answer: string;
  sortOrder?: number;
}

export interface ProductImageItem {
  id: string;
  url: string;
  fileName?: string;
  mimeType?: string;
  fileSize?: number;
  width?: number;
  height?: number;
  storageProvider?: 'S3' | 'LOCAL_OBJECT_STORAGE';
  storageKey?: string;
  isPrimary?: boolean;
  sortOrder?: number;
  uploadedAt?: string;
}

export type ReturnExchangePolicyType =
  | 'RETURN_AND_EXCHANGE'
  | 'RETURN_ONLY'
  | 'EXCHANGE_ONLY'
  | 'NO_RETURN_NO_EXCHANGE';

export interface ProductReturnExchangePolicy {
  policyType: ReturnExchangePolicyType;
  returnWindowDays?: number;
  exchangeWindowDays?: number;
  returnEligibilityConditions?: string;
  exchangeEligibilityConditions?: string;
  acceptedReasons?: string[];
  productConditionRequirements?: string;
  packagingRequirements?: string;
  additionalInstructions?: string;
  platformMandatoryNote?: string;
  enforcedPlatformFloor?: boolean;
}

export interface Product {
  id: string;
  name: string;
  slug: string;
  sku: string;
  brand: string;
  brandSlug: string;
  brandId?: string;
  mainCategoryId?: string;
  mainCategorySlug?: string;
  mainCategoryName?: string;
  childCategoryId?: string;
  childCategorySlug?: string;
  childCategoryName?: string;
  productTypeId?: string;
  productTypeSlug?: string;
  productTypeName?: string;
  categoryId?: string;
  category: string;
  categorySlug: string;
  subcategoryId?: string;
  subcategory: string;
  subcategorySlug: string;
  description: string;
  descriptionHtml?: string;
  shortDescription?: string;
  highlights?: string[];
  images: string[];
  imageItems?: ProductImageItem[];
  primaryImageId?: string;
  price: number;
  mrp: number;
  discount: number;
  unit: string; // e.g. "50kg Bag", "Sheet", "Coil (90m)", "Litre", "Box"
  packSize?: string;
  gstRate: number; // e.g. 18 or 28
  rating: number;
  reviewCount: number;
  inStock: boolean;
  stockCount: number;
  moq?: number;
  warehouseId?: string;
  isBulkEligible: boolean;
  productType?: string;
  size?: string;
  bulkPricing?: BulkPriceTier[];
  attributes?: ProductAttribute[];
  variants?: ProductVariant[];
  specifications: Record<string, string>;
  categoryAttributes?: Record<string, any>;
  applications?: string[];
  installationTips?: string[];
  safetyInstructions?: string[];
  warranty?: string;
  certifications?: string[];
  faqs?: ProductFaq[];
  returnPolicy?: string;
  returnExchangePolicy?: ProductReturnExchangePolicy;
  deliverySpeedAvailable: DeliverySpeed[];
  isFeatured?: boolean;
  isBestSeller?: boolean;
  isTrending?: boolean;
  isDealOfTheDay?: boolean;
  isNewLaunch?: boolean;
  newLaunchCollectionId?: string;
  newLaunchCollectionSlug?: string;
  newLaunchCollectionTitle?: string;
  rewardPointsPerUnit?: number;
  rewardPoints?: number;
}

export interface NewLaunchCategory {
  id: string;
  name: string;
  slug: string;
  masterCategorySlug: string;
  icon: string;
  image: string;
  description: string;
  badge?: string;
}

export interface CartItem {
  productId: string;
  variantId?: string;
  categorySlug?: string;
  sku: string;
  name: string;
  slug: string;
  brand: string;
  image: string;
  unit: string;
  price: number;
  mrp: number;
  gstRate: number;
  quantity: number;
  moq?: number;
  bulkPricing?: BulkPriceTier[];
  bulkDiscountPercentage: number;
  effectiveUnitPrice: number;
  totalPrice: number;
  maxStock: number;
  rewardPointsPerUnit?: number;
  totalEstimatedRewardPoints?: number;
  selectedOptions?: Record<string, string>;
  warehouseLocation?: string;
}

export interface Coupon {
  code: string;
  title: string;
  description: string;
  discountType: 'PERCENTAGE' | 'FIXED';
  discountValue: number;
  minOrderValue: number;
  maxDiscount?: number;
  expiryDate: string;
}

export interface Address {
  id: string;
  type: AddressType;
  recipientName: string;
  mobile: string;
  alternatePhone?: string;
  building: string;
  street: string;
  area: string;
  landmark?: string;
  city: string;
  state: string;
  pincode: string;
  deliveryInstructions?: string;
  isDefault: boolean;
  isConstructionSite?: boolean;
  latitude?: number;
  longitude?: number;
  fullAddress?: string;
}

export interface CustomerProfile {
  id: string;
  name: string;
  firstName?: string;
  lastName?: string;
  phone: string;
  email?: string;
  avatarUrl?: string;
  isPhoneVerified: boolean;
  isEmailVerified: boolean;
  gstin?: string;
  businessName?: string;
  walletBalance: number;
  rewardPoints: number;
  createdAt: string;
}

export interface OrderItem {
  productId: string;
  variantId?: string;
  vendorId?: string;
  sku: string;
  name: string;
  slug: string;
  brand: string;
  image: string;
  unit: string;
  unitPrice: number;
  quantity: number;
  gstAmount: number;
  totalAmount: number;
  rewardPointsPerUnit?: number;
  totalEstimatedRewardPoints?: number;
  actualEligibleRewardPoints?: number;
}

export interface Order {
  id: string;
  orderNumber: string;
  createdAt: string;
  status: OrderStatus;
  items: OrderItem[];
  deliveryAddress: Address;
  deliveryOption: DeliverySpeed;
  estimatedDeliveryTime: string;
  actualDeliveryTime?: string;
  paymentMethod: PaymentMethod;
  paymentStatus: PaymentStatus;
  razorpayOrderId?: string;
  razorpayPaymentId?: string;
  subtotal: number;
  itemDiscount: number;
  couponDiscount: number;
  couponCode?: string;
  gstTotal: number;
  deliveryFee: number;
  handlingFee?: number;
  handlingBreakdown?: {
    type: string;
    title: string;
    amount: number;
    explanation: string;
  }[];
  unloadingFee?: number;
  unloadingOptions?: {
    required: boolean;
    floor: number;
    hasLift: boolean;
    siteInstructions?: string;
  };
  walletUsed: number;
  grandTotal: number;
  payableAmount?: number;
  estimatedRewardPoints?: number;
  creditedRewardPoints?: number;
  rewardPointsStatus?: 'NONE' | 'PENDING_DELIVERY' | 'PENDING_WAITING_PERIOD' | 'CREDITED' | 'PARTIAL' | 'REVERSED';
  rewardSummary?: OrderRewardSummary;
  isBusinessOrder: boolean;
  gstin?: string;
  companyName?: string;
  timeline: {
    status: OrderStatus;
    title: string;
    description: string;
    timestamp: string;
    completed: boolean;
  }[];
  deliveryPartner?: {
    name: string;
    phone: string;
    vehicleNumber: string;
  };
}

export interface ServiceabilityArea {
  pincode: string;
  city: string;
  state: string;
  serviceable: boolean;
  supportedSpeeds: DeliverySpeed[];
  estimatedMinutes: number;
  deliveryFee: number;
  freeDeliveryThreshold: number;
  warehouseCode: string;
}

export type WalletTransactionStatus =
  | 'CREATED'
  | 'PENDING'
  | 'SUCCESS'
  | 'COMPLETED'
  | 'FAILED'
  | 'CANCELLED'
  | 'REFUNDED';

export interface WalletTransaction {
  id: string;
  customerId?: string;
  tenantId?: string;
  referenceNumber: string;
  type: 'CREDIT' | 'DEBIT';
  amount: number;
  currency?: string;
  description: string;
  category: 'CASHBACK' | 'REFUND' | 'CHECKOUT' | 'TOPUP' | 'PROMO' | 'REWARD' | 'REVERSAL';
  status: WalletTransactionStatus;
  orderId?: string;
  rewardPoints?: number;
  rewardCreditId?: string;
  fulfillmentRef?: string;
  razorpayOrderId?: string;
  razorpayPaymentId?: string;
  paymentMethod?: string;
  paymentChannelDetails?: string;
  walletCreditRef?: string;
  failureReason?: string;
  verifiedBy?: 'CALLBACK_SIGNATURE' | 'WEBHOOK' | 'RECONCILIATION' | string;
  verifiedAt?: string;
  createdAt: string;
  updatedAt?: string;
  balanceAfter: number;
}

export interface RewardTransaction {
  id: string;
  type: 'EARNED' | 'REDEEMED' | 'EXPIRED';
  points: number;
  description: string;
  orderId?: string;
  createdAt: string;
}

export type RewardCreditStatus = 'PENDING' | 'ELIGIBLE' | 'CREDITED' | 'CANCELLED' | 'SUSPENDED';

export type CustomerOrderRewardDisplayStatus =
  | 'NONE'
  | 'PENDING'
  | 'DELIVERED_VERIFICATION_PENDING'
  | 'ELIGIBLE_FOR_CREDIT'
  | 'CREDITED'
  | 'PARTIAL'
  | 'CANCELLED_NOT_ELIGIBLE';

export interface OrderRewardItemBreakdown {
  productId: string;
  variantId?: string;
  sku?: string;
  productName: string;
  quantity: number;
  rewardPointsPerUnit: number;
  totalPoints: number;
  vendorId?: string;
}

export interface OrderRewardSummary {
  hasRewards: boolean;
  status: CustomerOrderRewardDisplayStatus;
  statusLabel: string;
  statusMessage: string;
  totalRewardPoints: number;
  creditedRewardPoints: number;
  pendingRewardPoints: number;
  blockedRewardPoints: number;
  pointValueInr: number;
  walletCreditAmountInr: number;
  waitingPeriodDays: number;
  deliveredAt?: string;
  creditEligibleAt?: string;
  creditedAt?: string;
  walletTransactionId?: string;
  reason?: string;
  items: OrderRewardItemBreakdown[];
}

export interface RewardCreditRecord {
  id: string;
  tenantId: string;
  customerId: string;
  orderId: string;
  orderNumber: string;
  vendorOrderId?: string;
  vendorId?: string;
  fulfillmentRef: string;
  items: Array<{
    productId: string;
    variantId?: string;
    sku: string;
    productName: string;
    quantity: number;
    rewardPointsPerUnit: number;
    estimatedRewardPoints: number;
  }>;
  eligibleRewardPoints: number;
  conversionRateInrPerPoint: number;
  walletCreditAmountInr: number;
  deliveredAt: string;
  creditEligibleAt: string;
  creditedAt?: string;
  cancelledAt?: string;
  status: RewardCreditStatus;
  suspensionReason?: string;
  cancellationReason?: string;
  walletTransactionId?: string;
  createdAt: string;
  updatedAt: string;
}

export interface ProjectMaterialItem {
  id: string;
  productId: string;
  productName: string;
  productSlug: string;
  brand: string;
  unit: string;
  price: number;
  estimatedQuantity: number;
  totalCost: number;
  image: string;
}

export interface Project {
  id: string;
  title: string;
  type: ProjectType;
  location: string;
  pincode: string;
  startDate: string;
  budget: number;
  notes?: string;
  materials: ProjectMaterialItem[];
  createdAt: string;
}

export interface Review {
  id: string;
  productId: string;
  authorName: string;
  rating: number;
  title: string;
  comment: string;
  isVerifiedPurchase: boolean;
  helpfulCount: number;
  images?: string[];
  createdAt: string;
}

export interface SupportTicket {
  id: string;
  ticketNumber: string;
  category: 'ORDER' | 'PRODUCT' | 'PAYMENT' | 'DELIVERY' | 'REFUND' | 'ACCOUNT' | 'OTHER';
  orderId?: string;
  priority: 'LOW' | 'MEDIUM' | 'HIGH';
  subject: string;
  description: string;
  status: 'OPEN' | 'IN_PROGRESS' | 'RESOLVED' | 'CLOSED';
  messages: {
    sender: 'CUSTOMER' | 'SUPPORT_AGENT';
    message: string;
    timestamp: string;
  }[];
  createdAt: string;
  updatedAt: string;
}

export interface KnowledgeArticle {
  id: string;
  slug: string;
  title: string;
  category: string;
  summary: string;
  content: string;
  readTimeMinutes: number;
  author: string;
  image: string;
  tags: string[];
  publishedAt: string;
}

export interface FaqItem {
  id: string;
  category: string;
  question: string;
  answer: string;
}

// ========================================================
// VENDOR PORTAL TYPES & INTERFACES (BUILDORA 60)
// ========================================================

export type BulkPricingTier = BulkPriceTier;

export type VendorAccountStatus =
  | 'DRAFT'
  | 'SUBMITTED'
  | 'UNDER_REVIEW'
  | 'RESUBMISSION_REQUIRED'
  | 'REGISTERED'
  | 'PENDING_VERIFICATION'
  | 'KYC_PENDING'
  | 'PENDING_APPROVAL'
  | 'APPROVED'
  | 'ACTIVE'
  | 'REJECTED'
  | 'SUSPENDED'
  | 'DISABLED';

export interface VendorLogoMetadata {
  url: string;
  fileName: string;
  mimeType: string;
  fileSize: number;
  uploadedAt: string;
  storageProvider?: 'S3' | 'LOCAL_OBJECT_STORAGE';
}

export type VendorRole =
  | 'VENDOR_OWNER'
  | 'VENDOR_ADMIN'
  | 'CATALOG_MANAGER'
  | 'INVENTORY_MANAGER'
  | 'ORDER_MANAGER'
  | 'FINANCE_MANAGER'
  | 'FINANCE_VIEWER'
  | 'SUPPORT_STAFF';

export interface VendorEmployee {
  id: string;
  vendorId: string;
  name: string;
  email: string;
  phone: string;
  role: VendorRole;
  status: 'ACTIVE' | 'INVITED' | 'INACTIVE';
  permissions: string[];
  invitedAt: string;
  lastLoginAt?: string;
}

export interface VendorStockMovement {
  id: string;
  productId: string;
  productName: string;
  sku: string;
  warehouseId: string;
  warehouseName: string;
  type: 'INWARD' | 'DISPATCH' | 'ADJUSTMENT' | 'RETURN' | 'TRANSFER' | 'DAMAGED';
  quantityDelta: number;
  quantityBefore: number;
  quantityAfter: number;
  reason: string;
  referenceNumber?: string;
  performedBy: string;
  createdAt: string;
}

export interface VendorReturnItem {
  productId: string;
  name: string;
  sku: string;
  quantity: number;
  price: number;
  returnReason: string;
  productCondition: 'SEALED' | 'OPENED_UNUSED' | 'DAMAGED' | 'DEFECTIVE';
  images?: string[];
}

export interface VendorReturnRequest {
  id: string;
  orderId: string;
  orderNumber: string;
  vendorId: string;
  customerId: string;
  customerName: string;
  customerPhone?: string;
  items: VendorReturnItem[];
  totalRefundAmount: number;
  status: 'REQUESTED' | 'APPROVED' | 'PICKED_UP' | 'INSPECTION_PENDING' | 'REFUNDED' | 'REJECTED';
  rejectionReason?: string;
  pickupAddress: string;
  requestedAt: string;
  resolvedAt?: string;
  restockDecision?: boolean;
}

export interface VendorPromotion {
  id: string;
  vendorId: string;
  title: string;
  description: string;
  discountType: 'PERCENTAGE' | 'FLAT';
  discountValue: number;
  startDate: string;
  endDate: string;
  applicableProductIds: string[];
  status: 'ACTIVE' | 'SCHEDULED' | 'EXPIRED' | 'PENDING_APPROVAL';
  bannerText?: string;
  usageCount?: number;
  salesGenerated?: number;
}

export interface VendorProductReview {
  id: string;
  productId: string;
  productName: string;
  sku: string;
  customerName: string;
  rating: number;
  title?: string;
  comment: string;
  verifiedPurchase: boolean;
  createdAt: string;
  vendorReply?: {
    message: string;
    repliedAt: string;
    repliedBy: string;
  };
}

export interface VendorInvoiceItem {
  sNo: number;
  productId: string;
  description: string;
  sku: string;
  hsnCode: string;
  quantity: number;
  unit: string;
  rate: number;
  discount: number;
  taxableValue: number;
  gstRate: number;
  cgstRate: number;
  cgstAmount: number;
  sgstRate: number;
  sgstAmount: number;
  igstRate: number;
  igstAmount: number;
  gstAmount: number;
  total: number;
}

export interface VendorInvoice {
  id: string;
  invoiceNumber: string;
  financialYear?: string;
  sequenceNumber?: number;
  orderId: string;
  vendorOrderId?: string;
  orderNumber: string;
  vendorId: string;
  tenantId?: string;
  shipmentId?: string;
  supplierDetails?: {
    legalBusinessName: string;
    tradeName?: string;
    address: string;
    gstin: string;
    stateName: string;
    stateCode: string;
    phone?: string;
    email?: string;
  };
  buyerDetails?: {
    name: string;
    businessName?: string;
    gstin?: string;
    billingAddress: string;
    shippingAddress: string;
    stateName: string;
    stateCode: string;
    placeOfSupply: string;
    phone?: string;
  };
  items?: VendorInvoiceItem[];
  isInterState?: boolean;
  reverseCharge?: boolean;
  customerName: string;
  customerGstin?: string;
  invoiceDate: string;
  subtotal: number;
  discount: number;
  taxableAmount: number;
  cgstAmount: number;
  sgstAmount: number;
  igstAmount: number;
  cessAmount?: number;
  deliveryCharges?: number;
  loadingCharges?: number;
  unloadingCharges?: number;
  roundOff?: number;
  totalAmount: number;
  amountInWords?: string;
  amountPaid?: number;
  amountDue?: number;
  paymentMethod?: string;
  paymentReference?: string;
  deliveryReference?: string;
  irn?: string;
  signedQrCode?: string;
  ewayBillNumber?: string;
  transporterId?: string;
  vehicleNumber?: string;
  distanceKm?: number;
  pdfUrl: string;
  status: 'GENERATED' | 'FINALIZED' | 'PAID' | 'CANCELLED';
  version?: number;
  creditNotes?: {
    creditNoteNumber: string;
    reason: string;
    amount: number;
    issuedAt: string;
  }[];
  createdAt?: string;
}

export interface VendorSupportTicket {
  id: string;
  ticketNumber: string;
  vendorId: string;
  subject: string;
  category: 'CATALOG' | 'ORDERS' | 'PAYMENT_SETTLEMENT' | 'DARK_STORE_LOGISTICS' | 'KYC_COMPLIANCE' | 'TECHNICAL';
  priority: 'LOW' | 'MEDIUM' | 'HIGH' | 'URGENT';
  description: string;
  status: 'OPEN' | 'IN_PROGRESS' | 'RESOLVED' | 'CLOSED';
  createdAt: string;
  updatedAt: string;
  messages: {
    id: string;
    sender: string;
    senderRole: 'VENDOR' | 'SUPPORT_AGENT';
    text: string;
    timestamp: string;
  }[];
}

export interface VendorBankDetails {
  accountHolderName: string;
  bankName: string;
  accountNumber: string;
  accountNumberMasked?: string;
  ifsc: string;
  accountType?: 'CURRENT' | 'SAVINGS';
  branch: string;
  isVerified: boolean;
  verificationStatus?: 'PENDING' | 'VERIFIED' | 'REJECTED';
  rejectionReason?: string;
  reviewedAt?: string;
  reviewedBy?: string;
  proofDocumentId?: string;
  proofFileName?: string;
}

export interface VendorBusinessAddress {
  building: string;
  street: string;
  area: string;
  district?: string;
  city: string;
  state: string;
  pincode: string;
  country?: string;
  lat?: number;
  lng?: number;
}

export interface VendorBusinessInfo {
  businessName: string;
  contactPerson: string;
  phone: string;
  email: string;
  businessType: 'PROPRIETORSHIP' | 'PARTNERSHIP' | 'LLP' | 'PRIVATE_LIMITED' | 'PUBLIC_LIMITED' | string;
  businessRegistrationType?: string;
  yearOfEstablishment?: string;
  website?: string;
  description?: string;
  logo?: string;
  logoMetadata?: VendorLogoMetadata;
  gstStatus?: VendorGstStatus;
  gstin?: string;
  gstApplicationNumber?: string;
  pan?: string;
  panMasked?: string;
  aadhaarNumber?: string;
  aadhaarMasked?: string;
  msmeStatus?: VendorMsmeStatus;
  udyamNumber?: string;
  msmeApplicationNumber?: string;
  businessRegNumber?: string;
  address: VendorBusinessAddress;
  bankDetails: VendorBankDetails;
  categories: string[]; // category slugs from master catalog
  storeName: string;
  storeDescription?: string;
  warehouseAddress?: string;
  pickupPincode?: string;
  assignedDarkStoreId?: string;
  dispatchCutoff?: string;
  preparationTimeMins?: number;
  documents?: {
    type: string;
    name: string;
    url: string;
    uploadedAt: string;
  }[];
}

export type WarehouseLocationSource = 'registeredBusinessAddress' | 'vendorProvidedLocation';
export type VendorWarehouseOwnership = 'VENDOR_OWNED' | 'LEGACY_PLATFORM';
export type VendorWarehouseStatus = 'ACTIVE' | 'INACTIVE' | 'FLAGGED_UNMATCHED';

export interface VendorWarehouse {
  id: string;
  code?: string;
  tenantId?: string;
  vendorId?: string;
  assignedVendorIds?: string[];
  name: string;
  warehouseName?: string;
  address: string;
  addressSnapshot?: string;
  locationSource?: WarehouseLocationSource;
  ownershipType?: VendorWarehouseOwnership;
  needsManualReview?: boolean;
  country?: string;
  city: string;
  district?: string;
  state: string;
  pincode: string;
  latitude?: number;
  longitude?: number;
  contactPerson?: string;
  phone?: string;
  servicePincodes?: string[];
  isPrimary?: boolean;
  isActive?: boolean;
  status?: VendorWarehouseStatus;
  createdAt?: string;
  updatedAt?: string;
}

export type VendorGstStatus = 'REGISTERED' | 'NOT_REGISTERED' | 'APPLIED';
export type VendorMsmeStatus = 'REGISTERED' | 'NOT_REGISTERED' | 'APPLIED';

export type VendorKycDocumentType =
  | 'AADHAAR_CARD'
  | 'PAN_CARD'
  | 'GST_CERTIFICATE'
  | 'GST_ACKNOWLEDGEMENT'
  | 'MSME_CERTIFICATE'
  | 'UDYAM_CERTIFICATE'
  | 'MSME_ACKNOWLEDGEMENT'
  | 'BUSINESS_REGISTRATION'
  | 'AUTHORIZED_ID'
  | 'CANCELLED_CHEQUE'
  | 'CATALOGUE'
  | 'OTHER';

export type VendorKycDocumentStatus =
  | 'NOT_UPLOADED'
  | 'PENDING'
  | 'SUBMITTED'
  | 'UNDER_REVIEW'
  | 'VERIFIED'
  | 'REJECTED'
  | 'RESUBMISSION_REQUIRED';

export interface VendorKycDocumentVersion {
  id: string;
  version?: number;
  fileName: string;
  fileSize: number;
  mimeType: string;
  fileUrl?: string;
  storageKey?: string;
  storageProvider?: 'LOCAL_OBJECT_STORAGE' | 'S3';
  identificationNumber?: string;
  identificationNumberMasked?: string;
  uploadedAt: string;
  uploadedBy?: string;
  verificationStatus: VendorKycDocumentStatus;
  rejectionReason?: string;
  additionalInstructions?: string;
  reviewedAt?: string;
  reviewedBy?: string;
  rejectedAt?: string;
  rejectedBy?: string;
  replacedAt?: string;
}

export interface VendorKycDocumentAuditEntry {
  id?: string;
  version?: number;
  action: string;
  actor: string;
  actorId?: string;
  timestamp: string;
  status?: string;
  fileName?: string;
  notes?: string;
  instructions?: string;
}

export interface VendorKycDocument {
  id: string;
  type: VendorKycDocumentType;
  title: string;
  fileName: string;
  fileSize: number;
  mimeType: string;
  fileUrl?: string;
  storageKey?: string;
  storageProvider?: 'LOCAL_OBJECT_STORAGE' | 'S3';
  identificationNumber?: string;
  identificationNumberMasked?: string;
  version?: number;
  uploadedAt: string;
  uploadedBy?: string;
  verificationStatus: VendorKycDocumentStatus;
  status?: VendorKycDocumentStatus;
  displayStatus?: string;
  rejectionReason?: string;
  additionalInstructions?: string;
  reviewedAt?: string;
  reviewedBy?: string;
  rejectedAt?: string;
  rejectedBy?: string;
  previousDocumentId?: string;
  requestId?: string;
  isAdditionalDocument?: boolean;
  isMandatory?: boolean;
  previousVersions?: VendorKycDocumentVersion[];
  auditHistory?: VendorKycDocumentAuditEntry[];
}

export interface VendorAdditionalKycRequest {
  id: string;
  vendorId: string;
  tenantId: string;
  documentName: string;
  description?: string;
  reasonForRequest?: string;
  documentNumberRequired: boolean;
  isMandatory: boolean;
  instructions?: string;
  dueDate?: string;
  status: VendorKycDocumentStatus;
  displayStatus?: string;
  requestedBy: string;
  requestedByName?: string;
  requestedAt: string;
  updatedAt: string;
  latestDocumentId?: string;
  rejectionReason?: string;
  additionalInstructions?: string;
  reviewedBy?: string;
  reviewedAt?: string;
}

export interface VendorAuditLog {
  id: string;
  action: string;
  performedBy: string;
  performedAt: string;
  details?: string;
  oldStatus?: string;
  newStatus?: string;
}

export interface VendorRegistrationWizardData {
  ownerName: string;
  email: string;
  phone: string;
  isEmailVerified: boolean;
  isPhoneVerified: boolean;
  password?: string;
  confirmPassword?: string;
  legalBusinessName: string;
  storeName: string;
  businessType: 'MANUFACTURER' | 'DISTRIBUTOR' | 'WHOLESALER' | 'RETAILER' | 'DEALER' | 'OTHER';
  businessRegistrationType: string;
  yearOfEstablishment?: string;
  website?: string;
  description?: string;
  logoUrl?: string;
  logoMetadata?: VendorLogoMetadata;
  country: string;
  state: string;
  district: string;
  city: string;
  area: string;
  pincode: string;
  completeAddress: string;
  dispatchAddress?: string;
  warehouses?: VendorWarehouse[];
  gstStatus?: VendorGstStatus;
  gstin?: string;
  gstApplicationNumber?: string;
  pan?: string;
  aadhaarNumber?: string;
  msmeStatus?: VendorMsmeStatus;
  udyamNumber?: string;
  msmeApplicationNumber?: string;
  documents: VendorKycDocument[];
  bankDetails: {
    accountHolderName: string;
    bankName: string;
    accountNumber: string;
    confirmAccountNumber?: string;
    ifsc: string;
    accountType: 'CURRENT' | 'SAVINGS';
    chequeDocUrl?: string;
    isVerified?: boolean;
    verificationStatus?: 'PENDING' | 'VERIFIED' | 'REJECTED';
    rejectionReason?: string;
    reviewedAt?: string;
    reviewedBy?: string;
    proofDocumentId?: string;
    proofFileName?: string;
  };
  productCategories?: string[];
  childCategories?: string[];
  brandsSupplied?: string[];
  operatingLocations?: string[];
  catalogueUrl?: string;
  termsAccepted: boolean;
  privacyAccepted: boolean;
  currentStep: number;
}

export interface VendorProfile {
  id: string;
  tenantId: string;
  businessInfo: VendorBusinessInfo;
  status: VendorAccountStatus;
  rejectionReason?: string;
  resubmissionReason?: string;
  suspendedReason?: string;
  approvedBy?: string;
  approvedAt?: string;
  rejectedBy?: string;
  rejectedAt?: string;
  suspendedAt?: string;
  rating: number;
  productCount: number;
  orderCount: number;
  createdAt: string;
  updatedAt: string;
  // Convenience top-level mirrors
  storeName?: string;
  name?: string;
  email?: string;
  phone?: string;
  logoUrl?: string;
  logoMetadata?: VendorLogoMetadata;
  aadhaarMasked?: string;
  panMasked?: string;
  gstStatus?: VendorGstStatus;
  gstApplicationNumber?: string;
  msmeStatus?: VendorMsmeStatus;
  udyamNumber?: string;
  msmeApplicationNumber?: string;
  latestKycSubmittedAt?: string;
  lastDocumentUploadedAt?: string;
  categories?: string[];
  business?: any;
  bankDetails?: any;
  isEmailVerified?: boolean;
  isPhoneVerified?: boolean;
  registrationStep?: number;
  applicationId?: string;
  submittedAt?: string;
  warehouses?: VendorWarehouse[];
  kycDocuments?: VendorKycDocument[];
  kycDocumentRequests?: VendorAdditionalKycRequest[];
  additionalDocumentRequests?: VendorAdditionalKycRequest[];
  kycSummary?: {
    verifiedCount: number;
    totalRequired: number;
    totalApplicable: number;
    uploadedCount: number;
    pendingCount: number;
    rejectedCount: number;
    notUploadedCount: number;
    notApplicableCount: number;
    optionalRequestedCount?: number;
    isFullyVerified?: boolean;
    slots?: any[];
  };
  auditLogs?: VendorAuditLog[];
  registrationData?: Partial<VendorRegistrationWizardData>;
}

export interface VendorProduct {
  id: string;
  vendorId: string;
  tenantId: string;
  name: string;
  slug: string;
  sku: string;
  brand: string;
  brandSlug: string;
  brandId?: string;
  mainCategoryId?: string;
  mainCategorySlug?: string;
  mainCategoryName?: string;
  childCategoryId?: string;
  childCategorySlug?: string;
  childCategoryName?: string;
  productTypeId?: string;
  productTypeSlug?: string;
  productTypeName?: string;
  categoryId?: string;
  category: string;
  categorySlug: string;
  subcategoryId?: string;
  subcategory: string;
  subcategorySlug: string;
  subCategory?: string;
  description: string;
  descriptionHtml?: string;
  shortDescription?: string;
  highlights?: string[];
  images: string[];
  imageItems?: ProductImageItem[];
  primaryImageId?: string;
  price: number;
  mrp: number;
  discount: number;
  unit: string;
  packSize?: string;
  gstRate: number;
  rating: number;
  reviewCount: number;
  inStock: boolean;
  stockCount: number;
  stock?: number;
  moq?: number;
  warehouseId?: string;
  lowStockThreshold: number;
  isBulkEligible: boolean;
  isNewLaunch?: boolean;
  newLaunchCollectionId?: string;
  newLaunchCollectionSlug?: string;
  newLaunchCollectionTitle?: string;
  productType?: string;
  size?: string;
  bulkPricing?: BulkPriceTier[];
  attributes?: ProductAttribute[];
  variants?: ProductVariant[];
  specifications: Record<string, string>;
  categoryAttributes?: Record<string, any>;
  applications?: string[];
  faqs?: ProductFaq[];
  returnPolicy?: string;
  returnExchangePolicy?: ProductReturnExchangePolicy;
  deliverySpeedAvailable: DeliverySpeed[];
  approvalStatus: 'DRAFT' | 'PENDING_APPROVAL' | 'APPROVED' | 'REJECTED';
  rejectionReason?: string;
  isActive: boolean;
  status?: 'ACTIVE' | 'DRAFT' | 'OUT_OF_STOCK';
  warehouseLocation?: string;
  rewardPointsPerUnit?: number;
  rewardPoints?: number;
  createdAt: string;
  updatedAt: string;
}

export type VendorOrderStatus =
  | 'NEW'
  | 'VENDOR_ACCEPTED'
  | 'ACCEPTED'
  | 'REJECTED'
  | 'PREPARING'
  | 'PICKING_IN_PROGRESS'
  | 'PACKING_IN_PROGRESS'
  | 'PROCESSING'
  | 'PACKED'
  | 'READY_FOR_PICKUP'
  | 'READY_FOR_DISPATCH'
  | 'PICKED_UP'
  | 'DISPATCHED'
  | 'IN_TRANSIT'
  | 'OUT_FOR_DELIVERY'
  | 'DELIVERED'
  | 'COMPLETED'
  | 'CANCELLED'
  | 'RETURN_REQUESTED'
  | 'RETURNED';

export type ShipmentStatus =
  | 'CREATED'
  | 'ASSIGNED'
  | 'PICKUP_PENDING'
  | 'PICKED_UP'
  | 'IN_TRANSIT'
  | 'OUT_FOR_DELIVERY'
  | 'DELIVERED'
  | 'FAILED_DELIVERY'
  | 'RETURNED';

export interface OrderPackingDetails {
  packageCount?: number;
  bagCount?: number;
  boxCount?: number;
  bundleCount?: number;
  pieceCount?: number;
  palletCount?: number;
  totalWeightKg?: number;
  dimensions?: string;
  fragileHandling?: boolean;
  loadingRequirements?: string;
  notes?: string;
  packedAt?: string;
}

export interface OrderStatusHistoryEntry {
  previousStatus: string;
  newStatus: string;
  updatedBy: string;
  role: 'CUSTOMER' | 'VENDOR' | 'ADMIN' | 'DELIVERY_PARTNER' | 'SYSTEM';
  timestamp: string;
  remarks?: string;
  source?: string;
}

export interface ShipmentRecord {
  id: string;
  orderId: string;
  orderNumber: string;
  vendorOrderId: string;
  vendorId: string;
  tenantId: string;
  status: ShipmentStatus;
  partnerId?: string;
  partnerName?: string;
  driverName?: string;
  driverPhone?: string;
  vehicleType?: string;
  vehicleNumber?: string;
  dispatchHub?: string;
  pickupWarehouseId?: string;
  pickupWarehouseName?: string;
  pickupAddress?: string;
  siteAddress?: string;
  packageCount?: number;
  totalWeightKg?: number;
  estimatedDispatchTime?: string;
  estimatedArrivalTime?: string;
  dispatchedAt?: string;
  dispatchReference?: string;
  dispatchProofUrl?: string;
  lastKnownLocation?: string;
  lastLocationUpdatedAt?: string;
  delayReason?: string;
  deliveryOtp?: string;
  deliveredAt?: string;
  recipientName?: string;
  recipientPhone?: string;
  proofOfDeliveryUrl?: string;
  recipientSignature?: string;
  deliveryRemarks?: string;
  trackingEvents: {
    status: ShipmentStatus;
    title: string;
    description?: string;
    location?: string;
    timestamp: string;
    actor?: string;
  }[];
  createdAt: string;
  updatedAt: string;
}

export interface VendorOrderItem {
  productId: string;
  sku: string;
  name: string;
  brand?: string;
  unit?: string;
  packSize?: string;
  variantId?: string;
  variantName?: string;
  selectedAttributes?: Record<string, string>;
  hsnCode?: string;
  gstRate?: number;
  image: string;
  unitPrice: number;
  quantity: number;
  taxableAmount?: number;
  gstAmount: number;
  totalPrice?: number;
  totalAmount: number;
  priceIncludesGst?: boolean;
  commissionRate: number;
  commissionAmount: number;
  netPayout: number;
  availableStock?: number;
  reservedStock?: number;
  stockCount?: number;
  stockReservationStatus?: 'RESERVED' | 'DEDUCTED' | 'RELEASED' | 'INSUFFICIENT' | 'UNAVAILABLE';
  eligibleLocationIds?: string[];
}

export interface VendorOrder {
  id: string;
  orderNumber: string;
  customerOrderId: string;
  vendorId: string;
  tenantId: string;
  createdAt: string;
  updatedAt?: string;
  status: VendorOrderStatus;
  items: VendorOrderItem[];
  subtotal: number;
  gstTotal: number;
  gstAmount?: number;
  commissionTotal: number;
  netPayout: number;
  deliveryAddress: Address;
  pickupAddress?: Address;
  pickupWarehouseId?: string;
  pickupWarehouseName?: string;
  pickupAddressSnapshot?: string;
  pickupLocation?: {
    warehouseId?: string;
    warehouseName: string;
    address: string;
    city?: string;
    state?: string;
    pincode?: string;
    locationStockMapped?: boolean;
    warning?: string;
  };
  deliveryOption: DeliverySpeed;
  estimatedDispatchTime?: string;
  totalAmount?: number;
  customerName?: string;
  customerPhone?: string;
  paymentMethod?: string;
  paymentStatus?: string;
  refundStatus?: string;
  acceptedAt?: string;
  preparingAt?: string;
  readyForPickupAt?: string;
  readyForDispatchAt?: string;
  pickedUpAt?: string;
  outForDeliveryAt?: string;
  deliveredAt?: string;
  rejectedAt?: string;
  rejectionReason?: string;
  cancelledAt?: string;
  statusHistory?: OrderStatusHistoryEntry[];
  timeline: {
    status: VendorOrderStatus;
    title: string;
    description?: string;
    timestamp: string;
  }[];
}

export interface VendorSettlement {
  id: string;
  settlementNumber: string;
  vendorId: string;
  period: string;
  orderCount: number;
  grossRevenue: number;
  platformCommission: number;
  taxDeductions: number;
  netPayable: number;
  status: 'PENDING' | 'PROCESSING' | 'PAID';
  paidAt?: string;
  paymentReference?: string;
  createdAt: string;
  periodStart?: string;
  periodEnd?: string;
  grossAmount?: number;
  commission?: number;
  deductions?: number;
  netAmount?: number;
  utr?: string;
}

export interface VendorNotification {
  id: string;
  vendorId: string;
  type: 'ORDER' | 'STOCK' | 'PRODUCT_APPROVAL' | 'SETTLEMENT' | 'SYSTEM';
  title: string;
  message: string;
  read: boolean;
  isRead?: boolean;
  readAt?: string;
  isCleared?: boolean;
  archivedAt?: string;
  clearedAt?: string;
  actionUrl?: string;
  createdAt: string;
}

export interface VendorDashboardMetrics {
  totalProducts: number;
  activeProducts: number;
  pendingApprovalProducts: number;
  lowStockCount: number;
  outOfStockCount: number;
  totalOrders: number;
  pendingOrders: number;
  processingOrders: number;
  dispatchedOrders: number;
  deliveredOrders: number;
  grossRevenue: number;
  netEarnings: number;
  pendingSettlement: number;
  completedPayouts: number;
}

// ========================================================
// HOME CONSTRUCTION CALCULATOR TYPES (Reference-Based 13 Categories)
// ========================================================

export type ConstructionQualityTier = 'BASIC' | 'STANDARD' | 'PREMIUM';

export type ConstructionPropertyType =
  | 'INDEPENDENT_HOUSE'
  | 'VILLA'
  | 'APARTMENT'
  | 'COMMERCIAL_BUILDING'
  | 'RENOVATION';

export type ConstructionStageType =
  | 'FULL_CONSTRUCTION'
  | 'FOUNDATION'
  | 'STRUCTURAL'
  | 'BRICKWORK'
  | 'ROOFING'
  | 'INTERIOR_FINISHING';

export type ConstructionAreaUnit = 'SQ_FT' | 'SQ_M';

export type ConstructionCategoryKey =
  | 'cement'
  | 'steel'
  | 'bricks'
  | 'aggregate'
  | 'sand'
  | 'tiles_flooring'
  | 'windows_grills'
  | 'doors'
  | 'electrical_wiring'
  | 'paint_putty'
  | 'sanitaryware'
  | 'modular_kitchen'
  | 'contractor_labour';

export interface ConstructionCategoryItem {
  key: ConstructionCategoryKey;
  name: string;
  iconName: string;
  quantity: number;
  unit: string;
  specification: string;
  quality: ConstructionQualityTier;
  cost: number;
  percentage: number;
  isDeliverable: boolean;
  categorySlug?: string;
  recommendedProductSlug?: string;
  isExcluded: boolean;
  hasOverride: boolean;
}

export interface ConstructionAdvancedDetails {
  bedrooms?: number;
  bathrooms?: number;
  kitchens?: number;
  siteCondition?: 'PLAIN' | 'SLOPED_ROCKY' | 'BLACK_COTTON';
  brandPreference?: string;
  additionalInclusions?: {
    compoundWall?: boolean;
    sumpAndTank?: boolean;
    rooftopSolar?: boolean;
    falseCeiling?: boolean;
  };
}

export interface ConstructionCalculatorInput {
  state: string;
  city: string;
  builtUpArea: number;
  areaUnit: ConstructionAreaUnit;
  propertyType: ConstructionPropertyType;
  floors: number;
  stage: ConstructionStageType;
  globalQuality: ConstructionQualityTier;
  categoryOverrides?: Partial<Record<ConstructionCategoryKey, ConstructionQualityTier>>;
  excludedCategories?: ConstructionCategoryKey[];
  advancedDetails?: ConstructionAdvancedDetails;
}

export interface ConstructionCostChartSegment {
  key: ConstructionCategoryKey;
  name: string;
  amount: number;
  percentage: number;
  color: string;
  isDeliverable: boolean;
}

export interface ConstructionCalculatorResult {
  summary: {
    builtUpAreaSqFt: number;
    perFloorAreaSqFt?: number;
    totalConstructedSqFt?: number;
    structuralFloorFactor?: number;
    state: string;
    city: string;
    isFallbackLocationRate?: boolean;
    locationMultiplier?: number;
    propertyType: ConstructionPropertyType;
    floors: number;
    stage: ConstructionStageType;
    globalQuality: ConstructionQualityTier;
    totalEstimatedCost: number;
    costPerSqFt: number;
    materialCost: number;
    labourCost: number;
    architecturalCost: number;
    categoriesIncludedCount: number;
    deliverableCategoriesCount: number;
    currency: string;
  };
  categories: ConstructionCategoryItem[];
  chartData: ConstructionCostChartSegment[];
  calculationTimestamp: string;
}

export interface SavedConstructionProject {
  id: string;
  userId?: string;
  projectName: string;
  input: ConstructionCalculatorInput;
  resultSnapshot: ConstructionCalculatorResult;
  createdAt: string;
  updatedAt: string;
}

export interface ConstructionQuotationRequest {
  id: string;
  customerName: string;
  phone: string;
  email?: string;
  state: string;
  city: string;
  builtUpArea: number;
  categoriesRequested: string[];
  notes?: string;
  status: 'PENDING' | 'CONTACTED' | 'QUOTED' | 'CLOSED';
  createdAt: string;
}

export type HeroBannerVariant = 'DESKTOP' | 'MOBILE';

export type HeroBannerApprovalStatus =
  | 'DRAFT'
  | 'PENDING'
  | 'APPROVED'
  | 'REJECTED'
  | 'CHANGES_REQUESTED';

export interface HeroBannerAuditEntry {
  id: string;
  action: string;
  actorId: string;
  actorName: string;
  actorRole: 'ADMIN' | 'VENDOR' | 'SYSTEM';
  fromApprovalStatus?: HeroBannerApprovalStatus | string;
  toApprovalStatus?: HeroBannerApprovalStatus | string;
  fromStatus?: string;
  toStatus?: string;
  notes?: string;
  timestamp: string;
}

export interface HeroBannerImageUploadMeta {
  id: string;
  url: string;
  fileName: string;
  mimeType: string;
  fileSize: number;
  width: number;
  height: number;
  variant: HeroBannerVariant;
  storageProvider: 'S3' | 'LOCAL_OBJECT_STORAGE';
  storageKey: string;
  uploadedAt: string;
}



