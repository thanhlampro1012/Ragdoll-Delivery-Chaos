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
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local ServerFolder = script.Parent :: Instance
local DataManager = require(ServerFolder:WaitForChild("DataManager"))
local RagdollManager = require(ServerFolder:WaitForChild("RagdollManager"))
local CargoAndRopeService = require(ServerFolder:WaitForChild("CargoAndRopeService"))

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
		TrollCharges = prof.TrollCharges,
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
		local info = MonetizationConfig.GAMEPASSES[passKey]
		local label = if info then info.DisplayName else passKey
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			"Đã kích hoạt gói trang bị VIP: " .. label .. "!",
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
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, info.Id)
			end)
			if ok and owns and player.Parent == Players then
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
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			"Đã cộng +3 Lượt Sóng Đẩy Trêu Bạn [G]!",
			Color3.fromRGB(220, 95, 255)
		)
		return true
	elseif rewardAction == "RepairAndShieldCrate" then
		CargoAndRopeService.HealAndShieldCrate(100, 10)
		RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
			player.DisplayName .. " đã bọc Khiên Bất Tử 10s & Hàn đầy 100% Kiện Hàng cho cả đội!",
			Color3.fromRGB(95, 245, 255)
		)
		return true
	elseif rewardAction == "AirLiftNextCheckpoint" then
		if CargoAndRopeService.AirLiftToNextCheckpoint() then
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				player.DisplayName .. " đã gọi Trực Thăng cẩu cả đội vượt thẳng tới Trạm Checkpoint tiếp theo!",
				Color3.fromRGB(255, 215, 75)
			)
			return true
		else
			-- Trường hợp hiếm đội vừa chạm 400M đúng lúc thanh toán xong: cộng bù Khiên Bất Tử 12s + 2 lượt Troll để không bao giờ mất quyền lợi!
			CargoAndRopeService.HealAndShieldCrate(100, 12)
			prof.TrollCharges += 2
			MonetizationService.SyncPerks(player)
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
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
	RemotesInit.GetEvent("BuyUpgradeRequest").OnServerEvent:Connect(function(player: Player, upgId: any)
		if typeof(upgId) ~= "string" or not checkShopRateLimit(player) then
			return
		end
		local spec = GameConfig.UPGRADES[upgId]
		local prof = DataManager.GetProfile(player)
		if not spec or not prof then
			return
		end

		if
			(upgId == "MagnetGloves" and prof.HasMagnetGloves)
			or (upgId == "SpikedBoots" and prof.HasSpikedBoots)
			or (upgId == "LuckyCharm" and prof.HasLuckyCharm)
		then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Bạn đã sở hữu nâng cấp vĩnh viễn này rồi!",
				Color3.fromRGB(115, 225, 255)
			)
			return
		end

		if upgId == "BubbleWrapPatch" and not CargoAndRopeService.NeedsCrateRepair() then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Kiện hàng đang nguyên vẹn 100%, chưa cần dán bọc chống sốc!",
				Color3.fromRGB(255, 210, 95)
			)
			return
		end

		if not DataManager.SpendCoins(player, spec.CostCoins, "Upgrade_" .. upgId) then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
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
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			"Đã trang bị thành công: " .. spec.DisplayName,
			Color3.fromRGB(95, 240, 145)
		)
	end)

	-- 1B. Mở khóa & Trang bị Hiệu Ứng Dây Thừng & Vệt Chạy 3D Cá Nhân (F2P Xu Giao Hàng + Dây Vàng VIP)
	RemotesInit.GetEvent("RopeSkinRequest").OnServerEvent:Connect(function(player: Player, skinId: any)
		if typeof(skinId) ~= "string" or #skinId > 40 or not checkShopRateLimit(player) then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof then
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
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					if trailId == "None" then "Đã tắt Vệt Chạy 3D!" else "Đã trang bị: " .. tSpec.DisplayName .. "!",
					tSpec.ColorStart
				)
				return
			end
			if not DataManager.SpendCoins(player, tSpec.CostCoins, "CarrierTrail_" .. trailId) then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					string.format("Chưa đủ Xu Giao Hàng! Cần %d Xu để mở %s (Hiện có: %d).", tSpec.CostCoins, tSpec.DisplayName, prof.DeliveryCoins),
					Color3.fromRGB(255, 95, 85)
				)
				return
			end
			prof.UnlockedTrails[trailId] = true
			prof.EquippedTrail = trailId
			RagdollManager.RefreshCarrierTrail(player)
			MonetizationService.SyncPerks(player)
			DataManager.RequestSave(player)
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Mở khóa & trang bị thành công: " .. tSpec.DisplayName .. "!",
				tSpec.ColorStart
			)
			return
		end

		local spec = GameConfig.ROPE_SKINS[skinId]
		if not spec then
			return
		end

		if spec.RequiresVIP and not prof.HasGoldenVIP then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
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
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Đã trang bị hiệu ứng dây: " .. spec.DisplayName .. "!",
				spec.ColorStart
			)
			return
		end

		if not DataManager.SpendCoins(player, spec.CostCoins, "RopeSkin_" .. skinId) then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Chưa đủ Xu Giao Hàng! Cần %d Xu để mở %s (Hiện có: %d).", spec.CostCoins, spec.DisplayName, prof.DeliveryCoins),
				Color3.fromRGB(255, 95, 85)
			)
			return
		end

		prof.UnlockedRopeSkins[skinId] = true
		prof.EquippedRopeSkin = skinId
		CargoAndRopeService.RefreshPlayerRopeSkin(player)
		MonetizationService.SyncPerks(player)
		DataManager.RequestSave(player)
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			"Mở khóa & trang bị thành công: " .. spec.DisplayName .. "!",
			spec.ColorStart
		)
	end)

	-- 1C. Nhập Giftcode Cộng Đồng (Kiểm tra hợp lệ trên Server & lưu RedeemedCodes chống nhập trùng)
	RemotesInit.GetEvent("RedeemCodeRequest").OnServerEvent:Connect(function(player: Player, rawCode: any)
		if typeof(rawCode) ~= "string" or #rawCode > 32 or not checkShopRateLimit(player) then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof then
			return
		end

		local trimmed = string.match(rawCode, "^%s*(.-)%s*$") or ""
		local code = string.upper(trimmed)
		if code == "" then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Hãy nhập mã Giftcode vào ô trước khi bấm NHẬN QUÀ!",
				Color3.fromRGB(255, 200, 85)
			)
			return
		end

		local spec = GameConfig.GIFTCODES[code]
		if not spec then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Mã Giftcode [" .. code .. "] không hợp lệ hoặc đã hết hạn!",
				Color3.fromRGB(255, 95, 85)
			)
			return
		end

		if prof.RedeemedCodes[code] == true then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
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
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			"NHẬP MÃ [" .. code .. "] THÀNH CÔNG! Nhận ngay " .. spec.Description .. "!",
			Color3.fromRGB(95, 245, 145)
		)
	end)

	-- 1D. Nhận thưởng Nhiệm Vụ Hàng Ngày & Quà Điểm Danh 7 Ngày (Xác thực hoàn toàn trên Server)
	RemotesInit.GetEvent("QuestClaimRequest").OnServerEvent:Connect(function(player: Player, questId: any)
		if typeof(questId) ~= "string" or #questId > 32 or not checkShopRateLimit(player) then
			return
		end
		DataManager.EnsureDailyQuestsFresh(player)
		local prof = DataManager.GetProfile(player)
		if not prof then
			return
		end

		if questId == "DailyLogin" then
			local okClaim, claimedDay, rewardSpec = DataManager.ClaimDailyLogin(player)
			if not okClaim or not rewardSpec then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Bạn đã nhận Quà Điểm Danh hôm nay rồi! Quay lại vào ngày mai để giữ chuỗi nhé!",
					Color3.fromRGB(255, 195, 85)
				)
				return
			end

			MonetizationService.SyncPerks(player)
			DataManager.RequestSave(player)
			local bonusTroll = if rewardSpec.TrollCharges > 0
				then string.format(" + %d Lượt Đẩy Bạn [G]", rewardSpec.TrollCharges)
				else ""
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("ĐIỂM DANH NGÀY %d/7 THÀNH CÔNG! Nhận +%d Xu Giao Hàng%s!", claimedDay, rewardSpec.Coins, bonusTroll),
				Color3.fromRGB(95, 245, 145)
			)
			return
		end

		local spec = GameConfig.DAILY_QUESTS[questId]
		if not spec then
			return
		end

		if prof.DailyQuestClaimed[questId] == true then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Bạn đã nhận thưởng nhiệm vụ này hôm nay rồi!",
				Color3.fromRGB(255, 195, 85)
			)
			return
		end

		local progress = prof.DailyQuestProgress[questId] or 0
		if progress < spec.Target then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Chưa đủ tiến độ nhiệm vụ (%d/%d %s)!", progress, spec.Target, spec.UnitLabel),
				Color3.fromRGB(255, 185, 85)
			)
			return
		end

		prof.DailyQuestClaimed[questId] = true
		DataManager.AddCoins(player, spec.RewardCoins, true, "DailyQuest_" .. questId)
		MonetizationService.SyncPerks(player)
		DataManager.RequestSave(player)

		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			string.format("NHẬN THƯỞNG NHIỆM VỤ NGÀY! +%d Xu Giao Hàng (%s)!", spec.RewardCoins, spec.Title),
			Color3.fromRGB(95, 245, 145)
		)
	end)

	-- 2. Mua Gamepass & Developer Products Robux (Chặn mua trùng & mua lúc không hợp lệ trước khi bật bảng giá!)
	RemotesInit.GetEvent("ShopPurchaseRequest").OnServerEvent:Connect(function(player: Player, kind: any, key: any)
		if typeof(kind) ~= "string" or typeof(key) ~= "string" or not checkShopRateLimit(player) then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof then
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
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Bạn đã sở hữu gói VIP này rồi!",
					Color3.fromRGB(115, 225, 255)
				)
				return
			end
			if studioFree then
				MonetizationService.GrantGamepass(player, key)
			elseif info.Id <= 0 then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Gói Gamepass này đang được cấu hình trên Creator Hub, vui lòng thử lại sau!",
					Color3.fromRGB(255, 200, 85)
				)
			else
				MarketplaceService:PromptGamePassPurchase(player, info.Id)
			end
		elseif kind == "Product" then
			local info = MonetizationConfig.PRODUCTS[key]
			if not info then
				return
			end
			if key == "InstantCrateShield" and not CargoAndRopeService.CanUseCrateShield() then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Kiện hàng đang đầy 100% và còn Khiên Bất Tử (hoặc đang nghỉ chuyển chuyến)!",
					Color3.fromRGB(255, 210, 95)
				)
				return
			end
			if key == "HelicopterSkipStage" and not CargoAndRopeService.CanAirLift() then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Đội đã ở chặng cuối 400M-500M sát vạch đích, hãy cùng nhau kéo nốt đoạn cuối nhé!",
					Color3.fromRGB(255, 210, 95)
				)
				return
			end
			if studioFree then
				MonetizationService.ExecuteProductReward(player, info.RewardAction)
			elseif info.Id <= 0 then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Gói vật phẩm Robux này đang được cấu hình trên Creator Hub, vui lòng thử lại sau!",
					Color3.fromRGB(255, 200, 85)
				)
			else
				MarketplaceService:PromptProductPurchase(player, info.Id)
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

	MarketplaceService.ProcessReceipt = function(receipt)
		local buyer = Players:GetPlayerByUserId(receipt.PlayerId)
		local buyerProf = if buyer then DataManager.GetProfile(buyer) else nil
		if not buyer or not buyerProf then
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
		local ok, granted = pcall(function()
			return MonetizationService.ExecuteProductReward(buyer, actionName)
		end)
		if ok and granted then
			DataManager.MarkReceiptProcessed(buyer, pId)
			local savedOk = DataManager.SavePlayer(buyer)
			if actionName == "GrantTrollCharges" and not savedOk then
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

return MonetizationService
