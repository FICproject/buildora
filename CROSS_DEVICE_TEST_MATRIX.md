# BUILDORA 60 – Cross-Device Test Matrix

## 1. Web Build Verification Matrix

| Application | Command | Result | Scope Covered |
|---|---|---|---|
| `apps/customer-web` | `npm run build` (`tsc && vite build`) | Passed (exit `0`, `21.87s`) | TypeScript + Vite production bundle |
| `apps/vendor-web` | `npm run build` (`tsc && vite build`) | Passed (exit `0`, `17.36s`) | TypeScript + Vite production bundle |
| `apps/company-admin-web` | `npm run build` (`tsc && vite build`) | Failed on pre-existing `GlobalLogsPage.tsx(474,34)` TS2322 | Modified responsive files had 0 TS errors |
| `apps/platform-admin-web` | N/A | Scaffold only (`export {};`) | No UI implemented |

> Note: No Playwright E2E runner is configured in the repository; live browser screenshot testing across all 10 viewport widths (`320px` through `2560px+`) was not executed in this session.

## 2. Flutter Static Analysis & Widget Test Matrix

| Application | `flutter analyze` | `flutter test` | Notes |
|---|---|---|---|
| `mobile/customer-app` | 0 errors (14 pre-existing `info`/`warning` items in `customer_push_notification_service.dart`, `product_models.dart`, and `test/`) | `27/27` passed (`phase2_splash_onboarding_animations_test.dart`, `phase3_auth_test.dart`, `pdp_restructure_acceptance_test.dart`) | Includes `320×568` & `320×640` viewport checks |
| `mobile/vendor-app` | Passed (`No issues found!`, exit `0`) | `167 passed, 1 failed` | 1 pre-existing failure in `notifications_realtime_workflow_test.dart` (`AuthSessionNotifier registers push token...`); all dashboard/earnings/orders/commerce/warehouse widget tests passed |
| `mobile/delivery-app` | Passed (`No issues found!`, exit `0`) | `91 passed, 3 failed` | 3 pre-existing failures (`phase11_earnings_test.dart` Socket.IO test and 2 tests in `phase4_kyc_test.dart`); all `320×568` compact viewport & signature POD tests passed |
