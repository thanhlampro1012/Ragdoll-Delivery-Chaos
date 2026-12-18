# CHECKLIST VIỆC BẠN CẦN LÀM ĐỂ PHÁT HÀNH LIVE — RAGDOLL DELIVERY CHAOS (UPDATE 1.3)

Toàn bộ mã nguồn (`13` module `--!strict`, `12` `RemoteEvents`), đồ họa 3 cấp bậc (`THẤP / VỪA / CAO`), 5 Biến Thể Chuyến Hàng, 6 Vệt Chạy 3D, nhạc nền BGM, ảnh quảng bá và GitHub Actions CI đều đã hoàn thiện & kiểm định `100%`. Dưới đây là **6 bước thực tế** bạn cần trực tiếp thao tác trên **Roblox Studio** & **Roblox Creator Hub** để đưa game lên phát hành chính thức (`LIVE`).

---

## Bước 1 — Playtest Thực Tế Trong Roblox Studio (15–20 phút)

Mở trực tiếp file `Ragdoll_Delivery_Chaos_MVP.rbxlx` trong **Roblox Studio** và kiểm tra lần lượt 3 chế độ:

- [ ] **Test Solo (`F5`):**
  - [ ] Kiểm tra 3 cấp bậc đồ họa bằng nút **`CAO / VỪA / THẤP`** trên góc phải TopBar (hoặc phím **`[V]`**): xác nhận cấp `CAO` hiện đầy đủ tuyết rơi, mây 3D, đèn lồng, khinh khí cầu `500M`, còn cấp `THẤP` tắt bóng động & mượt rõ rệt.
  - [ ] Kiểm tra âm thanh bằng nút **`LOA / SFX / TẮT`**: xác nhận **nhạc nền BGM (`Paradise Falls`)** và **5 âm thanh SFX** trong `src/shared/GameConfig.luau` phát tiếng bình thường trên tài khoản của bạn. *(Nếu âm thanh nào bị Roblox Audio Privacy chặn im lặng, chọn âm thanh miễn phí mới trên Creator Store và thay ID vào `GameConfig.SOUNDS`.)*
  - [ ] Tại Trạm `0M`, thử bấm **`[E]`** ở **Trụ Đổi Kiện Hàng** (5 loại hàng, gồm *Bom Hẹn Giờ*) và **Trụ Đèo Bão Tố** (`x1.5 Xu`).
  - [ ] Móc dây **`[R]`**, kéo qua đủ 5 chặng (Cầu Treo Gió Tạt → Búa Quả Lắc + Đệm Nhún → Sàn Băng + Cầu Kính Vỡ → Thanh Quét → Đá Lăn Chặng 5) tới Đích `500M`.
  - [ ] Mở **Cửa Hàng (`[B]`)**: thử nhập 3 Giftcode (`SHIPPER500`, `TROLLBRO`, `UPDATE11`), mua Găng Tay, Giày Đinh, Bùa May Mắn `+15%`, Skin Dây, Vệt Chạy 3D (`Trail`); mở **Nhiệm Vụ (`[M]`)** nhận Quà Điểm Danh Ngày 1.
  - [ ] Thử bấm **`[Q]` (Balô Phản Lực)** khi nhảy ra ngoài mép cầu xem có tự kéo ngược về tim cầu an toàn không.
- [ ] **Test Co-op 2 người (`Test → Local Server → 2 Players → Start`):**
  - [ ] Thử để 1 nhân vật ngã/ra sát mép cầu và nhân vật kia bấm **`[E]` Quăng Dây Cứu Đồng Đội**.
  - [ ] Thử bấm **`[G]` Đẩy Bạn Bè** (xem vòng sóng xung kích 3D) và bấm **`Z / X / C`** (Hô Hiệu `TIẾN! / DỪNG! / CỨU!`).
- [ ] **Test Điện Thoại (`Test → Device → iPhone / Android`):**
  - [ ] Xác nhận game tự chọn mặc định đồ họa **`VỪA`**, bấm đổi sang **`THẤP`** không bị khựng.
  - [ ] Kiểm tra cụm nút đáy (`396px`) không bị chồng lên cần điều khiển cảm ứng (joystick) và chữ tiếng Việt dễ đọc.

---

## Bước 2 — Tùy Biến Thêm Mesh 3D Trong Studio *(Tùy chọn)*

Bản hiện tại đã có đầy đủ kiến trúc 3D Low-Poly (Kho Hàng `0M`, Xe Tải Giao Hàng, 14 cây thông, núi, cụm mây 3D, Cúp Vàng, Khinh Khí Cầu `500M`). Nếu muốn gắn thêm Mesh/Model miễn phí từ **Creator Store**:

- [ ] Ở chế độ Edit trong Studio, mở **Command Bar**, dán toàn bộ nội dung file `STUDIO_COMMAND_BAR_BUILD_MAP.luau` và nhấn `Enter` để bung map ra `Workspace.DeliveryCourse`.
- [ ] Chỉ thêm vật trang trí (`CanCollide = false`), **tuyệt đối không đổi tên** các thư mục/Part neo trong `AGENTS.md`:
  `DeliveryCourse`, `TrackSegments`, `MovingHazards`, `Checkpoints`, `BouncePads`, `DynamicHazards`, `GlassBridgeTiles`, `MountainScenery`, `DepotLeaderboardBoard`, `StormModeConsole`, `CargoSelectorConsole`.

---

## Bước 3 — Publish Game & Cấu Hình Creator Hub

- [ ] Trong Roblox Studio: chọn **`File → Publish to Roblox...`**, đặt tên **`Ragdoll Delivery Chaos`** (tạm để `Private` trong lúc gắn ID).
- [ ] Vào **`Home → Game Settings → Security`**: bật **`Enable Studio Access to API Services`** (bắt buộc để `DataStore` lưu tiến trình).
- [ ] Vào **`Home → Game Settings → Communication`**: bật **`Enable Microphone` (Spatial Voice)** để người chơi Co-op nói chuyện & tạo clip viral.
- [ ] Mở **Roblox Creator Hub** → chọn Experience vừa tạo → mục **Configure Experience / Places**:
  - [ ] Upload **Thumbnail `16:9`**: `assets/thumbnail_16x9.jpg`
  - [ ] Upload **Game Icon `1:1`**: `assets/game_icon_1x1.jpg`
  - [ ] Điền mô tả tiếng Việt + tiếng Anh ngắn gọn (kèm nhắc mã quà tân thủ **`UPDATE11`** & **`SHIPPER500`**).

---

## Bước 4 — Tạo 6 Sản Phẩm Robux (+ 4 Huy Hiệu Tùy Chọn)

Vào **Creator Hub → Monetization**, tạo đủ 6 mục dưới đây (nhớ tích bật **`Regional Pricing`** để tối ưu doanh thu toàn cầu) rồi ghi lại **ID dạng số**:

### A. 3 Gamepasses (`Monetization → Passes`)
| Khóa trong code | Tên gợi ý | Giá gợi ý | ID thật của bạn |
| :--- | :--- | :---: | :--- |
| `JetpackSavePass` | Balô Phản Lực Cứu Nguy `[Q]` | `99–149 Robux` | `________________` |
| `GoldenRopeVIP` | Dây Thừng Vàng VIP (`x1.5 Xu`) | `149–199 Robux` | `________________` |
| `HeavyHelmetPass` | Mũ Bảo Hộ Chống Văng (`-40%` lực hất) | `69–99 Robux` | `________________` |

### B. 3 Developer Products (`Monetization → Developer Products`)
| Khóa trong code | Tên gợi ý | Giá gợi ý | ID thật của bạn |
| :--- | :--- | :---: | :--- |
| `TrollBananaPack` | Gói +3 Lượt Sóng Đẩy Bạn Bè `[G]` | `19–29 Robux` | `________________` |
| `InstantCrateShield` | Khiên Bất Tử 10s & Hàn 100% Thùng | `25–39 Robux` | `________________` |
| `HelicopterSkipStage` | Trực Thăng Cẩu Đội Qua Trạm `100M` | `49–69 Robux` | `________________` |

### C. 4 Badges chính thức *(Tùy chọn — `Engagement → Badges`)*
| Khóa trong `GameConfig.ACHIEVEMENTS` | Mô tả | Badge ID *(để `0` nếu chưa tạo)* |
| :--- | :--- | :--- |
| `FirstSummit500M` | Hoàn thành chuyến `500M` đầu tiên | `________________` |
| `StormSurvivor` | Về đích `500M` trong Đèo Bão Tố | `________________` |
| `GuardianAngel` | Quăng dây cứu đồng đội đủ 5 lần | `________________` |
| `PerfectShipper` | Về đích `500M` còn `>= 80%` độ bền thùng | `________________` |

---

## Bước 5 — Chuyển Sang Bản `LIVE` & Kiểm Định Chốt Cuối

Bạn có thể tự điền hoặc gửi 6 ID (và 4 Badge ID nếu có) cho Antigravity làm giúp tự động:

- [ ] Dán 6 ID thật vào `src/shared/MonetizationConfig.luau` và đổi `DEV_FREE_TEST_IN_STUDIO = false`.
- [ ] Đổi `DATASTORE_NAME` trong `src/server/DataManager.luau` từ `"RagdollDelivery_Data_v1"` thành **`"RagdollDelivery_LIVE_v1"`** để mở kho dữ liệu sạch cho ngày ra mắt.
- [ ] *(Nếu có)* Dán 4 `RobloxBadgeId` vào `src/shared/GameConfig.luau`.
- [ ] Chạy 2 lệnh kiểm định bắt buộc trong Terminal:
  ```powershell
  python tools/build_packages.py
  python tools/verify_project.py --live
  ```
  Cả 2 lệnh phải báo **`[BUILD PACKAGES PASSED]`** và **`[VERIFY PASSED]`**.
- [ ] Mở lại `Ragdoll_Delivery_Chaos_MVP.rbxlx` trong Roblox Studio → **`File → Publish to Roblox`** (cập nhật đè bản mới nhất) → chuyển Experience sang **`Public`**!

---

## Bước 6 — Soft-Launch & Kéo Người Chơi Đợt Đầu (Tuần 1–4)

- [ ] Rủ 2–4 người bạn vào chơi chung, quay **2–3 clip dọc 15–30 giây** các pha hài hước nhất (bị Búa đập văng rồi đồng đội quăng dây cứu, Bom Hẹn Giờ qua Cầu Kính Vỡ, Biến Thể *Trọng Lực Mặt Trăng* / *Mưa Thiên Thạch*).
- [ ] Đăng clip lên **Roblox Moments**, **TikTok**, **YouTube Shorts** gắn tên game `Ragdoll Delivery Chaos` + mã quà tân thủ **`UPDATE11`**.
- [ ] Sau 3–7 ngày có người chơi thật, kiểm tra **Creator Hub → Analytics**:
  - **Onboarding Funnel (4 bước):** `JoinedDepot` → `FirstRopeHooked` → `ReachedCheckpoint100M` → `CompletedFirst500M` (xem người chơi rớt nhiều nhất ở bước nào để tinh chỉnh độ khó).
  - **Economy (`LogEconomyEvent`):** theo dõi nguồn thu/chi `Xu Giao Hàng` để điều chỉnh giá Shop hoặc lên kế hoạch **Update 1.4 (Map 2 / Chế Độ Đua 2 Đội)**!
