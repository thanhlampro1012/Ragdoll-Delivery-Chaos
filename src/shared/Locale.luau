--!strict
-- Hệ thống Song Ngữ Quốc Tế (EN mặc định Global tương thích Roblox Auto-Translate + tự nhận diện Tiếng Việt VI)!

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")

local Shared = script.Parent :: Instance
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local Locale = {}

export type LangCode = "en" | "vi"

function Locale.IsVietnamese(localeId: string?): boolean
	if typeof(localeId) ~= "string" then
		return false
	end
	return string.sub(string.lower(localeId), 1, 2) == "vi"
end

function Locale.GetPlayerLang(player: Player): LangCode
	local override = player:GetAttribute("Lang")
	if override == "vi" or override == "en" then
		return override
	end
	return if Locale.IsVietnamese(player.LocaleId) then "vi" else "en"
end

function Locale.GetClientLang(): LangCode
	local lp = Players.LocalPlayer
	if lp then
		local override = lp:GetAttribute("Lang")
		if override == "vi" or override == "en" then
			return override
		end
	end
	local ok, sysLoc = pcall(function()
		return LocalizationService.RobloxLocaleId
	end)
	if ok and Locale.IsVietnamese(sysLoc) then
		return "vi"
	end
	return "en"
end

function Locale.Pick(lang: string, enText: string, viText: string): string
	return if lang == "vi" then viText else enText
end

function Locale.SendBanner(player: Player, enText: string, viText: string, color: Color3)
	local lang = Locale.GetPlayerLang(player)
	RemotesInit.GetEvent("GameBannerAlert"):FireClient(player, if lang == "vi" then viText else enText, color)
end

function Locale.BroadcastBanner(enText: string, viText: string, color: Color3)
	local ev = RemotesInit.GetEvent("GameBannerAlert")
	for _, plr in ipairs(Players:GetPlayers()) do
		local lang = Locale.GetPlayerLang(plr)
		ev:FireClient(plr, if lang == "vi" then viText else enText, color)
	end
end

-- Bản đồ tên Tiếng Việt cho toàn bộ thực thể trong GameConfig & MonetizationConfig (mặc định English nằm trực tiếp ở Config!)
local CARGO_VI: { [string]: string } = {
	NitroBarrelCrate = "Thùng Nitro Dễ Nổ",
	CrystalCore = "Lõi Pha Lê Dị Giới",
	RoyalGoldSafe = "Két Vàng Hoàng Gia",
	SlimeBioTank = "Bình Slime Đàn Hồi",
	TimeBombCrate = "Kiện Hàng Bom Hẹn Giờ",
}

local STAGE_VI: { string } = {
	"Chặng 1: Cầu Treo Gió Tạt",
	"Chặng 2: Thung Lũng Búa Đập Vật Lý",
	"Chặng 3: Sàn Băng Trơn & Cầu Kính Vỡ",
	"Chặng 4: Trục Quét Xoay Liên Hoàn",
	"Chặng 5: Dốc Đích Đỉnh Đèo 500M",
}

local MODIFIER_VI: { [string]: { Name: string, Tag: string, Desc: string } } = {
	Normal = {
		Name = "Nắng Chiều Đẹp Trời",
		Tag = "",
		Desc = "Thời tiết tiêu chuẩn, lý tưởng để phá kỷ lục Speedrun!",
	},
	LowGravity = {
		Name = "Trọng Lực Mặt Trăng",
		Tag = "MẶT TRĂNG x1.25",
		Desc = "Trọng lực giảm mạnh! Nhảy siêu cao & thùng nảy bồng bềnh (+25% Xu)!",
	},
	GoldenRush = {
		Name = "Giờ Vàng Săn Xu",
		Tag = "GIỜ VÀNG x1.5",
		Desc = "Đợt giao hàng siêu giá trị! Cộng thẳng x1.5 Xu ở Đích 500M!",
	},
	SlipperyChaos = {
		Name = "Băng Giá Tràn Đèo",
		Tag = "BĂNG GIÁ x1.35",
		Desc = "Thùng hàng trượt mượt khắp 5 chặng & gió mạnh hơn (+35% Xu)!",
	},
	MeteorShower = {
		Name = "Mưa Thiên Thạch",
		Tag = "THIÊN THẠCH x1.4",
		Desc = "Né vòng tròn đỏ cảnh báo thiên thạch rơi dọc đường đèo (+40% Xu)!",
	},
}

local UPGRADE_VI: { [string]: string } = {
	MagnetGloves = "Găng Tay Nam Châm (+25% Lực Kéo Vĩnh Viễn)",
	SpikedBoots = "Giày Đinh Leo Đèo (+Tốc Chạy & Đứng Dậy 1.25s)",
	BubbleWrapPatch = "Bọc Bong Bóng Chống Sốc (+50% Độ Bền Thùng)",
	LuckyCharm = "Bùa May Mắn Shipper (+15% Xu Vĩnh Viễn)",
}

local ROPE_SKIN_VI: { [string]: string } = {
	Default = "Dây Thừng Cổ Điển",
	ElectricCyan = "Dây Điện Từ Xanh",
	MagmaOrange = "Dây Dung Nham Lửa",
	NeonEmerald = "Dây Ngọc Lục Bảo",
	GoldenVIP = "Dây Vàng VIP Hoàng Kim",
}

local TRAIL_VI: { [string]: string } = {
	None = "Tắt Vệt Chạy",
	CloudMist = "Vệt Mây Trắng Đỉnh Đèo",
	CyberBolt = "Vệt Tia Chớp Điện Từ",
	SolarFlame = "Vệt Lửa Hoàng Hôn",
	GalaxyStar = "Vệt Ngân Hà Tím",
	RainbowSummit = "Vệt Cầu Vồng Huyền Thoại",
}

local GIFTCODE_DESC_VI: { [string]: string } = {
	SHIPPER500 = "+120 Xu Giao Hàng",
	TROLLBRO = "+2 Lượt Sóng Đẩy Bạn Bè [G]",
	UPDATE11 = "+100 Xu Giao Hàng (Quà Update)",
}

local QUEST_VI: { [string]: { Title: string, Unit: string } } = {
	Reach300M = { Title = "Vượt mốc 300M Đèo Tử Thần", Unit = "M" },
	TeamRescueOrWin = { Title = "Cứu đồng đội hoặc về đích 500M", Unit = "lần" },
	CompleteDelivery = { Title = "Hoàn thành 1 chuyến Đỉnh Đèo 500M", Unit = "chuyến" },
}

local ACH_VI: { [string]: { Title: string, Desc: string } } = {
	FirstSummit500M = {
		Title = "Chinh Phục Đỉnh Đèo 500M",
		Desc = "Hoàn thành chuyến giao hàng 500M đầu tiên",
	},
	StormSurvivor = {
		Title = "Vượt Đèo Bão Tố Hardcore",
		Desc = "Giao hàng tới 500M trong Chế Độ Đèo Bão Tố",
	},
	GuardianAngel = {
		Title = "Thiên Thần Quăng Dây",
		Desc = "Kéo cứu đồng đội thoát vực đủ 5 lần",
	},
	PerfectShipper = {
		Title = "Shipper Hoàn Hảo",
		Desc = "Về đích 500M giữ nguyên độ bền thùng >= 80%",
	},
}

local RANK_VI: { [number]: string } = {
	[20] = "Huyền Thoại Shipper Đèo Tử Thần",
	[8] = "Tổ Trưởng Khuân Vác",
	[2] = "Shipper Chuyên Nghiệp",
	[0] = "Thực Tập Sinh Khuân Vác",
}

local CALLOUT_VI: { [string]: { Btn: string, Bubble: string } } = {
	Callout_Go = { Btn = "TIẾN!", Bubble = "KÉO TIẾN LÊN!!" },
	Callout_Stop = { Btn = "DỪNG!", Bubble = "DỪNG LẠI!! BẪY!!" },
	Callout_Help = { Btn = "CỨU!", Bubble = "CỨU TÔI VỚI!!" },
}

local GRAPHICS_VI: { [string]: { Short: string, Desc: string } } = {
	Low = { Short = "THẤP", Desc = "THẤP (Siêu Mượt 60 FPS — Tối Ưu Máy RAM 2GB)" },
	Medium = { Short = "VỪA", Desc = "VỪA (Cân Bằng Đẹp & Mát Máy Cho Mobile)" },
	High = { Short = "CAO", Desc = "CAO (9.5+ Cinematic: Đổ Bóng, Tuyết, Mây 3D & DOF)" },
}

local GAMEPASS_VI: { [string]: string } = {
	JetpackSavePass = "Balô Phản Lực Cứu Nguy [Q]",
	GoldenRopeVIP = "Dây Thừng Vàng VIP (x1.5 Xu & Tên Vàng)",
	HeavyHelmetPass = "Mũ Bảo Hộ Chống Văng (-40% Lực Hất)",
}

function Locale.UpdateTitle(lang: string): string
	return if lang == "vi"
		then "Update 1.3 - Biến Thể Đèo, Đồ Họa 3 Cấp & Vệt Chạy 3D"
		else GameConfig.UPDATE_TITLE
end

function Locale.CargoName(cargoId: string, lang: string): string
	if lang == "vi" and CARGO_VI[cargoId] then
		return CARGO_VI[cargoId]
	end
	for _, spec in ipairs(GameConfig.CARGO_TYPES) do
		if spec.Id == cargoId then
			return spec.DisplayName
		end
	end
	return cargoId
end

function Locale.StageTitle(stageIdx: number, lang: string): string
	local idx = math.clamp(stageIdx, 1, #GameConfig.STAGE_ZONES)
	if lang == "vi" and STAGE_VI[idx] then
		return STAGE_VI[idx]
	end
	return GameConfig.STAGE_ZONES[idx].Title
end

function Locale.ModifierName(modId: string, lang: string): string
	if lang == "vi" and MODIFIER_VI[modId] then
		return MODIFIER_VI[modId].Name
	end
	local spec = GameConfig.RUN_MODIFIERS[modId]
	return if spec then spec.DisplayName else modId
end

function Locale.ModifierShortTag(modId: string, lang: string): string
	if lang == "vi" and MODIFIER_VI[modId] then
		return MODIFIER_VI[modId].Tag
	end
	local spec = GameConfig.RUN_MODIFIERS[modId]
	return if spec then spec.ShortTag else ""
end

function Locale.ModifierDesc(modId: string, lang: string): string
	if lang == "vi" and MODIFIER_VI[modId] then
		return MODIFIER_VI[modId].Desc
	end
	local spec = GameConfig.RUN_MODIFIERS[modId]
	return if spec then spec.Description else ""
end

function Locale.UpgradeName(upgId: string, lang: string): string
	if lang == "vi" and UPGRADE_VI[upgId] then
		return UPGRADE_VI[upgId]
	end
	local spec = GameConfig.UPGRADES[upgId]
	return if spec then spec.DisplayName else upgId
end

function Locale.RopeSkinName(skinId: string, lang: string): string
	if lang == "vi" and ROPE_SKIN_VI[skinId] then
		return ROPE_SKIN_VI[skinId]
	end
	local spec = GameConfig.ROPE_SKINS[skinId]
	return if spec then spec.DisplayName else skinId
end

function Locale.TrailName(trailId: string, lang: string): string
	if lang == "vi" and TRAIL_VI[trailId] then
		return TRAIL_VI[trailId]
	end
	local spec = GameConfig.CARRIER_TRAILS[trailId]
	return if spec then spec.DisplayName else trailId
end

function Locale.GiftcodeDesc(code: string, lang: string): string
	if lang == "vi" and GIFTCODE_DESC_VI[code] then
		return GIFTCODE_DESC_VI[code]
	end
	local spec = GameConfig.GIFTCODES[code]
	return if spec then spec.Description else code
end

function Locale.QuestTitle(questId: string, lang: string): string
	if lang == "vi" and QUEST_VI[questId] then
		return QUEST_VI[questId].Title
	end
	local spec = GameConfig.DAILY_QUESTS[questId]
	return if spec then spec.Title else questId
end

function Locale.QuestUnit(questId: string, lang: string): string
	if lang == "vi" and QUEST_VI[questId] then
		return QUEST_VI[questId].Unit
	end
	local spec = GameConfig.DAILY_QUESTS[questId]
	return if spec then spec.UnitLabel else ""
end

function Locale.AchievementTitle(achId: string, lang: string): string
	if lang == "vi" and ACH_VI[achId] then
		return ACH_VI[achId].Title
	end
	local spec = GameConfig.ACHIEVEMENTS[achId]
	return if spec then spec.Title else achId
end

function Locale.AchievementDesc(achId: string, lang: string): string
	if lang == "vi" and ACH_VI[achId] then
		return ACH_VI[achId].Desc
	end
	local spec = GameConfig.ACHIEVEMENTS[achId]
	return if spec then spec.Description else ""
end

function Locale.RankTitle(deliveries: number, lang: string): string
	for _, r in ipairs(GameConfig.CARRIER_RANKS) do
		if deliveries >= r.MinDeliveries then
			if lang == "vi" and RANK_VI[r.MinDeliveries] then
				return RANK_VI[r.MinDeliveries]
			end
			return r.Title
		end
	end
	return if lang == "vi" then "Thực Tập Sinh Khuân Vác" else "Rookie Carrier"
end

function Locale.CalloutButton(calloutId: string, lang: string): string
	if lang == "vi" and CALLOUT_VI[calloutId] then
		return CALLOUT_VI[calloutId].Btn
	end
	local spec = GameConfig.CALLOUTS[calloutId]
	return if spec then spec.ButtonText else calloutId
end

function Locale.CalloutBubble(calloutId: string, lang: string): string
	if lang == "vi" and CALLOUT_VI[calloutId] then
		return CALLOUT_VI[calloutId].Bubble
	end
	local spec = GameConfig.CALLOUTS[calloutId]
	return if spec then spec.BubbleText else calloutId
end

function Locale.GraphicsShort(tierId: string, lang: string): string
	if lang == "vi" and GRAPHICS_VI[tierId] then
		return GRAPHICS_VI[tierId].Short
	end
	local spec = GameConfig.GRAPHICS_TIERS[tierId]
	return if spec then spec.ShortLabel else tierId
end

function Locale.GraphicsDesc(tierId: string, lang: string): string
	if lang == "vi" and GRAPHICS_VI[tierId] then
		return GRAPHICS_VI[tierId].Desc
	end
	local spec = GameConfig.GRAPHICS_TIERS[tierId]
	return if spec then spec.DisplayName else tierId
end

function Locale.GamepassName(passKey: string, lang: string): string
	if lang == "vi" and GAMEPASS_VI[passKey] then
		return GAMEPASS_VI[passKey]
	end
	local info = MonetizationConfig.GAMEPASSES[passKey]
	return if info then info.DisplayName else passKey
end

return Locale
