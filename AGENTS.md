# AGENTS.md — QUY TẮC KIẾN TRÚC & AI AGENT CHO ANTIGRAVITY IDE (GAME 07: RAGDOLL DELIVERY CHAOS)

Tệp này cung cấp ngữ cảnh chuẩn xác cho các AI Agent trong **Antigravity IDE (Anti IDE)** khi phát triển dự án **Khiêng Hàng Vật Lý Co-op (`Ragdoll Delivery Chaos` — Update 1.3)**.

## 1. Kiến Trúc Rojo & Luau Strict Mode (14 Module `--!strict` | 12 `RemoteEvents`)
- Mọi tệp trong `src/` bật `--!strict` (khai báo trong `.luaurc`).
- Ánh xạ `default.project.json`:
  - `src/shared/` -> `ReplicatedStorage.Shared` (`GameConfig`, `MonetizationConfig`, `RemotesInit`, `Locale`)
  - `src/server/` -> `ServerScriptService.Server` (`Main.server`, `AnalyticsTracker`, `CourseBuilder`, `CargoAndRopeService`, `HazardDirector`, `RagdollManager`, `DataManager`, `MonetizationService`)
  - `src/client/` -> `StarterPlayer.StarterPlayerScripts.Client` (`DeliveryHUD.client`, `CameraAndRagdollFX.client`)

## 2. Hợp Đồng Tên Instance 3D Bắt Buộc Giữ Nguyên (`3D Anchor Contract`)
- `Workspace.DeliveryCourse` (`Folder`):
  - `TrackSegments` (chứa `StartDepotPlatform`, `CarrierSpawn`, `DepotLeaderboardBoard`, `StormModeConsole`, `CargoSelectorConsole`, và 5 mặt đường chặng từ `Z = 0` về `Z = -1500`).
  - `MovingHazards` (`Folder` chứa các Part có Attribute `HazardKind = "Pendulum" | "Spinner"`, `BaseZ`, `PhaseOffset`, `SpinSpeed`).
  - `Checkpoints` (`Folder` chứa `CheckpointPad_1..5` & `CheckpointArch_1..5` tại mỗi `-300 studs` tương đương `100M`).
  - `BouncePads`, `DynamicHazards` (`RollingBoulder`), `GlassBridgeTiles` (21 tấm kính nứt vỡ Chặng 3), `MountainScenery` (hậu cảnh núi Low-Poly & biển mây `CanCollide = false`).
- `Workspace.ActiveCargoCrate` (`Part` do `CargoAndRopeService` sinh động, bắt buộc giữ `SetNetworkOwner(nil)` trên Server và dùng Dây Lò Xo Giảm Chấn + `Beam` hiển thị, không dùng `RopeConstraint` vật lý giữa 2 Client).

## 3. Quy Tắc Vật Lý, Bảo Mật & Đóng Gói
1. **Khóa Quyền Vật Lý Kiện Hàng:** Mọi thay đổi lên `ActiveCargoCrate` phải giữ `SetNetworkOwner(nil)`, điều tiết lực qua `TeamPullForce` (`VectorForce`), và dùng `ApplyHazardHit` cho đòn đập từ chướng ngại vật (không gán trực tiếp `AssemblyLinearVelocity` kèm `ApplyDamageToCrate` gây trừ đúp Delta-V).
2. **Ragdoll An Toàn R15/R6:** Khi bật `PlatformStand = true`, luôn khóa đồng bộ `JumpPower = 0`, `JumpHeight = 0`, `HumanoidStateType.Jumping = false` và khôi phục đầy đủ qua `RagdollManager.RecoverFromRagdoll` / `task.delay`.
3. **Client FX An Toàn 60 FPS Mobile:** Không bao giờ đặt `Highlight` hoặc `OnboardingGuideBeam` làm con trực tiếp của `ActiveCargoCrate` (luôn neo cố định ngoài `Workspace` để tránh lỗi khóa `Parent` khi thùng nổ/đổi hợp đồng).
4. **Đồng Bộ & Kiểm Định Sau Mỗi Thay Đổi:** Chạy `python tools/build_packages.py` (build `.rbxlx`, `.rbxmx`, `sourcemap.json`, chạy `tools/verify_project.py` đối chiếu từng ký tự mã nguồn XML và `selene src`) đạt `[BUILD PACKAGES PASSED]`. Khi chuyển `LIVE`, kiểm định thêm bằng `python tools/verify_project.py --live`.
