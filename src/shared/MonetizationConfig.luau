--!strict
-- Cấu hình Gamepass & Developer Products cho Game 07: Khiêng Hàng Vật Lý Co-op
-- Đặt DEV_FREE_TEST_IN_STUDIO = false sau khi điền ID thật từ Roblox Creator Hub.

local MonetizationConfig = {}

MonetizationConfig.DEV_FREE_TEST_IN_STUDIO = true

MonetizationConfig.GAMEPASSES = {
	JetpackSavePass = {
		Id = 0,
		DisplayName = "Balô Phản Lực Cứu Nguy [Q]",
		PriceRobux = 129,
		Description = "Bấm [Q] phóng vọt lên không trung thoát rơi vực mỗi 9 giây!",
	},
	GoldenRopeVIP = {
		Id = 0,
		DisplayName = "Dây Thừng Vàng VIP (x1.5 Xu & Tên Vàng)",
		PriceRobux = 149,
		Description = "Nhận x1.5 Xu Giao Hàng mọi chặng, Dây Thừng Vàng phát sáng & Bảng Tên [VIP]",
	},
	HeavyHelmetPass = {
		Id = 0,
		DisplayName = "Mũ Bảo Hộ Chống Văng (-40% Lực Hất)",
		PriceRobux = 79,
		Description = "Giảm 40% lực hất văng của búa đập, gió tạt và đòn trêu chọc từ bạn bè",
	},
}

MonetizationConfig.PRODUCTS = {
	TrollBananaPack = {
		Id = 0,
		DisplayName = "Gói +3 Lượt Sóng Đẩy Trêu Bạn Bè [G]",
		PriceRobux = 39,
		RewardAction = "GrantTrollCharges",
	},
	InstantCrateShield = {
		Id = 0,
		DisplayName = "Hàn Đầy 100% Thùng & Khiên Bất Tử 10s",
		PriceRobux = 29,
		RewardAction = "RepairAndShieldCrate",
	},
	HelicopterSkipStage = {
		Id = 0,
		DisplayName = "Trực Thăng Cẩu Tới Trạm 100M Kế Tiếp",
		PriceRobux = 49,
		RewardAction = "AirLiftNextCheckpoint",
	},
}

return MonetizationConfig
