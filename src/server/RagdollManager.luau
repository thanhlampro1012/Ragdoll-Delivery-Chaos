--!strict
-- Xử lý Té Ngã Vật Lý Hài Hước (Ragdoll Tumble v2.3 Cross-Audited):
-- 1. Gửi xung lực trực tiếp về Client sở hữu nhân vật qua ClientImpulseEvent để cú hất văng hoạt động 100% chuẩn xác trong Multiplayer!
-- 2. Gắn cầu đệm va chạm vô hình (RagdollBumperSphere) khi nằm ngã để nhân vật lăn tròn mượt trên sàn cầu gỗ, không lún chân tay.
-- 3. Quản lý Bảng tên cấp bậc Shipper 3D (+ VIP), Balô Phản Lực cứu nguy [Q] và Sóng Đẩy Trêu Bạn [G].

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Locale = require(Shared:WaitForChild("Locale"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local ServerFolder = script.Parent :: Instance
local DataManager = require(ServerFolder:WaitForChild("DataManager"))

local RagdollManager = {}

local ragdollTokens: { [Player]: number } = {}
local lastJetpackClock: { [Player]: number } = {}
local lastTrollClock: { [Player]: number } = {}
local lastCalloutClock: { [Player]: number } = {}
local calloutTokens: { [Player]: number } = {}

local function removeRagdollBumper(char: Model?)
	if not char then
		return
	end
	local old = char:FindFirstChild("RagdollBumperSphere")
	if old then
		old:Destroy()
	end
end

local function attachRagdollBumper(char: Model, root: BasePart)
	removeRagdollBumper(char)
	local ball = Instance.new("Part")
	ball.Name = "RagdollBumperSphere"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(3.4, 3.4, 3.4)
	ball.Transparency = 1
	ball.CanCollide = true
	ball.Massless = true
	ball.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.25, 0.35, 1, 1)
	ball.CFrame = root.CFrame
	ball.Parent = char

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = ball
	weld.Parent = ball
end

function RagdollManager.ComputeWalkSpeed(player: Player): number
	local prof = DataManager.GetProfile(player)
	local base = 16.0
	if prof and prof.HasSpikedBoots then
		base += 2.8
	end
	return base
end

function RagdollManager.RefreshCarrierBadge(player: Player)
	local prof = DataManager.GetProfile(player)
	local char = player.Character
	local head = if char then char:FindFirstChild("Head") else nil
	if not prof or not head or not head:IsA("BasePart") then
		return
	end

	local title = "Rookie Carrier"
	for _, r in ipairs(GameConfig.CARRIER_RANKS) do
		if prof.DeliveriesCompleted >= r.MinDeliveries then
			title = r.Title
			break
		end
	end

	local gui = head:FindFirstChild("CarrierRankBadge") :: BillboardGui?
	if not gui then
		local created = Instance.new("BillboardGui")
		created.Name = "CarrierRankBadge"
		created.Size = UDim2.fromOffset(185, 38)
		created.StudsOffset = Vector3.new(0, 2.3, 0)
		created.MaxDistance = 65
		created.Parent = head
		gui = created
	end
	if gui then
		local lbl = gui:FindFirstChild("BadgeText") :: TextLabel?
		if not lbl then
			local createdLbl = Instance.new("TextLabel")
			createdLbl.Name = "BadgeText"
			createdLbl.Size = UDim2.fromScale(1, 1)
			createdLbl.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
			createdLbl.BackgroundTransparency = 0.25
			createdLbl.Font = Enum.Font.GothamBold
			createdLbl.TextScaled = true
			createdLbl.Parent = gui
			lbl = createdLbl
		end
		if lbl then
			local prefix = if prof.HasGoldenVIP then "[VIP] " else ""
			lbl.Text = string.format("%s%s\n<%s>", prefix, player.DisplayName, title)
			lbl.TextColor3 = if prof.HasGoldenVIP
				then Color3.fromRGB(255, 215, 65)
				else Color3.fromRGB(215, 238, 255)
		end
	end
end

-- Gắn / cập nhật Vệt Chạy 3D (Native GPU Trail trên HumanoidRootPart, 0 chi phí Heartbeat -> giữ 60 FPS Mobile!)
function RagdollManager.RefreshCarrierTrail(player: Player)
	local prof = DataManager.GetProfile(player)
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not prof or not root then
		return
	end

	local oldTrail = root:FindFirstChild("CarrierTrailFX")
	if oldTrail then
		oldTrail:Destroy()
	end
	local oldTop = root:FindFirstChild("CarrierTrailAttTop")
	local oldBot = root:FindFirstChild("CarrierTrailAttBot")

	local trailId = prof.EquippedTrail or "None"
	local spec = GameConfig.CARRIER_TRAILS[trailId]
	if not spec or trailId == "None" then
		if oldTop then
			oldTop:Destroy()
		end
		if oldBot then
			oldBot:Destroy()
		end
		return
	end

	local attTop = if oldTop and oldTop:IsA("Attachment") then oldTop else Instance.new("Attachment")
	attTop.Name = "CarrierTrailAttTop"
	attTop.Position = Vector3.new(0, 1.05, 0)
	attTop.Parent = root

	local attBot = if oldBot and oldBot:IsA("Attachment") then oldBot else Instance.new("Attachment")
	attBot.Name = "CarrierTrailAttBot"
	attBot.Position = Vector3.new(0, -1.05, 0)
	attBot.Parent = root

	local trail = Instance.new("Trail")
	trail.Name = "CarrierTrailFX"
	trail.Attachment0 = attTop
	trail.Attachment1 = attBot
	trail.Lifetime = 0.44
	trail.MinLength = 0.2
	trail.LightEmission = 0.85
	trail.FaceCamera = true
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(0.6, 0.45),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(1, 0.08),
	})

	if spec.IsRainbow then
		trail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromRGB(255, 78, 92)),
			ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 215, 65)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(72, 242, 155)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(72, 185, 255)),
			ColorSequenceKeypoint.new(1.0, Color3.fromRGB(195, 110, 255)),
		})
	elseif spec.ColorMid then
		trail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, spec.ColorStart),
			ColorSequenceKeypoint.new(0.5, spec.ColorMid),
			ColorSequenceKeypoint.new(1.0, spec.ColorEnd),
		})
	else
		trail.Color = ColorSequence.new(spec.ColorStart, spec.ColorEnd)
	end
	trail.Parent = root
end

function RagdollManager.SendClientPush(player: Player, mode: string, velocityDelta: Vector3, duration: number?)
	RemotesInit.GetEvent("ClientImpulseEvent"):FireClient(player, mode, velocityDelta, duration or 0)
end

-- Hủy sạch trạng thái Ragdoll/rơi và khôi phục thông số Humanoid an toàn cho R15/R6
function RagdollManager.RecoverFromRagdoll(player: Player)
	ragdollTokens[player] = (ragdollTokens[player] or 0) + 1
	player:SetAttribute("IsRagdolled", false)

	local char = player.Character
	removeRagdollBumper(char)
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum and hum.Health > 0 then
		hum.Sit = false
		hum.PlatformStand = false
		hum.WalkSpeed = RagdollManager.ComputeWalkSpeed(player)
		hum.JumpPower = 50
		hum.JumpHeight = 7.2
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	end
end

-- Kéo vọt đồng đội đang Ragdoll/rơi mép cầu về vị trí an toàn cạnh người cứu bằng ClientImpulseEvent
function RagdollManager.ExecuteRescuePull(rescuer: Player, target: Player): boolean
	local rChar = rescuer.Character
	local rRoot = if rChar then rChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local rHum = if rChar then rChar:FindFirstChildOfClass("Humanoid") else nil

	local tChar = target.Character
	local tRoot = if tChar then tChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local tHum = if tChar then tChar:FindFirstChildOfClass("Humanoid") else nil

	if not rRoot or not rHum or rHum.Health <= 0 or not tRoot or not tHum or tHum.Health <= 0 then
		return false
	end

	RagdollManager.RecoverFromRagdoll(target)

	-- Điểm đáp an toàn cạnh đồng đội, hơi thu vào tâm cầu (X * 0.65) để tránh văng lố sang mép bên kia
	local safePos = Vector3.new(
		rRoot.Position.X * 0.65,
		math.max(rRoot.Position.Y + 2.2, 2.2),
		rRoot.Position.Z
	)
	local delta = safePos - tRoot.Position
	local flightTime = GameConfig.RESCUE.PullFlightTime

	local horizDelta = Vector3.new(delta.X, 0, delta.Z)
	local horizVel = Vector3.zero
	if horizDelta.Magnitude > 0.1 then
		local horizSpeed = math.clamp(horizDelta.Magnitude / flightTime, 16, 52)
		horizVel = horizDelta.Unit * horizSpeed
	end

	local gravity = Workspace.Gravity
	local vy = math.clamp((delta.Y + 0.5 * gravity * flightTime * flightTime) / flightTime, 38, 82)
	local pullVel = Vector3.new(horizVel.X, vy, horizVel.Z)

	RagdollManager.SendClientPush(target, "RescuePull", pullVel, GameConfig.RESCUE.BeamDuration)
	return true
end

function RagdollManager.TriggerTumble(player: Player, impulseVec: Vector3, customDuration: number?)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not char or not hum or not root or hum.Health <= 0 then
		return
	end

	local prof = DataManager.GetProfile(player)
	local knockMult = if prof and prof.HasHeavyHelmet then GameConfig.RAGDOLL.HelmetKnockbackMultiplier else 1.0
	local duration = customDuration
		or (if prof and prof.HasSpikedBoots then GameConfig.RAGDOLL.BootsReducedDuration else GameConfig.RAGDOLL.DefaultDuration)

	local tok = (ragdollTokens[player] or 0) + 1
	ragdollTokens[player] = tok
	player:SetAttribute("IsRagdolled", true)

	hum.Sit = false
	hum.WalkSpeed = 0
	hum.JumpPower = 0
	hum.JumpHeight = 0
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	hum.PlatformStand = true
	attachRagdollBumper(char, root)

	local bonk = root:FindFirstChild("RagdollBonkSound") :: Sound?
	if not bonk then
		local s = Instance.new("Sound")
		s.Name = "RagdollBonkSound"
		s.SoundId = GameConfig.SOUNDS.RagdollBonk
		s.Volume = 0.75
		s.RollOffMaxDistance = 80
		s.Parent = root
		bonk = s
	end
	if bonk then
		bonk:Play()
	end

	local scaledImpulse = impulseVec * knockMult
	-- Đồng bộ xung lực sang Client đang giữ Network Ownership của Character để cú văng nổ ra tức thì!
	RagdollManager.SendClientPush(player, "Ragdoll", scaledImpulse, duration)

	task.delay(duration, function()
		if ragdollTokens[player] ~= tok or player.Character ~= char then
			return
		end
		player:SetAttribute("IsRagdolled", false)
		removeRagdollBumper(char)
		if hum.Parent and hum.Health > 0 then
			hum.PlatformStand = false
			hum.WalkSpeed = RagdollManager.ComputeWalkSpeed(player)
			hum.JumpPower = 50
			hum.JumpHeight = 7.2
			hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
		RagdollManager.SendClientPush(player, "StandUp", Vector3.zero, 0)
	end)
end

function RagdollManager.TryUseJetpack(player: Player)
	local prof = DataManager.GetProfile(player)
	if not prof or not prof.HasJetpackPass then
		Locale.SendBanner(
			player,
			"Unlock [Emergency Jetpack] in the Shop to blast back onto the bridge every 9s!",
			"Mở khóa [Balô Phản Lực Cứu Nguy] trong Shop để bay vọt thoát vực mỗi 9 giây!",
			Color3.fromRGB(255, 195, 80)
		)
		return
	end

	local now = os.clock()
	if lastJetpackClock[player] and (now - lastJetpackClock[player]) < GameConfig.RAGDOLL.JetpackCooldownSeconds then
		local waitSec = math.ceil(GameConfig.RAGDOLL.JetpackCooldownSeconds - (now - lastJetpackClock[player]))
		Locale.SendBanner(
			player,
			"Jetpack recharging (" .. tostring(waitSec) .. "s)!",
			"Balô Phản Lực đang nạp nhiên liệu (" .. tostring(waitSec) .. "s)!",
			Color3.fromRGB(130, 215, 255)
		)
		return
	end

	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not char or not root or not hum or hum.Health <= 0 then
		return
	end

	lastJetpackClock[player] = now
	if player:GetAttribute("IsRagdolled") == true then
		RagdollManager.RecoverFromRagdoll(player)
	end

	-- Tự kéo ngang hướng về tim cầu (X = 0) khi đang bị gió/búa hất ra ngoài mép (|X| > 6.5) để cứu rơi vực chuẩn xác!
	local lateralRecoverX = if math.abs(root.Position.X) > 6.5
		then math.clamp(-root.Position.X * 1.65, -38, 38)
		else 0
	local boostVec = Vector3.new(lateralRecoverX, GameConfig.RAGDOLL.JetpackUpwardImpulse, GameConfig.RAGDOLL.JetpackForwardBoost)
	RagdollManager.SendClientPush(player, "Jetpack", boostVec, 0)
	Locale.SendBanner(
		player,
		"EMERGENCY JETPACK ACTIVATED! Blasting back onto the bridge!",
		"PHẢN LỰC CỨU NGUY KÍCH HOẠT! Bay vọt trở lại mặt cầu!",
		Color3.fromRGB(95, 235, 255)
	)
end

function RagdollManager.TryTrollShoveFriends(player: Player)
	local prof = DataManager.GetProfile(player)
	if not prof or prof.TrollCharges <= 0 then
		Locale.SendBanner(
			player,
			"Out of Troll Shoves! Grab more in the Shop for hilarious ragdoll moments!",
			"Đã hết lượt Đẩy Trêu Bạn! Mua thêm trong Shop để tạo pha ngã Ragdoll cười bể bụng!",
			Color3.fromRGB(255, 185, 85)
		)
		return
	end

	local now = os.clock()
	if lastTrollClock[player] and (now - lastTrollClock[player]) < GameConfig.RAGDOLL.TrollCooldownSeconds then
		local remain = math.ceil(GameConfig.RAGDOLL.TrollCooldownSeconds - (now - lastTrollClock[player]))
		Locale.SendBanner(
			player,
			"Wait " .. tostring(remain) .. "s before your next Troll Shockwave!",
			"Chờ thêm " .. tostring(remain) .. "s để tung Sóng Đẩy tiếp!",
			Color3.fromRGB(215, 160, 255)
		)
		return
	end

	local char = player.Character
	local myRoot = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local myHum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not myRoot or not myHum or myHum.Health <= 0 or player:GetAttribute("IsRagdolled") == true then
		return
	end

	local hitAny = false
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			local oChar = other.Character
			local oRoot = if oChar then oChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			local oHum = if oChar then oChar:FindFirstChildOfClass("Humanoid") else nil
			if oRoot and oHum and oHum.Health > 0 then
				local delta = oRoot.Position - myRoot.Position
				if delta.Magnitude <= GameConfig.RAGDOLL.TrollShoveRadius then
					hitAny = true
					local flat = Vector3.new(delta.X, 0, delta.Z)
					local safeHorizontal = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(1, 0, 0)
					local pushDir = (safeHorizontal + Vector3.new(0, 0.55, 0)).Unit
					RagdollManager.TriggerTumble(other, pushDir * GameConfig.RAGDOLL.TrollShoveImpulse)
				end
			end
		end
	end

	if not hitAny then
		Locale.SendBanner(
			player,
			"No teammates within 14 studs (Charge NOT consumed)!",
			"Chưa có đồng đội nào đứng gần trong bán kính 14 studs (Chưa bị trừ lượt)!",
			Color3.fromRGB(255, 200, 95)
		)
		return
	end

	lastTrollClock[player] = now
	prof.TrollCharges -= 1

	-- Hiệu ứng vòng sóng xung kích 3D bung rộng 28 studs cực bắt mắt cho clip Roblox Moments (tự dọn bằng Debris 0.55s!)
	local ring = Instance.new("Part")
	ring.Name = "TrollShockwaveRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(220, 95, 255)
	ring.Transparency = 0.22
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Size = Vector3.new(0.45, 2.2, 2.2)
	ring.CFrame = CFrame.new(myRoot.Position.X, myRoot.Position.Y - 1.4, myRoot.Position.Z) * CFrame.Angles(0, 0, math.pi * 0.5)
	ring.Parent = Workspace

	local waveSnd = Instance.new("Sound")
	waveSnd.SoundId = GameConfig.SOUNDS.RagdollBonk
	waveSnd.Volume = 0.85
	waveSnd.PlaybackSpeed = 0.72
	waveSnd.RollOffMaxDistance = 110
	waveSnd.Parent = ring
	waveSnd:Play()

	local targetDiameter = GameConfig.RAGDOLL.TrollShoveRadius * 2.0
	local tw = TweenService:Create(
		ring,
		TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.16, targetDiameter, targetDiameter), Transparency = 1.0 }
	)
	tw:Play()
	Debris:AddItem(ring, 1.5)

	Locale.BroadcastBanner(
		player.DisplayName .. " unleashed a TROLL SHOCKWAVE sending teammates flying!",
		player.DisplayName .. " vừa tung SÓNG ĐẨY TRÊU BẠN làm đồng đội ngã lăn quay!",
		Color3.fromRGB(220, 95, 255)
	)
end

-- Hiển thị bong bóng Hô Hiệu Co-op 3D trên đầu nhân vật (cho phép gọi "CỨU!" ngay cả khi đang nằm Ragdoll!)
function RagdollManager.ShowQuickCallout(player: Player, calloutKey: string): boolean
	local spec = GameConfig.CALLOUTS[calloutKey]
	if not spec then
		return false
	end

	local now = os.clock()
	if lastCalloutClock[player] and (now - lastCalloutClock[player]) < GameConfig.CALLOUT_COOLDOWN_SECONDS then
		return false
	end

	local char = player.Character
	local anchor = if char then (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")) else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not anchor or not anchor:IsA("BasePart") or not hum or hum.Health <= 0 then
		return false
	end

	lastCalloutClock[player] = now
	local tok = (calloutTokens[player] or 0) + 1
	calloutTokens[player] = tok

	local existing = anchor:FindFirstChild("QuickCalloutBubble")
	if existing then
		existing:Destroy()
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "QuickCalloutBubble"
	bb.Size = UDim2.fromOffset(204, 40)
	bb.StudsOffset = if anchor.Name == "Head" then Vector3.new(0, 4.35, 0) else Vector3.new(0, 5.8, 0)
	bb.MaxDistance = 120
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	lbl.BackgroundTransparency = 0.08
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextColor3 = spec.Color
	lbl.Text = spec.BubbleText
	lbl.Parent = bb

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 3)
	pad.PaddingBottom = UDim.new(0, 3)
	pad.Parent = lbl

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = lbl

	local stroke = Instance.new("UIStroke")
	stroke.Color = spec.Color
	stroke.Thickness = 2.0
	stroke.Parent = lbl

	local snd = anchor:FindFirstChild("QuickCalloutSound") :: Sound?
	if not snd then
		local created = Instance.new("Sound")
		created.Name = "QuickCalloutSound"
		created.SoundId = GameConfig.SOUNDS.CheckpointChime
		created.Volume = 0.45
		created.RollOffMaxDistance = 95
		created.Parent = anchor
		snd = created
	end
	if snd then
		snd.PlaybackSpeed = spec.Pitch
		snd:Play()
	end

	Debris:AddItem(bb, 2.8)
	task.delay(2.4, function()
		if calloutTokens[player] == tok and bb.Parent then
			bb:Destroy()
		end
	end)
	return true
end

function RagdollManager.CleanupPlayer(player: Player)
	removeRagdollBumper(player.Character)
	ragdollTokens[player] = nil
	lastJetpackClock[player] = nil
	lastTrollClock[player] = nil
	lastCalloutClock[player] = nil
	calloutTokens[player] = nil
end

return RagdollManager
