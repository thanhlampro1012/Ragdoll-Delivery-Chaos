# CHECKLIST VIỆC BẠN CẦN LÀM ĐỂ PHÁT HÀNH LIVE — RAGDOLL DELIVERY CHAOS (UPDATE 1.3)

Toàn bộ mã nguồn (`14` module `--!strict`, `12` `RemoteEvents`), **Song Ngữ Quốc Tế (`EN` Global mặc định + tự nhận diện `VI` + nút đổi nóng `EN / VI`)**, đồ họa 3 cấp bậc (`LOW / MED / HIGH`), 5 Biến Thể Chuyến Hàng, 6 Vệt Chạy 3D, nhạc nền BGM, ảnh quảng bá không chữ và GitHub Actions CI đều đã hoàn thiện & kiểm định `100%`. Dưới đây là **6 bước thực tế** bạn cần trực tiếp thao tác trên **Roblox Studio** & **Roblox Creator Hub** để đưa game lên phát hành chính thức (`LIVE`) toàn cầu.

---

## Bước 1 — Playtest Thực Tế Trong Roblox Studio (15–20 phút)

Mở trực tiếp file `Ragdoll_Delivery_Chaos_MVP.rbxlx` trong **Roblox Studio** và kiểm tra lần lượt 3 chế độ:

- [ ] **Test Solo (`F5`):**
  - [ ] Kiểm tra nút chuyển ngôn ngữ **`EN / VI`** trên TopBar: xác nhận toàn bộ HUD, Shop, Nhiệm Vụ, Thẻ Tân Thủ và thông báo từ Server chuyển mượt giữa **Tiếng Anh Quốc Tế** và **Tiếng Việt** tức thì.
  - [ ] Kiểm tra 3 cấp bậc đồ họa bằng nút **`HIGH / MED / LOW`** (`CAO / VỪA / THẤP`) trên góc phải TopBar (hoặc phím **`[V]`**): xác nhận cấp `HIGH` hiện đầy đủ tuyết rơi, mây 3D, đèn lồng, khinh khí cầu `500M`, còn cấp `LOW` tắt bóng động & mượt rõ rệt.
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

## Bước 3 — Publish Game & Cấu Hình Creator Hub (Chuẩn Phát Hành Quốc Tế)

- [ ] Trong Roblox Studio: chọn **`File → Publish to Roblox...`**, đặt tên **`Ragdoll Delivery Chaos [CO-OP]`** (tạm để `Private` trong lúc gắn ID).
- [ ] Vào **`Home → Game Settings → Security`**: bật **`Enable Studio Access to API Services`** (bắt buộc để `DataStore` lưu tiến trình).
- [ ] Vào **`Home → Game Settings → Communication`**: bật **`Enable Microphone` (Spatial Voice)** để người chơi Co-op nói chuyện & tạo clip viral.
- [ ] Mở **Roblox Creator Hub** → chọn Experience vừa tạo:
  - [ ] **Places / Media:** Upload **Thumbnail `16:9`** (`assets/thumbnail_16x9.jpg`) và **Game Icon `1:1`** (`assets/game_icon_1x1.jpg`) — cả 2 ảnh đều không dính chữ, dùng thẳng toàn cầu.
  - [ ] **Description (Tiếng Anh Global):** Dán mô tả chuẩn SEO (gợi ý):
    > `Team up (1-4 Players) to haul crazy physics cargo 500M up the mountain! Survive mountain wind gusts, pendulum hammers, glass bridges, spinning sweepers, rolling boulders & random run modifiers! Press [R] to hook rope (+25% Coins per teammate), [E] to rescue falling friends, and [G] to troll-shove! 🎁 Codes: UPDATE11, SHIPPER500, TROLLBRO`
  - [ ] **Localization → Settings:** Bật **`Automatic Text Capture`** + **`Automatic Translation`** để Roblox tự dịch tự động từ Tiếng Anh gốc sang **16+ ngôn ngữ toàn cầu** (Tây Ban Nha, Bồ Đào Nha, Nhật, Hàn, Pháp, Đức...) — riêng người chơi Việt Nam đã có sẵn bản dịch Tiếng Việt tự nhiên tích hợp trong game!
  - [ ] **Audience → Content Maturity Questionnaire:** Trả lời bảng khảo sát để nhận nhãn **`Minimal (All Ages)`** (bắt buộc để thuật toán đề xuất toàn cầu cho mọi độ tuổi).

---

## Bước 4 — Tạo 6 Sản Phẩm Robux (+ 4 Huy Hiệu Tùy Chọn)

Vào **Creator Hub → Monetization**, tạo đủ 6 mục dưới đây (nhớ tích bật **`Regional Pricing`** để tối ưu doanh thu toàn cầu) rồi ghi lại **ID dạng số**:

### A. 3 Gamepasses (`Monetization → Passes`)
| Khóa trong code | Tên Tiếng Anh Global trên Store | Giá gợi ý | ID thật của bạn |
| :--- | :--- | :---: | :--- |
| `JetpackSavePass` | Emergency Jetpack `[Q]` | `99–149 Robux` | `________________` |
| `GoldenRopeVIP` | Golden VIP Rope (`x1.5 Coins`) | `149–199 Robux` | `________________` |
| `HeavyHelmetPass` | Heavy Safety Helmet (`-40% Knockback`) | `69–99 Robux` | `________________` |

### B. 3 Developer Products (`Monetization → Developer Products`)
| Khóa trong code | Tên Tiếng Anh Global trên Store | Giá gợi ý | ID thật của bạn |
| :--- | :--- | :---: | :--- |
| `TrollBananaPack` | +3 Troll Shove Shockwaves `[G]` | `19–29 Robux` | `________________` |
| `InstantCrateShield` | 100% Repair & 10s Invincible Shield | `25–39 Robux` | `________________` |
| `HelicopterSkipStage` | Helicopter Airlift (Skip Stage) | `49–69 Robux` | `________________` |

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
