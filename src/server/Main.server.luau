--!strict
-- Điểm khởi chạy trung tâm trên Server cho Game 07: Khiêng Hàng Vật Lý Co-op (v2.3 Cross-Audited)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Locale = require(Shared:WaitForChild("Locale"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local AnalyticsTracker = require(script.Parent:WaitForChild("AnalyticsTracker"))
local CourseBuilder = require(script.Parent:WaitForChild("CourseBuilder"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local RagdollManager = require(script.Parent:WaitForChild("RagdollManager"))
local CargoAndRopeService = require(script.Parent:WaitForChild("CargoAndRopeService"))
local HazardDirector = require(script.Parent:WaitForChild("HazardDirector"))
local MonetizationService = require(script.Parent:WaitForChild("MonetizationService"))

-- 1. Khởi tạo Bản đồ 500M, Dịch vụ & Kiện Hàng đầu tiên
Players.RespawnTime = 2.5
RemotesInit.GetFolder()
local courseFolder = CourseBuilder.BuildCourse()
DataManager.Init()
HazardDirector.Init(courseFolder)
HazardDirector.SetRunModifier("Normal")
MonetizationService.Init()
CargoAndRopeService.SetOnPlayerProgressChanged(MonetizationService.SyncPerks)
CargoAndRopeService.SpawnCrateAtCurrentCheckpoint(false)
CourseBuilder.SyncUnlockedCheckpoints(courseFolder, 0, nil)
CourseBuilder.UpdateCargoSelectorSign(courseFolder, CargoAndRopeService.GetActiveCargoSpec())

-- 1A. Nối Trụ Bật / Tắt Chế Độ Đèo Bão Tố (Hardcore x1.5 Xu) tại Trạm 0M (chống bật gian lận giữa đường!)
local lastStormToggleClock = 0
local lastCargoSwapClock = 0
local trackSegments = courseFolder:FindFirstChild("TrackSegments")
local stormConsole = if trackSegments then trackSegments:FindFirstChild("StormModeConsole") else nil
local stormPrompt = if stormConsole then stormConsole:FindFirstChild("ToggleStormModePrompt") :: ProximityPrompt? else nil
if stormPrompt then
	stormPrompt.Triggered:Connect(function(player: Player)
		local now = os.clock()
		if (now - lastStormToggleClock) < GameConfig.STORM_MODE.ToggleCooldownSeconds then
			return
		end
		if not CargoAndRopeService.CanToggleStormMode() then
			Locale.SendBanner(
				player,
				"Storm Mode can only be toggled while Cargo is at the 0M Depot (under 25M)!",
				"Chỉ được bật / tắt Đèo Bão Tố khi Kiện Hàng còn ở Trạm 0M (dưới 25M)!",
				Color3.fromRGB(255, 190, 85)
			)
			return
		end

		lastStormToggleClock = now
		local nextEnabled = not HazardDirector.IsStormMode()
		HazardDirector.SetStormMode(nextEnabled)
		CourseBuilder.ApplyAtmosphereForRun(courseFolder, nextEnabled, HazardDirector.GetActiveRunModifier().Id)
		Locale.BroadcastBanner(
			if nextEnabled
				then player.DisplayName .. " ENABLED STORM MODE! Stronger Wind & Boulders — x1.5 Coins at 500M!"
				else player.DisplayName .. " switched back to Normal Pass Mode.",
			if nextEnabled
				then player.DisplayName .. " đã BẬT CHẾ ĐỘ ĐÈO BÃO TỐ! Gió & Đá mạnh hơn — Thưởng x1.5 Xu ở Đích 500M!"
				else player.DisplayName .. " đã chuyển về Chế Độ Đèo Thường.",
			if nextEnabled then Color3.fromRGB(235, 130, 255) else Color3.fromRGB(130, 225, 255)
		)
	end)
end

-- 1A2. Nối Trụ Đổi Hợp Đồng Kiện Hàng tại Trạm 0M (cho phép chọn ngay 1 trong 5 loại hàng, kể cả Bom Hẹn Giờ!)
local cargoConsole = if trackSegments then trackSegments:FindFirstChild("CargoSelectorConsole") else nil
local cargoPrompt = if cargoConsole then cargoConsole:FindFirstChild("ToggleCargoTypePrompt") :: ProximityPrompt? else nil
if cargoPrompt then
	cargoPrompt.Triggered:Connect(function(player: Player)
		local now = os.clock()
		if (now - lastCargoSwapClock) < 2.0 then
			return
		end
		local okSwap, newSpec = CargoAndRopeService.CycleCargoTypeAtDepot()
		if not okSwap then
			Locale.SendBanner(
				player,
				"Cargo Type can only be swapped while at the 0M Depot (under 25M)!",
				"Chỉ được đổi loại kiện hàng khi Kiện Hàng đang nằm tại Trạm 0M (dưới 25M)!",
				Color3.fromRGB(255, 190, 85)
			)
			return
		end

		lastCargoSwapClock = now
		CourseBuilder.UpdateCargoSelectorSign(courseFolder, newSpec)
		local fuseHintEn = if newSpec.FuseSeconds
			then string.format(" (%ds fuse per 100M!)", math.floor(newSpec.FuseSeconds))
			else ""
		local fuseHintVi = if newSpec.FuseSeconds
			then string.format(" (Hẹn giờ %ds mỗi 100M!)", math.floor(newSpec.FuseSeconds))
			else ""
		Locale.BroadcastBanner(
			string.format(
				"%s swapped contract to [%s] — Base %d Coins%s!",
				player.DisplayName,
				newSpec.DisplayName,
				newSpec.BaseRewardCoins,
				fuseHintEn
			),
			string.format(
				"%s đã đổi hợp đồng sang [%s] — Thưởng gốc %d Xu%s!",
				player.DisplayName,
				Locale.CargoName(newSpec.Id, "vi"),
				newSpec.BaseRewardCoins,
				fuseHintVi
			),
			Color3.fromRGB(255, 225, 105)
		)
	end)
end

-- 1B. Cập nhật Bảng Điện Tử Vinh Danh 3D (Top 5 Shipper trong phòng, làm mới mỗi 5 giây)
local function refreshDepotLeaderboard()
	local entries: { CourseBuilder.LeaderboardEntry } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local prof = DataManager.GetProfile(plr)
		if prof then
			table.insert(entries, {
				DisplayName = plr.DisplayName,
				DeliveriesCompleted = prof.DeliveriesCompleted,
				BestMeters = prof.BestMeters,
				BestRunSeconds = prof.BestRunSeconds,
				IsVIP = prof.HasGoldenVIP,
			})
		end
	end

	table.sort(entries, function(a: CourseBuilder.LeaderboardEntry, b: CourseBuilder.LeaderboardEntry): boolean
		if a.DeliveriesCompleted ~= b.DeliveriesCompleted then
			return a.DeliveriesCompleted > b.DeliveriesCompleted
		end
		local aRun = a.BestRunSeconds or 0
		local bRun = b.BestRunSeconds or 0
		local aHasRun = aRun > 0
		local bHasRun = bRun > 0
		if aHasRun ~= bHasRun then
			return aHasRun
		end
		if aHasRun and aRun ~= bRun then
			return aRun < bRun
		end
		if a.BestMeters ~= b.BestMeters then
			return a.BestMeters > b.BestMeters
		end
		return a.DisplayName < b.DisplayName
	end)

	CourseBuilder.UpdateDepotLeaderboard(courseFolder, entries)
end

task.spawn(function()
	while true do
		refreshDepotLeaderboard()
		task.wait(5)
	end
end)

-- 2. Xử lý phím thao tác nhanh từ HUD (Nối dây [R], Jetpack [Q], Đẩy Bạn [G], Hô Hiệu Co-op & Đồng bộ)
local lastActionClock: { [Player]: number } = {}
local lastSyncReqClock: { [Player]: number } = {}
local lastLangClock: { [Player]: number } = {}

RemotesInit.GetEvent("CarrierActionRequest").OnServerEvent:Connect(function(player: Player, action: unknown)
	if typeof(action) ~= "string" or #action > 32 then
		return
	end
	local now = os.clock()

	-- Tách riêng giới hạn tần suất cho RequestSync và Hô Hiệu Co-op để không bao giờ chặn nhầm nút khẩn cấp [R] / [Q] / [G]!
	if action == "RequestSync" then
		if lastSyncReqClock[player] and (now - lastSyncReqClock[player]) < 1.0 then
			return
		end
		lastSyncReqClock[player] = now
		MonetizationService.SyncPerks(player)
		return
	elseif action == "SetLang_en" or action == "SetLang_vi" then
		if lastLangClock[player] and (now - lastLangClock[player]) < 0.25 then
			return
		end
		lastLangClock[player] = now
		player:SetAttribute("Lang", if action == "SetLang_vi" then "vi" else "en")
		return
	elseif GameConfig.CALLOUTS[action] ~= nil then
		RagdollManager.ShowQuickCallout(player, action)
		return
	end

	if lastActionClock[player] and (now - lastActionClock[player]) < 0.28 then
		return
	end
	lastActionClock[player] = now

	if action == "ToggleRope" then
		CargoAndRopeService.ToggleTether(player)
	elseif action == "JetpackSave" then
		RagdollManager.TryUseJetpack(player)
	elseif action == "TrollShove" then
		RagdollManager.TryTrollShoveFriends(player)
		MonetizationService.SyncPerks(player)
	end
end)

-- 3. Quản lý người chơi vào / rời phòng
local charAddedConns: { [Player]: RBXScriptConnection } = {}
local function onPlayerAdded(player: Player)
	local prof = DataManager.LoadPlayer(player)
	if not prof then
		return
	end
	-- Kiểm tra quyền sở hữu Gamepass bất đồng bộ để không chặn CharacterAdded trên máy chủ LIVE!
	task.spawn(MonetizationService.CheckOwnedPasses, player)
	DataManager.MarkOnboardingStep(player, 1) -- Bước 1: JoinedDepot
	refreshDepotLeaderboard()

	Locale.SendBanner(
		player,
		"WELCOME TO " .. Locale.UpdateTitle("en") .. "! Redeem [UPDATE11] in Shop for +100 Coins!",
		"CHÀO MỪNG " .. Locale.UpdateTitle("vi") .. "! Nhập mã [UPDATE11] trong Shop nhận ngay +100 Xu!",
		Color3.fromRGB(255, 225, 105)
	)

	local isFirstSpawn = true
	local function onCharacter(char: Model)
		local joinedNow = isFirstSpawn
		isFirstSpawn = false
		CargoAndRopeService.DetachPlayer(player)
		RagdollManager.RecoverFromRagdoll(player)
		player:SetAttribute("IsRagdolled", false)
		player:SetAttribute("IsTethered", false)
		local humObj = char:WaitForChild("Humanoid", 5)
		local rootObj = char:WaitForChild("HumanoidRootPart", 5)
		if humObj and humObj:IsA("Humanoid") then
			task.wait(0.2)
			if char.Parent and player.Character == char then
				if rootObj and rootObj:IsA("BasePart") then
					local cpMeters = CargoAndRopeService.TryPlacePlayerAtActiveCheckpoint(player)
					if cpMeters > 0 then
						local msgEn = if joinedNow
							then string.format("Squad is at %dM — Teleported you straight to your team! (Code: UPDATE11)", cpMeters)
							else string.format("Respawned at Checkpoint %dM with your squad!", cpMeters)
						local msgVi = if joinedNow
							then string.format("Đội đang ở Trạm %dM — Đã đưa bạn tới sát đồng đội! (Mã quà: UPDATE11)", cpMeters)
							else string.format("Đã hồi sinh tại Trạm Checkpoint %dM cùng đồng đội!", cpMeters)
						Locale.SendBanner(player, msgEn, msgVi, Color3.fromRGB(115, 230, 255))
					end
				end
				MonetizationService.SyncPerks(player)
			end
		end
	end

	if charAddedConns[player] then
		charAddedConns[player]:Disconnect()
	end
	charAddedConns[player] = player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, existing in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, existing)
end

Players.PlayerRemoving:Connect(function(player)
	if charAddedConns[player] then
		charAddedConns[player]:Disconnect()
		charAddedConns[player] = nil
	end
	lastActionClock[player] = nil
	lastSyncReqClock[player] = nil
	lastLangClock[player] = nil
	CargoAndRopeService.CleanupPlayer(player)
	RagdollManager.CleanupPlayer(player)
	HazardDirector.CleanupPlayer(player)
	MonetizationService.CleanupPlayer(player)
	AnalyticsTracker.CleanupPlayer(player)
	DataManager.CleanupPlayer(player)
	refreshDepotLeaderboard()
end)

-- 4. Vòng lặp vật lý chính 60Hz & Đồng bộ HUD 5Hz
local hudAcc = 0
local resettingNextContract = false
local lastKnownCpMeters = 0

RunService.Heartbeat:Connect(function(dt: number)
	HazardDirector.Step(dt)
	local justWon, activeCarriers, snap = CargoAndRopeService.Step(dt)

	if snap.CheckpointMeters and snap.CheckpointMeters ~= lastKnownCpMeters then
		local prevCpIdx = math.floor(lastKnownCpMeters / GameConfig.CHECKPOINT_INTERVAL_M)
		lastKnownCpMeters = snap.CheckpointMeters
		local nextCpIdx = math.floor(lastKnownCpMeters / GameConfig.CHECKPOINT_INTERVAL_M)
		CourseBuilder.SyncUnlockedCheckpoints(courseFolder, nextCpIdx, if nextCpIdx > prevCpIdx then nextCpIdx else nil)
		for _, plr in ipairs(Players:GetPlayers()) do
			MonetizationService.SyncPerks(plr)
		end
	end

	if justWon and not resettingNextContract then
		resettingNextContract = true
		local coopMult = 1.0 + math.max(0, activeCarriers - 1) * 0.25
		local isStorm = HazardDirector.IsStormMode()
		local stormMult = if isStorm then GameConfig.STORM_MODE.RewardMultiplier else 1.0
		local activeMod = HazardDirector.GetActiveRunModifier()
		local modMult = activeMod.RewardMultiplier
		local integrityPct = tonumber(snap.IntegrityPct) or 0
		local isPerfect = integrityPct >= GameConfig.CRATE.PerfectDeliveryMinPct
		local perfectMult = if isPerfect then GameConfig.CRATE.PerfectDeliveryMultiplier else 1.0
		local totalReward = math.floor((tonumber(snap.BaseReward) or 150) * coopMult * stormMult * modMult * perfectMult)
		local contributorNames = CargoAndRopeService.GetContributorNames()
		local runSeconds = tonumber(snap.RunSeconds) or 0
		local usedAirLift = snap.UsedAirLift == true
		local summaryEvent = RemotesInit.GetEvent("DeliverySummaryEvent")

		for _, plr in ipairs(Players:GetPlayers()) do
			local prof = DataManager.GetProfile(plr)
			local isVIP = prof ~= nil and prof.HasGoldenVIP
			local actualCoins = math.floor(totalReward * DataManager.ComputeCoinMultiplier(plr))

			DataManager.RecordDeliveryWin(plr, totalReward)
			local isNewBestRun = false
			local bestRunSeconds = if prof then prof.BestRunSeconds else 0
			if not usedAirLift and runSeconds > 0 then
				isNewBestRun, bestRunSeconds = DataManager.RecordBestRunTime(plr, runSeconds)
			end
			DataManager.UpdateDailyQuestProgress(plr, "Reach300M", 500, true)
			DataManager.UpdateDailyQuestProgress(plr, "TeamRescueOrWin", 1, false)
			DataManager.UpdateDailyQuestProgress(plr, "CompleteDelivery", 1, false)

			local unlockedIds: { string } = {}
			local achBonusCoins = 0
			if DataManager.UnlockAchievement(plr, "FirstSummit500M") then
				table.insert(unlockedIds, "FirstSummit500M")
				achBonusCoins += GameConfig.ACHIEVEMENTS.FirstSummit500M.RewardCoins
			end
			if isStorm and DataManager.UnlockAchievement(plr, "StormSurvivor") then
				table.insert(unlockedIds, "StormSurvivor")
				achBonusCoins += GameConfig.ACHIEVEMENTS.StormSurvivor.RewardCoins
			end
			if isPerfect and DataManager.UnlockAchievement(plr, "PerfectShipper") then
				table.insert(unlockedIds, "PerfectShipper")
				achBonusCoins += GameConfig.ACHIEVEMENTS.PerfectShipper.RewardCoins
			end
			if #unlockedIds > 0 then
				local targetPlr = plr
				local idsCopy = unlockedIds
				local bonusSum = achBonusCoins
				task.delay(3.2, function()
					if targetPlr.Parent == Players then
						local enNames: { string } = {}
						local viNames: { string } = {}
						for _, aId in ipairs(idsCopy) do
							table.insert(enNames, Locale.AchievementTitle(aId, "en"))
							table.insert(viNames, Locale.AchievementTitle(aId, "vi"))
						end
						Locale.SendBanner(
							targetPlr,
							string.format("ACHIEVEMENT UNLOCKED [%s]! Bonus +%d Coins!", table.concat(enNames, ", "), bonusSum),
							string.format("MỞ KHÓA HUY HIỆU [%s]! Nhận thêm +%d Xu!", table.concat(viNames, ", "), bonusSum),
							Color3.fromRGB(255, 220, 75)
						)
					end
				end)
			end
			DataManager.MarkOnboardingStep(plr, 4) -- Bước 4: CompletedFirst500M
			RagdollManager.RefreshCarrierBadge(plr)
			MonetizationService.SyncPerks(plr)
			DataManager.RequestSave(plr)

			summaryEvent:FireClient(plr, {
				Action = "Show",
				CargoId = tostring(snap.CargoId or ""),
				CargoName = tostring(snap.CargoName or "Summit Cargo"),
				CarriersCount = activeCarriers,
				CoopMultiplier = coopMult,
				TotalReward = actualCoins,
				BaseTeamReward = totalReward,
				HasVIP = isVIP,
				IsStormMode = isStorm,
				ModifierId = activeMod.Id,
				ModifierName = activeMod.DisplayName,
				ModifierTag = activeMod.ShortTag,
				ModifierMultiplier = modMult,
				IsPerfectDelivery = isPerfect,
				IntegrityPct = integrityPct,
				RunSeconds = runSeconds,
				BestRunSeconds = bestRunSeconds,
				IsNewBestRun = isNewBestRun,
				UsedAirLift = usedAirLift,
				Contributors = contributorNames,
				IntermissionSeconds = GameConfig.INTERMISSION_SECONDS,
			})
		end

		refreshDepotLeaderboard()

		local bonusTagsEn = ""
		local bonusTagsVi = ""
		if isStorm then
			bonusTagsEn ..= " + Storm x1.5"
			bonusTagsVi ..= " + Bão Tố x1.5"
		end
		if modMult > 1.0 and activeMod.ShortTag ~= "" then
			bonusTagsEn ..= " + " .. activeMod.ShortTag
			bonusTagsVi ..= " + " .. Locale.ModifierShortTag(activeMod.Id, "vi")
		end
		if isPerfect then
			bonusTagsEn ..= " + Flawless +20%"
			bonusTagsVi ..= " + Hoàn Hảo +20%"
		end

		Locale.BroadcastBanner(
			string.format(
				"500M SUMMIT DELIVERY COMPLETE! +%d Coins (Co-op x%.2f%s)! Next contract in %ds...",
				totalReward,
				coopMult,
				bonusTagsEn,
				GameConfig.INTERMISSION_SECONDS
			),
			string.format(
				"GIAO HÀNG ĐỈNH ĐÈO 500M THÀNH CÔNG! Nhận +%d Xu (Co-op x%.2f%s)! Chuyến mới sau %ds...",
				totalReward,
				coopMult,
				bonusTagsVi,
				GameConfig.INTERMISSION_SECONDS
			),
			Color3.fromRGB(90, 245, 140)
		)

		task.delay(GameConfig.INTERMISSION_SECONDS, function()
			HazardDirector.ResetDynamicHazards()
			local nextMod = HazardDirector.RollNextRunModifier()
			CargoAndRopeService.ResetFullRun()
			CourseBuilder.SyncUnlockedCheckpoints(courseFolder, 0, nil)
			CourseBuilder.ApplyAtmosphereForRun(courseFolder, HazardDirector.IsStormMode(), nextMod.Id)
			CourseBuilder.UpdateCargoSelectorSign(courseFolder, CargoAndRopeService.GetActiveCargoSpec())
			lastKnownCpMeters = 0
			resettingNextContract = false
			summaryEvent:FireAllClients({ Action = "Hide" })
			if nextMod.Id ~= "Normal" then
				Locale.BroadcastBanner(
					string.format(
						"NEW RUN AT 0M — MODIFIER [%s]: %s",
						nextMod.DisplayName,
						nextMod.Description
					),
					string.format(
						"CHUYẾN MỚI TẠI TRẠM 0M — BIẾN THỂ [%s]: %s",
						Locale.ModifierName(nextMod.Id, "vi"),
						Locale.ModifierDesc(nextMod.Id, "vi")
					),
					nextMod.Color
				)
			else
				Locale.BroadcastBanner(
					"NEW CARGO READY AT 0M DEPOT! Press [R] to hook your rope and climb!",
					"KIỆN HÀNG MỚI ĐÃ XUẤT KHO TẠI TRẠM 0M! Cùng móc dây [R] và khiêng lên đèo!",
					Color3.fromRGB(115, 230, 255)
				)
			end
		end)
	end

	hudAcc += dt
	if hudAcc >= 0.2 and snap.TargetMeters then
		hudAcc = 0
		local activeMod = HazardDirector.GetActiveRunModifier()
		snap.IsStormMode = HazardDirector.IsStormMode()
		snap.ModifierId = activeMod.Id
		snap.ModifierTag = activeMod.ShortTag
		snap.ModifierName = activeMod.DisplayName
		RemotesInit.GetEvent("DeliveryStateUpdate"):FireAllClients(snap)
	end
end)

print("[RagdollDeliveryChaos - Server v2.3] Khoi tao thanh cong! Duong deo vat ly 500M Cross-Audited san sang.")
