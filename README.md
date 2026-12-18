# RAGDOLL DELIVERY CHAOS — Khiêng Hàng Vật Lý Co-op (Update 1.2)

[![Verify Ragdoll Delivery Chaos](https://github.com/thanhlampro1012/Ragdoll-Delivery-Chaos/actions/workflows/ci.yml/badge.svg)](https://github.com/thanhlampro1012/Ragdoll-Delivery-Chaos/actions/workflows/ci.yml)

![Ragdoll Delivery Chaos Cover Thumbnail](assets/thumbnail_16x9.jpg)

> **Bộ ảnh sẵn sàng tải lên Roblox Creator Hub:** Ảnh bìa/Thumbnail `16:9` ([assets/thumbnail_16x9.jpg](assets/thumbnail_16x9.jpg)) • Icon game `1:1` ([assets/game_icon_1x1.jpg](assets/game_icon_1x1.jpg))

Dự án hoàn chỉnh đánh thẳng vào nhánh **Physics Sandbox & Co-op** (nhánh tăng trưởng **6,3 lần** lên hơn `615,000 CCU` với **89% người chơi nằm ở game mới** trên Roblox cuối năm 2026). Tối ưu cho **Roblox Moments** (tự sinh clip ngã Ragdoll hài hước, quăng dây cứu bạn thoát vực, vòng sóng xung kích `[G]` đẩy bạn bè) và **Intentional Co-Play** (`+25% Xu` cho mỗi đồng đội cùng móc dây khiêng!).

## Cách Mở & Chạy Ngay Trong Antigravity IDE + Roblox Studio

1. Mở **Antigravity IDE** -> `File -> Open Folder` -> chọn thư mục dự án.
2. Đồng bộ gói & kiểm định toàn diện trong Terminal bằng 1 lệnh: `python tools/build_packages.py` (tự build `.rbxlx`, `.rbxmx`, `sourcemap.json`, chạy `verify_project.py`, 7 nhóm kiểm thử toán học `test_invariants.py` và `selene src`).
3. Mở trực tiếp **`Ragdoll_Delivery_Chaos_MVP.rbxlx`** trong **Roblox Studio** và nhấn **`Play (F5)`**:
   - Tại Trạm `0M`, bạn có thể bấm **`E`** tại **Trụ Đổi Kiện Hàng** (chọn 5 loại hàng, kể cả *Bom Hẹn Giờ*) hoặc **Trụ Đèo Bão Tố** (`Hardcore x1.5 Xu`), và xem **Bảng Vinh Danh 3D**.
   - Tiến lại gần kiện hàng đang phát sáng viền vàng (có **Tia Dẫn Đường 3D** nếu đứng xa `> 16 studs`), nhấn **`R`** (hoặc **`E`**) để móc dây lò xo giảm chấn.
   - Kéo kiện hàng vượt 5 chặng đèo vật lý dài **`500M`** (Cầu treo gió tạt có La Bàn Gió, Búa quả lắc + Bệ nhún, Sàn băng trơn + Cầu Kính Vỡ, Trục quét xoay + Bệ nhún, Đá tảng lăn Đỉnh Đèo) giữa **hậu cảnh núi đá Low-Poly & biển mây 3D**.
   - Phím tắt nhanh PC/Mobile: **`R`** (Móc/Tháo dây), **`Q`** (`PHẢN LỰC CỨU` tự kéo ngược về tim cầu & nháy sáng khi sắp rơi vực), **`G`** (`SÓNG ĐẨY BẠN BÈ` kèm vòng xung kích 3D), **`Z / X / C`** (Hô Hiệu Co-op **`TIẾN! / DỪNG! / CỨU!`**), **`B`** (`CỬA HÀNG`), **`M`** (`NHIỆM VỤ & HỒ SƠ`), **`H` / `?`** (Thẻ Hướng Dẫn 3 Bước), nút **`LOA`** tắt/mở toàn bộ SFX & gió nền, và bấm **`E`** cạnh đồng đội đang ngã/sát mép cầu để **Quăng Dây Cứu Bạn (`+15..25 Xu` theo chuỗi)**!

## Nhật Ký Nâng Cấp Toàn Diện (Update 1.2 — 13 Module `--!strict` | 12 `RemoteEvents`)
- **Phối hợp Co-op & Mobile HUD:** Cơ chế **Quăng Dây Cứu Đồng Đội** (`Beam` xanh ngọc `0.9s` + thưởng chuỗi `+5 Xu`/lần), **Tự động đưa bạn vào sát Trạm Checkpoint** khi tham gia giữa chặng (hồi sinh nhanh `2.5s`), **Thẻ Hướng Dẫn Tân Thủ 3 Bước 1 lần** (`?` / `[H]`), **3 nút Hô Hiệu Co-op 1 chạm** (`TIẾN! / DỪNG! / CỨU!`), **La Bàn Gió Đèo** cảnh báo sớm `2s`, **Thanh Mini-Map 5 chặng** có **Chấm Vị Trí Cá Nhân**, đếm ngược **`KHIÊN: Xs`** kèm **Quầng `ForceField` 3D**, nút tắt/mở **`LOA`** đồng bộ **Gió Núi Nền (`AmbientMountainWind`)**, nháy cảnh báo **`CỨU NGAY [Q]!`** khi trượt mép vực và **Tia Dẫn Đường 3D**.
- **Địa Hình, Kiện Hàng & Speedrun:** **Hậu cảnh núi đá Low-Poly 3D + 3 đỉnh biểu tượng 500M + biển mây dưới vực + `SunRays`/`Bloom`/`Terrain.Clouds`** đổi theo Bão Tố, 5 loại kiện hàng luân phiên gồm **Kiện Hàng Bom Hẹn Giờ (`260 Xu`, `48s/100M`)**, **Cầu Kính Vỡ** 21 ô (Chặng 3), **Đá Tảng Lăn** `6.5s` (Chặng 5), **2 Đệm Bạt Lò Xo** (Chặng 2 & 4), **Đổi màu & pháo sáng 3D Trạm Checkpoint khi mở khóa**, **Đèo Bão Tố (`x1.5 Xu`)**, **Trụ Đổi Kiện Hàng `0M`**, **Thưởng Giao Hàng Hoàn Hảo (`+20% Xu`)**, **Đồng Hồ Speedrun & Kỷ Lục `BestRunSeconds`**, **Kỷ Lục Cá Nhân mỗi `100M`** và **Tự cứu kiện hàng kẹt ngoài mép sau `3.5s`**.
- **Meta-Progression & Phân Tích Creator Hub:** **Quà Điểm Danh 7 Ngày Liên Tiếp**, **Bảng Tổng Kết 500M** (vinh danh `★KỶ LỤC MỚI!`), **Thẻ Hồ Sơ Shipper Cá Nhân**, **3 Skin Dây Thừng F2P** + Dây Vàng VIP, **3 Giftcodes** (`SHIPPER500`, `TROLLBRO`, `UPDATE11`), **Nhiệm Vụ Hàng Ngày**, **4 Thành Tích & Huy Hiệu (`BadgeService`)**, **Bảng Vinh Danh 3D Speedrun** và **`AnalyticsTracker`** (`AnalyticsService`).
- **Tối ưu 60 FPS Mobile (RAM 2GB–3GB), Bảo Mật & Chốt `LIVE`:** DataStore dùng **`UpdateAsync` merge an toàn** + `RequestSave` lưu nền không chặn `Heartbeat`/banner, mọi `OnServerEvent` kiểm tra `typeof`/độ dài/cooldown tách biệt, dọn sạch 100% bảng `[Player]`, Camera micro-shake/FOV động theo `dt`, chống trừ đúp Delta-V qua `ApplyHazardHit`, bộ kiểm thử bất biến 7 nhóm `tools/test_invariants.py`, **GitHub Actions CI** tự kiểm định mỗi lần push và kiểm định phát hành `python tools/verify_project.py --live`.
