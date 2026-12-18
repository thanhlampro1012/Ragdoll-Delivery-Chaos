--!strict
-- Điều khiển Gió Tạt Cầu Treo (có cảnh báo sớm 2 giây + đẩy cả người lẫn thùng hàng!),
-- Búa Đập Quả Lắc và Thanh Quét Xoay có hồi chiêu sát thương thùng hàng 0.85s chuẩn xác (v2.3 Cross-Audited)!

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Locale = require(Shared:WaitForChild("Locale"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local ServerFolder = script.Parent :: Instance
local DataManager = require(ServerFolder:WaitForChild("DataManager"))
local RagdollManager = require(ServerFolder:WaitForChild("RagdollManager"))
local CargoAndRopeService = require(ServerFolder:WaitForChild("CargoAndRopeService"))

local HazardDirector = {}

type BoulderRecord = {
	Part: Part,
	LaneX: number,
	CurrentZ: number,
	RollAngle: number,
	SpawnClock: number,
	LastCrateHitClock: number,
}

type GlassTileRecord = {
	Part: BasePart,
	Emitter: ParticleEmitter?,
	State: number, -- 0 = Nguyên vẹn, 1 = Đang nứt đỏ, 2 = Đã vỡ
	StateChangeClock: number,
	LastFlashState: boolean,
}

type MeteorRecord = {
	Ring: Part,
	Rock: Part?,
	TargetPos: Vector3,
	SpawnClock: number,
	ImpactAt: number,
	Impacted: boolean,
}

local GLASS_INTACT_COLOR = Color3.fromRGB(150, 232, 255)
local GLASS_CRACK_BRIGHT = Color3.fromRGB(255, 110, 95)
local GLASS_CRACK_DARK = Color3.fromRGB(220, 62, 62)

local hazardsFolder: Folder? = nil
local bouncePadsFolder: Folder? = nil
local dynamicHazardsFolder: Folder? = nil
local glassTiles: { GlassTileRecord } = {}
local lastHazardHitByPlayer: { [Player]: number } = {}
local lastCrateHitByHazard: { [BasePart]: number } = {}
local lastBounceByPlayer: { [Player]: number } = {}
local activeBoulders: { BoulderRecord } = {}
local activeMeteors: { MeteorRecord } = {}
local windTimer = 0
local windWarnedThisCycle = false
local windDirection = 1
local boulderSpawnAcc = 0
local meteorSpawnAcc = 0
local lastBoulderBannerClock = 0
local stormModeActive = false
local activeRunModifierId = "Normal"
local pendulumSimClock = 0
local spinnerSimClock = 0

function HazardDirector.GetActiveRunModifier(): GameConfig.RunModifierSpec
	return GameConfig.RUN_MODIFIERS[activeRunModifierId] or GameConfig.RUN_MODIFIERS.Normal
end

function HazardDirector.SetRunModifier(modId: string): GameConfig.RunModifierSpec
	local spec = GameConfig.RUN_MODIFIERS[modId] or GameConfig.RUN_MODIFIERS.Normal
	activeRunModifierId = spec.Id
	Workspace.Gravity = spec.Gravity
	CargoAndRopeService.SetRunBrakeScale(spec.SlipperyBrakeScale)
	meteorSpawnAcc = 0
	return spec
end

function HazardDirector.RollNextRunModifier(): GameConfig.RunModifierSpec
	local totalWeight = 0
	for _, id in ipairs(GameConfig.RUN_MODIFIER_ORDER) do
		local spec = GameConfig.RUN_MODIFIERS[id]
		if spec then
			totalWeight += spec.Weight
		end
	end
	local roll = math.random() * math.max(1, totalWeight)
	local acc = 0
	local chosenId = "Normal"
	for _, id in ipairs(GameConfig.RUN_MODIFIER_ORDER) do
		local spec = GameConfig.RUN_MODIFIERS[id]
		if spec then
			acc += spec.Weight
			if roll <= acc then
				chosenId = id
				break
			end
		end
	end
	return HazardDirector.SetRunModifier(chosenId)
end

function HazardDirector.SetStormMode(enabled: boolean)
	stormModeActive = enabled
	-- Đặt lại cờ cảnh báo gió nếu chu kỳ rút ngắn xuống 6.5s để tránh bỏ sót cảnh báo 2s
	local cycleSec = if stormModeActive then GameConfig.STORM_MODE.WindCycleSeconds else 9.0
	if windTimer >= (cycleSec - 2.0) then
		windTimer = math.max(0, cycleSec - 2.2)
		windWarnedThisCycle = false
	end
end

function HazardDirector.IsStormMode(): boolean
	return stormModeActive
end

local function isInWindZone(z: number): boolean
	-- Chặng 1 Cầu Treo (-15 -> -282) & Chặng 3 Sàn Băng + Cầu Kính (-618 -> -882): giữ 100% các đảo Checkpoint lặng gió an toàn!
	return (z < -15 and z > -282) or (z < -618 and z > -882)
end

local function playDetachedSoundAt(soundId: string, pos: Vector3, volume: number, pitch: number?)
	local p = Instance.new("Part")
	p.Name = "HazardSoundAnchor"
	p.Size = Vector3.new(0.5, 0.5, 0.5)
	p.Position = pos
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Parent = Workspace

	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = pitch or 1.0
	s.RollOffMaxDistance = 160
	s.Parent = p
	s:Play()
	Debris:AddItem(p, 3.0)
end

local function playWindSoundAt(pos: Vector3)
	playDetachedSoundAt(GameConfig.SOUNDS.WindGust, pos, 0.65, 1.0)
end

local function isStage5BoulderZoneActive(crate: BasePart?): boolean
	-- Ngừng sinh đá lăn khi đã cán đích 500M để không phá 10s ăn mừng & không đè Banner Vinh Danh!
	if CargoAndRopeService.IsDeliveryFinished() then
		return false
	end
	local triggerZ = GameConfig.HAZARDS.RollingBoulder.TriggerZoneZ
	local summitGateZ = -1485
	if crate and crate.Position.Z < triggerZ and crate.Position.Z > summitGateZ and crate.Position.Y > -8 then
		return true
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local c = plr.Character
		local r = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if c then c:FindFirstChildOfClass("Humanoid") else nil
		if r and hum and hum.Health > 0 and r.Position.Z < triggerZ and r.Position.Z > summitGateZ and r.Position.Y > -8 then
			return true
		end
	end
	return false
end

local function spawnRollingBoulder(now: number)
	local bCfg = GameConfig.HAZARDS.RollingBoulder
	local lanes = bCfg.LanesX
	local laneX = lanes[math.random(1, #lanes)]
	local diameter = bCfg.DiameterStuds
	local radius = diameter * 0.5

	local boulder = Instance.new("Part")
	boulder.Name = "RollingBoulder"
	boulder.Shape = Enum.PartType.Ball
	boulder.Size = Vector3.new(diameter, diameter, diameter)
	boulder.Color = Color3.fromRGB(115, 100, 86)
	boulder.Material = Enum.Material.Rock
	boulder.Anchored = true
	boulder.CanCollide = false
	boulder.CanQuery = false
	boulder.CanTouch = false
	boulder.CFrame = CFrame.new(laneX, radius, bCfg.StartZ)
	boulder.Parent = dynamicHazardsFolder or Workspace

	-- Bụi đá nhẹ bám theo quả cầu lăn (giữ 60 FPS Mobile)
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "BoulderDust"
	dust.Color = ColorSequence.new(Color3.fromRGB(165, 150, 130), Color3.fromRGB(95, 86, 78))
	dust.Size = NumberSequence.new(0.8, 2.2)
	dust.Transparency = NumberSequence.new(0.45, 1)
	dust.Lifetime = NumberRange.new(0.45, 0.7)
	dust.Rate = 10
	dust.Speed = NumberRange.new(2, 5)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.Parent = boulder

	-- Chốt chặn Debris 8.0s đảm bảo không bao giờ rò rỉ bộ nhớ
	Debris:AddItem(boulder, bCfg.LifetimeSeconds)

	table.insert(activeBoulders, {
		Part = boulder,
		LaneX = laneX,
		CurrentZ = bCfg.StartZ,
		RollAngle = 0,
		SpawnClock = now,
		LastCrateHitClock = 0,
	})

	playDetachedSoundAt(GameConfig.SOUNDS.RagdollBonk, boulder.Position, 0.75, 0.55)
	if (now - lastBoulderBannerClock) >= bCfg.BannerAlertCooldown then
		lastBoulderBannerClock = now
		Locale.BroadcastBanner(
			"WATCH OUT! ROLLING BOULDERS FROM 500M SUMMIT! Dodge Left / Mid / Right lanes!",
			"CẨN THẬN! ĐÁ TẢNG LĂN TỪ ĐỈNH ĐÈO 500M! Né làn trái / giữa / phải!",
			Color3.fromRGB(255, 165, 75)
		)
	end
end

local function stepRollingBoulders(dt: number, now: number, crate: BasePart?)
	local bCfg = GameConfig.HAZARDS.RollingBoulder
	local radius = bCfg.DiameterStuds * 0.5
	local hitCooldownPlayer = GameConfig.HAZARDS.PlayerHazardHitCooldown
	local hitCooldownCrate = GameConfig.HAZARDS.CrateDirectHitCooldown
	local effectiveInterval = bCfg.SpawnIntervalSeconds * (if stormModeActive then GameConfig.STORM_MODE.BoulderIntervalMultiplier else 1.0)
	local effectiveRollSpeed = bCfg.RollSpeedStudsPerSec * (if stormModeActive then GameConfig.STORM_MODE.BoulderSpeedMultiplier else 1.0)

	if isStage5BoulderZoneActive(crate) then
		boulderSpawnAcc += dt
		if boulderSpawnAcc >= effectiveInterval then
			boulderSpawnAcc = 0
			spawnRollingBoulder(now)
		end
	else
		-- Nạp sẵn bộ đếm để viên đá đầu tiên lăn xuống chỉ sau ~1.5s kể từ khi đội vừa đặt chân vào Chặng 5!
		boulderSpawnAcc = math.max(0, effectiveInterval - 1.5)
	end

	local angularSpeed = effectiveRollSpeed / math.max(0.5, radius)

	for idx = #activeBoulders, 1, -1 do
		local rec = activeBoulders[idx]
		local boulder = rec.Part
		local expired = (not boulder.Parent)
			or (rec.CurrentZ >= bCfg.EndZ)
			or ((now - rec.SpawnClock) >= bCfg.LifetimeSeconds)

		if expired then
			if boulder.Parent then
				boulder:Destroy()
			end
			table.remove(activeBoulders, idx)
		else
			rec.CurrentZ += effectiveRollSpeed * dt
			rec.RollAngle += angularSpeed * dt
			local bPos = Vector3.new(rec.LaneX, radius, rec.CurrentZ)
			boulder.CFrame = CFrame.new(bPos) * CFrame.Angles(rec.RollAngle, 0, 0)

			-- Va chạm Đá Tảng với người chơi -> Hất ngã Ragdoll!
			for _, plr in ipairs(Players:GetPlayers()) do
				if not lastHazardHitByPlayer[plr] or (now - lastHazardHitByPlayer[plr]) > hitCooldownPlayer then
					local c = plr.Character
					local r = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					local hum = if c then c:FindFirstChildOfClass("Humanoid") else nil
					if r and hum and hum.Health > 0 and (r.Position - bPos).Magnitude <= (radius + 2.1) then
						lastHazardHitByPlayer[plr] = now
						local diff = (r.Position - bPos) + Vector3.new(0, 4.2, 4.5)
						local outDir = if diff.Magnitude > 0.05 then diff.Unit else Vector3.new(0, 0.7, 0.7)
						RagdollManager.TriggerTumble(plr, outDir * bCfg.PlayerKnockbackImpulse)
					end
				end
			end

			-- Va chạm Đá Tảng với Kiện Hàng (Dùng ApplyHazardHit để không bị tính đúp sát thương Delta-V cùng frame!)
			if crate and (not CargoAndRopeService.IsDeliveryFinished()) and (now - rec.LastCrateHitClock) > hitCooldownCrate then
				local crateRadius = math.max(crate.Size.X, crate.Size.Z) * 0.5
				if (crate.Position - bPos).Magnitude <= (radius + crateRadius) then
					rec.LastCrateHitClock = now
					local diff = (crate.Position - bPos) + Vector3.new(0, 3.0, 5.0)
					local push = if diff.Magnitude > 0.05 then diff.Unit else Vector3.new(0, 0.6, 0.8)
					CargoAndRopeService.ApplyHazardHit(push * bCfg.CrateKnockbackSpeed, GameConfig.CRATE.HazardDirectHitDamage)
				end
			end
		end
	end
end

local function stepBouncePads(now: number)
	local folder = bouncePadsFolder
	if not folder then
		return
	end

	local padCfg = GameConfig.HAZARDS.BouncePads
	for _, item in ipairs(folder:GetChildren()) do
		if item:IsA("BasePart") and item:GetAttribute("IsBouncePad") == true then
			local halfX = item.Size.X * 0.5 + 1.15
			local halfZ = item.Size.Z * 0.5 + 1.15
			local upVel = tonumber(item:GetAttribute("UpwardVelocity")) or padCfg.UpwardVelocity
			local fwdVel = tonumber(item:GetAttribute("ForwardVelocity")) or padCfg.ForwardVelocity

			for _, plr in ipairs(Players:GetPlayers()) do
				if not lastBounceByPlayer[plr] or (now - lastBounceByPlayer[plr]) >= padCfg.CooldownSeconds then
					local c = plr.Character
					local r = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					local hum = if c then c:FindFirstChildOfClass("Humanoid") else nil
					if r and hum and hum.Health > 0 then
						local localPos = item.CFrame:PointToObjectSpace(r.Position)
						if math.abs(localPos.X) <= halfX
							and math.abs(localPos.Z) <= halfZ
							and localPos.Y >= -0.5
							and localPos.Y <= 4.2
						then
							lastBounceByPlayer[plr] = now
							if plr:GetAttribute("IsRagdolled") == true then
								RagdollManager.RecoverFromRagdoll(plr)
							end
							RagdollManager.SendClientPush(plr, "BouncePad", Vector3.new(0, upVel, fwdVel), 0)
							playDetachedSoundAt(GameConfig.SOUNDS.CheckpointChime, item.Position, 0.72, 1.35)
						end
					end
				end
			end
		end
	end
end

local function stepGlassBridgeTiles(now: number, crate: BasePart?)
	if #glassTiles == 0 then
		return
	end

	local gCfg = GameConfig.HAZARDS.GlassBridge
	local crackDur = gCfg.CrackDurationSeconds
	local respawnDur = gCfg.RespawnSeconds

	-- Thu thập vị trí các đối tượng đang đứng trong dải Cầu Kính (-750 -> -890) để tránh lặp thừa khi đội ở chặng khác
	local activePositions: { Vector3 } = {}
	if crate and crate.Position.Z < -750 and crate.Position.Z > -892 and crate.Position.Y > -3.5 and crate.Position.Y < 5.5 then
		table.insert(activePositions, crate.Position)
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local c = plr.Character
		local r = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if c then c:FindFirstChildOfClass("Humanoid") else nil
		if r and hum and hum.Health > 0 and r.Position.Z < -750 and r.Position.Z > -892 and r.Position.Y > -3.5 and r.Position.Y < 6.0 then
			table.insert(activePositions, r.Position)
		end
	end

	for _, rec in ipairs(glassTiles) do
		local tile = rec.Part
		if rec.State == 0 then
			if #activePositions > 0 then
				local halfX = tile.Size.X * 0.5 + 0.6
				local halfZ = tile.Size.Z * 0.5 + 0.6
				local tPos = tile.Position
				for _, pos in ipairs(activePositions) do
					if math.abs(pos.X - tPos.X) <= halfX and math.abs(pos.Z - tPos.Z) <= halfZ then
						rec.State = 1
						rec.StateChangeClock = now
						rec.LastFlashState = true
						tile.Color = GLASS_CRACK_BRIGHT
						tile.Transparency = 0.16
						playDetachedSoundAt(GameConfig.SOUNDS.RopeSnap, tPos, 0.52, 1.55)
						break
					end
				end
			end
		elseif rec.State == 1 then
			local elapsed = now - rec.StateChangeClock
			if elapsed >= crackDur then
				rec.State = 2
				rec.StateChangeClock = now
				tile.CanCollide = false
				tile.Transparency = 0.92
				tile.Color = GLASS_INTACT_COLOR
				if rec.Emitter then
					rec.Emitter:Emit(10)
				end
				playDetachedSoundAt(GameConfig.SOUNDS.RagdollBonk, tile.Position, 0.55, 1.75)
			else
				local flashOn = (math.floor(elapsed * 9) % 2) == 0
				if flashOn ~= rec.LastFlashState then
					rec.LastFlashState = flashOn
					tile.Color = if flashOn then GLASS_CRACK_BRIGHT else GLASS_CRACK_DARK
				end
			end
		elseif rec.State == 2 then
			if (now - rec.StateChangeClock) >= respawnDur then
				rec.State = 0
				rec.StateChangeClock = now
				tile.CanCollide = true
				tile.Transparency = 0.32
				tile.Color = GLASS_INTACT_COLOR
			end
		end
	end
end

function HazardDirector.Init(courseFolder: Folder)
	hazardsFolder = courseFolder:WaitForChild("MovingHazards") :: Folder
	bouncePadsFolder = courseFolder:FindFirstChild("BouncePads") :: Folder?
	local dyn = courseFolder:FindFirstChild("DynamicHazards") :: Folder?
	if not dyn then
		local created = Instance.new("Folder")
		created.Name = "DynamicHazards"
		created.Parent = courseFolder
		dyn = created
	end
	dynamicHazardsFolder = dyn

	table.clear(glassTiles)
	local glassFolder = courseFolder:FindFirstChild("GlassBridgeTiles") :: Folder?
	if glassFolder then
		for _, item in ipairs(glassFolder:GetChildren()) do
			if item:IsA("BasePart") and item:GetAttribute("IsGlassTile") == true then
				local fx = item:FindFirstChild("GlassShatterFX")
				table.insert(glassTiles, {
					Part = item,
					Emitter = if fx and fx:IsA("ParticleEmitter") then fx else nil,
					State = 0,
					StateChangeClock = 0,
					LastFlashState = false,
				})
			end
		end
	end
end

function HazardDirector.CleanupPlayer(player: Player)
	lastHazardHitByPlayer[player] = nil
	lastBounceByPlayer[player] = nil
end

-- Dọn sạch Đá Tảng đang lăn & phục hồi toàn bộ Cầu Kính khi mở hợp đồng chuyến hàng mới
local function isSafeCheckpointZ(z: number): boolean
	if z >= -26 then
		return true
	end
	for cpIdx = 1, 5 do
		local cpZ = -cpIdx * GameConfig.CHECKPOINT_INTERVAL_M * GameConfig.STUDS_PER_METER
		-- Giữ vùng đệm >= 25 studs (> nửa đảo 17 + bán kính nổ thiên thạch 6.2) để 5 đảo Checkpoint an toàn tuyệt đối!
		if math.abs(z - cpZ) <= 25 then
			return true
		end
	end
	return false
end

-- Biến thể Mưa Thiên Thạch: vòng tròn đỏ Neon cảnh báo 1.45s -> rơi thiên thạch + tự dọn Debris sạch 100%!
local function stepMeteorShower(dt: number, now: number, crate: BasePart?, enabled: boolean)
	local dynFolder = dynamicHazardsFolder
	if not dynFolder then
		return
	end

	if enabled and crate and (not CargoAndRopeService.IsDeliveryFinished()) and crate.Position.Z < -22 and crate.Position.Z > -1476 and crate.Position.Y > -4 then
		meteorSpawnAcc += dt
		local interval = if stormModeActive then 3.8 else 4.8
		if meteorSpawnAcc >= interval then
			meteorSpawnAcc = 0
			local targetZ = math.clamp(crate.Position.Z - math.random(10, 24), -1474, -26)
			if not isSafeCheckpointZ(targetZ) then
				local targetX = math.clamp(crate.Position.X + math.random(-7, 7), -7.5, 7.5)
				local targetPos = Vector3.new(targetX, 0.08, targetZ)

				local ring = Instance.new("Part")
				ring.Name = "MeteorWarningRing"
				ring.Shape = Enum.PartType.Cylinder
				ring.Size = Vector3.new(0.14, 10.5, 10.5)
				ring.CFrame = CFrame.new(targetPos) * CFrame.Angles(0, 0, math.pi * 0.5)
				ring.Color = Color3.fromRGB(255, 75, 55)
				ring.Material = Enum.Material.Neon
				ring.Transparency = 0.35
				ring.Anchored = true
				ring.CanCollide = false
				ring.CanQuery = false
				ring.CanTouch = false
				ring.CastShadow = false
				ring.Parent = dynFolder
				Debris:AddItem(ring, 3.0)

				playDetachedSoundAt(GameConfig.SOUNDS.RopeSnap, targetPos, 0.45, 1.85)
				table.insert(activeMeteors, {
					Ring = ring,
					Rock = nil,
					TargetPos = targetPos,
					SpawnClock = now,
					ImpactAt = now + 1.45,
					Impacted = false,
				})
			end
		end
	end

	for idx = #activeMeteors, 1, -1 do
		local m = activeMeteors[idx]
		if not m.Ring.Parent then
			if m.Rock and m.Rock.Parent then
				m.Rock:Destroy()
			end
			table.remove(activeMeteors, idx)
		elseif not m.Impacted then
			local remain = m.ImpactAt - now
			local pulse = (math.floor(now * 10) % 2) == 0
			m.Ring.Transparency = if pulse then 0.22 else 0.52

			-- Sinh viên thiên thạch lao xuống trong 0.35s cuối trước khi chạm mặt cầu
			if remain <= 0.35 then
				if not m.Rock then
					local rock = Instance.new("Part")
					rock.Name = "MeteorProjectile"
					rock.Shape = Enum.PartType.Ball
					rock.Size = Vector3.new(4.4, 4.4, 4.4)
					rock.Color = Color3.fromRGB(255, 125, 45)
					rock.Material = Enum.Material.Neon
					rock.Anchored = true
					rock.CanCollide = false
					rock.CanQuery = false
					rock.CanTouch = false
					rock.CastShadow = false
					rock.Position = m.TargetPos + Vector3.new(0, 52, 0)
					rock.Parent = dynFolder
					Debris:AddItem(rock, 2.0)
					m.Rock = rock
				end
				if m.Rock and m.Rock.Parent then
					local alpha = math.clamp(1 - (remain / 0.35), 0, 1)
					m.Rock.Position = m.TargetPos + Vector3.new(0, 52 * (1 - alpha) + 2.0, 0)
				end
			end

			if remain <= 0 then
				m.Impacted = true
				playDetachedSoundAt(GameConfig.SOUNDS.CrateExplosion, m.TargetPos, 0.52, 1.35)
				if m.Rock and m.Rock.Parent then
					m.Rock.Position = m.TargetPos + Vector3.new(0, 2.0, 0)
					m.Rock.Transparency = 0.85
					local burst = Instance.new("ParticleEmitter")
					burst.Color = ColorSequence.new(Color3.fromRGB(255, 195, 65), Color3.fromRGB(255, 65, 35))
					burst.Size = NumberSequence.new(1.5, 0.1)
					burst.Lifetime = NumberRange.new(0.25, 0.55)
					burst.Speed = NumberRange.new(14, 28)
					burst.SpreadAngle = Vector2.new(360, 360)
					burst.Enabled = false
					burst.Parent = m.Rock
					burst:Emit(16)
					Debris:AddItem(m.Rock, 0.8)
				end
				m.Ring:Destroy()

				-- Hất ngã người chơi & thùng hàng trong bán kính nổ 6.2 studs
				for _, plr in ipairs(Players:GetPlayers()) do
					local c = plr.Character
					local r = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					local hum = if c then c:FindFirstChildOfClass("Humanoid") else nil
					if r and hum and hum.Health > 0 and (not lastHazardHitByPlayer[plr] or (now - lastHazardHitByPlayer[plr]) > 0.8) then
						local diff = r.Position - m.TargetPos
						if Vector3.new(diff.X, 0, diff.Z).Magnitude <= 6.2 and math.abs(diff.Y) <= 7.0 then
							lastHazardHitByPlayer[plr] = now
							local pushDir = if diff.Magnitude > 0.1 then (diff + Vector3.new(0, 4.5, 0)).Unit else Vector3.new(0, 1, 0)
							RagdollManager.TriggerTumble(plr, pushDir * 44)
						end
					end
				end

				if crate and (not CargoAndRopeService.IsDeliveryFinished()) then
					local cDiff = crate.Position - m.TargetPos
					if Vector3.new(cDiff.X, 0, cDiff.Z).Magnitude <= 6.0 and math.abs(cDiff.Y) <= 6.5 then
						local pushDir = if cDiff.Magnitude > 0.1 then (cDiff + Vector3.new(0, 3.2, 0)).Unit else Vector3.new(0, 1, 0)
						CargoAndRopeService.ApplyHazardHit(pushDir * 24, 18)
					end
				end
				table.remove(activeMeteors, idx)
			end
		end
	end
end

function HazardDirector.ResetDynamicHazards()
	for idx = #activeBoulders, 1, -1 do
		local rec = activeBoulders[idx]
		if rec.Part.Parent then
			rec.Part:Destroy()
		end
		table.remove(activeBoulders, idx)
	end
	boulderSpawnAcc = math.max(0, GameConfig.HAZARDS.RollingBoulder.SpawnIntervalSeconds - 1.5)

	for idx = #activeMeteors, 1, -1 do
		local m = activeMeteors[idx]
		if m.Ring.Parent then
			m.Ring:Destroy()
		end
		if m.Rock and m.Rock.Parent then
			m.Rock:Destroy()
		end
		table.remove(activeMeteors, idx)
	end
	meteorSpawnAcc = 0

	for _, rec in ipairs(glassTiles) do
		rec.State = 0
		rec.StateChangeClock = 0
		rec.LastFlashState = false
		rec.Part.CanCollide = true
		rec.Part.Transparency = 0.32
		rec.Part.Color = GLASS_INTACT_COLOR
	end
end

function HazardDirector.Step(dt: number)
	local folder = hazardsFolder
	if not folder then
		return
	end

	local t = os.clock()
	local crate = Workspace:FindFirstChild("ActiveCargoCrate") :: BasePart?

	-- 1. Cơn Gió Tạt Ngang trên Cầu Treo Chặng 1 & Sàn Băng Chặng 3 (Bình thường 9s, Bão Tố 6.5s — luôn cảnh báo trước 2s!)
	local activeMod = HazardDirector.GetActiveRunModifier()
	local windCycleSec = if stormModeActive then GameConfig.STORM_MODE.WindCycleSeconds else 9.0
	local windWarnAtSec = math.max(1.0, windCycleSec - 2.0)
	local windForceMult = (if stormModeActive then GameConfig.STORM_MODE.WindForceMultiplier else 1.0) * activeMod.WindForceMultiplier

	windTimer += dt
	local nextDir = -windDirection
	local nextSideEn = if nextDir > 0 then "RIGHT" else "LEFT"
	local nextSideVi = if nextDir > 0 then "PHẢI" else "TRÁI"

	if not windWarnedThisCycle and windTimer >= windWarnAtSec then
		windWarnedThisCycle = true
		local anyoneNearWind = crate ~= nil and crate.Position.Y > -8 and isInWindZone(crate.Position.Z)
		if not anyoneNearWind then
			for _, plr in ipairs(Players:GetPlayers()) do
				local c = plr.Character
				local r = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local hum = if c then c:FindFirstChildOfClass("Humanoid") else nil
				if r and hum and hum.Health > 0 and r.Position.Y > -8 and isInWindZone(r.Position.Z) then
					anyoneNearWind = true
					break
				end
			end
		end
		if anyoneNearWind then
			RemotesInit.GetEvent("WindAlertEvent"):FireAllClients("Warn", nextDir, 2.0)
			Locale.BroadcastBanner(
				(if stormModeActive then "[STORM] " else "WARNING: ")
					.. "Strong mountain wind blowing "
					.. nextSideEn
					.. " in 2s! Lean the opposite way!",
				(if stormModeActive then "[BÃO TỐ] " else "CẢNH BÁO: ")
					.. "Gió đèo sắp thổi tạt mạnh sang bên "
					.. nextSideVi
					.. " sau 2 giây! Nép sang mép ngược lại!",
				if stormModeActive then Color3.fromRGB(245, 130, 255) else Color3.fromRGB(255, 220, 95)
			)
		end
	end

	if windTimer >= windCycleSec then
		windTimer = 0
		windWarnedThisCycle = false
		windDirection = -windDirection
		local gustSideEn = if windDirection > 0 then "RIGHT" else "LEFT"
		local gustSideVi = if windDirection > 0 then "PHẢI" else "TRÁI"

		local anyoneHitByWind = false
		local soundOrigin: Vector3? = nil

		for _, plr in ipairs(Players:GetPlayers()) do
			local c = plr.Character
			local r = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			local hum = if c then c:FindFirstChildOfClass("Humanoid") else nil
			if r and hum and hum.Health > 0 and r.Position.Y > -8 and isInWindZone(r.Position.Z) then
				anyoneHitByWind = true
				soundOrigin = soundOrigin or r.Position
				local prof = DataManager.GetProfile(plr)
				local helmMult = if prof and prof.HasHeavyHelmet then GameConfig.RAGDOLL.HelmetKnockbackMultiplier else 1.0
				local bootResist = if prof and prof.HasSpikedBoots then 0.8 else 1.0
				local gustVec = Vector3.new(windDirection * 25 * windForceMult * helmMult * bootResist, 5, 0)
				RagdollManager.SendClientPush(plr, "Wind", gustVec, 0)
			end
		end

		local crateInWind = crate ~= nil and crate.Position.Y > -8 and isInWindZone(crate.Position.Z)
		if crate and crateInWind then
			crate.AssemblyLinearVelocity += Vector3.new(windDirection * 13 * windForceMult, 2.5, 0)
			soundOrigin = soundOrigin or crate.Position
		end

		if soundOrigin then
			playWindSoundAt(soundOrigin)
		end

		if anyoneHitByWind or crateInWind then
			RemotesInit.GetEvent("WindAlertEvent"):FireAllClients("Gust", windDirection, 1.6)
		else
			RemotesInit.GetEvent("WindAlertEvent"):FireAllClients("Clear", 0, 0)
		end

		if anyoneHitByWind then
			Locale.BroadcastBanner(
				(if stormModeActive then "[STORM] " else "")
					.. "MOUNTAIN WIND GUST PUSHING "
					.. gustSideEn
					.. "! Hold onto your rope!",
				(if stormModeActive then "[BÃO TỐ] " else "")
					.. "GIÓ ĐÈO TẠT MẠNH SANG BÊN "
					.. gustSideVi
					.. "! Ghì chặt dây thừng!",
				if stormModeActive then Color3.fromRGB(235, 145, 255) else Color3.fromRGB(145, 225, 255)
			)
		end
	end

	-- 2. Cập nhật chuyển động Búa Quả Lắc & Thanh Quét Xoay bằng đồng hồ tích lũy mượt (không giật pha khi đổi Bão Tố!)
	pendulumSimClock += dt * (if stormModeActive then GameConfig.STORM_MODE.PendulumSpeedMultiplier else 1.0)
	spinnerSimClock += dt * (if stormModeActive then GameConfig.STORM_MODE.SpinnerSpeedMultiplier else 1.0)

	for _, item in ipairs(folder:GetChildren()) do
		if item:IsA("BasePart") then
			local kind = item:GetAttribute("HazardKind")
			local baseZ = tonumber(item:GetAttribute("BaseZ")) or item.Position.Z

			if kind == "Pendulum" then
				local phase = tonumber(item:GetAttribute("PhaseOffset")) or 0
				local swingX = math.sin(pendulumSimClock * 2.1 + phase) * 9.5
				local liftY = 3.4 + math.abs(math.sin(pendulumSimClock * 2.1 + phase)) * 2.2
				item.CFrame = CFrame.new(swingX, liftY, baseZ)
			elseif kind == "Spinner" then
				local spd = tonumber(item:GetAttribute("SpinSpeed")) or 2.0
				item.CFrame = CFrame.new(0, 2.0, baseZ) * CFrame.Angles(0, spinnerSimClock * spd, 0)
			end

			-- Kiểm tra va chạm với người chơi -> Hất ngã Ragdoll hài hước qua ClientImpulseEvent!
			for _, plr in ipairs(Players:GetPlayers()) do
				if not lastHazardHitByPlayer[plr] or (t - lastHazardHitByPlayer[plr]) > GameConfig.HAZARDS.PlayerHazardHitCooldown then
					local c = plr.Character
					local r = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					local hum = if c then c:FindFirstChildOfClass("Humanoid") else nil
					if r and hum and hum.Health > 0 then
						local localOffset = item.CFrame:PointToObjectSpace(r.Position)
						local half = item.Size * 0.5 + Vector3.new(1.4, 2.2, 1.4)
						if math.abs(localOffset.X) <= half.X and math.abs(localOffset.Y) <= half.Y and math.abs(localOffset.Z) <= half.Z then
							lastHazardHitByPlayer[plr] = t
							local diff = r.Position - item.Position + Vector3.new(0, 4.5, 0)
							local outDir = if diff.Magnitude > 0.05 then diff.Unit else Vector3.new(0, 1, 0)
							RagdollManager.TriggerTumble(plr, outDir * 52)
						end
					end
				end
			end

			-- Kiểm tra va chạm trực diện với Kiện Hàng (Dùng ApplyHazardHit để không bị tính đúp Delta-V cùng frame!)
			if crate and (not CargoAndRopeService.IsDeliveryFinished()) and (not lastCrateHitByHazard[item] or (t - lastCrateHitByHazard[item]) > GameConfig.HAZARDS.CrateDirectHitCooldown) then
				local cLocal = item.CFrame:PointToObjectSpace(crate.Position)
				local cHalf = item.Size * 0.5 + crate.Size * 0.5
				if math.abs(cLocal.X) <= cHalf.X and math.abs(cLocal.Y) <= cHalf.Y and math.abs(cLocal.Z) <= cHalf.Z then
					lastCrateHitByHazard[item] = t
					local diff = crate.Position - item.Position + Vector3.new(0, 3.2, 0)
					local push = if diff.Magnitude > 0.05 then diff.Unit else Vector3.new(0, 1, 0)
					CargoAndRopeService.ApplyHazardHit(push * 32, GameConfig.CRATE.HazardDirectHitDamage)
				end
			end
		end
	end

	-- 3. Chu kỳ Đá Tảng Lăn Đỉnh Đèo ở Chặng 5 (Z < -1210)
	stepRollingBoulders(dt, t, crate)

	-- 4. Đệm Bạt Lò Xo Vượt Nhanh ở mép khó Chặng 2 & Chặng 4
	stepBouncePads(t)

	-- 5. Cầu Kính Vỡ Update 1.1 ở nửa sau Chặng 3 (Z: -755 -> -885)
	stepGlassBridgeTiles(t, crate)

	-- 6. Biến Thể Mưa Thiên Thạch (chỉ kích hoạt khi chuyến hàng quay trúng MeteorShower!)
	stepMeteorShower(dt, t, crate, activeMod.EnableMeteors)
end

return HazardDirector
