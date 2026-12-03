# BUILDORA 60 – Delivery Partner Phase 9: Maps Provider Integration

## 1. Audited Map & Routing Configuration
- **Configured Map Tile Provider:** OpenStreetMap (`https://tile.openstreetmap.org/{z}/{x}/{y}.png`), matching `mobile/customer-app` (`DeliveryTrackingMap`) and `apps/customer-web` (`DeliveryLocationMap`).
- **Paid Map SDK Status:** Neither Google Maps Flutter SDK, Mapbox SDK, nor a backend-proxied Directions/OSRM API is configured in BUILDORA 60. No API keys exist or are embedded in source code.
- **Selected Flutter Architecture:**
  - In-app interactive Web-Mercator Slippy-Tile OpenStreetMap canvas (`LiveTrackingMapWidget`) plotting projected `Pickup` (Vendor Warehouse), `Live Partner` (GPS), and `Customer Destination` markers plus coordinate connector path, interactive pan/zoom reset, fallback degraded tile state (`tileNetworkEnabled` / error fallback), and non-fabricated status cards.
  - External turn-by-turn navigation via `url_launcher` (`PickupNavigationService`) opening device-installed Google Maps / Apple Maps / OSM using verified backend coordinates or formatted address fallback.
- **No Unapproved Paid Providers / Fake Routes:** Never embeds raw Google/Mapbox API keys or reports straight-line Haversine distance as road driving distance/ETA.
