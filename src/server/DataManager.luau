--!strict
-- Quản lý lưu trữ DataStoreService an toàn (v2.2 Hardened):
-- Lưu Xu Giao Hàng, Số Chuyến Thành Công, Kỷ Lục Mét, Trang bị F2P, Gamepass & Biên lai ProcessReceipt Idempotent.

local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local ServerFolder = script.Parent :: Instance
local AnalyticsTracker = require(ServerFolder:WaitForChild("AnalyticsTracker"))

local DataManager = {}

local DATASTORE_NAME = "RagdollDelivery_Data_v1"
local MAX_SAVED_RECEIPTS = 50

local store: GlobalDataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore(DATASTORE_NAME)
end)

export type CarrierProfile = {
	DeliveryCoins: number,
	DeliveriesCompleted: number,
	BestMeters: number,
	BestRunSeconds: number,
	HasMagnetGloves: boolean,
	HasSpikedBoots: boolean,
	HasLuckyCharm: boolean,
	HasJetpackPass: boolean,
	HasGoldenVIP: boolean,
	HasHeavyHelmet: boolean,
	TrollCharges: number,
	UnlockedRopeSkins: { [string]: boolean },
	EquippedRopeSkin: string,
	UnlockedTrails: { [string]: boolean },
	EquippedTrail: string,
	RedeemedCodes: { [string]: boolean },
	LoggedOnboardingSteps: { [string]: boolean },
	DailyQuestDay: number,
	DailyQuestProgress: { [string]: number },
	DailyQuestClaimed: { [string]: boolean },
	LoginStreak: number,
	LastLoginClaimDay: number,
	RescuesCompleted: number,
	UnlockedAchievements: { [string]: boolean },
	ProcessedReceipts: { string },
	LoadedFromStore: boolean,
}

local profiles: { [Player]: CarrierProfile } = {}
local savingInFlight: { [Player]: boolean } = {}
local pendingSave: { [Player]: boolean } = {}

local function cloneBoolMap(src: { [string]: boolean }): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for k, v in pairs(src) do
		if v == true then
			out[k] = true
		end
	end
	return out
end

local function cloneNumMap(src: { [string]: number }): { [string]: number }
	return table.clone(src)
end

local function cloneStringList(src: { string }): { string }
	return table.clone(src)
end

local function getCurrentUtcDay(): number
	return math.floor(os.time() / 86400)
end

local function createDefaultProfile(loadedOk: boolean): CarrierProfile
	return {
		DeliveryCoins = 60,
		DeliveriesCompleted = 0,
		BestMeters = 0,
		BestRunSeconds = 0,
		HasMagnetGloves = false,
		HasSpikedBoots = false,
		HasLuckyCharm = false,
		HasJetpackPass = false,
		HasGoldenVIP = false,
		HasHeavyHelmet = false,
		TrollCharges = 1, -- Tặng sẵn 1 lượt đẩy trêu bạn bè đầu tay để kích hoạt tiếng cười & Moments!
		UnlockedRopeSkins = { Default = true },
		EquippedRopeSkin = "Default",
		UnlockedTrails = { None = true },
		EquippedTrail = "None",
		RedeemedCodes = {},
		LoggedOnboardingSteps = {},
		DailyQuestDay = getCurrentUtcDay(),
		DailyQuestProgress = {},
		DailyQuestClaimed = {},
		LoginStreak = 0,
		LastLoginClaimDay = 0,
		RescuesCompleted = 0,
		UnlockedAchievements = {},
		ProcessedReceipts = {},
		LoadedFromStore = loadedOk,
	}
end

local function refreshLeaderstats(player: Player, prof: CarrierProfile)
	local ls = player:FindFirstChild("leaderstats") :: Folder?
	if not ls then
		local f = Instance.new("Folder")
		f.Name = "leaderstats"
		f.Parent = player
		ls = f
	end
	if ls then
		local bestM = ls:FindFirstChild("Best M") :: IntValue?
		if not bestM then
			local c = Instance.new("IntValue")
			c.Name = "Best M"
			c.Parent = ls
			bestM = c
		end
		if bestM then
			bestM.Value = math.floor(prof.BestMeters)
		end

		local coins = ls:FindFirstChild("Xu Giao Hang") :: IntValue?
		if not coins then
			local c = Instance.new("IntValue")
			c.Name = "Xu Giao Hang"
			c.Parent = ls
			coins = c
		end
		if coins then
			coins.Value = prof.DeliveryCoins
		end
	end
end

function DataManager.LoadPlayer(player: Player): CarrierProfile?
	local prof = createDefaultProfile(store == nil)
	local key = "Carrier_" .. tostring(player.UserId)

	if store then
		local storeRef = store
		for _ = 1, 3 do
			local ok, saved = pcall(function()
				return storeRef:GetAsync(key)
			end)
			if ok then
				prof.LoadedFromStore = true
				if type(saved) == "table" then
					prof.DeliveryCoins = tonumber(saved.DeliveryCoins) or prof.DeliveryCoins
					prof.DeliveriesCompleted = tonumber(saved.DeliveriesCompleted) or 0
					prof.BestMeters = math.clamp(math.floor(tonumber(saved.BestMeters) or 0), 0, GameConfig.TARGET_DISTANCE_M)
					local savedBestRun = tonumber(saved.BestRunSeconds) or 0
					prof.BestRunSeconds = if savedBestRun >= 15 then math.floor(savedBestRun * 10 + 0.5) / 10 else 0
					prof.TrollCharges = tonumber(saved.TrollCharges) or prof.TrollCharges
					if saved.HasMagnetGloves == true then
						prof.HasMagnetGloves = true
					end
					if saved.HasSpikedBoots == true then
						prof.HasSpikedBoots = true
					end
					if saved.HasLuckyCharm == true then
						prof.HasLuckyCharm = true
					end
					if saved.HasJetpackPass == true then
						prof.HasJetpackPass = true
					end
					if saved.HasGoldenVIP == true then
						prof.HasGoldenVIP = true
					end
					if saved.HasHeavyHelmet == true then
						prof.HasHeavyHelmet = true
					end
					if type(saved.UnlockedRopeSkins) == "table" then
						for skinId, owned in pairs(saved.UnlockedRopeSkins) do
							if type(skinId) == "string" and owned == true and GameConfig.ROPE_SKINS[skinId] ~= nil then
								prof.UnlockedRopeSkins[skinId] = true
							end
						end
					end
					prof.UnlockedRopeSkins["Default"] = true
					if prof.HasGoldenVIP then
						prof.UnlockedRopeSkins["GoldenVIP"] = true
					end
					if type(saved.EquippedRopeSkin) == "string"
						and GameConfig.ROPE_SKINS[saved.EquippedRopeSkin] ~= nil
						and prof.UnlockedRopeSkins[saved.EquippedRopeSkin] == true
					then
						prof.EquippedRopeSkin = saved.EquippedRopeSkin
					elseif prof.HasGoldenVIP then
						prof.EquippedRopeSkin = "GoldenVIP"
					end
					if type(saved.UnlockedTrails) == "table" then
						for trailId, owned in pairs(saved.UnlockedTrails) do
							if type(trailId) == "string" and owned == true and GameConfig.CARRIER_TRAILS[trailId] ~= nil then
								prof.UnlockedTrails[trailId] = true
							end
						end
					end
					if type(saved.EquippedTrail) == "string" and GameConfig.CARRIER_TRAILS[saved.EquippedTrail] ~= nil then
						if saved.EquippedTrail == "None" or prof.UnlockedTrails[saved.EquippedTrail] == true then
							prof.EquippedTrail = saved.EquippedTrail
						end
					end
					if type(saved.RedeemedCodes) == "table" then
						for codeKey, redeemed in pairs(saved.RedeemedCodes) do
							if type(codeKey) == "string" and redeemed == true then
								prof.RedeemedCodes[codeKey] = true
							end
						end
					end
					if type(saved.LoggedOnboardingSteps) == "table" then
						for stepKey, logged in pairs(saved.LoggedOnboardingSteps) do
							if type(stepKey) == "string" and logged == true then
								prof.LoggedOnboardingSteps[stepKey] = true
							end
						end
					end
					local today = getCurrentUtcDay()
					local savedDay = tonumber(saved.DailyQuestDay) or 0
					if savedDay == today then
						prof.DailyQuestDay = today
						if type(saved.DailyQuestProgress) == "table" then
							for qId, val in pairs(saved.DailyQuestProgress) do
								if type(qId) == "string" and GameConfig.DAILY_QUESTS[qId] ~= nil then
									local numVal = tonumber(val)
									if numVal and numVal > 0 then
										prof.DailyQuestProgress[qId] = math.min(GameConfig.DAILY_QUESTS[qId].Target, math.floor(numVal))
									end
								end
							end
						end
						if type(saved.DailyQuestClaimed) == "table" then
							for qId, claimed in pairs(saved.DailyQuestClaimed) do
								if type(qId) == "string" and GameConfig.DAILY_QUESTS[qId] ~= nil and claimed == true then
									prof.DailyQuestClaimed[qId] = true
								end
							end
						end
					end
					prof.LoginStreak = math.clamp(math.floor(tonumber(saved.LoginStreak) or 0), 0, #GameConfig.DAILY_LOGIN_REWARDS)
					prof.LastLoginClaimDay = math.max(0, math.floor(tonumber(saved.LastLoginClaimDay) or 0))
					prof.RescuesCompleted = math.max(0, math.floor(tonumber(saved.RescuesCompleted) or 0))
					if type(saved.UnlockedAchievements) == "table" then
						for achId, unlocked in pairs(saved.UnlockedAchievements) do
							if type(achId) == "string" and GameConfig.ACHIEVEMENTS[achId] ~= nil and unlocked == true then
								prof.UnlockedAchievements[achId] = true
							end
						end
					end
					if type(saved.ProcessedReceipts) == "table" then
						for _, rId in ipairs(saved.ProcessedReceipts) do
							if type(rId) == "string" then
								table.insert(prof.ProcessedReceipts, rId)
							end
						end
					end
				end
				break
			end
			task.wait(0.4)
		end
	end

	if player.Parent ~= Players then
		return nil
	end

	profiles[player] = prof
	refreshLeaderstats(player, prof)
	return prof
end

function DataManager.SavePlayer(player: Player): boolean
	local prof = profiles[player]
	if not prof or not store then
		return true
	end
	if not prof.LoadedFromStore then
		warn("[DataManager] Bo qua UpdateAsync cho " .. player.Name .. " vi GetAsync chua thanh cong.")
		return false
	end

	local storeRef = store
	local key = "Carrier_" .. tostring(player.UserId)
	local payload = {
		DeliveryCoins = prof.DeliveryCoins,
		DeliveriesCompleted = prof.DeliveriesCompleted,
		BestMeters = prof.BestMeters,
		BestRunSeconds = prof.BestRunSeconds,
		TrollCharges = prof.TrollCharges,
		HasMagnetGloves = prof.HasMagnetGloves,
		HasSpikedBoots = prof.HasSpikedBoots,
		HasLuckyCharm = prof.HasLuckyCharm,
		HasJetpackPass = prof.HasJetpackPass,
		HasGoldenVIP = prof.HasGoldenVIP,
		HasHeavyHelmet = prof.HasHeavyHelmet,
		UnlockedRopeSkins = cloneBoolMap(prof.UnlockedRopeSkins),
		EquippedRopeSkin = prof.EquippedRopeSkin,
		UnlockedTrails = cloneBoolMap(prof.UnlockedTrails),
		EquippedTrail = prof.EquippedTrail,
		RedeemedCodes = cloneBoolMap(prof.RedeemedCodes),
		LoggedOnboardingSteps = cloneBoolMap(prof.LoggedOnboardingSteps),
		DailyQuestDay = prof.DailyQuestDay,
		DailyQuestProgress = cloneNumMap(prof.DailyQuestProgress),
		DailyQuestClaimed = cloneBoolMap(prof.DailyQuestClaimed),
		LoginStreak = prof.LoginStreak,
		LastLoginClaimDay = prof.LastLoginClaimDay,
		RescuesCompleted = prof.RescuesCompleted,
		UnlockedAchievements = cloneBoolMap(prof.UnlockedAchievements),
		ProcessedReceipts = cloneStringList(prof.ProcessedReceipts),
	}

	for _ = 1, 3 do
		local ok = pcall(function()
			storeRef:UpdateAsync(key, function(oldRaw: any): any
				local merged = {
					DeliveryCoins = payload.DeliveryCoins,
					DeliveriesCompleted = payload.DeliveriesCompleted,
					BestMeters = payload.BestMeters,
					BestRunSeconds = payload.BestRunSeconds,
					TrollCharges = payload.TrollCharges,
					HasMagnetGloves = payload.HasMagnetGloves,
					HasSpikedBoots = payload.HasSpikedBoots,
					HasLuckyCharm = payload.HasLuckyCharm,
					HasJetpackPass = payload.HasJetpackPass,
					HasGoldenVIP = payload.HasGoldenVIP,
					HasHeavyHelmet = payload.HasHeavyHelmet,
					UnlockedRopeSkins = cloneBoolMap(payload.UnlockedRopeSkins),
					EquippedRopeSkin = payload.EquippedRopeSkin,
					UnlockedTrails = cloneBoolMap(payload.UnlockedTrails),
					EquippedTrail = payload.EquippedTrail,
					RedeemedCodes = cloneBoolMap(payload.RedeemedCodes),
					LoggedOnboardingSteps = cloneBoolMap(payload.LoggedOnboardingSteps),
					DailyQuestDay = payload.DailyQuestDay,
					DailyQuestProgress = cloneNumMap(payload.DailyQuestProgress),
					DailyQuestClaimed = cloneBoolMap(payload.DailyQuestClaimed),
					LoginStreak = payload.LoginStreak,
					LastLoginClaimDay = payload.LastLoginClaimDay,
					RescuesCompleted = payload.RescuesCompleted,
					UnlockedAchievements = cloneBoolMap(payload.UnlockedAchievements),
					ProcessedReceipts = cloneStringList(payload.ProcessedReceipts),
				}

				if type(oldRaw) == "table" then
					merged.DeliveriesCompleted = math.max(
						merged.DeliveriesCompleted,
						math.max(0, math.floor(tonumber(oldRaw.DeliveriesCompleted) or 0))
					)
					merged.BestMeters = math.max(
						merged.BestMeters,
						math.max(0, math.floor(tonumber(oldRaw.BestMeters) or 0))
					)
					merged.RescuesCompleted = math.max(
						merged.RescuesCompleted,
						math.max(0, math.floor(tonumber(oldRaw.RescuesCompleted) or 0))
					)

					local oldBestRun = tonumber(oldRaw.BestRunSeconds) or 0
					if oldBestRun >= 15 and (merged.BestRunSeconds <= 0 or oldBestRun < merged.BestRunSeconds) then
						merged.BestRunSeconds = math.floor(oldBestRun * 10 + 0.5) / 10
					end

					merged.HasMagnetGloves = merged.HasMagnetGloves or oldRaw.HasMagnetGloves == true
					merged.HasSpikedBoots = merged.HasSpikedBoots or oldRaw.HasSpikedBoots == true
					merged.HasLuckyCharm = merged.HasLuckyCharm or oldRaw.HasLuckyCharm == true
					merged.HasJetpackPass = merged.HasJetpackPass or oldRaw.HasJetpackPass == true
					merged.HasGoldenVIP = merged.HasGoldenVIP or oldRaw.HasGoldenVIP == true
					merged.HasHeavyHelmet = merged.HasHeavyHelmet or oldRaw.HasHeavyHelmet == true

					if type(oldRaw.UnlockedRopeSkins) == "table" then
						for skinId, owned in pairs(oldRaw.UnlockedRopeSkins) do
							if type(skinId) == "string" and owned == true and GameConfig.ROPE_SKINS[skinId] ~= nil then
								merged.UnlockedRopeSkins[skinId] = true
							end
						end
					end
					if type(oldRaw.UnlockedTrails) == "table" then
						for trailId, owned in pairs(oldRaw.UnlockedTrails) do
							if type(trailId) == "string" and owned == true and GameConfig.CARRIER_TRAILS[trailId] ~= nil then
								merged.UnlockedTrails[trailId] = true
							end
						end
					end
					if type(oldRaw.RedeemedCodes) == "table" then
						for codeKey, redeemed in pairs(oldRaw.RedeemedCodes) do
							if type(codeKey) == "string" and redeemed == true then
								merged.RedeemedCodes[codeKey] = true
							end
						end
					end
					if type(oldRaw.LoggedOnboardingSteps) == "table" then
						for stepKey, logged in pairs(oldRaw.LoggedOnboardingSteps) do
							if type(stepKey) == "string" and logged == true then
								merged.LoggedOnboardingSteps[stepKey] = true
							end
						end
					end
					if type(oldRaw.UnlockedAchievements) == "table" then
						for achId, unlocked in pairs(oldRaw.UnlockedAchievements) do
							if type(achId) == "string" and unlocked == true and GameConfig.ACHIEVEMENTS[achId] ~= nil then
								merged.UnlockedAchievements[achId] = true
							end
						end
					end

					local oldQuestDay = math.max(0, math.floor(tonumber(oldRaw.DailyQuestDay) or 0))
					if oldQuestDay == merged.DailyQuestDay then
						if type(oldRaw.DailyQuestProgress) == "table" then
							for qId, val in pairs(oldRaw.DailyQuestProgress) do
								if type(qId) == "string" and GameConfig.DAILY_QUESTS[qId] ~= nil then
									local oldNum = math.min(
										GameConfig.DAILY_QUESTS[qId].Target,
										math.max(0, math.floor(tonumber(val) or 0))
									)
									local curNum = merged.DailyQuestProgress[qId] or 0
									if oldNum > curNum then
										merged.DailyQuestProgress[qId] = oldNum
									end
								end
							end
						end
						if type(oldRaw.DailyQuestClaimed) == "table" then
							for qId, claimed in pairs(oldRaw.DailyQuestClaimed) do
								if type(qId) == "string" and GameConfig.DAILY_QUESTS[qId] ~= nil and claimed == true then
									merged.DailyQuestClaimed[qId] = true
								end
							end
						end
					end

					local oldLoginDay = math.max(0, math.floor(tonumber(oldRaw.LastLoginClaimDay) or 0))
					if oldLoginDay > merged.LastLoginClaimDay then
						merged.LastLoginClaimDay = oldLoginDay
						merged.LoginStreak = math.clamp(
							math.floor(tonumber(oldRaw.LoginStreak) or merged.LoginStreak),
							0,
							#GameConfig.DAILY_LOGIN_REWARDS
						)
					end

					if type(oldRaw.ProcessedReceipts) == "table" then
						local combined: { string } = {}
						local seen: { [string]: boolean } = {}
						for _, rId in ipairs(oldRaw.ProcessedReceipts) do
							if type(rId) == "string" and not seen[rId] then
								seen[rId] = true
								table.insert(combined, rId)
							end
						end
						for _, rId in ipairs(merged.ProcessedReceipts) do
							if not seen[rId] then
								seen[rId] = true
								table.insert(combined, rId)
							end
						end
						while #combined > MAX_SAVED_RECEIPTS do
							table.remove(combined, 1)
						end
						merged.ProcessedReceipts = combined
					end
				end

				return merged
			end)
		end)
		if ok then
			return true
		end
		task.wait(0.4)
	end
	return false
end

-- Lưu nền bất đồng bộ + gom nhiều yêu cầu liên tiếp của cùng 1 người chơi để không chặn Heartbeat / UI Banner
function DataManager.RequestSave(player: Player)
	if not profiles[player] or not store then
		return
	end
	if savingInFlight[player] then
		pendingSave[player] = true
		return
	end
	savingInFlight[player] = true
	task.spawn(function()
		repeat
			pendingSave[player] = nil
			DataManager.SavePlayer(player)
		until not pendingSave[player] or not profiles[player]
		savingInFlight[player] = nil
		pendingSave[player] = nil
	end)
end

function DataManager.GetProfile(player: Player): CarrierProfile?
	return profiles[player]
end

function DataManager.MarkOnboardingStep(player: Player, step: number)
	local prof = profiles[player]
	AnalyticsTracker.LogOnboardingStep(player, step, if prof then prof.LoggedOnboardingSteps else nil)
end

function DataManager.EnsureDailyQuestsFresh(player: Player)
	local prof = profiles[player]
	if not prof then
		return
	end
	local today = getCurrentUtcDay()
	if prof.DailyQuestDay ~= today then
		prof.DailyQuestDay = today
		table.clear(prof.DailyQuestProgress)
		table.clear(prof.DailyQuestClaimed)
	end
end

-- Trạng thái Điểm Danh 7 Ngày theo ngày UTC: (có thể nhận hôm nay?, ngày mục tiêu 1..7, số ngày đã nhận trong chu kỳ 0..7)
function DataManager.GetDailyLoginStatus(player: Player): (boolean, number, number)
	local prof = profiles[player]
	local totalDays = #GameConfig.DAILY_LOGIN_REWARDS
	if not prof or totalDays <= 0 then
		return false, 1, 0
	end

	local today = getCurrentUtcDay()
	if prof.LastLoginClaimDay >= today then
		local claimed = math.clamp(prof.LoginStreak, 1, totalDays)
		return false, claimed, claimed
	end

	if prof.LastLoginClaimDay == (today - 1) and prof.LoginStreak >= 1 then
		if prof.LoginStreak >= totalDays then
			return true, 1, 0
		end
		return true, prof.LoginStreak + 1, prof.LoginStreak
	end

	return true, 1, 0
end

function DataManager.ClaimDailyLogin(player: Player): (boolean, number, GameConfig.DailyLoginRewardSpec?)
	local prof = profiles[player]
	if not prof then
		return false, 1, nil
	end

	local canClaim, targetDay = DataManager.GetDailyLoginStatus(player)
	if not canClaim then
		return false, targetDay, nil
	end

	local spec = GameConfig.DAILY_LOGIN_REWARDS[targetDay]
	if not spec then
		return false, targetDay, nil
	end

	prof.LastLoginClaimDay = getCurrentUtcDay()
	prof.LoginStreak = targetDay
	DataManager.AddCoins(player, spec.Coins, true, "DailyLogin_Day" .. tostring(targetDay))
	if spec.TrollCharges > 0 then
		prof.TrollCharges += spec.TrollCharges
	end
	return true, targetDay, spec
end

function DataManager.UpdateDailyQuestProgress(player: Player, questId: string, value: number, isAbsoluteMax: boolean?): boolean
	local prof = profiles[player]
	local spec = GameConfig.DAILY_QUESTS[questId]
	if not prof or not spec or value <= 0 then
		return false
	end

	DataManager.EnsureDailyQuestsFresh(player)
	local prev = prof.DailyQuestProgress[questId] or 0
	if prev >= spec.Target then
		return false
	end

	local nextVal = if isAbsoluteMax
		then math.min(spec.Target, math.max(prev, math.floor(value)))
		else math.min(spec.Target, prev + math.floor(value))
	prof.DailyQuestProgress[questId] = nextVal
	return nextVal >= spec.Target
end

function DataManager.UnlockAchievement(player: Player, achId: string): boolean
	local prof = profiles[player]
	local spec = GameConfig.ACHIEVEMENTS[achId]
	if not prof or not spec or prof.UnlockedAchievements[achId] == true then
		return false
	end

	prof.UnlockedAchievements[achId] = true
	DataManager.AddCoins(player, spec.RewardCoins, true, "Achievement_" .. achId)

	-- Nếu đã cấu hình RobloxBadgeId thật trên Creator Hub (và chạy trên server LIVE), trao luôn Badge chính thức!
	if (not RunService:IsStudio()) and spec.RobloxBadgeId > 0 then
		local userId = player.UserId
		local badgeId = spec.RobloxBadgeId
		task.spawn(function()
			pcall(function()
				BadgeService:AwardBadge(userId, badgeId)
			end)
		end)
	end

	return true
end

function DataManager.RecordTeammateRescue(player: Player): (number, boolean)
	local prof = profiles[player]
	if not prof then
		return 0, false
	end
	prof.RescuesCompleted += 1
	local unlockedGuardian = false
	if prof.RescuesCompleted >= 5 then
		unlockedGuardian = DataManager.UnlockAchievement(player, "GuardianAngel")
	end
	return prof.RescuesCompleted, unlockedGuardian
end

function DataManager.ComputeCoinMultiplier(player: Player): number
	local prof = profiles[player]
	if not prof then
		return 1.0
	end
	local mult = 1.0
	if prof.HasGoldenVIP then
		mult *= 1.5
	end
	if prof.HasLuckyCharm then
		mult *= 1.15
	end
	return mult
end

function DataManager.AddCoins(player: Player, baseCoins: number, ignoreVipMult: boolean?, sourceSku: string?)
	local prof = profiles[player]
	if not prof or baseCoins <= 0 then
		return
	end
	local mult = if ignoreVipMult then 1.0 else DataManager.ComputeCoinMultiplier(player)
	local actualAdded = math.floor(baseCoins * mult)
	if actualAdded <= 0 then
		return
	end
	prof.DeliveryCoins += actualAdded
	refreshLeaderstats(player, prof)
	AnalyticsTracker.LogCoinSource(player, actualAdded, prof.DeliveryCoins, sourceSku or "GameplayReward")
end

function DataManager.SpendCoins(player: Player, cost: number, sinkSku: string?): boolean
	local prof = profiles[player]
	if not prof or cost <= 0 or prof.DeliveryCoins < cost then
		return false
	end
	prof.DeliveryCoins -= cost
	refreshLeaderstats(player, prof)
	AnalyticsTracker.LogCoinSink(player, cost, prof.DeliveryCoins, sinkSku or "ShopPurchase")
	return true
end

function DataManager.UpdateBestMeters(player: Player, meters: number): boolean
	local prof = profiles[player]
	if not prof then
		return false
	end
	local cleanMeters = math.clamp(math.floor(meters), 0, GameConfig.TARGET_DISTANCE_M)
	local prevTier = math.floor(prof.BestMeters / GameConfig.CHECKPOINT_INTERVAL_M)
	local nextTier = math.floor(cleanMeters / GameConfig.CHECKPOINT_INTERVAL_M)
	if cleanMeters > prof.BestMeters then
		prof.BestMeters = cleanMeters
		refreshLeaderstats(player, prof)
	end
	return nextTier > prevTier
end

-- Ghi nhận kỷ lục Speedrun 500M hợp lệ (chỉ gọi khi chuyến hàng KHÔNG dùng Trực Thăng vượt trạm!)
function DataManager.RecordBestRunTime(player: Player, elapsedSec: number): (boolean, number)
	local prof = profiles[player]
	if not prof then
		return false, 0
	end
	local rounded = math.floor(elapsedSec * 10 + 0.5) / 10
	if rounded < 15.0 then
		return false, prof.BestRunSeconds
	end
	if prof.BestRunSeconds <= 0 or rounded < prof.BestRunSeconds then
		prof.BestRunSeconds = rounded
		return true, rounded
	end
	return false, prof.BestRunSeconds
end

function DataManager.RecordDeliveryWin(player: Player, baseReward: number)
	local prof = profiles[player]
	if not prof then
		return
	end
	prof.DeliveriesCompleted += 1
	DataManager.UpdateBestMeters(player, 500)
	DataManager.AddCoins(player, baseReward, false, "DeliveryWin_500M")
end

function DataManager.HasProcessedReceipt(player: Player, purchaseId: string): boolean
	local prof = profiles[player]
	if not prof then
		return false
	end
	return table.find(prof.ProcessedReceipts, purchaseId) ~= nil
end

function DataManager.MarkReceiptProcessed(player: Player, purchaseId: string)
	local prof = profiles[player]
	if not prof then
		return
	end
	if not table.find(prof.ProcessedReceipts, purchaseId) then
		table.insert(prof.ProcessedReceipts, purchaseId)
		while #prof.ProcessedReceipts > MAX_SAVED_RECEIPTS do
			table.remove(prof.ProcessedReceipts, 1)
		end
	end
end

function DataManager.CleanupPlayer(player: Player)
	pendingSave[player] = nil
	DataManager.SavePlayer(player)
	profiles[player] = nil
	savingInFlight[player] = nil
	pendingSave[player] = nil
end

function DataManager.Init()
	task.spawn(function()
		while true do
			task.wait(120)
			for _, plr in ipairs(Players:GetPlayers()) do
				task.spawn(DataManager.SavePlayer, plr)
			end
		end
	end)

	game:BindToClose(function()
		local list = Players:GetPlayers()
		local remaining = #list
		for _, plr in ipairs(list) do
			task.spawn(function()
				DataManager.SavePlayer(plr)
				remaining -= 1
			end)
		end
		local deadline = os.clock() + (if RunService:IsStudio() then 1.5 else 8.0)
		while remaining > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataManager
