# BUILDORA 60 – Delivery Partner Phase 8: Customer Delivery Status Flow

## 1. Fulfilment & Shipment Transitions Verified in `fulfilment-lifecycle.service.ts`

```text
[PICKED_UP]
    │
    ├──► POST /out-for-delivery ──► [OUT_FOR_DELIVERY]
    │                                    │
    │                                    ├──► POST /verify-delivery-otp (marks deliveryOtpVerifiedAt; status stays OUT_FOR_DELIVERY)
    │                                    │
    │                                    ├──► POST /deliver ──► Shipment: DELIVERED, VendorOrder: DELIVERED
    │                                    │         │
    │                                    │         └──► Master Order:
    │                                    │               • all active splits DELIVERED/COMPLETED => DELIVERED
    │                                    │               • subset DELIVERED => PARTIALLY_DELIVERED
    │                                    │
    │                                    └──► POST /failed-delivery ──► Shipment: FAILED_DELIVERY, VendorOrder: FAILED_ATTEMPT
    │                                              │
    │                                              └──► Master Order:
    │                                                    • all active splits FAILED => FAILED
    │                                                    • otherwise preserves active aggregate + Admin exception DELIVERY_FAILED
    │
    └──► (also allows direct /deliver or /failed-delivery once PICKED_UP if OUT_FOR_DELIVERY step was skipped, with backend OTP check intact)
```

## 2. Terminal & Guard Rules
- `DELIVERED` and `COMPLETED` block any further `/out-for-delivery`, `/verify-delivery-otp`, `/failed-delivery`, or non-idempotent `/deliver` calls (`409 Conflict`).
- `CANCELLED` or `REJECTED` orders/shipments block all Phase 8 actions (`409 Conflict`).
- Pre-pickup statuses (`ASSIGNED`, `READY_FOR_PICKUP`, `READY_FOR_DISPATCH`) are rejected with `400 BadRequest` on `/out-for-delivery`, `/verify-delivery-otp`, `/deliver`, and `/failed-delivery`.
