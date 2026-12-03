# BUILDORA 60 Vendor App — Phase 16 Parity Test Cases

| Test ID | Module | Test Scenario | Verification Method |
|---|---|---|---|
| **TC-P16-01** | Auth & Restrictions | Unauthenticated `401`, wrong credentials `400/401`, Suspended vendor blocked (`403`) from operational mutations while allowed read profile/logout | Live NestJS `verify_phase16_parity_backend.ts` |
| **TC-P16-02** | Dashboard Parity | `GET /vendor/dashboard/metrics` matches vendor product, order & revenue totals with vendor isolation | Live NestJS `verify_phase16_parity_backend.ts` |
| **TC-P16-03** | Product Approval (`SKU-BLR-6166`) | Create & submit Electrical Wires & Cables (`SKU-BLR-6166`) -> appears in Admin Approvals `PENDING_APPROVAL` -> hidden from Customer `/api/v1/products` -> Admin approves -> visible in Vendor & Customer APIs; Vendor A cannot modify Vendor B product (`403`) | Live NestJS `verify_phase16_parity_backend.ts` |
| **TC-P16-04** | Inventory Parity | Stock adjustments reflect in movement ledger, reject negative stock (`400`), preserve warehouse stock isolation on address edit | Live NestJS `verify_phase16_parity_backend.ts` |
| **TC-P16-05** | Warehouse Isolation | Vendor A cannot edit/delete Vendor B warehouse (`403`), default warehouse toggle maintains single primary | Live NestJS `verify_phase16_parity_backend.ts` |
| **TC-P16-06** | Orders & Fulfilment | Vendor A accepts -> prepares -> picking -> packing -> `READY_FOR_PICKUP`; backend rejects Vendor `PICKED_UP` / `DELIVERED` (`403`); Vendor B order access denied (`403`) | Live NestJS `verify_phase16_parity_backend.ts` |
| **TC-P16-07** | Payments & Settlements | Vendor A settlement summary & list isolated from Vendor B (`403` on foreign settlement ID) | Live NestJS `verify_phase16_parity_backend.ts` |
| **TC-P16-08** | Reports & Analytics | Overview, Sales, Products, Warehouses, Cancellations/Refunds isolate strictly by authenticated `vendorId` | Live NestJS `verify_phase16_parity_backend.ts` |
| **TC-P16-09** | Notifications & Support | Vendor creates ticket -> visible in Admin Support Portal -> Admin updates/closes -> notification carries `ticketId` -> closed ticket blocks replies (`400`) -> foreign vendor denied | Live NestJS `verify_phase16_parity_backend.ts` |
| **TC-P16-10** | Profile, Settings & Commerce | Suspended vendor denied `PUT /vendor/profile`, `PUT /vendor/products/:id/bulk-pricing`, `POST /vendor/promotions`, `PUT /vendor/returns/:id/status`, `POST /vendor/new-launches/:id`; Vendor B denied foreign return/invoice/promotion (`403`) | Live NestJS `verify_phase16_parity_backend.ts` |
| **TC-P16-11** | Mobile Router Parity | Every operational `GoRouter` path resolves without any `PlaceholderFeatureScreen`; `RouteGuards` isolates unapproved/suspended accounts cleanly | Flutter `phase16_complete_parity_suite_test.dart` |
| **TC-P16-12** | Pricing Bulk Tier Actions | `VendorPricingOffersScreen` Add Tier, Edit Min Qty/Discount, Remove Tier, and client-side validation parity match `VendorPricingOffersPage.tsx` | Flutter `phase16_complete_parity_suite_test.dart` |
