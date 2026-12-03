# BUILDORA 60 — Customer Mobile App Performance Audit (Phase 16)

> **Audit Date:** 2026-12-02

---

## 1. Performance & Lifecycle Audit Findings

| Area | Finding | Status / Action Taken |
|---|---|---|
| **Startup & Splash** | `AppBootstrap.run` runs non-blocking while `StartupController` restores auth & location asynchronously | Verified clean |
| **Search Input** | `SearchSuggestionsNotifier` debounces queries by `300ms` and cancels superseded requests with Dio `CancelToken` | Verified clean |
| **Orders & Lists** | `CustomerOrdersNotifier`, `SupportTicketsNotifier`, `NotificationsNotifier` use server pagination (`page`, `limit: 20`) & `CancelToken` cancellation on filter change/dispose | Verified clean |
| **Socket.IO Lifecycle** | `OrderSocketNotifier` detaches on background (`paused`/`detached`), reconnects on resume, disconnects on logout, and deduplicates events via signature tracking | Upgraded to also listen for `membership.updated`, `order.ready_for_pickup`, and `delivery.partner.assigned` |
| **Image Caching & Bitmap Memory** | `BuildoraNetworkImage` used `CachedNetworkImage` without `memCacheWidth`/`memCacheHeight`/`maxWidthDiskCache`, and 2 commerce thumbnails (`checkout_screen.dart`, `order_summary_card.dart`) used uncached `Image.network` | **Optimized in Phase 16:** Added bounded `memCacheWidth`/`memCacheHeight` (clamped 96–1200px) + `maxWidthDiskCache: 1200` in `BuildoraNetworkImage`, and migrated Checkout & Order Summary thumbnails to `BuildoraNetworkImage` |
| **Controller & Timer Disposal** | Audited `TextEditingController`, `ScrollController`, `Timer`, `CancelToken`, and `StreamSubscription` across Phases 2–15 | Properly disposed in `dispose()` and `ref.onDispose()` |
| **Financial & Order Freshness** | Financial balances, payment verification, and active order statuses are never served from long-lived stale UI caches; Socket.IO events trigger targeted silent refreshes | Verified clean |

---

## 2. Measured Automated Test Execution Comparison
- **Pre-Phase 16 Full Suite (Phases 1–15, 120 tests):** `00:36 +120: All tests passed!` (`task-653`)
- **Post-Phase 16 Full Suite (Phases 1–16, 127 tests):** `00:25 +127: All tests passed!` (`task-803`)
- **Icon Font Tree-Shaking (`assembleRelease` stage before host AOT block):** `MaterialIcons-Regular.otf` reduced from `1,645,184` bytes to `28,004` bytes (`98.3%` size reduction).

> **Note:** On-device frame-time GPU/CPU profiling (DevTools Timeline / APK memory heap trace) was not measured because no Android emulator or physical device was connected in this workspace.
