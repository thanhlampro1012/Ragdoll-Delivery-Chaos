--!strict
-- Trái tim vật lý của Game 07 (v2.3 Cross-Audited Hardened):
-- 1. Loại bỏ hoàn toàn xung đột Network Ownership bằng Dây Lò Xo Giảm Chấn Server (Server Damped Spring-Rope) + Beam đổi màu theo độ căng dây!
-- 2. Tính sát thương va đập theo Giảm Tốc Đột Ngột thực tế (Delta-V Deceleration) thay vì vận tốc thô, phát âm thanh nổ trên neo độc lập không bị cắt tiếng!
-- 3. Chống gian lận rơi vực ăn trạm Checkpoint (kiểm tra biên mặt cầu X/Y) và kiểm tra điều kiện an toàn trước khi cho mua Khiên / Trực Thăng.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Locale = require(Shared:WaitForChild("Locale"))

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local RagdollManager = require(script.Parent:WaitForChild("RagdollManager"))

local CargoAndRopeService = {}

export type DeliverySnapshot = {
	Meters: number?,
	TargetMeters: number?,
	CargoId: string?,
	CargoName: string?,
	IntegrityPct: number?,
	CarriersCount: number?,
	CheckpointMeters: number?,
	StageIndex: number?,
	StageTitle: string?,
	BaseReward: number?,
	BombSeconds: number?,
	BombArmed: boolean?,
	ShieldSeconds: number?,
	IsFinished: boolean?,
	RunSeconds: number?,
	RunTimerStarted: boolean?,
	UsedAirLift: boolean?,
	IsStormMode: boolean?,
	ModifierId: string?,
	ModifierTag: string?,
	ModifierName: string?,
}

type TetherRecord = {
	PlayerAtt: Attachment,
	CrateAtt: Attachment,
	VisualBeam: Beam,
	MaxLength: number,
	BaseColor: ColorSequence,
	BaseLightEmission: number,
	TensionTier: number,
	LastTugClock: number,
}

type RescuePromptRecord = {
	Prompt: ProximityPrompt,
	Root: BasePart,
	Conn: RBXScriptConnection,
}

local TENSION_RED_COLOR = ColorSequence.new(Color3.fromRGB(255, 70, 65))
local TENSION_AMBER_COLOR = ColorSequence.new(Color3.fromRGB(255, 175, 55))

local cratePart: Part? = nil
local pullForce: VectorForce? = nil
local damageSmokeEmitter: ParticleEmitter? = nil
local criticalSparksEmitter: ParticleEmitter? = nil
local iceSlideEmitter: ParticleEmitter? = nil
local bombGlowLight: PointLight? = nil
local shieldBubblePart: Part? = nil
local activeTethers: { [Player]: TetherRecord } = {}
local runContributors: { [Player]: boolean } = {}
local lastWinContributors: { string } = {}
local rescuePrompts: { [Player]: RescuePromptRecord } = {}
local lastRescuedClock: { [Player]: number } = {}
local runRescuesByPlayer: { [Player]: number } = {}
local cargoTypeIndex = 1
local currentIntegrity = 100
local maxIntegrity = 100
local shieldUntilClock = 0
local currentCheckpointIdx = 0 -- 0 = 0M, 1 = 100M, ..., 4 = 400M
local deliveryFinished = false
local lastCollisionDamageClock = 0
local prevCrateVelocity = Vector3.zero
local bombFuseRemaining = 0
local bombFuseArmed = false
local bombLastBeepSecond = -1
local runElapsedSeconds = 0
local runTimerStarted = false
local usedAirLiftThisRun = false
local crateStuckTimer = 0
local runBrakeScale = 1.0
local onPlayerProgressChanged: ((Player) -> ())? = nil

function CargoAndRopeService.SetRunBrakeScale(scale: number)
	runBrakeScale = math.clamp(scale, 0.1, 1.5)
end

function CargoAndRopeService.SetOnPlayerProgressChanged(cb: (Player) -> ())
	onPlayerProgressChanged = cb
end

local function playDetached3DSound(soundId: string, worldPos: Vector3, volume: number, pitch: number?)
	local anchor = Instance.new("Part")
	anchor.Name = "DetachedFXSoundAnchor"
	anchor.Size = Vector3.new(0.5, 0.5, 0.5)
	anchor.Position = worldPos
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Parent = Workspace

	local snd = Instance.new("Sound")
	snd.SoundId = soundId
	snd.Volume = volume
	snd.PlaybackSpeed = pitch or 1.0
	snd.RollOffMaxDistance = 140
	snd.Parent = anchor
	snd:Play()

	Debris:AddItem(anchor, 3.5)
end

-- Dây Beam xanh ngọc tạm thời (0.9s) nối trực quan giữa 2 người chơi khi cứu hộ — KHÔNG dùng RopeConstraint!
local function spawnRescueVisualBeam(rescuerRoot: BasePart, targetRoot: BasePart, duration: number)
	local rAtt = Instance.new("Attachment")
	rAtt.Name = "RescueBeamAtt_Rescuer"
	rAtt.Position = Vector3.new(0, 0.4, 0)
	rAtt.Parent = rescuerRoot

	local tAtt = Instance.new("Attachment")
	tAtt.Name = "RescueBeamAtt_Target"
	tAtt.Position = Vector3.new(0, 0.4, 0)
	tAtt.Parent = targetRoot

	local beam = Instance.new("Beam")
	beam.Name = "TeammateRescueBeam"
	beam.Attachment0 = rAtt
	beam.Attachment1 = tAtt
	beam.Width0 = 0.34
	beam.Width1 = 0.22
	beam.CurveSize0 = 1.0
	beam.CurveSize1 = -1.0
	beam.LightEmission = 0.7
	beam.FaceCamera = true
	beam.Color = ColorSequence.new(Color3.fromRGB(45, 240, 210), Color3.fromRGB(130, 255, 235))
	beam.Parent = rescuerRoot

	Debris:AddItem(beam, duration)
	Debris:AddItem(rAtt, duration)
	Debris:AddItem(tAtt, duration)
end

-- Tính ngưỡng mép nguy hiểm theo đúng bề rộng từng phân đoạn cầu/đảo (chống hiện nút cứu nhầm tại Trạm 0M & đảo Checkpoint!)
local function getEdgeThresholdXForZ(z: number): number
	if z >= -11 then
		return 19.0 -- StartDepotPlatform rộng 44 studs (X = -22..+22): an toàn tại bảng vinh danh, trụ bão tố & trụ đổi hàng
	end
	for cpIdx = 1, 5 do
		local cpZ = -cpIdx * GameConfig.CHECKPOINT_INTERVAL_M * GameConfig.STUDS_PER_METER
		if math.abs(z - cpZ) <= 17 then
			return 14.5 -- Đảo Checkpoint rộng 34 studs (X = -17..+17)
		end
	end
	if z > -283 then
		return GameConfig.RESCUE.EdgeThresholdX -- Cầu Treo Chặng 1 hẹp 18 studs (|X| >= 6.5)
	elseif z > -883 then
		return 9.0 -- Chặng 2 Đá & Chặng 3 Băng/Cầu Kính rộng 24 studs
	elseif z > -1183 then
		return 10.0 -- Chặng 4 Trục Quét rộng 26 studs
	end
	return 11.0 -- Chặng 5 Đỉnh Đèo rộng 28 studs
end

local function isPlayerInRescueDanger(plr: Player, root: BasePart): boolean
	if root.Position.Y <= GameConfig.CRATE.VoidFallY then
		return false
	end
	if plr:GetAttribute("IsRagdolled") == true then
		return true
	end
	if math.abs(root.Position.X) >= getEdgeThresholdXForZ(root.Position.Z) then
		return true
	end
	return root.Position.Y < -1.5
end

local function cleanupRescuePrompt(player: Player)
	local rec = rescuePrompts[player]
	if rec then
		rec.Conn:Disconnect()
		if rec.Prompt.Parent then
			rec.Prompt:Destroy()
		end
		rescuePrompts[player] = nil
	end
end

local function tryRescueTeammate(rescuer: Player, target: Player)
	if rescuer == target then
		return
	end

	local now = os.clock()
	if lastRescuedClock[target] and (now - lastRescuedClock[target]) < GameConfig.RESCUE.CooldownSeconds then
		return
	end

	local rChar = rescuer.Character
	local rRoot = if rChar then rChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local rHum = if rChar then rChar:FindFirstChildOfClass("Humanoid") else nil
	if not rRoot or not rHum or rHum.Health <= 0 or rescuer:GetAttribute("IsRagdolled") == true then
		return
	end

	local tChar = target.Character
	local tRoot = if tChar then tChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local tHum = if tChar then tChar:FindFirstChildOfClass("Humanoid") else nil
	if not tRoot or not tHum or tHum.Health <= 0 then
		return
	end

	if not isPlayerInRescueDanger(target, tRoot) then
		return
	end

	-- Cho phép sai số mạng nhỏ (+4 studs) khi đồng đội đang trượt nhanh gần mép cầu
	if (rRoot.Position - tRoot.Position).Magnitude > (GameConfig.RESCUE.MaxActivationDistance + 4.0) then
		return
	end

	lastRescuedClock[target] = now
	local existingRec = rescuePrompts[target]
	if existingRec then
		existingRec.Prompt.Enabled = false
	end

	if not RagdollManager.ExecuteRescuePull(rescuer, target) then
		return
	end

	spawnRescueVisualBeam(rRoot, tRoot, GameConfig.RESCUE.BeamDuration)
	playDetached3DSound(GameConfig.SOUNDS.RopeSnap, tRoot.Position, 0.85)
	playDetached3DSound(GameConfig.SOUNDS.CheckpointChime, rRoot.Position, 0.65)

	local runRescueCount = (runRescuesByPlayer[rescuer] or 0) + 1
	runRescuesByPlayer[rescuer] = runRescueCount
	local streakBonus = math.min(
		GameConfig.RESCUE.MaxStreakBonusCoins,
		math.max(0, runRescueCount - 1) * GameConfig.RESCUE.StreakStepBonusCoins
	)
	local baseReward = GameConfig.RESCUE.RewardCoins + streakBonus
	DataManager.AddCoins(rescuer, baseReward, false, "TeammateRescue")
	local completedQuest = DataManager.UpdateDailyQuestProgress(rescuer, "TeamRescueOrWin", 1, false)
	local _, unlockedGuardian = DataManager.RecordTeammateRescue(rescuer)
	if unlockedGuardian then
		DataManager.RequestSave(rescuer)
	end
	local progressCb = onPlayerProgressChanged
	if progressCb then
		progressCb(rescuer)
	end
	local shownCoins = math.floor(baseReward * DataManager.ComputeCoinMultiplier(rescuer))

	local streakTagEn = if runRescueCount >= 2 then string.format("Streak x%d: ", runRescueCount) else ""
	local streakTagVi = if runRescueCount >= 2 then string.format("Chuỗi x%d: ", runRescueCount) else ""
	Locale.BroadcastBanner(
		string.format(
			"%s CLUTCH RESCUED %s from the cliff! (%s+%d Delivery Coins!)",
			rescuer.DisplayName,
			target.DisplayName,
			streakTagEn,
			shownCoins
		),
		string.format(
			"%s vừa QUĂNG DÂY KÉO CỨU %s thoát vực cực đỉnh! (%s+%d Xu Giao Hàng!)",
			rescuer.DisplayName,
			target.DisplayName,
			streakTagVi,
			shownCoins
		),
		Color3.fromRGB(65, 245, 215)
	)

	if unlockedGuardian then
		task.delay(2.5, function()
			if rescuer.Parent == Players then
				local ach = GameConfig.ACHIEVEMENTS.GuardianAngel
				Locale.SendBanner(
					rescuer,
					string.format("ACHIEVEMENT UNLOCKED [%s]! Bonus +%d Coins!", ach.Title, ach.RewardCoins),
					string.format("MỞ KHÓA HUY HIỆU [%s]! Thưởng +%d Xu Giao Hàng!", Locale.AchievementTitle("GuardianAngel", "vi"), ach.RewardCoins),
					Color3.fromRGB(255, 220, 75)
				)
			end
		end)
	elseif completedQuest then
		task.delay(2.6, function()
			if rescuer.Parent == Players then
				Locale.SendBanner(
					rescuer,
					"DAILY QUEST COMPLETE! Open [QUESTS] to claim your Delivery Coins!",
					"HOÀN THÀNH NHIỆM VỤ NGÀY! Mở bảng [NHIỆM VỤ] để nhận thưởng Xu Giao Hàng!",
					Color3.fromRGB(95, 245, 145)
				)
			end
		end)
	end
end

local function updateTeammateRescuePrompts(now: number)
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil

		local rec = rescuePrompts[plr]
		if not root or not hum or hum.Health <= 0 then
			cleanupRescuePrompt(plr)
		else
			if rec and rec.Root ~= root then
				cleanupRescuePrompt(plr)
				rec = nil
			end

			local onCooldown = lastRescuedClock[plr] ~= nil
				and (now - lastRescuedClock[plr]) < GameConfig.RESCUE.CooldownSeconds
			local shouldShow = (not onCooldown) and isPlayerInRescueDanger(plr, root)

			if shouldShow then
				if not rec then
					local prompt = Instance.new("ProximityPrompt")
					prompt.Name = "TeammateRescuePrompt"
					prompt.ActionText = "Rescue Teammate!"
					prompt.ObjectText = plr.DisplayName
					prompt.HoldDuration = 0
					prompt.MaxActivationDistance = GameConfig.RESCUE.MaxActivationDistance
					prompt.RequiresLineOfSight = false
					prompt.UIOffset = Vector2.new(0, -28)
					prompt.Parent = root

					local targetPlr = plr
					local conn = prompt.Triggered:Connect(function(rescuer: Player)
						tryRescueTeammate(rescuer, targetPlr)
					end)

					rescuePrompts[plr] = {
						Prompt = prompt,
						Root = root,
						Conn = conn,
					}
				elseif not rec.Prompt.Enabled then
					rec.Prompt.Enabled = true
				end
			elseif rec and rec.Prompt.Enabled then
				rec.Prompt.Enabled = false
			end
		end
	end
end

function CargoAndRopeService.CleanupPlayer(player: Player)
	CargoAndRopeService.DetachPlayer(player)
	cleanupRescuePrompt(player)
	lastRescuedClock[player] = nil
	runRescuesByPlayer[player] = nil
	runContributors[player] = nil
end

local function resolvePlayerRopeVisual(player: Player): (ColorSequence, number)
	local prof = DataManager.GetProfile(player)
	local skinId = if prof then prof.EquippedRopeSkin else "Default"
	local spec = GameConfig.ROPE_SKINS[skinId]

	if not spec then
		skinId = if prof and prof.HasGoldenVIP then "GoldenVIP" else "Default"
		spec = GameConfig.ROPE_SKINS[skinId]
	elseif spec.RequiresVIP and (not prof or not prof.HasGoldenVIP) then
		spec = GameConfig.ROPE_SKINS.Default
	end

	local chosen = spec or GameConfig.ROPE_SKINS.Default
	return ColorSequence.new(chosen.ColorStart, chosen.ColorEnd), chosen.LightEmission
end

function CargoAndRopeService.RefreshPlayerRopeSkin(player: Player)
	local rec = activeTethers[player]
	if not rec then
		return
	end
	local baseCol, baseGlow = resolvePlayerRopeVisual(player)
	rec.BaseColor = baseCol
	rec.BaseLightEmission = baseGlow
	rec.TensionTier = -1
	rec.VisualBeam.Color = baseCol
	rec.VisualBeam.LightEmission = baseGlow
end

function CargoAndRopeService.GetContributorNames(): { string }
	if deliveryFinished and #lastWinContributors > 0 then
		return lastWinContributors
	end

	local seen: { [Player]: boolean } = {}
	local names: { string } = {}

	-- Ưu tiên liệt kê các thành viên đang trực tiếp móc dây lúc cán đích 500M trước
	for plr in pairs(activeTethers) do
		if plr.Parent == Players and not seen[plr] then
			seen[plr] = true
			table.insert(names, plr.DisplayName)
		end
	end
	for plr in pairs(runContributors) do
		if plr.Parent == Players and not seen[plr] then
			seen[plr] = true
			table.insert(names, plr.DisplayName)
		end
	end
	if #names == 0 then
		for _, plr in ipairs(Players:GetPlayers()) do
			table.insert(names, plr.DisplayName)
		end
	end
	return names
end

local function getCheckpointSpawnPos(cpIdx: number): Vector3
	if cpIdx <= 0 then
		return Vector3.new(0, 3.2, 4)
	end
	local z = -cpIdx * GameConfig.CHECKPOINT_INTERVAL_M * GameConfig.STUDS_PER_METER
	return Vector3.new(0, 3.4, z)
end

local function clearAllTethers()
	for plr, rec in pairs(activeTethers) do
		if rec.VisualBeam.Parent then
			rec.VisualBeam:Destroy()
		end
		if rec.PlayerAtt.Parent then
			rec.PlayerAtt:Destroy()
		end
		if rec.CrateAtt.Parent then
			rec.CrateAtt:Destroy()
		end
		plr:SetAttribute("IsTethered", false)
		activeTethers[plr] = nil
	end
end

function CargoAndRopeService.DetachPlayer(player: Player)
	local rec = activeTethers[player]
	if not rec then
		return
	end
	if rec.VisualBeam.Parent then
		rec.VisualBeam:Destroy()
	end
	if rec.PlayerAtt.Parent then
		rec.PlayerAtt:Destroy()
	end
	if rec.CrateAtt.Parent then
		rec.CrateAtt:Destroy()
	end
	activeTethers[player] = nil
	player:SetAttribute("IsTethered", false)
end

function CargoAndRopeService.CountCarriers(): number
	local n = 0
	for _ in pairs(activeTethers) do
		n += 1
	end
	return n
end

function CargoAndRopeService.ToggleTether(player: Player)
	if activeTethers[player] then
		CargoAndRopeService.DetachPlayer(player)
		return
	end

	if deliveryFinished then
		Locale.SendBanner(
			player,
			"Cargo already reached 500M! Waiting for the next contract at 0M...",
			"Chuyến hàng đã về đích 500M! Chờ kiện hàng mới xuất kho tại Trạm 0M...",
			Color3.fromRGB(115, 230, 255)
		)
		return
	end

	if player:GetAttribute("IsRagdolled") == true then
		return
	end

	local crate = cratePart
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not crate or not root or not hum or hum.Health <= 0 then
		return
	end

	if (root.Position - crate.Position).Magnitude > 18 then
		Locale.SendBanner(
			player,
			"Move closer to the Cargo Crate (within 18 studs) and press [R] to hook!",
			"Hãy tiến lại gần Kiện Hàng (dưới 18 studs) rồi bấm [R] để móc dây khiêng!",
			Color3.fromRGB(255, 200, 85)
		)
		return
	end

	if CargoAndRopeService.CountCarriers() >= GameConfig.MAX_CARRIERS_PER_CRATE then
		Locale.SendBanner(
			player,
			"Cargo crate already has the max 4 carriers hooked!",
			"Kiện hàng đã đủ tối đa 4 người khiêng!",
			Color3.fromRGB(255, 165, 75)
		)
		return
	end

	local prof = DataManager.GetProfile(player)
	local ropeLen = GameConfig.ROPE_BASE_LENGTH + (if prof and prof.HasMagnetGloves then GameConfig.ROPE_GLOVE_BONUS else 0)
	local baseColor, baseGlow = resolvePlayerRopeVisual(player)

	local pAtt = Instance.new("Attachment")
	pAtt.Name = "CarrierRopeAtt"
	pAtt.Position = Vector3.new(0, 0.3, 0)
	pAtt.Parent = root

	local cAtt = Instance.new("Attachment")
	cAtt.Name = "CrateHook_" .. tostring(player.UserId)
	cAtt.Position = Vector3.new(0, 0.8, 0)
	cAtt.Parent = crate

	-- Dây hiển thị Beam mềm mại (hiển thị màu Skin cá nhân khi dây chùng, đổi cam/đỏ khi quá căng, không dùng RopeConstraint cứng!)
	local beam = Instance.new("Beam")
	beam.Name = "RopeVisualBeam"
	beam.Attachment0 = pAtt
	beam.Attachment1 = cAtt
	beam.Width0 = 0.24
	beam.Width1 = 0.24
	beam.CurveSize0 = 0.6
	beam.CurveSize1 = -0.6
	beam.FaceCamera = true
	beam.Color = baseColor
	beam.LightEmission = baseGlow
	beam.Parent = crate

	activeTethers[player] = {
		PlayerAtt = pAtt,
		CrateAtt = cAtt,
		VisualBeam = beam,
		MaxLength = ropeLen,
		BaseColor = baseColor,
		BaseLightEmission = baseGlow,
		TensionTier = 0,
		LastTugClock = 0,
	}
	runContributors[player] = true
	player:SetAttribute("IsTethered", true)
	DataManager.MarkOnboardingStep(player, 2) -- Bước 2: FirstRopeHooked

	-- Nếu là Kiện Hàng Bom Hẹn Giờ: bắt đầu kích hoạt đồng hồ đếm ngược ngay khi có người móc dây đầu tiên!
	local spec = GameConfig.CARGO_TYPES[cargoTypeIndex]
	if spec and spec.FuseSeconds and not bombFuseArmed then
		bombFuseArmed = true
		Locale.BroadcastBanner(
			string.format("TIME BOMB ARMED (%ds)! Reach the next 100M Checkpoint to reset the fuse!", math.floor(bombFuseRemaining)),
			string.format("BOM HẸN GIỜ ĐÃ KÍCH HOẠT (%ds)! Kéo nhanh qua Trạm 100M kế tiếp để nạp lại giờ!", math.floor(bombFuseRemaining)),
			Color3.fromRGB(255, 95, 115)
		)
	end

	local snapSnd = crate:FindFirstChild("RopeSnapSound") :: Sound?
	if snapSnd then
		snapSnd:Play()
	end
end

function CargoAndRopeService.SpawnCrateAtCurrentCheckpoint(advanceCargoType: boolean)
	clearAllTethers()
	damageSmokeEmitter = nil
	criticalSparksEmitter = nil
	iceSlideEmitter = nil
	bombGlowLight = nil
	if shieldBubblePart then
		if shieldBubblePart.Parent then
			shieldBubblePart:Destroy()
		end
		shieldBubblePart = nil
	end
	if cratePart then
		cratePart:Destroy()
		cratePart = nil
	end

	if advanceCargoType then
		cargoTypeIndex = (cargoTypeIndex % #GameConfig.CARGO_TYPES) + 1
	end
	local spec = GameConfig.CARGO_TYPES[cargoTypeIndex]
	maxIntegrity = spec.MaxIntegrity
	currentIntegrity = maxIntegrity
	deliveryFinished = false
	prevCrateVelocity = Vector3.zero
	bombFuseRemaining = spec.FuseSeconds or 0
	bombFuseArmed = false
	bombLastBeepSecond = -1
	crateStuckTimer = 0

	local spawnPos = getCheckpointSpawnPos(currentCheckpointIdx)

	local part = Instance.new("Part")
	part.Name = "ActiveCargoCrate"
	part.Size = spec.Size
	part.Position = spawnPos
	part.Color = spec.Color
	part.Material = spec.Material
	part.Anchored = false
	part.CanCollide = true
	part.CustomPhysicalProperties = PhysicalProperties.new(1.1, spec.Friction, spec.Elasticity, 1, 1)
	part:SetAttribute("DeliveryFinished", false)
	part.Parent = Workspace

	pcall(function()
		part:SetNetworkOwner(nil)
	end)

	local centerAtt = Instance.new("Attachment")
	centerAtt.Name = "PullCenterAtt"
	centerAtt.Parent = part

	local vf = Instance.new("VectorForce")
	vf.Name = "TeamPullForce"
	vf.Attachment0 = centerAtt
	vf.RelativeTo = Enum.ActuatorRelativeTo.World
	vf.Force = Vector3.zero
	vf.Parent = part
	pullForce = vf

	local snapSnd = Instance.new("Sound")
	snapSnd.Name = "RopeSnapSound"
	snapSnd.SoundId = GameConfig.SOUNDS.RopeSnap
	snapSnd.Volume = 0.7
	snapSnd.Parent = part

	-- Phản hồi hư hại trực quan (nhẹ cho 60 FPS Mobile): khói xám (<= 50%) & tia lửa cam (<= 25%)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "DamageSmoke"
	smoke.Enabled = false
	smoke.Color = ColorSequence.new(Color3.fromRGB(150, 155, 165), Color3.fromRGB(62, 66, 74))
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(0.5, 1.75),
		NumberSequenceKeypoint.new(1, 2.5),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.38),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(0.85, 1.35)
	smoke.Rate = 14
	smoke.Speed = NumberRange.new(3.0, 5.5)
	smoke.SpreadAngle = Vector2.new(24, 24)
	smoke.RotSpeed = NumberRange.new(-45, 45)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Parent = part
	damageSmokeEmitter = smoke

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "CriticalSparks"
	sparks.Enabled = false
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 225, 95), Color3.fromRGB(255, 95, 25))
	sparks.LightEmission = 0.85
	sparks.Size = NumberSequence.new(0.42, 0.08)
	sparks.Transparency = NumberSequence.new(0, 0.9)
	sparks.Lifetime = NumberRange.new(0.28, 0.52)
	sparks.Rate = 24
	sparks.Speed = NumberRange.new(10, 18)
	sparks.SpreadAngle = Vector2.new(75, 75)
	sparks.Acceleration = Vector3.new(0, -28, 0)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Parent = part
	criticalSparksEmitter = sparks

	-- Vệt bụi tuyết/băng trượt dưới đáy thùng khi kéo qua Sàn Băng Trơn Chặng 3 (chỉ bật khi đang trượt)
	local iceTrail = Instance.new("ParticleEmitter")
	iceTrail.Name = "IceSlideTrail"
	iceTrail.Enabled = false
	iceTrail.Color = ColorSequence.new(Color3.fromRGB(225, 248, 255), Color3.fromRGB(150, 225, 255))
	iceTrail.Size = NumberSequence.new(0.65, 1.35)
	iceTrail.Transparency = NumberSequence.new(0.35, 1)
	iceTrail.Lifetime = NumberRange.new(0.28, 0.52)
	iceTrail.Rate = 16
	iceTrail.Speed = NumberRange.new(2, 5)
	iceTrail.SpreadAngle = Vector2.new(55, 55)
	iceTrail.EmissionDirection = Enum.NormalId.Bottom
	iceTrail.Parent = part
	iceSlideEmitter = iceTrail

	-- Đèn nháy cảnh báo không đổ bóng (Shadows = false) đặc trưng cho Kiện Hàng Bom Hẹn Giờ
	if spec.FuseSeconds then
		local bombLight = Instance.new("PointLight")
		bombLight.Name = "TimeBombGlow"
		bombLight.Color = Color3.fromRGB(255, 55, 85)
		bombLight.Brightness = 1.6
		bombLight.Range = 16
		bombLight.Shadows = false
		bombLight.Parent = part
		bombGlowLight = bombLight
	end

	-- Vòng quầng ForceField 3D siêu nhẹ bao quanh thùng khi kích hoạt Khiên Bất Tử 10s
	-- Đặt ngoài ActiveCargoCrate (trong DynamicHazards) để OnboardingCrateHighlight chỉ ôm sát mặt thùng chứ không phủ khối cầu!
	local bubbleDiam = math.max(spec.Size.X, spec.Size.Y, spec.Size.Z) + 2.4
	local bubble = Instance.new("Part")
	bubble.Name = "CrateShieldBubble"
	bubble.Shape = Enum.PartType.Ball
	bubble.Material = Enum.Material.ForceField
	bubble.Color = Color3.fromRGB(80, 240, 255)
	bubble.Size = Vector3.new(bubbleDiam, bubbleDiam, bubbleDiam)
	bubble.CFrame = part.CFrame
	bubble.Anchored = false
	bubble.CanCollide = false
	bubble.CanQuery = false
	bubble.CanTouch = false
	bubble.Massless = true
	bubble.CastShadow = false
	bubble.Transparency = 1
	local courseRef = Workspace:FindFirstChild("DeliveryCourse")
	local dynRef = if courseRef then courseRef:FindFirstChild("DynamicHazards") else nil
	bubble.Parent = dynRef or Workspace

	local bubbleWeld = Instance.new("WeldConstraint")
	bubbleWeld.Part0 = part
	bubbleWeld.Part1 = bubble
	bubbleWeld.Parent = bubble
	part.Destroying:Connect(function()
		if bubble.Parent then
			bubble:Destroy()
		end
	end)
	pcall(function()
		part:SetNetworkOwner(nil)
	end)
	shieldBubblePart = bubble

	-- Nhãn 3D hiển thị tên kiện hàng & Độ nguyên vẹn ngay trên nóc thùng
	local bb = Instance.new("BillboardGui")
	bb.Name = "CrateStatusGui"
	bb.Size = UDim2.fromOffset(220, 50)
	bb.StudsOffset = Vector3.new(0, 3.4, 0)
	bb.MaxDistance = 125
	bb.Parent = part

	local lbl = Instance.new("TextLabel")
	lbl.Name = "StatusText"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
	lbl.BackgroundTransparency = 0.2
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(255, 230, 120)
	lbl.Text = string.format("%s\nIntegrity: %d%%", spec.DisplayName, 100)
	lbl.Parent = bb

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TetherCratePrompt"
	prompt.ActionText = "Hook / Unhook Rope [R]"
	prompt.ObjectText = spec.DisplayName
	prompt.HoldDuration = 0.15
	prompt.MaxActivationDistance = 15
	prompt.RequiresLineOfSight = false
	prompt.Parent = part

	prompt.Triggered:Connect(function(plr: Player)
		CargoAndRopeService.ToggleTether(plr)
	end)

	cratePart = part
end

local function updateCrateBillboard()
	local crate = cratePart
	if not crate then
		return
	end
	local spec = GameConfig.CARGO_TYPES[cargoTypeIndex]
	local pct = math.clamp(math.floor((currentIntegrity / maxIntegrity) * 100), 0, 100)
	local now = os.clock()
	local shielded = now < shieldUntilClock
	local isTimeBomb = spec.FuseSeconds ~= nil
	local bombUrgent = (not deliveryFinished) and isTimeBomb and bombFuseArmed and bombFuseRemaining <= 10.0

	-- Chỉ đổi trạng thái ParticleEmitter & đèn bom khi vượt ngưỡng để tránh replication thừa mỗi frame
	local showSmoke = (not deliveryFinished) and (pct <= 50)
	local showSparks = (not deliveryFinished) and ((pct <= 25) or (isTimeBomb and bombFuseArmed and bombFuseRemaining <= 6.0))
	if damageSmokeEmitter and damageSmokeEmitter.Enabled ~= showSmoke then
		damageSmokeEmitter.Enabled = showSmoke
	end
	if criticalSparksEmitter and criticalSparksEmitter.Enabled ~= showSparks then
		criticalSparksEmitter.Enabled = showSparks
	end
	if bombGlowLight then
		local glowOn = if deliveryFinished
			then false
			elseif bombUrgent then ((math.floor(now * 6) % 2) == 0)
			else true
		if bombGlowLight.Enabled ~= glowOn then
			bombGlowLight.Enabled = glowOn
		end
	end
	if shieldBubblePart then
		local targetBubbleTrans = if (not deliveryFinished) and shielded then 0.32 else 1.0
		if math.abs(shieldBubblePart.Transparency - targetBubbleTrans) > 0.01 then
			shieldBubblePart.Transparency = targetBubbleTrans
		end
	end

	local gui = crate:FindFirstChild("CrateStatusGui")
	local lbl = if gui then gui:FindFirstChild("StatusText") :: TextLabel? else nil
	if lbl then
		local newText: string
		local newTextColor: Color3
		local newBgColor: Color3
		local fuseTag = if isTimeBomb and not deliveryFinished
			then string.format(" | BOMB: %ds", math.max(0, math.ceil(bombFuseRemaining)))
			else ""

		if deliveryFinished then
			newText = string.format("%s\n500M SUMMIT DELIVERED!", spec.DisplayName)
			newTextColor = Color3.fromRGB(95, 250, 145)
			newBgColor = Color3.fromRGB(18, 52, 34)
		elseif shielded then
			newText = string.format("%s [SHIELDED]\nIntegrity: %d%%%s", spec.DisplayName, pct, fuseTag)
			newTextColor = Color3.fromRGB(95, 245, 255)
			newBgColor = Color3.fromRGB(16, 42, 54)
		elseif pct <= 25 or bombUrgent then
			local flashOn = (math.floor(now * 4) % 2) == 0
			newText = if bombUrgent
				then string.format(
					"%s (%d/4 Crew)\nBOOM IN %ds! HP: %d%%!",
					spec.DisplayName,
					CargoAndRopeService.CountCarriers(),
					math.max(0, math.ceil(bombFuseRemaining)),
					pct
				)
				else string.format(
					"%s (%d/4 Crew)\nDANGER: %d%%%s!",
					spec.DisplayName,
					CargoAndRopeService.CountCarriers(),
					pct,
					fuseTag
				)
			newTextColor = if flashOn then Color3.fromRGB(255, 240, 230) else Color3.fromRGB(255, 95, 85)
			newBgColor = if flashOn then Color3.fromRGB(138, 28, 28) else Color3.fromRGB(52, 18, 22)
		elseif pct <= 50 then
			newText = string.format(
				"%s (%d/4 Crew)\nIntegrity: %d%%%s",
				spec.DisplayName,
				CargoAndRopeService.CountCarriers(),
				pct,
				fuseTag
			)
			newTextColor = Color3.fromRGB(255, 175, 75)
			newBgColor = Color3.fromRGB(36, 28, 22)
		else
			newText = string.format(
				"%s (%d/4 Crew)\nIntegrity: %d%%%s",
				spec.DisplayName,
				CargoAndRopeService.CountCarriers(),
				pct,
				fuseTag
			)
			newTextColor = if isTimeBomb then Color3.fromRGB(255, 165, 180) else Color3.fromRGB(255, 230, 120)
			newBgColor = Color3.fromRGB(20, 24, 32)
		end

		if lbl.Text ~= newText then
			lbl.Text = newText
		end
		if lbl.TextColor3 ~= newTextColor then
			lbl.TextColor3 = newTextColor
		end
		if lbl.BackgroundColor3 ~= newBgColor then
			lbl.BackgroundColor3 = newBgColor
		end
	end
end

local function explodeAndRespawnAtCheckpoint(reasonEn: string, reasonVi: string)
	local crate = cratePart
	if not crate then
		return
	end
	local boomPos = crate.Position

	-- Phát âm thanh nổ trên neo độc lập ngoài Workspace để không bị mất tiếng khi xóa thùng cũ!
	playDetached3DSound(GameConfig.SOUNDS.CrateExplosion, boomPos, 0.92)

	local exp = Instance.new("Explosion")
	exp.Position = boomPos
	exp.BlastRadius = 0
	exp.BlastPressure = 0
	exp.Parent = Workspace
	Debris:AddItem(exp, 3.0)

	for _, plr in ipairs(Players:GetPlayers()) do
		local c = plr.Character
		local r = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if r and (r.Position - boomPos).Magnitude <= 22 then
			local offset = r.Position - boomPos + Vector3.new(0, 6, 0)
			local dir = if offset.Magnitude > 0.05 then offset.Unit else Vector3.new(0, 1, 0)
			RagdollManager.TriggerTumble(plr, dir * 50)
		end
	end

	Locale.BroadcastBanner(
		reasonEn .. string.format(" Fresh crate spawned at %dM Checkpoint!", currentCheckpointIdx * 100),
		reasonVi .. string.format(" Đã cấp kiện hàng mới tại Trạm %dM!", currentCheckpointIdx * 100),
		Color3.fromRGB(255, 95, 75)
	)
	CargoAndRopeService.SpawnCrateAtCurrentCheckpoint(false)
end

function CargoAndRopeService.CanUseCrateShield(): boolean
	if deliveryFinished or cratePart == nil then
		return false
	end
	if os.clock() < shieldUntilClock and currentIntegrity >= maxIntegrity - 1 then
		return false
	end
	return true
end

function CargoAndRopeService.CanAirLift(): boolean
	return (not deliveryFinished) and (cratePart ~= nil) and (currentCheckpointIdx < 4)
end

function CargoAndRopeService.HealAndShieldCrate(healPercent: number, shieldSeconds: number)
	currentIntegrity = math.min(maxIntegrity, currentIntegrity + (maxIntegrity * healPercent / 100))
	if shieldSeconds > 0 then
		shieldUntilClock = os.clock() + shieldSeconds
	end
	updateCrateBillboard()
end

function CargoAndRopeService.AirLiftToNextCheckpoint(): boolean
	if not CargoAndRopeService.CanAirLift() then
		return false
	end
	usedAirLiftThisRun = true
	runTimerStarted = true
	crateStuckTimer = 0
	currentCheckpointIdx += 1
	local curSpec = GameConfig.CARGO_TYPES[cargoTypeIndex]
	if curSpec and curSpec.FuseSeconds then
		bombFuseRemaining = curSpec.FuseSeconds
		bombLastBeepSecond = -1
	end
	local nextPos = getCheckpointSpawnPos(currentCheckpointIdx)
	if cratePart then
		cratePart.AssemblyLinearVelocity = Vector3.zero
		cratePart.AssemblyAngularVelocity = Vector3.zero
		cratePart.CFrame = CFrame.new(nextPos)
		prevCrateVelocity = Vector3.zero
	end
	playDetached3DSound(GameConfig.SOUNDS.CheckpointChime, nextPos, 0.85)
	local cpMeters = currentCheckpointIdx * GameConfig.CHECKPOINT_INTERVAL_M
	for idx, plr in ipairs(Players:GetPlayers()) do
		local c = plr.Character
		local r = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if r then
			if plr:GetAttribute("IsRagdolled") == true then
				RagdollManager.RecoverFromRagdoll(plr)
			end
			local col = ((idx - 1) % 5) - 2
			local row = math.floor((idx - 1) / 5)
			r.CFrame = CFrame.new(nextPos + Vector3.new(col * 3.2, 2.5, 5.0 + row * 3.2))
			RagdollManager.SendClientPush(plr, "ZeroVelocity", Vector3.zero, 0)
		end
		DataManager.UpdateBestMeters(plr, cpMeters)
		local questDone = DataManager.UpdateDailyQuestProgress(plr, "Reach300M", cpMeters, true)
		local progressCb = onPlayerProgressChanged
		if progressCb then
			progressCb(plr)
		end
		if questDone then
			task.delay(2.6, function()
				if plr.Parent == Players then
					Locale.SendBanner(
						plr,
						"300M DAILY QUEST COMPLETE! Open [QUESTS] to claim +90 Coins!",
						"HOÀN THÀNH NHIỆM VỤ VƯỢT 300M! Mở bảng [NHIỆM VỤ] nhận +90 Xu!",
						Color3.fromRGB(95, 245, 145)
					)
				end
			end)
		end
		if currentCheckpointIdx >= 1 then
			DataManager.MarkOnboardingStep(plr, 3) -- Bước 3: ReachedCheckpoint100M
		end
	end
	return true
end

function CargoAndRopeService.ResetFullRun()
	currentCheckpointIdx = 0
	shieldUntilClock = 0
	runElapsedSeconds = 0
	runTimerStarted = false
	usedAirLiftThisRun = false
	crateStuckTimer = 0
	table.clear(runContributors)
	table.clear(lastWinContributors)
	table.clear(runRescuesByPlayer)
	CargoAndRopeService.SpawnCrateAtCurrentCheckpoint(true)
	local origin = getCheckpointSpawnPos(0)
	for idx, plr in ipairs(Players:GetPlayers()) do
		local c = plr.Character
		local r = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if r then
			if plr:GetAttribute("IsRagdolled") == true then
				RagdollManager.RecoverFromRagdoll(plr)
			end
			local col = ((idx - 1) % 5) - 2
			local row = math.floor((idx - 1) / 5)
			r.CFrame = CFrame.new(origin + Vector3.new(col * 3.2, 2.2, 9.5 + row * 3.2))
			RagdollManager.SendClientPush(plr, "ZeroVelocity", Vector3.zero, 0)
		end
	end
end

function CargoAndRopeService.IsDeliveryFinished(): boolean
	return deliveryFinished
end

function CargoAndRopeService.TryPlacePlayerAtActiveCheckpoint(player: Player): number
	if deliveryFinished or currentCheckpointIdx <= 0 then
		return 0
	end
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not root or not hum or hum.Health <= 0 then
		return 0
	end
	local cpPos = getCheckpointSpawnPos(currentCheckpointIdx)
	root.CFrame = CFrame.new(cpPos + Vector3.new(math.random(-6, 6), 2.5, 8))
	RagdollManager.SendClientPush(player, "ZeroVelocity", Vector3.zero, 0)
	return currentCheckpointIdx * GameConfig.CHECKPOINT_INTERVAL_M
end

function CargoAndRopeService.ApplyDamageToCrate(amount: number)
	if os.clock() < shieldUntilClock or deliveryFinished then
		return
	end
	currentIntegrity = math.max(0, currentIntegrity - amount)
	updateCrateBillboard()
	if currentIntegrity <= 0 then
		explodeAndRespawnAtCheckpoint(
			"BOOM! Cargo shattered from heavy impact!",
			"BÙM! Kiện hàng đã vỡ tung vì va đập quá mạnh!"
		)
	end
end

-- Xử lý cú hất & sát thương trực tiếp từ Búa/Thanh Quét/Đá Lăn (đồng bộ prevCrateVelocity để không bị tính đúp Delta-V cùng frame!)
function CargoAndRopeService.ApplyHazardHit(knockVelocity: Vector3, damage: number)
	local crate = cratePart
	if not crate or deliveryFinished then
		return
	end
	local spec = GameConfig.CARGO_TYPES[cargoTypeIndex]
	playDetached3DSound(GameConfig.SOUNDS.RagdollBonk, crate.Position, 0.72, if spec then spec.ImpactPitch else 1.0)
	crate.AssemblyLinearVelocity = knockVelocity
	prevCrateVelocity = knockVelocity
	lastCollisionDamageClock = os.clock()
	CargoAndRopeService.ApplyDamageToCrate(damage)
end

function CargoAndRopeService.Step(dt: number): (boolean, number, DeliverySnapshot)
	local initialCrate = cratePart
	local spec = GameConfig.CARGO_TYPES[cargoTypeIndex]
	if not initialCrate then
		return false, 0, {}
	end
	local crate: Part = initialCrate

	local now = os.clock()

	-- 0. Đếm ngược cho Kiện Hàng Bom Hẹn Giờ (tự kích hoạt khi móc dây HOẶC đẩy thùng rời trạm > 12 studs, tạm dừng khi có Khiên Bất Tử)
	if spec.FuseSeconds and not deliveryFinished then
		if not bombFuseArmed then
			local cpOrigin = getCheckpointSpawnPos(currentCheckpointIdx)
			if (crate.Position - cpOrigin).Magnitude > 12.0 then
				bombFuseArmed = true
				Locale.BroadcastBanner(
					string.format("TIME BOMB ARMED (%ds)! Reach the next 100M Checkpoint to reset the fuse!", math.floor(bombFuseRemaining)),
					string.format("BOM HẸN GIỜ ĐÃ KÍCH HOẠT (%ds)! Kéo nhanh qua Trạm 100M kế tiếp để nạp lại giờ!", math.floor(bombFuseRemaining)),
					Color3.fromRGB(255, 95, 115)
				)
			end
		end
		if bombFuseArmed and (now >= shieldUntilClock) then
			bombFuseRemaining = math.max(0, bombFuseRemaining - dt)
			local secLeft = math.ceil(bombFuseRemaining)
			if secLeft <= 10 and secLeft > 0 and secLeft ~= bombLastBeepSecond then
				bombLastBeepSecond = secLeft
				playDetached3DSound(GameConfig.SOUNDS.RopeSnap, crate.Position, 0.55)
			end
			if bombFuseRemaining <= 0 then
				explodeAndRespawnAtCheckpoint(
					"BOOM! Time Bomb Cargo ran out of time!",
					"BÙM! Kiện Hàng Bom Hẹn Giờ đã phát nổ vì hết giờ!"
				)
				local respawned = cratePart
				if not respawned then
					return false, 0, {}
				end
				crate = respawned
			end
		end
	end

	-- 0A. Đồng hồ Speedrun chuyến hàng (chỉ bắt đầu bấm giờ khi kiện hàng thực sự rời vạch Trạm 0M >= 5M!)
	if not deliveryFinished then
		if not runTimerStarted then
			local initMeters = (4 - crate.Position.Z) / GameConfig.STUDS_PER_METER
			if currentCheckpointIdx > 0 or initMeters >= 5.0 then
				runTimerStarted = true
			end
		end
		if runTimerStarted then
			runElapsedSeconds += dt
		end
	end

	-- 1. Kiểm tra kiện hàng rơi xuống vực hoặc kẹt ngoài mép / dưới gầm cầu (tự cứu sạch sau 3.5s, chống softlock!)
	if (not deliveryFinished) and crate.Position.Y < GameConfig.CRATE.VoidFallY then
		explodeAndRespawnAtCheckpoint(
			"CARGO FELL INTO THE CANYON!",
			"KIỆN HÀNG ĐÃ RƠI XUỐNG VỰC ĐÈO!"
		)
		local respawned = cratePart
		if not respawned then
			return false, 0, {}
		end
		crate = respawned
	elseif not deliveryFinished then
		local offAllDecksX = math.abs(crate.Position.X) > 23.5
		local stuckUnderDeck = (crate.Position.Y < -1.2) and (crate.AssemblyLinearVelocity.Magnitude < 2.5)
		if offAllDecksX or stuckUnderDeck then
			crateStuckTimer += dt
			if crateStuckTimer >= 3.5 then
				crateStuckTimer = 0
				explodeAndRespawnAtCheckpoint(
					"CARGO STUCK OFF THE BRIDGE!",
					"KIỆN HÀNG BỊ KẸT NGOÀI MÉP CẦU!"
				)
				local respawned = cratePart
				if not respawned then
					return false, 0, {}
				end
				crate = respawned
			end
		else
			crateStuckTimer = 0
		end
	end

	-- 2. Kiểm tra người chơi rơi vực -> đưa an toàn về cạnh Checkpoint hiện tại (hoặc đảo Đích 500M trong lúc ăn mừng!)
	local safeFallback = if deliveryFinished
		then Vector3.new(0, 3, -GameConfig.TARGET_DISTANCE_M * GameConfig.STUDS_PER_METER)
		else getCheckpointSpawnPos(currentCheckpointIdx)
	for _, plr in ipairs(Players:GetPlayers()) do
		local c = plr.Character
		local r = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if c then c:FindFirstChildOfClass("Humanoid") else nil
		if r and hum and hum.Health > 0 and r.Position.Y < GameConfig.CRATE.VoidFallY then
			CargoAndRopeService.DetachPlayer(plr)
			if plr:GetAttribute("IsRagdolled") == true then
				RagdollManager.RecoverFromRagdoll(plr)
			end
			r.CFrame = CFrame.new(safeFallback + Vector3.new(math.random(-4, 4), 2.5, 6))
			RagdollManager.SendClientPush(plr, "ZeroVelocity", Vector3.zero, 0)
		end
	end

	-- 2B. Cập nhật nút Quăng Dây Cứu Bạn cho đồng đội đang Ragdoll hoặc trượt sát mép cầu (|X| >= 6.5)
	updateTeammateRescuePrompts(now)

	-- 3. Hợp lực kéo Lò Xo Giảm Chấn (Damped Spring-Rope) không gây xung đột Network Ownership!
	local desiredDirSum = Vector3.zero
	local activePullers = 0
	local validCarriers = 0
	local glovePowerSum = 0

	for plr, rec in pairs(activeTethers) do
		local char = plr.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if not root or not hum or hum.Health <= 0 or not rec.PlayerAtt.Parent then
			CargoAndRopeService.DetachPlayer(plr)
		else
			local delta = root.Position - crate.Position
			local dist3D = delta.Magnitude

			-- Nếu bị văng quá xa vượt ngưỡng giãn tối đa -> tự động bật chốt dây an toàn!
			if dist3D > (rec.MaxLength + GameConfig.ROPE_SNAP_OVERSTRETCH) then
				CargoAndRopeService.DetachPlayer(plr)
				playDetached3DSound(GameConfig.SOUNDS.RopeSnap, crate.Position, 0.8)
				Locale.SendBanner(
					plr,
					"Rope snapped from overstretching! Get close and press [R] to re-hook!",
					"Dây thừng bị kéo quá căng nên đã tuột chốt! Lại gần kiện hàng bấm [R] để móc lại!",
					Color3.fromRGB(255, 175, 75)
				)
			else
				validCarriers += 1
				local stretchRatio = dist3D / math.max(1, rec.MaxLength)

				-- Chỉ cập nhật thuộc tính Beam khi mức căng thay đổi (tránh cấp phát ColorSequence & replication thừa 60Hz trên Mobile!)
				local newTier = if stretchRatio >= 0.92 then 2 elseif stretchRatio >= 0.72 then 1 else 0
				if newTier ~= rec.TensionTier then
					rec.TensionTier = newTier
					if newTier == 2 then
						rec.VisualBeam.Color = TENSION_RED_COLOR
						rec.VisualBeam.LightEmission = 0.65
						rec.VisualBeam.CurveSize0 = 0.05
						rec.VisualBeam.CurveSize1 = -0.05
					elseif newTier == 1 then
						rec.VisualBeam.Color = TENSION_AMBER_COLOR
						rec.VisualBeam.LightEmission = 0.35
						rec.VisualBeam.CurveSize0 = 0.22
						rec.VisualBeam.CurveSize1 = -0.22
					else
						rec.VisualBeam.Color = rec.BaseColor
						rec.VisualBeam.LightEmission = rec.BaseLightEmission
						rec.VisualBeam.CurveSize0 = 0.65
						rec.VisualBeam.CurveSize1 = -0.65
					end
				end

				-- Phản lực ghì nhẹ người chơi lại khi chạy vượt quá chiều dài dây thừng
				if dist3D > rec.MaxLength and (now - rec.LastTugClock) > 0.42 then
					rec.LastTugClock = now
					local backToCrate = (crate.Position - root.Position).Unit
					local over = math.min(dist3D - rec.MaxLength, 6.0)
					RagdollManager.SendClientPush(plr, "RopeTug", backToCrate * (8 + over * 2.4), 0)
				end

				if plr:GetAttribute("IsRagdolled") ~= true then
					local prof = DataManager.GetProfile(plr)
					local gloveMult = if prof and prof.HasMagnetGloves then 1.25 else 1.0
					local flat = Vector3.new(delta.X, 0, delta.Z)

					-- Giữ khoảng đệm SafeFollowSlackStuds (5.2 studs) để thùng hàng không bao giờ ủi vào lưng người kéo!
					if flat.Magnitude > GameConfig.CRATE.SafeFollowSlackStuds then
						local tensionFactor = math.clamp(
							(flat.Magnitude - GameConfig.CRATE.SafeFollowSlackStuds) / 4.5,
							0.25,
							1.25
						)
						desiredDirSum += flat.Unit * (tensionFactor * gloveMult)
						activePullers += 1
						glovePowerSum += gloveMult
					elseif flat.Magnitude > 3.6 and hum.MoveDirection.Magnitude > 0.15 then
						-- Chỉ trợ lực nhẹ nếu người chơi đang đi ra xa kiện hàng (dot product > 0.25)
						local moveFlat = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
						if moveFlat.Magnitude > 0.1 and moveFlat.Unit:Dot(flat.Unit) > 0.25 then
							desiredDirSum += moveFlat.Unit * (0.45 * gloveMult)
							activePullers += 1
							glovePowerSum += gloveMult
						end
					end
				end
			end
		end
	end

	local velNow = crate.AssemblyLinearVelocity
	local onSlipperyIce = crate.Position.Z <= -615 and crate.Position.Z >= -755
	local currentHorizSpeed = Vector3.new(velNow.X, 0, velNow.Z).Magnitude
	if iceSlideEmitter then
		local showIceTrail = onSlipperyIce and currentHorizSpeed > 3.5 and crate.Position.Y > -1.0
		if iceSlideEmitter.Enabled ~= showIceTrail then
			iceSlideEmitter.Enabled = showIceTrail
		end
	end

	if pullForce then
		if activePullers > 0 and desiredDirSum.Magnitude > 0.05 then
			local avgGlove = glovePowerSum / activePullers
			local targetSpeed = math.min(
				GameConfig.CRATE.MaxHorizontalSpeed,
				(GameConfig.CRATE.SoloTargetSpeed + (activePullers - 1) * GameConfig.CRATE.BonusSpeedPerExtraCarrier) * avgGlove
			)
			local desiredHorizVel = desiredDirSum.Unit * targetSpeed
			local currentHorizVel = Vector3.new(velNow.X, 0, velNow.Z)
			local velError = desiredHorizVel - currentHorizVel

			local mass = crate.AssemblyMass
			local rawHorizForce = velError * (mass * GameConfig.CRATE.DampingGainKP)
			local maxForceCap = GameConfig.CRATE.MaxPullForceBase * math.pow(activePullers, 0.75) * avgGlove
			if rawHorizForce.Magnitude > maxForceCap then
				rawHorizForce = rawHorizForce.Unit * maxForceCap
			end

			local liftAssist = mass * Workspace.Gravity * 0.26
			pullForce.Force = Vector3.new(rawHorizForce.X, liftAssist, rawHorizForce.Z)
		else
			-- Phanh ma sát êm khi cả đội dừng chân trước Búa Đập / Thanh Quét / Đá Lăn (tắt trên Sàn Băng & giảm theo Biến Thể Băng Giá!)
			local currentHorizVel = Vector3.new(velNow.X, 0, velNow.Z)
			if currentHorizVel.Magnitude > 0.5 and not onSlipperyIce then
				local brake = -currentHorizVel * (crate.AssemblyMass * 1.8 * runBrakeScale)
				pullForce.Force = Vector3.new(brake.X, 0, brake.Z)
			else
				pullForce.Force = Vector3.zero
			end
		end
	end

	-- 4. Trừ độ bền theo Giảm Tốc Va Đập Đột Ngột thực tế (Delta-V Deceleration) + âm thanh đặc trưng theo từng loại kiện hàng
	local crateReplaced = false
	local deltaV = (prevCrateVelocity - velNow).Magnitude
	-- Chỉ tính va chạm khi kiện hàng bị chặn khựng lại đột ngột (tốc độ trước > tốc độ sau hoặc đổi hướng gắt)
	if (not deliveryFinished)
		and deltaV >= GameConfig.CRATE.ImpactDeltaVThreshold
		and prevCrateVelocity.Magnitude > 14
		and (now - lastCollisionDamageClock) > 0.85
	then
		lastCollisionDamageClock = now
		local dmg = (deltaV - GameConfig.CRATE.ImpactDeltaVThreshold + 7) * GameConfig.CRATE.ImpactDamageScale
		playDetached3DSound(GameConfig.SOUNDS.RagdollBonk, crate.Position, 0.65, spec.ImpactPitch)
		CargoAndRopeService.ApplyDamageToCrate(dmg)
		if cratePart ~= crate then
			crateReplaced = true
			validCarriers = 0
			local respawned = cratePart
			if not respawned then
				return false, 0, {}
			end
			crate = respawned
		end
	end
	if not crateReplaced then
		prevCrateVelocity = velNow
	end

	-- 5. Tính số Mét tiến trình & Mở khóa Checkpoint mới mỗi 100M (Chống exploit rơi vực bên ngoài mặt cầu!)
	local meters = math.clamp((4 - crate.Position.Z) / GameConfig.STUDS_PER_METER, 0, GameConfig.TARGET_DISTANCE_M)
	local onValidDeck = (math.abs(crate.Position.X) <= 18.0) and (crate.Position.Y >= -2.5)
	local reachedCp = math.floor(meters / GameConfig.CHECKPOINT_INTERVAL_M)

	if onValidDeck and reachedCp > currentCheckpointIdx and reachedCp <= 4 then
		currentCheckpointIdx = reachedCp
		if spec.FuseSeconds then
			bombFuseRemaining = spec.FuseSeconds
			bombLastBeepSecond = -1
		end
		local cpMeters = currentCheckpointIdx * 100
		local cpBonus = 25 + currentCheckpointIdx * 10
		local cpSku = "Checkpoint_" .. tostring(cpMeters) .. "M"
		playDetached3DSound(GameConfig.SOUNDS.CheckpointChime, crate.Position, 0.85)
		for _, plr in ipairs(Players:GetPlayers()) do
			DataManager.AddCoins(plr, cpBonus, false, cpSku)
			local isNewMilestone = DataManager.UpdateBestMeters(plr, cpMeters)
			local milestoneBonus = GameConfig.MILESTONE_RECORD_BONUS_COINS
			if isNewMilestone then
				DataManager.AddCoins(plr, milestoneBonus, true, "PersonalRecord_" .. tostring(cpMeters) .. "M")
			end
			local questDone = DataManager.UpdateDailyQuestProgress(plr, "Reach300M", cpMeters, true)
			if isNewMilestone or questDone then
				local targetPlr = plr
				local achievedMilestone = isNewMilestone
				local achievedQuest = questDone
				local milestoneMeters = cpMeters
				task.delay(2.6, function()
					if targetPlr.Parent == Players then
						local msgEn = if achievedMilestone and achievedQuest
							then string.format(
								"NEW RECORD %dM (+%d Coins) & 300M QUEST DONE! Open [QUESTS] for +90 Coins!",
								milestoneMeters,
								milestoneBonus
							)
							elseif achievedQuest then "300M DAILY QUEST COMPLETE! Open [QUESTS] to claim +90 Coins!"
							else string.format("NEW PERSONAL RECORD: %dM! Bonus +%d Delivery Coins!", milestoneMeters, milestoneBonus)
						local msgVi = if achievedMilestone and achievedQuest
							then string.format(
								"KỶ LỤC %dM (+%d Xu) & HOÀN THÀNH NHIỆM VỤ 300M! Mở [NHIỆM VỤ] nhận +90 Xu!",
								milestoneMeters,
								milestoneBonus
							)
							elseif achievedQuest then "HOÀN THÀNH NHIỆM VỤ VƯỢT 300M! Mở bảng [NHIỆM VỤ] nhận +90 Xu!"
							else string.format("KỶ LỤC CÁ NHÂN MỚI: %dM! Thưởng thêm +%d Xu Giao Hàng!", milestoneMeters, milestoneBonus)
						Locale.SendBanner(
							targetPlr,
							msgEn,
							msgVi,
							if achievedQuest then Color3.fromRGB(95, 245, 145) else Color3.fromRGB(255, 224, 95)
						)
					end
				end)
			end
			if currentCheckpointIdx >= 1 then
				DataManager.MarkOnboardingStep(plr, 3) -- Bước 3: ReachedCheckpoint100M
			end
		end
		Locale.BroadcastBanner(
			string.format("CHECKPOINT %dM UNLOCKED! Squad earned +%d Delivery Coins!", cpMeters, cpBonus),
			string.format("ĐÃ LƯU TRẠM CHECKPOINT %dM! Cả đội nhận +%d Xu Giao Hàng!", cpMeters, cpBonus),
			Color3.fromRGB(95, 225, 255)
		)
	end

	-- 6. Cán đích 500M trên đúng sàn trạm Đỉnh Đèo!
	local justWon = false
	local winCarriers = validCarriers
	if onValidDeck and not deliveryFinished and meters >= (GameConfig.TARGET_DISTANCE_M - 2) then
		-- Chốt danh sách đồng đội góp công TRƯỚC khi tháo dây an toàn trên bệ Đích 500M
		lastWinContributors = CargoAndRopeService.GetContributorNames()
		if winCarriers <= 0 then
			winCarriers = math.clamp(#lastWinContributors, 1, GameConfig.MAX_CARRIERS_PER_CRATE)
		end
		deliveryFinished = true
		justWon = true
		crate:SetAttribute("DeliveryFinished", true)
		clearAllTethers()
		if pullForce then
			pullForce.Force = Vector3.zero
		end
		crate.AssemblyLinearVelocity *= 0.25
		playDetached3DSound(GameConfig.SOUNDS.CheckpointChime, crate.Position, 1.0)

		-- Bắn thêm đợt pháo giấy chúc mừng ngay tại cổng vòm Đích 500M
		local course = Workspace:FindFirstChild("DeliveryCourse")
		local cps = if course then course:FindFirstChild("Checkpoints") else nil
		local finishArch = if cps then cps:FindFirstChild("CheckpointArch_5") else nil
		if finishArch then
			for _, child in ipairs(finishArch:GetChildren()) do
				if child:IsA("ParticleEmitter") then
					child:Emit(35)
				end
			end
		end
	end

	updateCrateBillboard()

	local stageIdx = 1
	local stageTitle = GameConfig.STAGE_ZONES[1].Title
	for i, st in ipairs(GameConfig.STAGE_ZONES) do
		if meters >= st.StartM and meters <= st.EndM then
			stageIdx = i
			stageTitle = st.Title
			break
		end
	end

	local snap: DeliverySnapshot = {
		Meters = meters,
		TargetMeters = GameConfig.TARGET_DISTANCE_M,
		CargoId = spec.Id,
		CargoName = spec.DisplayName,
		IntegrityPct = math.clamp(math.floor((currentIntegrity / maxIntegrity) * 100), 0, 100),
		CarriersCount = if justWon then winCarriers else validCarriers,
		CheckpointMeters = currentCheckpointIdx * 100,
		StageIndex = stageIdx,
		StageTitle = stageTitle,
		BaseReward = spec.BaseRewardCoins,
		BombSeconds = if spec.FuseSeconds then math.max(0, math.ceil(bombFuseRemaining)) else nil,
		BombArmed = bombFuseArmed,
		ShieldSeconds = if now < shieldUntilClock then math.ceil(shieldUntilClock - now) else 0,
		IsFinished = deliveryFinished,
		RunSeconds = math.floor(runElapsedSeconds * 10) / 10,
		RunTimerStarted = runTimerStarted,
		UsedAirLift = usedAirLiftThisRun,
	}
	return justWon, winCarriers, snap
end

function CargoAndRopeService.NeedsCrateRepair(): boolean
	return (not deliveryFinished) and (cratePart ~= nil) and (currentIntegrity < maxIntegrity - 2)
end

function CargoAndRopeService.CanToggleStormMode(): boolean
	local crate = cratePart
	if deliveryFinished or currentCheckpointIdx > 0 or not crate then
		return false
	end
	local meters = math.clamp((4 - crate.Position.Z) / GameConfig.STUDS_PER_METER, 0, GameConfig.TARGET_DISTANCE_M)
	return meters < GameConfig.STORM_MODE.MaxToggleMeters
end

function CargoAndRopeService.GetActiveCargoSpec(): GameConfig.CargoTypeSpec
	return GameConfig.CARGO_TYPES[cargoTypeIndex]
end

function CargoAndRopeService.CycleCargoTypeAtDepot(): (boolean, GameConfig.CargoTypeSpec)
	if not CargoAndRopeService.CanToggleStormMode() then
		return false, GameConfig.CARGO_TYPES[cargoTypeIndex]
	end
	runElapsedSeconds = 0
	runTimerStarted = false
	usedAirLiftThisRun = false
	crateStuckTimer = 0
	table.clear(runRescuesByPlayer)
	CargoAndRopeService.SpawnCrateAtCurrentCheckpoint(true)
	return true, GameConfig.CARGO_TYPES[cargoTypeIndex]
end

return CargoAndRopeService
