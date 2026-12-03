# VENDOR ORDER API MAPPING — BUILDORA 60 MOBILE APP (PHASE 9)

> **Primary References Audited:**
> - `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`
> - `apps/vendor-web/src/services/vendorApi.ts`

All endpoints are hosted under `/api/v1`, require Bearer JWT authentication + `assertOperationalVendor(vendor)`, and validate `order.vendorId === vendor.id` + tenant isolation.

---

## 1. Reused Endpoints

| Purpose | Method & Path | Query / Request Body | Response Payload | Notes |
| --- | --- | --- | --- | --- |
| Order KPI summary & paginated list | `GET /vendor/orders` | `?status=&search=&paymentStatus=&paymentMethod=&date=&dateFrom=&dateTo=&page=&limit=` | `{ success, total, page, limit, totalPages, summaryCounts, data: VendorOrder[] }` | Returns only splits belonging strictly to `vendor.id` & `tenantId` |
| Order detail & timeline | `GET /vendor/orders/:id` | Path `:id` (split `id` or `orderNumber`) | `{ success, data: VendorOrder }` | Throws `403` on cross-vendor order access |
| Accept vendor fulfilment | `POST /vendor/orders/:id/accept` | Header `Idempotency-Key: <uuid>`; Body `{ note? }` | `{ success, idempotentReplay?, message, data: VendorOrder }` | Validates payment status + live stock availability + reserves stock atomically |
| Reject vendor fulfilment | `POST /vendor/orders/:id/reject` | Header `Idempotency-Key: <uuid>`; Body `{ reason }` (`>= 3` chars) | `{ success, idempotentReplay?, message, data: VendorOrder }` | Releases reserved/deducted stock & initiates online refund if `PAID` |

> **Zero duplicate order collections or duplicate endpoints created.**
