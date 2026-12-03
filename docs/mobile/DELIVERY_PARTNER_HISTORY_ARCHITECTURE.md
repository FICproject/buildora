# BUILDORA 60 — Delivery Partner Phase 10: Delivery History Architecture

## 1. Objective & Design Principles

Phase 10 delivers a complete, read-only **Delivery History** module for the independent BUILDORA 60 Delivery Partner Mobile Application (`mobile/delivery-app`), backed directly by existing NestJS collections and services in `services/backend/api`.

Core architectural guardrails:
1. **Single Source of Truth (Zero Duplicate Records/Modules):** History items are dynamically projected from existing `PlatformShipmentModel` (`dbStore.shipments`), `PlatformOrderModel` (`vendorOrders` & `dbStore.orders`), `DispatchOfferModel` (`dispatch_offers` via `DeliveryDispatchOfferService`), `PlatformSupportTicketModel` (`dbStore.tickets`), and vendor warehouse records. No duplicate delivery history collection or parallel tracking store is created.
2. **Strict Multi-Vendor Split Independence:** Multi-vendor customer orders (`orderNumber` with multiple `vendorOrderId`s) are indexed and keyed by `vendorOrderId` (never merged by `orderNumber`). If Vendor Order A is `DELIVERED` and Vendor Order B is `CANCELLED` or `FAILED_ATTEMPT`, each appears independently in Delivery History with its own timeline, status, reason, and split metadata.
3. **Strict Partner & Tenant Isolation:** Every query runs behind `resolveAuthorizedDeliveryActor()` (`DELIVERY_PARTNER_ROLE`, JWT `partnerId` + `tenantId`, active KYC & Admin approval). Only terminal/closed assignments belonging to the partner (`shipment.partnerId === partner.id`) or dispatch offers directly associated with the partner (`offer.rejectedBy`, `offer.assignedPartnerId`, or `offer.eligiblePartnerIdsNotified`) are visible. Active deliveries (`ASSIGNED`, `PICKED_UP`, `IN_TRANSIT`, `OUT_FOR_DELIVERY`) and open offers (`PENDING_RESPONSE`) are excluded.
4. **Immutable Read-Only History:** Phase 10 exposes `GET` endpoints only. Completed, cancelled, failed, rejected, or expired entries cannot be mutated, re-accepted, re-delivered, or edited from History.
5. **No Fabricated Financial or Distance Data:** Because per-delivery rider payout ledger (`DeliveryEarningLedgerModel`) belongs to Phase 11 and external directions/distance APIs are unconfigured, `metrics.partnerEarning` and `metrics.distanceKm` remain `null` with explicit `partnerEarningConfigured: false` flags until configured by backend.
6. **Zero Accidental GPS Tracking:** Inspecting past deliveries or historical coordinates on `DeliveryHistoryDetailScreen` renders static address/coordinate metadata only and never initializes `GpsStreamService` or `liveTrackingControllerProvider`.

---

## 2. Backend Layer Architecture (`services/backend/api`)

```
DeliveryController (/api/v1/delivery)
 ├── GET /assignments/history       -> DeliveryHistoryService.listHistory(...)
 └── GET /assignments/history/:id   -> DeliveryHistoryService.getHistoryDetail(...)

DeliveryHistoryService (src/modules/delivery/services/delivery-history.service.ts)
 ├── Reads dbStore.shipments (PlatformShipmentModel)
 ├── Reads vendorOrders & dbStore.orders (PlatformOrderModel)
 ├── Reads DispatchOfferModel & memoryOffers (DeliveryDispatchOfferService)
 ├── Reads dbStore.tickets (PlatformSupportTicketModel) & Pickup Issues (DeliveryPickupService)
 ├── Classifies: COMPLETED | FAILED | CANCELLED | REJECTED | EXPIRED
 ├── Builds deduplicated timeline from trackingEvents + statusHistory + timeline + offer timestamps
 └── Sanitizes response: strips deliveryOtp, masks customer phone on non-assigned offers
```

---

## 3. Flutter Clean Feature Architecture (`mobile/delivery-app/lib/features/history`)

```
lib/features/history/
 ├── domain/
 │   ├── entities/
 │   │   └── delivery_history_entities.dart     # HistoryCategory, HistoryFeedSnapshot, HistoryItem, TimelineEvent
 │   └── repositories/
 │       └── delivery_history_repository.dart     # Abstract contract (listHistory, getHistoryDetail)
 ├── data/
 │   ├── models/
 │   │   └── delivery_history_models.dart       # Null-safe JSON parsing matching NestJS response contracts
 │   ├── datasources/
 │   │   └── delivery_history_remote_datasource.dart
 │   └── repositories/
 │       └── delivery_history_repository_impl.dart
 └── presentation/
     ├── providers/
     │   └── history_providers.dart             # HistoryState, HistoryController (pagination, filters, Socket.IO)
     ├── widgets/
     │   ├── history_filter_bar.dart            # Search, status category chips + counts, date range & sort controls
     │   ├── history_summary_card.dart          # Compact read-only card (split badge, category badge, route, reason)
     │   └── history_timeline_widget.dart       # Chronological statusHistory/trackingEvents timeline
     └── screens/
         ├── delivery_history_screen.dart       # Main History tab (RoutePaths.history)
         └── delivery_history_detail_screen.dart # Read-only detail view (RoutePaths.historyDetail)
```

---

## 4. Navigation & Real-Time Synchronization

- **Routes:**
  - `RoutePaths.history` (`/history`, `RouteNames.history`): Replaces the Phase 10 `ModulePlaceholderScreen` inside the primary navigation shell.
  - `RoutePaths.historyDetail` (`/history/:id`, `RouteNames.historyDetail`): Pushed detail screen displaying full read-only audit timeline, vendor split details, POD/OTP verification status, cancellation/failure reasons, and pickup/drop location coordinates without triggering GPS streaming.
  - Dashboard `RecentActivityAndAlertsSection` (`onOpenHistory`) routes to `RoutePaths.history`.
- **Real-Time Socket.IO Sync (`HistoryController`):**
  - Subscribes to `delivery.assignment.updated`, `delivery.request.cancelled`, `delivery.request.expired`, `delivery.request.rejected`, and `order.status.updated`.
  - When active controller detects terminal events while authenticated, triggers a silent page-1 refresh under active filters/search so newly completed, cancelled, failed, or expired records appear without manual app restart.
  - Automatically resets cached history state when `authSessionProvider` transitions to unauthenticated.
