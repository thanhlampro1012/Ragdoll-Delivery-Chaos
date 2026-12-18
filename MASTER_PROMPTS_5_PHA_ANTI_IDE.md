# BỘ MASTER PROMPTS 5 PHA — GAME 07: KHIÊNG HÀNG VẬT LÝ CO-OP (ANTI IDE)

Lưu sẵn tệp này ở thư mục gốc `Game_07_Ragdoll_Delivery_Chaos/` và yêu cầu Agent trong **Anti IDE** chạy **từng Prompt một** (kiểm tra `F5` trên Roblox Studio giữa các Pha).

## Pha 0 — Kiểm Định Khởi Động & Kết Nối Rojo
```text
Đọc `AGENTS.md`, `README.md`, `GDD_CHI_TIET_KHIENG_HANG_VAT_LY.md` và `src/shared/GameConfig.luau`. Chạy `python tools/verify_project.py` xác nhận toàn bộ 13 module `--!strict` và file `.rbxlx` đạt `[VERIFY PASSED]`, sau đó tóm tắt sơ đồ lực kéo vật lý `CargoAndRopeService` và sẵn sàng kết nối `rojo serve`. Không sửa code ở bước này.
```

## Pha 1 — Nâng Cấp Trải Nghiệm Tân Thủ & Hệ Thống Quăng Dây Cứu Bạn Dưới Vực
```text
Đọc `AGENTS.md`, `src/server/CargoAndRopeService.luau`, `src/server/RagdollManager.luau` và `src/client/DeliveryHUD.client.luau`.
1. Bổ sung cơ chế "Nắm Tay Cứu Đồng Đội": khi 1 người chơi đứng trên cầu nối thêm dây phụ (`ProximityPrompt` trên lưng đồng đội gần mép vực), giúp kéo giữ bạn mình khỏi rơi xuống vực trong các pha gió tạt mạnh.
2. Hiển thị chỉ báo mũi tên cảnh báo hướng Gió Đèo sắp thổi trước 2 giây trên HUD để đội kịp ghì sang hướng ngược lại.
3. Giữ chuẩn `--!strict`, cập nhật `sourcemap.json` nếu thêm file và chạy `python tools/verify_project.py` đạt `[VERIFY PASSED]`.
```

## Pha 2 — Mở Rộng Địa Hình Lên 1,000M (Thêm Đầm Lầy Bạt Nhún & Đá Lăn Đỉnh Núi)
```text
Đọc `AGENTS.md`, `src/shared/GameConfig.luau`, `src/server/CourseBuilder.luau` và `src/server/HazardDirector.luau`.
1. Bổ sung thêm các bệ lò xo bật nhảy (`BouncePads`) và chu kỳ Đá Tảng Lăn dọc sườn dốc (sinh khối cầu vật lý lăn dọc mặt dốc rồi tự hủy bằng `Debris` sau 9 giây để không tốn RAM Mobile).
2. Thêm hiệu ứng khói bụi và tia lửa trên kiện hàng khi `IntegrityPct <= 35%`.
3. Chạy `python tools/verify_project.py` xác nhận `[VERIFY PASSED]`.
```

## Pha 3 — Kho Skin Dây Thừng / Balô Bằng Xu Giao Hàng & Hệ Thống Giftcode
```text
Đọc `AGENTS.md`, `src/shared/GameConfig.luau`, `src/shared/RemotesInit.luau`, `src/server/DataManager.luau`, `src/server/CargoAndRopeService.luau` và `src/client/DeliveryHUD.client.luau`.
1. Thêm 3 hiệu ứng màu Dây Thừng (`Beam`) mở khóa bằng `Xu Giao Hàng` (Dây Sét Xanh `200 Xu`, Dây Lửa Đỏ `350 Xu`, Dây Cầu Vồng `600 Xu`) lưu vào `CarrierProfile`.
2. Thêm ô nhập Giftcode trên đầu Shop (`"SHIPPER500"` tặng `+100 Xu Giao Hàng`, `"TROLLBRO"` tặng `+2 Lượt Đẩy Bạn Bè`).
3. Giữ `--!strict` và chạy `python tools/verify_project.py` đạt `[VERIFY PASSED]`.
```

## Pha 4 & 5 — Tích Hợp Analytics 28 Ngày & Chuyển Sang ID Robux Thật (`LIVE`)
```text
Đọc `src/server/Main.server.luau`, `src/shared/MonetizationConfig.luau`, `src/server/MonetizationService.luau` và `src/server/DataManager.luau`.
1. Tích hợp `AnalyticsService` bọc trong `pcall` ghi nhận 4 bước Onboarding Funnel (`JoinedDepot` -> `FirstRopeHook` -> `Reached100M` -> `Delivered500M`) và dòng chảy kinh tế `Xu Giao Hàng`.
2. Kiểm tra dọn sạch toàn bộ bảng cooldown theo `[player]` khi `PlayerRemoving` và chạy `python tools/verify_project.py` đạt `[VERIFY PASSED]`.
```
