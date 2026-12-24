# Release Checklist — Ragdoll Delivery Chaos (Khiêng Hàng Vật Lý Co-op)

Danh sách kiểm tra kỹ thuật, playtest Studio và chuẩn bị media DevOrbit trước khi publish public.
*(Xem thêm [CHECKLIST_PHAT_HANH_LIVE.md](CHECKLIST_PHAT_HANH_LIVE.md).)*

## 1. Kiểm tra tự động
- [x] `Python 3.13`, `Rojo 7.4.4`, `Selene 0.27.1`, `luau-lsp`.
- [x] Đồng bộ 3 lớp (`src/`, `Ragdoll_Delivery_Chaos_MVP.rbxlx`, `Ragdoll_Delivery_Chaos_Package.rbxmx`, `sourcemap.json`).
- [x] `python -X utf8 tools/build_packages.py` đạt **`[BUILD PACKAGES PASSED]`** (`0 : any`, `0 SetAsync`, `0` API deprecated, `Selene 0/0`, `Rojo OK`, **`luau-lsp` 0 lỗi**, **`test_invariants.py` 7/7 PASS**).
- [x] CI `.github/workflows/ci.yml` tự cài Rokit `v1.2.0` + `luau-lsp` và chạy cả `verify_project.py` lẫn `test_invariants.py`.
- [x] `DataManager.luau` có `SessionLock` (TTL 300s), `IsLoading`, `IsReady`, `UpdateAsync` và lưu bền `ProcessedReceipts` (FIFO 50 ID).

## 2. Playtest Matrix (Roblox Studio / Private Server)
- [ ] **5 Chặng 500M & Checkpoints:** Kéo hàng qua Cầu Treo, Thung Lũng Búa, Sàn Băng & Cầu Kính Vỡ 21 ô, Trục Quét Xoay, Dốc Đích 500M (Đá lăn).
- [ ] **Chế độ chơi & Vật lý Co-op:** Móc dây `[R]`, Jetpack `[Q]`, Đẩy bạn `[G]`, Quăng dây cứu bạn `[E]`, Bom Hẹn Giờ, Đèo Bão Tố Hardcore (`x1.5`), 5 Biến thể đèo (`LowGravity`, `GoldenRush`, `SlipperyChaos`, `MeteorShower`).
- [ ] **Retention & Shop:** Điểm danh 7 ngày, Nhiệm vụ ngày, Thành tích, Bảng xếp hạng 3D Trạm 0M, Skin dây thừng & Vệt chạy 3D, Giftcode (`SHIPPER500`, `TROLLBRO`, `UPDATE11`), Đồ họa 3 cấp (`Low`/`Medium`/`High`), Song ngữ EN/VI.

### Device Emulator (bắt buộc kiểm cả **EN** và **VI**)
| Cỡ màn hình | Chế độ | Kiểm tra chính | EN | VI |
| :--- | :--- | :--- | :---: | :---: |
| `320×568` | Dọc · Touch | Nút `[R]` / `[Q]` / `[G]`, Mini-map, Shop/Quests không cắt chữ | [ ] | [ ] |
| `390×844` | Dọc · Touch | Không vướng thumbstick/jump, đồng hồ Speedrun & thanh bền thùng rõ | [ ] | [ ] |
| `844×390` | Ngang · Touch | Roblox topbar inset không che tổng kết 500M / nút âm thanh | [ ] | [ ] |
| `768×1024` | iPad | Quan sát tốt độ căng dây & cảnh báo gió/đá lăn | [ ] | [ ] |
| `1920×1080` | PC | Kiểm tra cấp đồ họa `High` (Bóng, Tuyết, Mây 3D, DOF) & `Low` | [ ] | [ ] |

## 3. Asset ID, Badge ID & DataStore trước khi Publish LIVE
Điền đủ **6 Asset ID** vào [MonetizationConfig.luau](src/shared/MonetizationConfig.luau) và đổi **`DEV_FREE_TEST_IN_STUDIO = false`**:

| Loại | Key | Giá | ID |
| :--- | :--- | :---: | :---: |
| GamePass | `JetpackSavePass` | 129 R$ | `0` |
| GamePass | `GoldenRopeVIP` | 149 R$ | `0` |
| GamePass | `HeavyHelmetPass` | 79 R$ | `0` |
| DevProduct | `TrollBananaPack` | 39 R$ | `0` |
| DevProduct | `InstantCrateShield` | 29 R$ | `0` |
| DevProduct | `HelicopterSkipStage` | 49 R$ | `0` |

Điền thêm trong [GameConfig.luau](src/shared/GameConfig.luau) và [DataManager.luau](src/server/DataManager.luau):
- **4 `RobloxBadgeId`** trong `GameConfig.ACHIEVEMENTS`: `FirstSummit500M`, `StormSurvivor`, `GuardianAngel`, `PerfectShipper`.
- Đổi `DATASTORE_NAME` khỏi `"RagdollDelivery_Data_v1"` (ví dụ `"RagdollDelivery_LIVE_v1"`).

Chạy cổng kiểm tra cuối trước khi mở public:
```powershell
python -X utf8 tools/build_packages.py; python -X utf8 tools/verify_project.py --release
```

## 4. Ảnh thật & Clip cho Roblox / DevOrbit
- [ ] Đối chiếu Icon `512×512` và ảnh in-game thật (`16:9`) trong `assets/`.
- [ ] Quay 1 clip `10–15s` cảnh kéo thùng qua Búa Đập / Cầu Kính Vỡ + cán đích 500M.
- [ ] Thay ảnh `D:\GITHUB\DevOrbit\media\covers\ragdoll-delivery-chaos.jpg`, sau đó chạy trong `D:\GITHUB\DevOrbit`:
```powershell
python scripts/media_variants.py; python scripts/media_variants.py --check
```
- [ ] Bật API Services trên bản thử riêng, test `SessionLock` & `ProcessReceipt`, mở Public sau khi PASS hết.
