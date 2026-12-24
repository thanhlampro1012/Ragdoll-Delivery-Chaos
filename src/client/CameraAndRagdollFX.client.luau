--!strict
-- Xử lý vật lý phía Client sở hữu nhân vật (v2.3 Cross-Audited):
-- 1. Nhận ClientImpulseEvent từ Server để thi hành ngay cú văng Ragdoll, lực đẩy Gió Đèo, lực ghì Dây Thừng và phản lực Jetpack [Q] mượt 100%!
-- 2. Nghiêng nhẹ Camera khi nằm ngã Ragdoll & Highlight Kiện Hàng dẫn đường trực quan cho người mới.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local crateHighlight = Instance.new("Highlight")
crateHighlight.Name = "OnboardingCrateHighlight"
crateHighlight.FillTransparency = 0.82
crateHighlight.OutlineColor = Color3.fromRGB(255, 220, 75)
crateHighlight.FillColor = Color3.fromRGB(255, 190, 55)
crateHighlight.Enabled = false
-- Đặt Highlight cố định trong Workspace (KHÔNG đặt làm con của ActiveCargoCrate để tránh bị :Destroy() khóa Parent gây crash 60 FPS!)
crateHighlight.Parent = Workspace

-- Tia dẫn đường 3D nhẹ cho người mới (neo trên Part cố định ngoài Workspace nên không bao giờ bị lỗi khóa Parent khi thùng nổ!)
local guideHolder = Instance.new("Part")
guideHolder.Name = "OnboardingGuideHolder"
guideHolder.Size = Vector3.new(0.2, 0.2, 0.2)
guideHolder.Position = Vector3.zero
guideHolder.Anchored = true
guideHolder.CanCollide = false
guideHolder.CanQuery = false
guideHolder.CanTouch = false
guideHolder.CastShadow = false
guideHolder.Transparency = 1
guideHolder.Parent = Workspace

local guideAtt0 = Instance.new("Attachment")
guideAtt0.Name = "GuideFromPlayer"
guideAtt0.Parent = guideHolder

local guideAtt1 = Instance.new("Attachment")
guideAtt1.Name = "GuideToCrate"
guideAtt1.Parent = guideHolder

local guideBeam = Instance.new("Beam")
guideBeam.Name = "OnboardingGuideBeam"
guideBeam.Attachment0 = guideAtt0
guideBeam.Attachment1 = guideAtt1
guideBeam.Width0 = 0.30
guideBeam.Width1 = 0.14
guideBeam.CurveSize0 = 0
guideBeam.CurveSize1 = 0
guideBeam.Segments = 4
guideBeam.FaceCamera = true
guideBeam.LightEmission = 0.85
guideBeam.Color = ColorSequence.new(Color3.fromRGB(255, 225, 80), Color3.fromRGB(95, 235, 255))
guideBeam.Transparency = NumberSequence.new(0.28, 0.72)
guideBeam.Enabled = false
guideBeam.Parent = guideHolder

local BASE_CAMERA_FOV = 70
local shakeMagnitude = 0
local fovBoost = 0
local fovDirty = false

-- Hệ thống Đồ Họa 3 Cấp Bậc (THẤP / VỪA / CAO): tự nhận diện Mobile/PC & tối ưu 60 FPS cho máy yếu RAM 2GB!
local defaultGraphicsTier = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	then "Medium"
	else "High"
if typeof(localPlayer:GetAttribute("GraphicsTier")) ~= "string" then
	localPlayer:SetAttribute("GraphicsTier", defaultGraphicsTier)
end

local highDetailParts: { BasePart } = {}
local highDetailSet: { [BasePart]: boolean } = {}
local ambientWeatherEmitters: { ParticleEmitter } = {}
local ambientEmitterSet: { [ParticleEmitter]: boolean } = {}
local trophyHaloPart: BasePart? = nil
local trophyHaloBaseCf: CFrame? = nil
local balloonParts: { { Part: BasePart, BaseCf: CFrame } } = {}
local balloonSeen: { [BasePart]: boolean } = {}
local currentGraphicsSpec: GameConfig.GraphicsTierSpec = GameConfig.GRAPHICS_TIERS[defaultGraphicsTier]

local function registerSceneryInstance(inst: Instance)
	if inst:IsA("BasePart") then
		if inst:GetAttribute("DetailTier") == "High" and not highDetailSet[inst] then
			highDetailSet[inst] = true
			table.insert(highDetailParts, inst)
			inst.LocalTransparencyModifier = if currentGraphicsSpec.ShowHighDetailParts then 0 else 1
		end
		if inst.Name == "SummitTrophyHalo" then
			trophyHaloPart = inst
			trophyHaloBaseCf = inst.CFrame
		elseif
			(inst.Name == "SummitHotAirBalloon" or inst.Name == "SummitBalloonBand" or inst.Name == "SummitBalloonBasket")
			and not balloonSeen[inst]
		then
			balloonSeen[inst] = true
			table.insert(balloonParts, { Part = inst, BaseCf = inst.CFrame })
		end
	elseif inst:IsA("ParticleEmitter") and inst:GetAttribute("AmbientVfx") == true and not ambientEmitterSet[inst] then
		ambientEmitterSet[inst] = true
		table.insert(ambientWeatherEmitters, inst)
		local baseRate = tonumber(inst:GetAttribute("BaseRate")) or 12
		inst.Rate = baseRate * currentGraphicsSpec.AmbientVfxRateScale
		inst.Enabled = currentGraphicsSpec.AmbientVfxRateScale > 0
	end
end

local function applyGraphicsTier()
	local tierId = tostring(localPlayer:GetAttribute("GraphicsTier") or defaultGraphicsTier)
	local spec = GameConfig.GRAPHICS_TIERS[tierId] or GameConfig.GRAPHICS_TIERS.Medium
	currentGraphicsSpec = spec

	local isStorm = Lighting:GetAttribute("RunStormMode") == true
	local modId = tostring(Lighting:GetAttribute("RunModifierId") or "Normal")

	Lighting.GlobalShadows = spec.GlobalShadows
	Lighting.EnvironmentDiffuseScale = 0.85 * spec.EnvReflectScale
	Lighting.EnvironmentSpecularScale = 0.72 * spec.EnvReflectScale

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		local baseDensity = if isStorm then 0.42 elseif modId == "SlipperyChaos" then 0.32 else 0.26
		atmo.Density = baseDensity * spec.AtmosphereScale
	end

	local colorGrade = Lighting:FindFirstChild("MountainColorGrade") :: ColorCorrectionEffect?
	if colorGrade then
		colorGrade.Enabled = spec.EnableColorGrade
	end

	local bloom = Lighting:FindFirstChild("MountainBloom") :: BloomEffect?
	if bloom then
		local baseBloom = if isStorm then 0.36 elseif modId == "GoldenRush" then 0.34 else 0.26
		bloom.Enabled = spec.EnableBloom
		bloom.Intensity = baseBloom * spec.BloomScale
	end

	local sunRays = Lighting:FindFirstChild("MountainSunRays") :: SunRaysEffect?
	if sunRays then
		local baseRays = if isStorm then 0.025 else 0.095
		sunRays.Enabled = spec.EnableSunRays
		sunRays.Intensity = baseRays * spec.SunRaysScale
	end

	local dof = Lighting:FindFirstChild("MountainDOF") :: DepthOfFieldEffect?
	if dof then
		dof.Enabled = spec.EnableDOF
	end

	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	local clouds = if terrain then terrain:FindFirstChild("MountainValleyClouds") :: Clouds? else nil
	if clouds then
		clouds.Enabled = spec.EnableClouds
	end

	local targetHide = if spec.ShowHighDetailParts then 0 else 1
	for idx = #highDetailParts, 1, -1 do
		local p = highDetailParts[idx]
		if p.Parent then
			p.LocalTransparencyModifier = targetHide
		else
			highDetailSet[p] = nil
			table.remove(highDetailParts, idx)
		end
	end

	local vfxScale = spec.AmbientVfxRateScale
	for idx = #ambientWeatherEmitters, 1, -1 do
		local em = ambientWeatherEmitters[idx]
		if em.Parent then
			local baseRate = tonumber(em:GetAttribute("BaseRate")) or 12
			em.Rate = baseRate * vfxScale
			em.Enabled = vfxScale > 0
		else
			ambientEmitterSet[em] = nil
			table.remove(ambientWeatherEmitters, idx)
		end
	end
end

local function bindSceneryFolder(scenery: Instance)
	for _, desc in ipairs(scenery:GetDescendants()) do
		registerSceneryInstance(desc)
	end
	scenery.DescendantAdded:Connect(registerSceneryInstance)
	applyGraphicsTier()
end

task.spawn(function()
	local course = Workspace:WaitForChild("DeliveryCourse", 15)
	local scenery = if course then course:WaitForChild("MountainScenery", 10) else nil
	if scenery then
		bindSceneryFolder(scenery)
	end
end)

localPlayer:GetAttributeChangedSignal("GraphicsTier"):Connect(applyGraphicsTier)
Lighting:GetAttributeChangedSignal("RunStormMode"):Connect(function()
	task.defer(applyGraphicsTier)
end)
Lighting:GetAttributeChangedSignal("RunModifierId"):Connect(function()
	task.defer(applyGraphicsTier)
end)
Lighting:GetAttributeChangedSignal("AtmosphereRevision"):Connect(function()
	task.defer(applyGraphicsTier)
end)
task.defer(applyGraphicsTier)

local function triggerCameraJuice(shake: number, fovAdd: number)
	if localPlayer:GetAttribute("ReduceMotion") == true then
		return
	end
	if shake > shakeMagnitude then
		shakeMagnitude = shake
	end
	if fovAdd > fovBoost then
		fovBoost = fovAdd
		fovDirty = true
	end
end

-- Thi hành xung lực trực tiếp trên Client đang giữ Network Ownership của HumanoidRootPart
RemotesInit.GetEvent("ClientImpulseEvent").OnClientEvent:Connect(function(mode: string, vec: Vector3, _dur: number)
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not root or not hum or hum.Health <= 0 then
		return
	end

	if mode == "Ragdoll" then
		triggerCameraJuice(0.42, 5.0)
		hum.Sit = false
		hum:ChangeState(Enum.HumanoidStateType.Physics)
		root:ApplyImpulse(vec * root.AssemblyMass)
		root:ApplyAngularImpulse(Vector3.new(math.random(-5, 5), math.random(-4, 4), math.random(-5, 5)) * root.AssemblyMass)
	elseif mode == "StandUp" then
		hum.PlatformStand = false
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	elseif mode == "Jetpack" then
		triggerCameraJuice(0.24, 9.0)
		localPlayer:SetAttribute("JetpackReadyAt", os.clock() + GameConfig.RAGDOLL.JetpackCooldownSeconds)
		hum.PlatformStand = false
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
		local cur = root.AssemblyLinearVelocity
		local nextVx = if math.abs(vec.X) > 0.1 then vec.X else cur.X * 0.35
		root.AssemblyAngularVelocity = Vector3.zero
		root.AssemblyLinearVelocity = Vector3.new(nextVx, vec.Y, math.clamp(cur.Z, -14, 14) + vec.Z)

		-- Hiệu ứng phụt tia lửa phản lực dưới lưng trong 0.45 giây
		local burst = Instance.new("ParticleEmitter")
		burst.Color = ColorSequence.new(Color3.fromRGB(110, 235, 255), Color3.fromRGB(45, 130, 255))
		burst.Size = NumberSequence.new(1.4, 0.1)
		burst.Lifetime = NumberRange.new(0.18, 0.32)
		burst.Rate = 90
		burst.Speed = NumberRange.new(18, 28)
		burst.EmissionDirection = Enum.NormalId.Bottom
		burst.Parent = root
		task.delay(0.42, function()
			if burst.Parent then
				burst.Enabled = false
			end
		end)
		Debris:AddItem(burst, 0.9)
	elseif mode == "RescuePull" then
		-- Hủy tức thì vận tốc rơi vực & kéo vọt người chơi theo quỹ đạo an toàn về cạnh đồng đội cứu hộ!
		triggerCameraJuice(0.26, 7.0)
		hum.Sit = false
		hum.PlatformStand = false
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
		root.AssemblyAngularVelocity = Vector3.zero
		root.AssemblyLinearVelocity = vec

		local rescueBurst = Instance.new("ParticleEmitter")
		rescueBurst.Color = ColorSequence.new(Color3.fromRGB(45, 245, 215), Color3.fromRGB(170, 255, 245))
		rescueBurst.Size = NumberSequence.new(1.1, 0.1)
		rescueBurst.Lifetime = NumberRange.new(0.2, 0.38)
		rescueBurst.Rate = 85
		rescueBurst.Speed = NumberRange.new(10, 20)
		rescueBurst.SpreadAngle = Vector2.new(360, 360)
		rescueBurst.Parent = root
		task.delay(0.45, function()
			if rescueBurst.Parent then
				rescueBurst.Enabled = false
			end
		end)
		Debris:AddItem(rescueBurst, 0.95)
	elseif mode == "BouncePad" then
		-- Bật nhảy vòng cung đẹp mắt từ Đệm Bạt Lò Xo vượt qua đầu Búa Quả Lắc / Thanh Quét Xoay
		triggerCameraJuice(0.22, 8.0)
		hum.Sit = false
		hum.PlatformStand = false
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
		local cur = root.AssemblyLinearVelocity
		root.AssemblyAngularVelocity = Vector3.zero
		root.AssemblyLinearVelocity = Vector3.new(cur.X * 0.5, vec.Y, vec.Z)

		local bounceBurst = Instance.new("ParticleEmitter")
		bounceBurst.Color = ColorSequence.new(Color3.fromRGB(255, 240, 85), Color3.fromRGB(255, 165, 35))
		bounceBurst.Size = NumberSequence.new(1.2, 0.1)
		bounceBurst.Lifetime = NumberRange.new(0.18, 0.34)
		bounceBurst.Rate = 85
		bounceBurst.Speed = NumberRange.new(12, 22)
		bounceBurst.EmissionDirection = Enum.NormalId.Bottom
		bounceBurst.Parent = root
		task.delay(0.35, function()
			if bounceBurst.Parent then
				bounceBurst.Enabled = false
			end
		end)
		Debris:AddItem(bounceBurst, 0.85)
	elseif mode == "Wind" then
		triggerCameraJuice(0.16, 2.5)
		root:ApplyImpulse(vec * root.AssemblyMass)
	elseif mode == "RopeTug" then
		root:ApplyImpulse(vec * root.AssemblyMass)
	elseif mode == "ZeroVelocity" then
		shakeMagnitude = 0
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	local safeDt = math.min(dt, 0.05)
	local isTethered = localPlayer:GetAttribute("IsTethered") == true
	local crate = Workspace:FindFirstChild("ActiveCargoCrate")
	local crateActive = crate ~= nil and crate:IsA("BasePart") and crate:GetAttribute("DeliveryFinished") ~= true
	if crateActive and crate and not isTethered then
		if crateHighlight.Adornee ~= crate then
			crateHighlight.Adornee = crate
		end
		if not crateHighlight.Enabled then
			crateHighlight.Enabled = true
		end
	else
		if crateHighlight.Enabled then
			crateHighlight.Enabled = false
		end
		if crateHighlight.Adornee ~= nil then
			crateHighlight.Adornee = nil
		end
	end

	local char = localPlayer.Character
	-- Ẩn ProximityPrompt cứu hộ trên chính HumanoidRootPart của bản thân để chỉ đồng đội mới thấy nút kéo cứu
	local ownRoot = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if ownRoot then
		local ownPrompt = ownRoot:FindFirstChild("TeammateRescuePrompt")
		if ownPrompt and ownPrompt:IsA("ProximityPrompt") and ownPrompt.Enabled then
			ownPrompt.Enabled = false
		end
	end

	-- Bật tia dẫn đường 3D khi chưa móc dây, thùng chưa về đích/chưa rơi vực và đứng xa > 16 studs
	local showGuide = false
	if (not isTethered) and crateActive and crate and crate:IsA("BasePart") and crate.Position.Y > -3.0 and ownRoot and ownRoot:IsA("BasePart") and hum and hum.Health > 0 then
		local distToCrate = (ownRoot.Position - crate.Position).Magnitude
		if distToCrate > 16.0 and distToCrate < 450.0 then
			showGuide = true
			guideAtt0.WorldPosition = ownRoot.Position + Vector3.new(0, 0.5, 0)
			guideAtt1.WorldPosition = crate.Position + Vector3.new(0, 1.5, 0)
		end
	end
	if guideBeam.Enabled ~= showGuide then
		guideBeam.Enabled = showGuide
	end

	-- Giảm chấn rung nhẹ & FOV động mượt theo dt (tự ngừng ghi khi về 0 để giữ 60 FPS Mobile!)
	local reduceMotion = localPlayer:GetAttribute("ReduceMotion") == true
	if reduceMotion then
		shakeMagnitude = 0
		if fovDirty then
			fovBoost = 0
			fovDirty = false
			local cam = Workspace.CurrentCamera
			if cam then
				cam.FieldOfView = BASE_CAMERA_FOV
			end
		end
	else
		if shakeMagnitude > 0 then
			shakeMagnitude = math.max(0, shakeMagnitude - safeDt * 1.45)
		end
		if fovDirty then
			local cam = Workspace.CurrentCamera
			if fovBoost > 0.05 then
				fovBoost = math.max(0, fovBoost - safeDt * 20.0)
				if cam then
					cam.FieldOfView = BASE_CAMERA_FOV + fovBoost
				end
			else
				fovBoost = 0
				fovDirty = false
				if cam then
					cam.FieldOfView = BASE_CAMERA_FOV
				end
			end
		end
	end

	-- Xoay nhẹ Vòng Hào Quang Cúp 500M & nhấp nhô Khinh Khí Cầu ở cấp VỪA/CAO (tắt hoàn toàn trên cấp THẤP hoặc ReduceMotion!)
	if currentGraphicsSpec.AnimateDecor and not reduceMotion then
		local animT = os.clock()
		if trophyHaloPart and trophyHaloPart.Parent and trophyHaloBaseCf then
			trophyHaloPart.CFrame = trophyHaloBaseCf * CFrame.Angles(0, animT * 1.15, 0)
		end
		if currentGraphicsSpec.ShowHighDetailParts and #balloonParts > 0 then
			local bobY = math.sin(animT * 0.95) * 2.2
			for _, rec in ipairs(balloonParts) do
				if rec.Part.Parent then
					rec.Part.CFrame = rec.BaseCf + Vector3.new(0, bobY, 0)
				end
			end
		end
	end

	if hum then
		local t = os.clock()
		if not reduceMotion and localPlayer:GetAttribute("IsRagdolled") == true then
			local extra = shakeMagnitude * 0.5
			hum.CameraOffset = Vector3.new(
				math.sin(t * 16) * (0.32 + extra),
				-0.55 + math.cos(t * 22) * extra,
				math.cos(t * 14) * (0.22 + extra)
			)
		elseif not reduceMotion and shakeMagnitude > 0.01 then
			hum.CameraOffset = Vector3.new(
				math.sin(t * 42) * shakeMagnitude,
				math.cos(t * 36) * shakeMagnitude * 0.7,
				0
			)
		elseif hum.CameraOffset.Magnitude > 0.005 then
			local alpha = 1 - math.exp(-12 * safeDt)
			local nextOffset = hum.CameraOffset:Lerp(Vector3.zero, alpha)
			hum.CameraOffset = if nextOffset.Magnitude <= 0.005 then Vector3.zero else nextOffset
		end
	end
end)
