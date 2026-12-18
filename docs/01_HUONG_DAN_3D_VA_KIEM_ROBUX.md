# HƯỚNG DẪN TÙY BIẾN MAP 3D, GẮN ROBUX & TỐI ƯU THUẬT TOÁN RFY 2026 (GAME 07 — UPDATE 1.3)

## 1. Bung Đường Đèo 500M Ra Chỉnh Sửa 3D Trong Studio
- Mở `Ragdoll_Delivery_Chaos_MVP.rbxlx` ở chế độ Edit -> bật `Command Bar` -> dán toàn bộ file `STUDIO_COMMAND_BAR_BUILD_MAP.luau` -> nhấn `Enter`.
- Trang trí thêm vách núi đá Low-Poly hai bên vực hoặc biển báo hài hước nhưng giữ nguyên các tên neo trong `AGENTS.md`: `DeliveryCourse`, `TrackSegments` (`DepotLeaderboardBoard`, `StormModeConsole`, `CargoSelectorConsole`), `MovingHazards`, `Checkpoints`, `BouncePads`, `DynamicHazards`, `GlassBridgeTiles`.
- Sau mỗi lần sửa code trong `src/`, chạy 1 lệnh `python tools/build_packages.py` để đồng bộ lại `.rbxlx`, `.rbxmx`, `sourcemap.json` và tự động kiểm định.

## 2. Gắn ID Robux & Huy Hiệu Thật Trên Creator Hub
- Trong Creator Hub -> `Monetization`: tạo 3 Passes & 3 Developer Products khớp `src/shared/MonetizationConfig.luau`, tích bật **`Regional Pricing`**, bật **`Localization -> Automatic Translation`** (Global 16+ ngôn ngữ), dán 6 ID thật, đặt `DEV_FREE_TEST_IN_STUDIO = false`, và đổi `DATASTORE_NAME` trong `src/server/DataManager.luau` thành `"RagdollDelivery_LIVE_v1"`.
- (Tùy chọn) Tạo 4 Badges trên Creator Hub và dán `RobloxBadgeId` vào `GameConfig.ACHIEVEMENTS` (`FirstSummit500M`, `StormSurvivor`, `GuardianAngel`, `PerfectShipper`).

## 3. Công Thức Quay Clip `Roblox Moments` & TikTok Kéo Traffic Tự Động
- Bật **Spatial Voice (Microphone)** trong `Game Settings -> Communication`.
- Chọn `Kiện Hàng Bom Hẹn Giờ` tại Trụ Đổi Kiện Hàng + bật **Đèo Bão Tố (x1.5 Xu)** tại Trạm `0M`, kéo qua **Cầu Kính Vỡ** ở Chặng 3 (`250M–300M`) rồi quăng dây cứu đồng đội thoát vực (`+15 Xu`) hoặc dùng **`[Q] Balô Phản Lực`** cứu pha rơi vực ở giây cuối!
