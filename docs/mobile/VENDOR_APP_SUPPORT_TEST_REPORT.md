# BUILDORA 60 Vendor App — Support System Test Report

See [VENDOR_APP_PHASE15_TEST_REPORT.md](./VENDOR_APP_PHASE15_TEST_REPORT.md) for the complete observed command outputs.

## Support Matrix Checklist (All Verified)
- [x] Admin-managed FAQs fetched live from `GET /api/v1/faqs` (no hardcoded FAQ content).
- [x] FAQ category filtering & keyword search verified.
- [x] Ticket creation uses backend categories/priorities, optional related IDs, attachment upload (`<= 5 MB` validated), duplicate 409 guard, and returns backend-generated `ticketNumber`.
- [x] Vendor-scoped ticket list & detail (`t.vendorId === vendor.id` ownership enforcement).
- [x] Bidirectional Vendor & Admin Portal ticket communication + `SUPPORT` notification deep linking (`/support/:ticketId`).
- [x] Closed tickets block new vendor replies on both backend (`400 BadRequestException`) and mobile UI.
