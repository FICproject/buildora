# BUILDORA 60 – Support Ticket Database Schema

Persisted in MongoDB via Mongoose models defined in `services/backend/api/src/database/platform-persistence.service.ts`.

## 1. `platform_support_tickets` (`PlatformSupportTicketModel`)
Key indexed fields and structure (`UnifiedSupportTicket`):
- `id` (`String`, required, unique, indexed) — canonical ID (`tkt-...`)
- `ticketNumber` (`String`, indexed) — human-readable reference (`TKT-YYYY-XXXX`)
- `tenantId` (`String`, indexed) — multi-tenant isolation key
- `sourceType` (`'CUSTOMER' | 'VENDOR' | 'DELIVERY_PARTNER'`, indexed)
- `customerId` (`String`, indexed, sparse), `customerName`, `customerEmail`, `customerPhone`
- `vendorId` (`String`, indexed, sparse), `vendorName`, `vendorBusinessName`
- `categoryId` (`String`, indexed), `category` (`code`), `categoryName`, `categoryLabel`
- `issueTypeId`, `issueTypeName`, `issueTypeLabel`
- `priority` (`'LOW' | 'NORMAL' | 'HIGH' | 'URGENT'`, indexed)
- `status` (`'NEW' | 'OPEN' | 'ASSIGNED' | 'IN_PROGRESS' | 'WAITING_FOR_CUSTOMER' | 'WAITING_FOR_VENDOR' | 'ESCALATED' | 'RESOLVED' | 'CLOSED' | 'REOPENED'`, indexed)
- `assignedTo` / `assignedToId` (`String`, indexed, sparse), `assignedToName`, `assignedAt`
- `relatedOrderId` (`String`, indexed), `relatedSubOrderId`, `relatedProductId`, `relatedProductName`, `orderedQuantity`, `affectedQuantity`, `relatedWarehouseId`, `relatedWarehouseName`
- `isRefundRequest` / `refundRequested` (`Boolean`), `refundStatus` (`'PENDING_REVIEW'`)
- `preferredContactMethod` (`'IN_APP' | 'PHONE' | 'EMAIL' | 'WHATSAPP'`)
- `attachments` (`SupportAttachmentRef[]`)
- `messages` (`UnifiedSupportMessage[]`): each entry carries `id`, `senderId`, `senderName`, `senderRole`, `message`, `visibility` (`'EXTERNAL' | 'INTERNAL' | 'SYSTEM'`), `attachments`, `readByAdmin`, `readByRequester`, `createdAt`
- `slaTargetMinutes`, `slaDueAt`, `isViewedByAdmin`, `resolutionNote`, `resolutionSummary`, `resolvedAt`, `closedAt`, `createdAt`, `updatedAt`.

Compound indexes:
- `{ tenantId: 1, sourceType: 1, status: 1, createdAt: -1 }`
- `{ tenantId: 1, assignedTo: 1, status: 1 }`
- `{ tenantId: 1, customerId: 1, createdAt: -1 }`
- `{ tenantId: 1, vendorId: 1, createdAt: -1 }`

## 2. `platform_support_categories` (`PlatformSupportCategoryModel`)
- `id` (`String`, required, unique, indexed)
- `tenantId` (`String`, indexed)
- `sourceType` (`'CUSTOMER' | 'VENDOR'`, indexed)
- `code`, `name`, `description`, `isActive`, `displayOrder`
- `issueTypes`: array of `{ id, code, name, requiresOrder, isRefundRelated, isActive, displayOrder }`
- Compound index `{ tenantId: 1, sourceType: 1, code: 1 }`

## 3. `platform_support_sla_configs` (`PlatformSupportSlaConfigModel`)
- `id` (`String`, required, unique, indexed)
- `tenantId` (`String`, indexed)
- `categoryId` (optional override per category)
- `priority` (`'LOW' | 'NORMAL' | 'HIGH' | 'URGENT'`, indexed)
- `targetMinutes`, `escalationMinutes`, `isActive`, `updatedAt`
- Compound index `{ tenantId: 1, priority: 1 }`
