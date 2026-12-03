# BUILDORA 60 – Delivery Partner Phase 8: Failed Delivery & Exception Workflow

## 1. Audited Failed Delivery Behavior
- `fulfilment-lifecycle.service.ts` supports `FAILED_DELIVERY` on `ShipmentRecord`, `FAILED_ATTEMPT` on `VendorOrder`, `'FAILED'` on Admin `DispatchAssignment`, and `FAILED` aggregate master status when all active splits fail.
- `detectOrderExceptions` flags `DELIVERY_FAILED` (`CRITICAL`: `"Site delivery failed — requires rescheduling"`) in the Admin Portal Exceptions Console.
- Delivery Partners cannot cancel orders or independently reschedule delivery windows.

## 2. Supported Failed Delivery Categories (`FAILED_DELIVERY_CATEGORIES`)
1. `CUSTOMER_UNAVAILABLE` – Customer or site engineer unavailable at delivery site
2. `CUSTOMER_NOT_REACHABLE` – Customer phone switched off or unreachable
3. `INCORRECT_ADDRESS` – Incorrect or incomplete customer address / inaccessible PIN
4. `CUSTOMER_REFUSED` – Customer or site representative refused the package
5. `LOCATION_INACCESSIBLE` – Construction site access blocked / unloading not permitted
6. `VERIFICATION_FAILED` – Handover OTP verification failed or mismatched
7. `PACKAGE_DAMAGED` – Package or material damage discovered at customer site
8. `OTHER_ISSUE` – Other delivery exception requiring Admin coordination

## 3. Side Effects of `POST /assignments/:orderId/failed-delivery`
- Validates partner ownership (`403`), pickup completed (`400`), not cancelled/delivered (`409`), category & description >= 5 chars (`400`), and `idempotencyKey` (`409` on duplicate).
- Attaches optional validated POD/exception evidence photo.
- Creates a `PlatformSupportTicketModel` record (`source: 'DELIVERY_PARTNER'`, prefix `DLV-`) in `dbStore.tickets` + Mongo persistence without cancelling the order.
- Transitions `shipment.status = 'FAILED_DELIVERY'` and `vo.status = 'FAILED_ATTEMPT'`, recomputes master order status, dispatches notifications to Admin, Vendor, and Customer, and emits Socket.IO `delivery.assignment.updated` and `order.status.updated`.
