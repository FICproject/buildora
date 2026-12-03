# BUILDORA 60 — Persistent File Storage Audit & Migration Readiness Report

> **Date:** 2026-12-03  
> **Status:** **BLOCKED BY CONFIGURATION** / **WAITING FOR USER APPROVAL** (S3/CloudFront credentials & bucket provisioning required)

---

## 1. Current Upload Architecture Audit (`services/backend/api`)
- **`StorageService` (`modules/vendors/services/storage.service.ts`):**
  - Handles Vendor logos, Vendor KYC docs, Delivery Partner KYC docs, and Product images with binary magic-byte validation (`detectImageSignature`, `detectKycDocumentSignature`).
  - Has a partial URL prefix check for `AWS_S3_BUCKET` + `AWS_ACCESS_KEY_ID` + `AWS_SECRET_ACCESS_KEY`, **but does NOT execute `@aws-sdk/client-s3` `PutObjectCommand` uploads yet** (neither `aws-sdk` nor `@aws-sdk/client-s3` is installed in `package.json`).
  - Stores uploaded assets locally under `uploads/vendor-logos/`, `uploads/vendor-docs/`, `uploads/delivery-partner-docs/`, `uploads/product-images/`.
- **Customer & Support Uploads (`customer.controller.ts`, `support.controller.ts`):**
  - Customer profile avatars save locally under `uploads/customer-avatars/`.
  - Customer support attachments save locally under `uploads/support-attachments/`.
- **Risk on Ephemeral Hosting (Render):**
  - Local container disks on Render ephemeral instances wipe upon redeploy/restart, breaking stored upload links unless backed by persistent S3-compatible object storage + CloudFront.

---

## 2. Migration Strategy & Security Rules (Ready for Execution Upon Credentials + Approval)
1. **Centralized Storage Adapter:** Install `@aws-sdk/client-s3` and `@aws-sdk/s3-request-presigner` inside `services/backend/api` when approved.
2. **Bucket Privacy Separation:**
   - Public CDN bucket/prefix (`CLOUDFRONT_PUBLIC_DOMAIN` or public S3): Product images, vendor logos, approved storefront assets.
   - **Private bucket/prefix ONLY** (served solely via ownership-checked controller proxy or short-lived presigned URLs): KYC documents, customer avatars, and support ticket attachments.
3. **Backward Compatibility & Legacy Safety:**
   - Do **not** delete existing files under `uploads/`. Keep local fallback lookup for historical relative paths while writing new uploads to object storage.
   - Keep existing MongoDB URL/path references intact and implement graceful retry/upload error surfacing without corrupting DB records.
