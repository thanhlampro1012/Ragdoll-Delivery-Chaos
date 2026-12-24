--!strict
-- Cấu hình Gamepass & Developer Products cho Game 07: Khiêng Hàng Vật Lý Co-op
-- Đặt DEV_FREE_TEST_IN_STUDIO = false sau khi điền ID thật từ Roblox Creator Hub.

local MonetizationConfig = {}

MonetizationConfig.DEV_FREE_TEST_IN_STUDIO = true

export type GamepassSpec = {
	Id: number,
	DisplayName: string,
	PriceRobux: number,
	Description: string,
}

export type ProductSpec = {
	Id: number,
	DisplayName: string,
	PriceRobux: number,
	RewardAction: string,
}

MonetizationConfig.GAMEPASSES = {
	JetpackSavePass = {
		Id = 0,
		DisplayName = "Emergency Jetpack [Q]",
		PriceRobux = 129,
		Description = "Press [Q] every 9s to blast back onto the bridge when falling!",
	},
	GoldenRopeVIP = {
		Id = 0,
		DisplayName = "Golden VIP Rope (x1.5 Coins & Gold Tag)",
		PriceRobux = 149,
		Description = "Earn x1.5 Delivery Coins everywhere, glowing Golden Rope & [VIP] tag!",
	},
	HeavyHelmetPass = {
		Id = 0,
		DisplayName = "Heavy Safety Helmet (-40% Knockback)",
		PriceRobux = 79,
		Description = "Reduces hammer, wind & troll shove knockback by 40%.",
	},
} :: { [string]: GamepassSpec }

MonetizationConfig.PRODUCTS = {
	TrollBananaPack = {
		Id = 0,
		DisplayName = "+3 Troll Shove Shockwaves [G]",
		PriceRobux = 39,
		RewardAction = "GrantTrollCharges",
	},
	InstantCrateShield = {
		Id = 0,
		DisplayName = "100% Repair & 10s Invincible Shield",
		PriceRobux = 29,
		RewardAction = "RepairAndShieldCrate",
	},
	HelicopterSkipStage = {
		Id = 0,
		DisplayName = "Helicopter Airlift to Next 100M Checkpoint",
		PriceRobux = 49,
		RewardAction = "AirLiftNextCheckpoint",
	},
} :: { [string]: ProductSpec }

return MonetizationConfig
