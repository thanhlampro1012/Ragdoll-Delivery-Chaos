--!strict
-- Xử lý Cửa hàng Nâng cấp F2P bằng Xu Giao Hàng + Thanh toán Robux an toàn (v2.3 Cross-Audited):
-- 1. Chống spam RemoteEvent với cooldown 0.35s mỗi người chơi.
-- 2. Chặn PromptProductPurchase khi Kiện Hàng đã đầy khiên hoặc đang ở Trạm 400M cuối cùng để người chơi không bao giờ tốn Robux vô ích!
-- 3. Đồng bộ trực tiếp số dư Xu Giao Hàng sang HUD Client.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Locale = require(Shared:WaitForChild("Locale"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local RagdollManager = require(script.Parent:WaitForChild("RagdollManager"))
local CargoAndRopeService = require(script.Parent:WaitForChild("CargoAndRopeService"))

local MonetizationService = {}

local lastShopReqClock: { [Player]: number } = {}

local function checkShopRateLimit(player: Player): boolean
	local now = os.clock()
	if lastShopReqClock[player] and (now - lastShopReqClock[player]) < 0.35 then
		return false
	end
	lastShopReqClock[player] = now
	return true
end

function MonetizationService.CleanupPlayer(player: Player)
	lastShopReqClock[player] = nil
end

function MonetizationService.SyncPerks(player: Player)
	DataManager.EnsureDailyQuestsFresh(player)
	local prof = DataManager.GetProfile(player)
	if not prof then
		return
	end

	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum and player:GetAttribute("IsRagdolled") ~= true then
		hum.WalkSpeed = RagdollManager.ComputeWalkSpeed(player)
	end
	RagdollManager.RefreshCarrierBadge(player)
	RagdollManager.RefreshCarrierTrail(player)

	local canClaimLogin, loginDay, loginClaimedCount = DataManager.GetDailyLoginStatus(player)

	RemotesInit.GetEvent("PlayerPerksSync"):FireClient(player, {
		HasJetpack = prof.HasJetpackPass,
		HasVIP = prof.HasGoldenVIP,
		HasHelmet = prof.HasHeavyHelmet,
		HasGloves = prof.HasMagnetGloves,
		HasBoots = prof.HasSpikedBoots,
		HasLuckyCharm = prof.HasLuckyCharm,
		TrollCharges = DataManager.GetAvailableTrollCharges(player),
		Coins = prof.DeliveryCoins,
		DeliveriesCompleted = prof.DeliveriesCompleted,
		BestMeters = prof.BestMeters,
		BestRunSeconds = prof.BestRunSeconds,
		UnlockedRopeSkins = prof.UnlockedRopeSkins,
		EquippedRopeSkin = prof.EquippedRopeSkin,
		UnlockedTrails = prof.UnlockedTrails,
		EquippedTrail = prof.EquippedTrail,
		DailyQuestProgress = prof.DailyQuestProgress,
		DailyQuestClaimed = prof.DailyQuestClaimed,
		DailyLoginCanClaim = canClaimLogin,
		DailyLoginDay = loginDay,
		DailyLoginClaimedCount = loginClaimedCount,
		RescuesCompleted = prof.RescuesCompleted,
		UnlockedAchievements = prof.UnlockedAchievements,
	})
end

function MonetizationService.GrantGamepass(player: Player, passKey: string, silent: boolean?)
	local prof = DataManager.GetProfile(player)
	if not prof then
		return
	end

	if passKey == "JetpackSavePass" then
		prof.HasJetpackPass = true
	elseif passKey == "GoldenRopeVIP" then
		prof.HasGoldenVIP = true
		prof.UnlockedRopeSkins["GoldenVIP"] = true
		if prof.EquippedRopeSkin == "Default" then
			prof.EquippedRopeSkin = "GoldenVIP"
		end
		CargoAndRopeService.RefreshPlayerRopeSkin(player)
	elseif passKey == "HeavyHelmetPass" then
		prof.HasHeavyHelmet = true
	end

	MonetizationService.SyncPerks(player)
	if not silent then
		Locale.SendBanner(
			player,
			"VIP Pass unlocked: " .. Locale.GamepassName(passKey, "en") .. "!",
			"Đã kích hoạt gói trang bị VIP: " .. Locale.GamepassName(passKey, "vi") .. "!",
			Color3.fromRGB(95, 240, 145)
		)
	end
end

function MonetizationService.CheckOwnedPasses(player: Player)
	for passKey, info in pairs(MonetizationConfig.GAMEPASSES) do
		if player.Parent ~= Players then
			return
		end
		if info.Id > 0 then
			local owns = false
			for attempt = 1, 3 do
				local ok, res = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, info.Id)
				end)
				if ok then
					owns = res == true
					break
				end
				if attempt < 3 then
					task.wait(0.5 * attempt)
				end
			end
			if owns and player.Parent == Players then
				MonetizationService.GrantGamepass(player, passKey, true)
			end
		end
	end
end

function MonetizationService.ExecuteProductReward(player: Player, rewardAction: string): boolean
	local prof = DataManager.GetProfile(player)
	if not prof then
		return false
	end

	if rewardAction == "GrantTrollCharges" then
		prof.TrollCharges += 3
		MonetizationService.SyncPerks(player)
		Locale.SendBanner(
			player,
			"Added +3 Troll Shove Shockwaves [G]!",
			"Đã cộng +3 Lượt Sóng Đẩy Trêu Bạn [G]!",
			Color3.fromRGB(220, 95, 255)
		)
		return true
	elseif rewardAction == "RepairAndShieldCrate" then
		CargoAndRopeService.HealAndShieldCrate(100, 10)
		Locale.BroadcastBanner(
			player.DisplayName .. " activated a 10s Invincible Shield & 100% Crate Repair for the squad!",
			player.DisplayName .. " đã bọc Khiên Bất Tử 10s & Hàn đầy 100% Kiện Hàng cho cả đội!",
			Color3.fromRGB(95, 245, 255)
		)
		return true
	elseif rewardAction == "AirLiftNextCheckpoint" then
		if CargoAndRopeService.AirLiftToNextCheckpoint() then
			Locale.BroadcastBanner(
				player.DisplayName .. " called a Helicopter Airlift straight to the next Checkpoint!",
				player.DisplayName .. " đã gọi Trực Thăng cẩu cả đội vượt thẳng tới Trạm Checkpoint tiếp theo!",
				Color3.fromRGB(255, 215, 75)
			)
			return true
		else
			-- Trường hợp hiếm đội vừa chạm 400M đúng lúc thanh toán xong: cộng bù Khiên Bất Tử 12s + 2 lượt Troll để không bao giờ mất quyền lợi!
			CargoAndRopeService.HealAndShieldCrate(100, 12)
			prof.TrollCharges += 2
			MonetizationService.SyncPerks(player)
			Locale.SendBanner(
				player,
				"Squad is already on the final 400M-500M stretch! Converted to 12s Shield + 2 Troll Charges!",
				"Đội đã ở chặng cuối 400M-500M! Trực Thăng chuyển thành Khiên Bất Tử 12s + 2 Lượt Đẩy Bạn!",
				Color3.fromRGB(95, 245, 255)
			)
			return true
		end
	end
	return false
end

function MonetizationService.Init()
	-- 1. Mua nâng cấp F2P bằng Xu Giao Hàng
	RemotesInit.GetEvent("BuyUpgradeRequest").OnServerEvent:Connect(function(player: Player, upgId: unknown)
		if typeof(upgId) ~= "string" or not checkShopRateLimit(player) then
			return
		end
		local spec = GameConfig.UPGRADES[upgId]
		local prof = DataManager.GetProfile(player)
		if not spec or not prof or not DataManager.IsReady(player) then
			return
		end

		if
			(upgId == "MagnetGloves" and prof.HasMagnetGloves)
			or (upgId == "SpikedBoots" and prof.HasSpikedBoots)
			or (upgId == "LuckyCharm" and prof.HasLuckyCharm)
		then
			Locale.SendBanner(
				player,
				"You already own this permanent upgrade!",
				"Bạn đã sở hữu nâng cấp vĩnh viễn này rồi!",
				Color3.fromRGB(115, 225, 255)
			)
			return
		end

		if upgId == "BubbleWrapPatch" and not CargoAndRopeService.NeedsCrateRepair() then
			Locale.SendBanner(
				player,
				"Cargo is already at 100% Integrity — no repair needed!",
				"Kiện hàng đang nguyên vẹn 100%, chưa cần dán bọc chống sốc!",
				Color3.fromRGB(255, 210, 95)
			)
			return
		end

		if not DataManager.SpendCoins(player, spec.CostCoins, "Upgrade_" .. upgId) then
			Locale.SendBanner(
				player,
				string.format("Not enough Coins! Need %d Coins (You have: %d).", spec.CostCoins, prof.DeliveryCoins),
				string.format("Chưa đủ Xu Giao Hàng! Cần %d Xu (Hiện có: %d).", spec.CostCoins, prof.DeliveryCoins),
				Color3.fromRGB(255, 95, 85)
			)
			return
		end

		if upgId == "MagnetGloves" then
			prof.HasMagnetGloves = true
		elseif upgId == "SpikedBoots" then
			prof.HasSpikedBoots = true
		elseif upgId == "LuckyCharm" then
			prof.HasLuckyCharm = true
		elseif upgId == "BubbleWrapPatch" then
			CargoAndRopeService.HealAndShieldCrate(50, 0)
		end

		MonetizationService.SyncPerks(player)
		DataManager.RequestSave(player)
		Locale.SendBanner(
			player,
			"Equipped: " .. Locale.UpgradeName(upgId, "en"),
			"Đã trang bị thành công: " .. Locale.UpgradeName(upgId, "vi"),
			Color3.fromRGB(95, 240, 145)
		)
	end)

	-- 1B. Mở khóa & Trang bị Hiệu Ứng Dây Thừng & Vệt Chạy 3D Cá Nhân (F2P Xu Giao Hàng + Dây Vàng VIP)
	RemotesInit.GetEvent("RopeSkinRequest").OnServerEvent:Connect(function(player: Player, skinId: unknown)
		if typeof(skinId) ~= "string" or #skinId > 40 or not checkShopRateLimit(player) then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof or not DataManager.IsReady(player) then
			return
		end

		-- Hỗ trợ mua & trang bị Vệt Chạy 3D ("Trail:<trailId>") mà không cần thêm RemoteEvent thừa!
		if string.sub(skinId, 1, 6) == "Trail:" then
			local trailId = string.sub(skinId, 7)
			local tSpec = GameConfig.CARRIER_TRAILS[trailId]
			if not tSpec then
				return
			end
			local ownedTrail = (trailId == "None") or (prof.UnlockedTrails[trailId] == true)
			if ownedTrail then
				prof.UnlockedTrails[trailId] = true
				prof.EquippedTrail = trailId
				RagdollManager.RefreshCarrierTrail(player)
				MonetizationService.SyncPerks(player)
				DataManager.RequestSave(player)
				Locale.SendBanner(
					player,
					if trailId == "None" then "3D Trail disabled!" else "Equipped: " .. Locale.TrailName(trailId, "en") .. "!",
					if trailId == "None" then "Đã tắt Vệt Chạy 3D!" else "Đã trang bị: " .. Locale.TrailName(trailId, "vi") .. "!",
					tSpec.ColorStart
				)
				return
			end
			if not DataManager.SpendCoins(player, tSpec.CostCoins, "CarrierTrail_" .. trailId) then
				Locale.SendBanner(
					player,
					string.format("Not enough Coins! Need %d Coins for %s (You have: %d).", tSpec.CostCoins, Locale.TrailName(trailId, "en"), prof.DeliveryCoins),
					string.format("Chưa đủ Xu Giao Hàng! Cần %d Xu để mở %s (Hiện có: %d).", tSpec.CostCoins, Locale.TrailName(trailId, "vi"), prof.DeliveryCoins),
					Color3.fromRGB(255, 95, 85)
				)
				return
			end
			prof.UnlockedTrails[trailId] = true
			prof.EquippedTrail = trailId
			RagdollManager.RefreshCarrierTrail(player)
			MonetizationService.SyncPerks(player)
			DataManager.RequestSave(player)
			Locale.SendBanner(
				player,
				"Unlocked & equipped: " .. Locale.TrailName(trailId, "en") .. "!",
				"Mở khóa & trang bị thành công: " .. Locale.TrailName(trailId, "vi") .. "!",
				tSpec.ColorStart
			)
			return
		end

		local spec = GameConfig.ROPE_SKINS[skinId]
		if not spec then
			return
		end

		if spec.RequiresVIP and not prof.HasGoldenVIP then
			Locale.SendBanner(
				player,
				"Requires [Golden VIP Rope] Gamepass to equip this golden skin!",
				"Cần sở hữu gói [Dây Thừng Vàng VIP] để trang bị hiệu ứng Dây Vàng Hoàng Kim!",
				Color3.fromRGB(255, 205, 80)
			)
			return
		end

		local alreadyUnlocked = (skinId == "Default")
			or (spec.RequiresVIP and prof.HasGoldenVIP)
			or (prof.UnlockedRopeSkins[skinId] == true)

		if alreadyUnlocked then
			prof.UnlockedRopeSkins[skinId] = true
			prof.EquippedRopeSkin = skinId
			CargoAndRopeService.RefreshPlayerRopeSkin(player)
			MonetizationService.SyncPerks(player)
			DataManager.RequestSave(player)
			Locale.SendBanner(
				player,
				"Equipped rope skin: " .. Locale.RopeSkinName(skinId, "en") .. "!",
				"Đã trang bị hiệu ứng dây: " .. Locale.RopeSkinName(skinId, "vi") .. "!",
				spec.ColorStart
			)
			return
		end

		if not DataManager.SpendCoins(player, spec.CostCoins, "RopeSkin_" .. skinId) then
			Locale.SendBanner(
				player,
				string.format("Not enough Coins! Need %d Coins for %s (You have: %d).", spec.CostCoins, Locale.RopeSkinName(skinId, "en"), prof.DeliveryCoins),
				string.format("Chưa đủ Xu Giao Hàng! Cần %d Xu để mở %s (Hiện có: %d).", spec.CostCoins, Locale.RopeSkinName(skinId, "vi"), prof.DeliveryCoins),
				Color3.fromRGB(255, 95, 85)
			)
			return
		end

		prof.UnlockedRopeSkins[skinId] = true
		prof.EquippedRopeSkin = skinId
		CargoAndRopeService.RefreshPlayerRopeSkin(player)
		MonetizationService.SyncPerks(player)
		DataManager.RequestSave(player)
		Locale.SendBanner(
			player,
			"Unlocked & equipped: " .. Locale.RopeSkinName(skinId, "en") .. "!",
			"Mở khóa & trang bị thành công: " .. Locale.RopeSkinName(skinId, "vi") .. "!",
			spec.ColorStart
		)
	end)

	-- 1C. Nhập Giftcode Cộng Đồng (Kiểm tra hợp lệ trên Server & lưu RedeemedCodes chống nhập trùng)
	RemotesInit.GetEvent("RedeemCodeRequest").OnServerEvent:Connect(function(player: Player, rawCode: unknown)
		if typeof(rawCode) ~= "string" or #rawCode > 32 or not checkShopRateLimit(player) then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof or not DataManager.IsReady(player) then
			return
		end

		local trimmed = string.match(rawCode, "^%s*(.-)%s*$") or ""
		local code = string.upper(trimmed)
		if code == "" then
			Locale.SendBanner(
				player,
				"Enter a Giftcode before pressing REDEEM!",
				"Hãy nhập mã Giftcode vào ô trước khi bấm NHẬN QUÀ!",
				Color3.fromRGB(255, 200, 85)
			)
			return
		end

		local spec = GameConfig.GIFTCODES[code]
		if not spec then
			Locale.SendBanner(
				player,
				"Invalid or expired Giftcode [" .. code .. "]!",
				"Mã Giftcode [" .. code .. "] không hợp lệ hoặc đã hết hạn!",
				Color3.fromRGB(255, 95, 85)
			)
			return
		end

		if prof.RedeemedCodes[code] == true then
			Locale.SendBanner(
				player,
				"You have already redeemed code [" .. code .. "]!",
				"Bạn đã nhận thưởng mã Giftcode [" .. code .. "] rồi!",
				Color3.fromRGB(255, 195, 85)
			)
			return
		end

		prof.RedeemedCodes[code] = true
		if spec.RewardType == "Coins" then
			DataManager.AddCoins(player, spec.Amount, true, "Giftcode_" .. code)
		elseif spec.RewardType == "TrollCharges" then
			prof.TrollCharges += spec.Amount
		end

		MonetizationService.SyncPerks(player)
		DataManager.RequestSave(player)
		Locale.SendBanner(
			player,
			"CODE [" .. code .. "] REDEEMED! Received " .. Locale.GiftcodeDesc(code, "en") .. "!",
			"NHẬP MÃ [" .. code .. "] THÀNH CÔNG! Nhận ngay " .. Locale.GiftcodeDesc(code, "vi") .. "!",
			Color3.fromRGB(95, 245, 145)
		)
	end)

	-- 1D. Nhận thưởng Nhiệm Vụ Hàng Ngày & Quà Điểm Danh 7 Ngày (Xác thực hoàn toàn trên Server)
	RemotesInit.GetEvent("QuestClaimRequest").OnServerEvent:Connect(function(player: Player, questId: unknown)
		if typeof(questId) ~= "string" or #questId > 32 or not checkShopRateLimit(player) then
			return
		end
		DataManager.EnsureDailyQuestsFresh(player)
		local prof = DataManager.GetProfile(player)
		if not prof or not DataManager.IsReady(player) then
			return
		end

		if questId == "DailyLogin" then
			local okClaim, claimedDay, rewardSpec = DataManager.ClaimDailyLogin(player)
			if not okClaim or not rewardSpec then
				Locale.SendBanner(
					player,
					"You already claimed today's Daily Login reward! Come back tomorrow to keep your streak!",
					"Bạn đã nhận Quà Điểm Danh hôm nay rồi! Quay lại vào ngày mai để giữ chuỗi nhé!",
					Color3.fromRGB(255, 195, 85)
				)
				return
			end

			MonetizationService.SyncPerks(player)
			DataManager.RequestSave(player)
			local bonusTrollEn = if rewardSpec.TrollCharges > 0
				then string.format(" + %d Troll Shoves [G]", rewardSpec.TrollCharges)
				else ""
			local bonusTrollVi = if rewardSpec.TrollCharges > 0
				then string.format(" + %d Lượt Đẩy Bạn [G]", rewardSpec.TrollCharges)
				else ""
			Locale.SendBanner(
				player,
				string.format("DAY %d/7 LOGIN CLAIMED! Received +%d Coins%s!", claimedDay, rewardSpec.Coins, bonusTrollEn),
				string.format("ĐIỂM DANH NGÀY %d/7 THÀNH CÔNG! Nhận +%d Xu Giao Hàng%s!", claimedDay, rewardSpec.Coins, bonusTrollVi),
				Color3.fromRGB(95, 245, 145)
			)
			return
		end

		local spec = GameConfig.DAILY_QUESTS[questId]
		if not spec then
			return
		end

		if prof.DailyQuestClaimed[questId] == true then
			Locale.SendBanner(
				player,
				"You already claimed this Daily Quest reward today!",
				"Bạn đã nhận thưởng nhiệm vụ này hôm nay rồi!",
				Color3.fromRGB(255, 195, 85)
			)
			return
		end

		local progress = prof.DailyQuestProgress[questId] or 0
		if progress < spec.Target then
			Locale.SendBanner(
				player,
				string.format("Quest not complete yet (%d/%d %s)!", progress, spec.Target, Locale.QuestUnit(questId, "en")),
				string.format("Chưa đủ tiến độ nhiệm vụ (%d/%d %s)!", progress, spec.Target, Locale.QuestUnit(questId, "vi")),
				Color3.fromRGB(255, 185, 85)
			)
			return
		end

		prof.DailyQuestClaimed[questId] = true
		DataManager.AddCoins(player, spec.RewardCoins, true, "DailyQuest_" .. questId)
		MonetizationService.SyncPerks(player)
		DataManager.RequestSave(player)

		Locale.SendBanner(
			player,
			string.format("DAILY QUEST CLAIMED! +%d Delivery Coins (%s)!", spec.RewardCoins, Locale.QuestTitle(questId, "en")),
			string.format("NHẬN THƯỞNG NHIỆM VỤ NGÀY! +%d Xu Giao Hàng (%s)!", spec.RewardCoins, Locale.QuestTitle(questId, "vi")),
			Color3.fromRGB(95, 245, 145)
		)
	end)

	-- 2. Mua Gamepass & Developer Products Robux (Chặn mua trùng & mua lúc không hợp lệ trước khi bật bảng giá!)
	RemotesInit.GetEvent("ShopPurchaseRequest").OnServerEvent:Connect(function(player: Player, kind: unknown, key: unknown)
		if typeof(kind) ~= "string" or typeof(key) ~= "string" or not checkShopRateLimit(player) then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof or not DataManager.IsReady(player) then
			return
		end
		local studioFree = MonetizationConfig.DEV_FREE_TEST_IN_STUDIO and RunService:IsStudio()

		if kind == "Gamepass" then
			local info = MonetizationConfig.GAMEPASSES[key]
			if not info then
				return
			end
			if (key == "JetpackSavePass" and prof.HasJetpackPass)
				or (key == "GoldenRopeVIP" and prof.HasGoldenVIP)
				or (key == "HeavyHelmetPass" and prof.HasHeavyHelmet)
			then
				Locale.SendBanner(
					player,
					"You already own this VIP Gamepass!",
					"Bạn đã sở hữu gói VIP này rồi!",
					Color3.fromRGB(115, 225, 255)
				)
				return
			end
			if studioFree then
				MonetizationService.GrantGamepass(player, key)
			elseif info.Id <= 0 then
				Locale.SendBanner(
					player,
					"This Gamepass is being configured on Creator Hub — please try again soon!",
					"Gói Gamepass này đang được cấu hình trên Creator Hub, vui lòng thử lại sau!",
					Color3.fromRGB(255, 200, 85)
				)
			else
				local okPrompt, promptErr = pcall(function()
					MarketplaceService:PromptGamePassPurchase(player, info.Id)
				end)
				if not okPrompt then
					warn("[MonetizationService] PromptGamePassPurchase failed:", promptErr)
				end
			end
		elseif kind == "Product" then
			local info = MonetizationConfig.PRODUCTS[key]
			if not info then
				return
			end
			if key == "InstantCrateShield" and not CargoAndRopeService.CanUseCrateShield() then
				Locale.SendBanner(
					player,
					"Cargo is already at 100% HP and Shielded (or between runs)!",
					"Kiện hàng đang đầy 100% và còn Khiên Bất Tử (hoặc đang nghỉ chuyển chuyến)!",
					Color3.fromRGB(255, 210, 95)
				)
				return
			end
			if key == "HelicopterSkipStage" and not CargoAndRopeService.CanAirLift() then
				Locale.SendBanner(
					player,
					"Your squad is already on the final 400M-500M climb — finish strong!",
					"Đội đã ở chặng cuối 400M-500M sát vạch đích, hãy cùng nhau kéo nốt đoạn cuối nhé!",
					Color3.fromRGB(255, 210, 95)
				)
				return
			end
			if studioFree then
				MonetizationService.ExecuteProductReward(player, info.RewardAction)
			elseif info.Id <= 0 then
				Locale.SendBanner(
					player,
					"This Robux item is being configured on Creator Hub — please try again soon!",
					"Gói vật phẩm Robux này đang được cấu hình trên Creator Hub, vui lòng thử lại sau!",
					Color3.fromRGB(255, 200, 85)
				)
			else
				local okPrompt, promptErr = pcall(function()
					MarketplaceService:PromptProductPurchase(player, info.Id)
				end)
				if not okPrompt then
					warn("[MonetizationService] PromptProductPurchase failed:", promptErr)
				end
			end
		end
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased or typeof(passId) ~= "number" or passId <= 0 then
			return
		end
		for passKey, info in pairs(MonetizationConfig.GAMEPASSES) do
			if info.Id > 0 and info.Id == passId then
				MonetizationService.GrantGamepass(player, passKey)
				DataManager.RequestSave(player)
			end
		end
	end)

	local receiptBusy: { [number]: boolean } = {}
	MarketplaceService.ProcessReceipt = function(receipt)
		local buyerId = receipt.PlayerId
		if receiptBusy[buyerId] then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		receiptBusy[buyerId] = true

		local okCall, res = pcall(function(): Enum.ProductPurchaseDecision
			local buyer = Players:GetPlayerByUserId(buyerId)
			if buyer and DataManager.IsLoading(buyer) then
				local waitDeadline = os.clock() + 5.0
				while DataManager.IsLoading(buyer) and buyer.Parent == Players and os.clock() < waitDeadline do
					task.wait(0.1)
				end
			end
			local buyerProf = if buyer then DataManager.GetProfile(buyer) else nil
			if not buyer or buyer.Parent ~= Players or not buyerProf or not DataManager.IsReady(buyer) then
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end

			local pId = tostring(receipt.PurchaseId)
			if DataManager.HasProcessedReceipt(buyer, pId) then
				if DataManager.SavePlayer(buyer) then
					return Enum.ProductPurchaseDecision.PurchaseGranted
				end
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end

			local matchedAction: string? = nil
			for _, info in pairs(MonetizationConfig.PRODUCTS) do
				if info.Id > 0 and info.Id == receipt.ProductId then
					matchedAction = info.RewardAction
					break
				end
			end

			if not matchedAction then
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end

			local actionName = matchedAction
			-- Gói cộng lượt bền vững: bọc pcall bảo vệ cặp Reserve..Save..Release, luôn hoàn nguyên sạch nếu có lỗi hoặc ngoại lệ.
			if actionName == "GrantTrollCharges" then
				local delta = 3
				DataManager.ReserveTrollCharges(buyer, delta)
				buyerProf.TrollCharges += delta
				DataManager.MarkReceiptProcessed(buyer, pId)
				local okSave, savedOk = pcall(function()
					return DataManager.SavePlayer(buyer)
				end)
				if not okSave or not savedOk then
					buyerProf.TrollCharges = math.max(0, buyerProf.TrollCharges - delta)
					DataManager.UnmarkReceiptProcessed(buyer, pId)
					DataManager.ReleaseReservedTrollCharges(buyer, delta)
					MonetizationService.SyncPerks(buyer)
					return Enum.ProductPurchaseDecision.NotProcessedYet
				end
				DataManager.ReleaseReservedTrollCharges(buyer, delta)
				MonetizationService.SyncPerks(buyer)
				Locale.SendBanner(
					buyer,
					"Added +3 Troll Shove Shockwaves [G]!",
					"Đã cộng +3 Lượt Sóng Đẩy Trêu Bạn [G]!",
					Color3.fromRGB(220, 95, 255)
				)
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end

			-- Hiệu ứng tức thời trong phiên: lưu bền vững biên lai TRƯỚC; nếu hiệu ứng thất bại gỡ thật pId khỏi DataStore qua removedReceipts.
			DataManager.MarkReceiptProcessed(buyer, pId)
			if not DataManager.SavePlayer(buyer) then
				DataManager.UnmarkReceiptProcessed(buyer, pId)
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end

			local chargesBefore = buyerProf.TrollCharges
			local ok, granted = pcall(function()
				return MonetizationService.ExecuteProductReward(buyer, actionName)
			end)
			if ok and granted then
				local fallbackDelta = math.max(0, buyerProf.TrollCharges - chargesBefore)
				if fallbackDelta > 0 then
					-- Khóa 2 lượt fallback cho đến khi ghi bền vững thành công xuống DataStore
					DataManager.ReserveTrollCharges(buyer, fallbackDelta)
					MonetizationService.SyncPerks(buyer)
					local okFb, savedFb = pcall(function()
						return DataManager.SavePlayer(buyer)
					end)
					if not okFb or not savedFb then
						DataManager.RequestSave(buyer)
					end
					DataManager.ReleaseReservedTrollCharges(buyer, fallbackDelta)
					MonetizationService.SyncPerks(buyer)
				end
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
			DataManager.UnmarkReceiptProcessed(buyer, pId)
			local okUndo, undone = pcall(function()
				return DataManager.SavePlayer(buyer)
			end)
			if not okUndo or not undone then
				DataManager.RequestSave(buyer)
			end
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end)

		receiptBusy[buyerId] = nil
		if not okCall or typeof(res) ~= "EnumItem" then
			warn("[MonetizationService] Loi ngoai le ProcessReceipt: " .. tostring(res))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		return res :: Enum.ProductPurchaseDecision
	end
end

return MonetizationService
