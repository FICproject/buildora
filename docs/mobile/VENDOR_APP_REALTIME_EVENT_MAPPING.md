# BUILDORA 60 Vendor Mobile App — Real-Time Socket.IO Event Mapping (Phase 13)

## 1. Gateway Connection & Room Authorization (`realtime.gateway.ts`)
- **Namespace**: `/realtime`
- **Transport**: `['websocket', 'polling']`
- **Handshake Auth**: `{ token: accessToken, tenantId, portal: 'VENDOR' }`
- **Rooms Joined on Verification**: `public`, `tenant:<tenantId>:public`, `vendor:<vendorId>`, `tenant:<tenantId>:vendor:<vendorId>` (never Admin or other Vendor rooms).

## 2. Verified Backend -> Vendor Event Streams (`realtime-bus.ts`)

| Domain | Socket Event Name | Source Trigger | Vendor App Behavior |
| :--- | :--- | :--- | :--- |
| **Notifications Inbox** | `notification.created` | Any `platformNotificationService.dispatch` to `VENDOR` (Orders, KYC, Products, Inventory, Warehouses, Settlements, Support, Admin announcements) | Deduplicates by `notification.id` / `eventId`, refreshes feed & unread badge from backend |
| **Orders & Fulfilment** | `order.created`, `order.status.updated`, `order.ready_for_pickup`, `delivery.partner.assigned` | `OrderSyncService`, `FulfilmentLifecycleService`, `CompanyAdminController`, `VendorController` | Refreshes active order views & unread notification count via REST APIs |
| **Products & Approval** | `product.submitted`, `product.approved`, `product.rejected`, `product.updated`, `product.suspended` | `VendorController` & `CompanyAdminController` | Refreshes catalog status & inbox without auto-approving locally |
| **Inventory & Warehouses** | `inventory.updated`, `warehouse.updated` | `VendorController` stock/warehouse mutations & `OrderSyncService` reservations/releases | Refreshes stock/warehouse data & alerts |
| **Payments & Settlements** | `payment.status.updated`, `settlement.status.updated` | `PaymentLedgerService`, `CompanyAdminController` (`mark-paid`, `generate`), `VendorController` payout request | Triggers authoritative REST refresh in `EarningsController` & `NotificationsController` |
| **Support & Announcements** | `support.ticket.updated`, `content.published`, `settings.updated` | `VendorController`, `CompanyAdminController` | Refreshes notification inbox & ticket state |

## 3. Reconnect & Deduplication Controls
- `SocketService` maintains TTL event deduplication (`AppConstants.socketDedupTtl`) keyed by `eventId`, `notification.id`, `orderId`, `productId`, `warehouseId`, `settlementId`, or `ticketId`.
- Listeners are disposed on controller unmount and sockets disconnect cleanly on logout/session expiry.
