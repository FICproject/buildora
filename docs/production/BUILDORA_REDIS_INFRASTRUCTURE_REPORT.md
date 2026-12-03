# BUILDORA 60 — Redis & BullMQ Infrastructure Evaluation Report

> **Date:** 2026-12-03  
> **Status:** **WAITING FOR USER APPROVAL** (Not installed in `services/backend/api`; evaluate paid/managed Redis before provisioning)

---

## 1. Current State Audit
- `services/backend/api/package.json` contains **zero** Redis (`ioredis`, `redis`) or BullMQ (`bullmq`) packages.
- `.env.example` lists placeholder keys (`REDIS_HOST`, `REDIS_PORT`, `REDIS_PASSWORD`), which are unused at runtime.
- Email/SMS notifications (`PlatformNotificationService`), database persistence, and catalog reads run in-process without a queue worker.

---

## 2. Workload Evaluation: Where Redis / BullMQ Is Actually Justified
1. **Recommended Use Cases at Scale:**
   - Retryable async email/SMS notification dispatch (`SendGrid`/`Resend`, `Twilio`/`MSG91`) with exponential backoff so slow third-party gateways never delay HTTP responses.
   - PDF invoice generation / scheduled settlement batch jobs and image post-processing.
   - Shared cross-instance storefront read cache + rate limiting if horizontally scaling beyond 1 Render instance.
2. **What Must Remain Synchronous:**
   - Critical Razorpay signature verification, checkout stock/price validation, wallet debits/credits, and COD order placement MUST remain synchronous transactional paths (never offloaded into fire-and-forget queues).
3. **Graceful Degradation Requirement:**
   - When introduced upon approval, configure idempotent job IDs (`dedupKey`), failed-job dead-letter inspection, TLS credentials (`REDIS_URL` / `REDIS_PASSWORD`), and automatic synchronous fallback if Redis is temporarily unavailable.
