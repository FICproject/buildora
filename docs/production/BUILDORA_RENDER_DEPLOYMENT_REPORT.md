# BUILDORA 60 — Git State & Render Deployment Report

> **Date:** 2026-12-03  
> **Git Push & Live Render Deployment Status:** **WAITING FOR USER APPROVAL**

---

## 1. Git Repository Audit (`git status --short`, `git branch -vv`, `git remote -v`)
- **Active Branch:** `main` tracking `origin/main` at `6ed2539`
- **Remote:** `origin -> https://github.com/FICproject/buildora.git`
- **Files Modified/Added by Customer Website / Mobile / Performance Work:**
  - `apps/customer-web/src/components/common/Header.tsx`, `CmsContentBlocks.tsx`, `utils/storefrontContent.ts`, `pages/HomePage.tsx`, `pages/DealsPage.tsx`
  - `services/backend/api/src/main.ts`, `database/platform-persistence.service.ts`, `modules/catalogue/controllers/catalogue.controller.ts`, `modules/products/controllers/products.controller.ts`
  - `mobile/customer-app/` (CMS sections, performance/startup/timeout optimizations, `.gitignore`, tests)
  - `docs/` reports
- **Unrelated Pre-Existing Workspace Changes (Left Untouched):**
  - `mobile/vendor-app/...`, `services/backend/api/src/modules/vendors/controllers/vendor.controller.ts`, `docs/mobile/VENDOR_APP_*`, `services/backend/api/uploads/product-images/`
  *(Should be committed separately from Customer Web/Mobile/Backend performance commits.)*

---

## 2. Render Infrastructure Audit (`render.yaml`)
- **Backend Service (`buildora-backend-api`):**
  - `buildCommand: pnpm install && pnpm --filter @buildora/backend-api build`
  - `startCommand: node services/backend/api/dist/main.js`
  - `healthCheckPath: /api/v1/health`
  - **Current Plan:** `plan: free`
- **Cold-Start Impact:**
  - Render `free` web services spin down after 15 minutes of zero inbound traffic and typically take ~30–50+ seconds to boot Node + NestJS + MongoDB Atlas connection on the first request.
  - Because client `connectTimeout` is `12s` and `receiveTimeout` is `25s`, a cold Render service can fail initial requests until warmed (mitigated slightly by 1x transient GET retry, but unsuitable for SLA production quick-commerce).
- **Recommended Production Upgrade (Do Not Activate Without Approval):**
  - Upgrade `buildora-backend-api` in `render.yaml` from `plan: free` to an always-on instance (`starter` or `standard`) in the Render Dashboard/YAML. Exact current pricing depends on Render account tier/billing UI (`render.com/pricing`, not queried externally in this session).
  - Do **not** deploy synthetic cron keep-alive pings against `free` tier as a substitute for always-on hosting.

---

## 3. Pre-Push & Post-Deploy Checklist (Waiting for Approval)
1. Stage only Customer Website + Backend Performance + Customer Mobile App changes (excluding unrelated vendor-app files and local `uploads/`).
2. Push to `origin/main` upon explicit user approval.
3. Verify Render build/runtime logs, `/api/v1/health`, `Content-Encoding: gzip`, and `x-buildora-view: mobile-home` against live `https://buildora-vl8k.onrender.com/api/v1`.
