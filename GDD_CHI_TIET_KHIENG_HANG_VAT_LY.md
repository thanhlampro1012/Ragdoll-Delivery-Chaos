# GAME DESIGN DOCUMENT (GDD Update 1.2): KHIÊNG HÀNG VẬT LÝ CO-OP (*RAGDOLL DELIVERY CHAOS*)

## 1. Móc Câu Thuật Toán Đề Xuất (`Recommended For You` 2026)
- **Thể loại:** Vận chuyển vật lý tổ đội hài hước (*Co-op Physics Ragdoll Delivery*, 1–4 người/nhóm).
- **Lý do tự động hút người chơi:**
  1. **Hiểu luật trong 5 giây đầu (`Low First-Play Bounce`):** Vừa vào phòng đã thấy kiện hàng phát sáng trước cầu treo, bấm 1 nút móc dây là kéo đi ngay.
  2. **Hệ số thưởng Đồng Đội (`Intentional Co-Play`):** Mỗi đồng đội cùng móc dây vào kiện hàng cộng thêm **`+25% Xu Giao Hàng`** ở vạch đích (4 người = `x1.75 Xu`), thúc đẩy người chơi chủ động mời bạn bè vào chung phòng.
  3. **Máy tạo Clip Viral (`Roblox Moments` & TikTok):** Cơn gió đèo bất ngờ, búa quả lắc và nút **`Đẩy Bạn Bè [G]`** tạo ra những pha 1 người trượt chân trên sàn băng kéo cả 3 người bạn lăn lông lốc nhưng vẫn kịp dùng Balô Phản Lực cứu thùng hàng ở giây cuối.

## 2. Cấu Trúc 5 Chặng Địa Hình Vật Lý (`0M -> 500M` | `1,500 Studs`)
- **Chặng 1 (`0M – 100M` - Cầu Treo Gió Tạt):** Cầu gỗ hẹp không lan can, cứ 9 giây gió núi đổi chiều thổi dạt ngang.
- **Chặng 2 (`100M – 200M` - Thung Lũng Búa Đập Vật Lý):** 4 quả lắc khổng lồ đung đưa lệch pha hất ngã Ragdoll người đi ẩu.
- **Chặng 3 (`200M – 300M` - Sàn Băng Trơn & Cầu Kính Vỡ):** Nửa đầu mặt băng `Friction = 0.03` có vệt bụi trượt dưới đáy thùng, nửa sau **21 tấm Cầu Kính Vỡ** nứt cảnh báo `1.45s` rồi vỡ `4.0s` buộc cả đội chạy liên tục không dừng.
- **Chặng 4 (`300M – 400M` - Trục Quét Xoay Liên Hoàn & Đệm Nhún):** 4 thanh Neon xoay ngược chiều kèm **Đệm Bạt Lò Xo** mép khó để bật nhảy qua đầu thanh quét.
- **Chặng 5 (`400M – 500M` - Đá Tảng Lăn Đỉnh Đèo & Cổng Pháo Giấy 500M):** Chu kỳ **Đá Tảng Lăn** mỗi `6.5s` theo 3 làn `{-9, 0, +9}`; chạm mốc `500M` nổ pháo giấy, hiện **Bảng Tổng Kết Hợp Đồng**, thưởng **`+20% Xu Hoàn Hảo`** (nếu độ bền `>= 80%`) và **`x1.5 Xu`** nếu bật **Đèo Bão Tố Hardcore**.
- **Chống ức chế (`Anti-Ragequit Checkpoints`):** Cứ mỗi `100M` có một Đảo Trạm Lưu rộng rãi; nếu thùng hàng rơi vực hoặc nổ hết `100% Độ Bền`, kiện hàng mới được cấp ngay tại Trạm `100M` gần nhất vừa đạt được!

## 3. Kinh Tế F2P (`Xu Giao Hàng`), Giữ Chân 7 Ngày & Gói Kiếm Robux
- **Nâng cấp F2P, Skin Dây, Điểm Danh 7 Ngày, Nhiệm Vụ & Huy Hiệu:** `Găng Tay Nam Châm` (`150 Xu`), `Giày Đinh Leo Đèo` (`220 Xu`), `Bọc Bong Bóng Chống Sốc` (`110 Xu`), 3 Skin Dây F2P (`ElectricCyan 180 Xu`, `MagmaOrange 320 Xu`, `NeonEmerald 500 Xu`), **Quà Điểm Danh 7 Ngày** (`50 -> 250 Xu + 3 lượt [G]`), 3 **Nhiệm Vụ Hàng Ngày** (làm mới UTC), 4 **Thành Tích/Huy Hiệu (`BadgeService`)**, **Bảng Vinh Danh Speedrun (`BestRunSeconds`)**, **3 Hô Hiệu Co-op (`TIẾN! / DỪNG! / CỨU!`)**, và 3 **Giftcodes** (`SHIPPER500`, `TROLLBRO`, `UPDATE11`).
- **3 Gamepasses:** `Balô Phản Lực Cứu Nguy [Q]` (`129 R$`), `Dây Thừng Vàng VIP x1.5 Xu + Tên Vàng` (`149 R$`), `Mũ Bảo Hộ Chống Văng -40%` (`79 R$`).
- **3 Developer Products:** `+3 Lượt Sóng Đẩy Trêu Bạn [G]` (`39 R$`), `Hàn Đầy 100% Thùng & Khiên Bất Tử 10s` (`29 R$`), `Trực Thăng Cẩu Tới Trạm 100M Kế Tiếp` (`49 R$`).


## Nhật Ký Kiểm Định Chéo v2.3 (Cross-Audit Hardened Release)
- **Vật lý Dây Thừng Lò Xo Giảm Chấn (`CargoAndRopeService.luau`)**: Thay thế `RopeConstraint` vật lý nối ngang qua ranh giới Network Ownership bằng hệ lực kéo điều tốc tỷ lệ $F = m \cdot k_P (v_{\text{mục tiêu}} - v_{\text{hiện tại}})$ có khoảng đệm `5.2 studs`, đổi màu `Beam` trực quan theo độ căng dây và tự bật chốt an toàn khi kéo giãn quá giới hạn.
- **Xung lực Ragdoll & Gió Đèo chuẩn Multiplayer (`ClientImpulseEvent`)**: Thi hành `ApplyImpulse` cho Ragdoll, Gió Đèo, Balô Phản Lực `[Q]` và Đẩy Bạn `[G]` trực tiếp trên Client sở hữu `HumanoidRootPart`, kèm cầu đệm lăn vô hình `RagdollBumperSphere` và cảnh báo gió đèo trước 2 giây.
- **Va Đập Giảm Tốc Thực Tế ($\Delta v$) & Âm Thanh Nổ Độc Lập**: Tính hư hại thùng theo giảm tốc đột ngột $\Delta v \ge 24\text{ studs/s}$, thêm hồi chiêu `0.85s` khi Búa/Thanh Quét đập trúng kiện hàng, và phát tiếng nổ trên neo âm thanh độc lập ngoài `Workspace`.
- **Chống Gian Lận & Chống Mua Nhầm Robux**: Kiểm tra biên mặt cầu (`|X| <= 18, Y >= -2.5`) trước khi trao thưởng Checkpoint `100M`, chặn mở bảng thanh toán Khiên/Trực Thăng khi không cần thiết, thu gọn cụm nút Mobile còn `396px` và hiển thị trực tiếp số dư `Xu Giao Hàng`.
