# BUILDORA 60 — Customer Profile Feature Mapping (Phase 15)

> **Audit Date:** 2026-12-02  
> **Reference Sources:** `apps/customer-web/src/pages/ProfilePage.tsx`, `AccountDashboardPage.tsx`, `CustomerAccountLayout.tsx`, `mobile/customer-app` Phases 1–14, `services/backend/api/src/modules/customer/controllers/customer.controller.ts`

---

## 1. Profile Feature Matrix

| Feature | Web / Backend Source | Mobile Phase 15 Implementation | Editable / Read-Only |
|---|---|---|---|
| **Customer Profile Photo (`avatarUrl`)** | `CustomerProfile.avatarUrl` (`packages/types/src/index.ts`); `@buildora/validation` (`detectImageSignature`, max 5 MB JPG/PNG/WEBP) | Header avatar display + Upload / Remove Photo sheet (`POST/DELETE /api/v1/customer/profile/avatar`) | Customer editable |
| **Full Name (`name` / First + Last)** | `ProfilePage.tsx` splits `name` into First Name (min 2 chars) + Last Name; backend persists `name` | Profile header displays full name; Edit Profile splits First Name (required, min 2) + Last Name and sends trimmed `name` | Customer editable |
| **Registered Mobile Number (`phone`)** | `AuthController` + `CustomerController` (`/customer/phone-change/*` dual-OTP verification) | Displayed with verified badge; editable strictly via verified 4-step Dual-OTP Phone Change flow | OTP-verified only |
| **Registered Email Address (`email`)** | `ProfilePage.tsx` + `PUT /api/v1/customer/profile` (`isEmailVerified`) | Pre-filled & validated (`^[^\s@]+@[^\s@]+\.[^\s@]+$`); backend rejects duplicate email (`409`) | Customer editable |
| **Customer ID (`id`)** | `CustomerProfile.id` (`cust-...`) | Read-only account badge / identifier | System-managed |
| **Account Status (`status`)** | `ACTIVE` / `INACTIVE` / `BLOCKED` (`CompanyCustomerSchema`) | Read-only status pill (`StatusBadge`) | System-managed |
| **GST & Business Details (`businessName`, `gstin`)** | `ProfilePage.tsx` Card 2 + `PUT /api/v1/customer/profile` (15-char GSTIN regex) | Pre-filled & validated (`^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$`) | Customer editable |
| **Date of Birth & Gender** | **Not present** in `CustomerProfile`, `CompanyCustomerSchema`, or `CustomerController` | **Not rendered / not invented** | Unsupported |
| **Membership Tier & Validity** | Phase 13 `membershipService.getProfileSummary(cust.sub)` returned in `/customer/profile` & `/membership/status` | Membership summary card (tier Silver/Gold/Diamond, status, start/expiry dates, savings, benefits preview, `Manage Plan` -> `/membership`, `Membership History` -> `/membership/history`) | Read-only from backend |
| **Saved Addresses** | Phase 9 `AddressesScreen` (`/addresses`), `AddressFormScreen` (`/addresses/new`, `/addresses/edit/:id`) | Profile & Account shortcuts navigate directly to Phase 9 Saved Addresses with add/edit/delete/default & PIN validation | Phase 9 integrated |
| **Account Creation Date / Wallet / Rewards** | `createdAt`, `walletBalance`, `rewardPoints` | Displayed read-only with shortcut to `/wallet` | System-managed |
