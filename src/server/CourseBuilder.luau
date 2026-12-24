--!strict
-- Tự động dựng Đường Đèo Vật Lý 500M (1,500 studs dọc trục -Z) gồm 5 Chặng Địa Hình,
-- 5 Trạm Checkpoint mỗi 100M, Búa Đập Vật Lý, Sàn Băng Trơn và Trục Quét Xoay!

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local CourseBuilder = {}

export type LeaderboardEntry = {
	DisplayName: string,
	DeliveriesCompleted: number,
	BestMeters: number,
	BestRunSeconds: number?,
	IsVIP: boolean,
}

local function formatSpeedrunTime(sec: number): string
	local tenths = math.floor(math.max(0, sec) * 10 + 0.5)
	local mins = math.floor(tenths / 600)
	local remTenths = tenths % 600
	local secs = math.floor(remTenths / 10)
	local frac = remTenths % 10
	return string.format("%02d:%02d.%d", mins, secs, frac)
end

local function escapeRichText(str: string): string
	local s = string.gsub(str, "&", "&amp;")
	s = string.gsub(s, "<", "&lt;")
	s = string.gsub(s, ">", "&gt;")
	return s
end

type PartProps = {
	Name: string?,
	Anchored: boolean?,
	CanCollide: boolean?,
	Material: Enum.Material?,
	Color: Color3?,
	Size: Vector3?,
	CFrame: CFrame?,
	Position: Vector3?,
	Transparency: number?,
	CastShadow: boolean?,
	CanQuery: boolean?,
	CanTouch: boolean?,
	Parent: Instance?,
}

local function makePart(props: PartProps): Part
	local p = Instance.new("Part")
	p.Anchored = if props.Anchored ~= nil then props.Anchored else true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Color = props.Color or Color3.fromRGB(165, 170, 175)
	p.Size = props.Size or Vector3.new(4, 1, 4)
	if props.CFrame then
		p.CFrame = props.CFrame
	elseif props.Position then
		p.Position = props.Position
	end
	if props.Transparency then
		p.Transparency = props.Transparency
	end
	if props.CastShadow ~= nil then
		p.CastShadow = props.CastShadow
	end
	if props.CanQuery ~= nil then
		p.CanQuery = props.CanQuery
	end
	if props.CanTouch ~= nil then
		p.CanTouch = props.CanTouch
	end
	p.Name = props.Name or "Part"
	p.Parent = props.Parent
	return p
end

-- Dựng cọc trụ gỗ & dây cáp treo trang trí (CanCollide = false) dọc 2 bên Cầu Treo Chặng 1, giữ nguyên các khoảng hở thành cầu
local function buildStage1BridgeDecor(parentFolder: Folder)
	local decor = Instance.new("Folder")
	decor.Name = "Stage1_BridgeDecor"
	decor.Parent = parentFolder

	local postZList = { -18, -52, -86, -120, -154, -188, -222, -256, -280 }
	local cableColor = ColorSequence.new(Color3.fromRGB(162, 122, 74))

	for sideIdx, sideX in ipairs({ -8.6, 8.6 }) do
		local sideTag = if sideIdx == 1 then "L" else "R"
		local prevTopAtt: Attachment? = nil
		local prevMidAtt: Attachment? = nil

		for idx, zPos in ipairs(postZList) do
			local post = makePart({
				Name = string.format("BridgePost_%s_%d", sideTag, idx),
				Size = Vector3.new(0.85, 6.2, 0.85),
				Position = Vector3.new(sideX, 2.6, zPos),
				Color = Color3.fromRGB(108, 72, 42),
				Material = Enum.Material.Wood,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				CastShadow = false,
				Parent = decor,
			})

			-- Xoay trục Axis của Attachment hướng thẳng xuống (-Y) để Beam võng tự nhiên theo dáng dây cáp treo
			local topAtt = Instance.new("Attachment")
			topAtt.Name = "CableTopAtt"
			topAtt.CFrame = CFrame.new(0, 2.3, 0) * CFrame.Angles(0, 0, -math.pi / 2)
			topAtt.Parent = post

			local midAtt = Instance.new("Attachment")
			midAtt.Name = "CableMidAtt"
			midAtt.CFrame = CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, -math.pi / 2)
			midAtt.Parent = post

			-- Để hở nhịp cáp mỗi nhịp chia hết cho 3 tạo các khoảng hở thành cầu kịch tính cho gió đèo hất văng
			if prevTopAtt and prevMidAtt and (idx % 3 ~= 0) then
				local upperCable = Instance.new("Beam")
				upperCable.Name = string.format("BridgeCableTop_%s_%d", sideTag, idx)
				upperCable.Attachment0 = prevTopAtt
				upperCable.Attachment1 = topAtt
				upperCable.Width0 = 0.22
				upperCable.Width1 = 0.22
				upperCable.CurveSize0 = 1.6
				upperCable.CurveSize1 = -1.6
				upperCable.Segments = 8
				upperCable.FaceCamera = true
				upperCable.Color = cableColor
				upperCable.Parent = post

				local lowerCable = Instance.new("Beam")
				lowerCable.Name = string.format("BridgeCableMid_%s_%d", sideTag, idx)
				lowerCable.Attachment0 = prevMidAtt
				lowerCable.Attachment1 = midAtt
				lowerCable.Width0 = 0.14
				lowerCable.Width1 = 0.14
				lowerCable.CurveSize0 = 1.15
				lowerCable.CurveSize1 = -1.15
				lowerCable.Segments = 8
				lowerCable.FaceCamera = true
				lowerCable.Color = cableColor
				lowerCable.Parent = post
			end

			prevTopAtt = topAtt
			prevMidAtt = midAtt
		end
	end
end

-- Dựng 2 trụ đèn bão phát sáng ấm (PointLight Shadows = false) tối ưu 60 FPS tại mỗi đảo Checkpoint
local function buildCheckpointLanterns(parentFolder: Folder, cpIdx: number, cpZ: number, isFinish: boolean)
	local lanternColor = if isFinish then Color3.fromRGB(255, 225, 115) else Color3.fromRGB(255, 192, 95)

	for sideIdx, sideX in ipairs({ -14.8, 14.8 }) do
		local sideTag = if sideIdx == 1 then "L" else "R"
		local postZ = cpZ + 13.5

		makePart({
			Name = string.format("StormLanternPost_%d_%s", cpIdx, sideTag),
			Size = Vector3.new(0.85, 7.6, 0.85),
			Position = Vector3.new(sideX, 3.8, postZ),
			Color = Color3.fromRGB(58, 62, 72),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = parentFolder,
		})

		local bulb = makePart({
			Name = string.format("StormLanternBulb_%d_%s", cpIdx, sideTag),
			Size = Vector3.new(1.5, 1.9, 1.5),
			Position = Vector3.new(sideX, 8.1, postZ),
			Color = lanternColor,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = parentFolder,
		})

		local light = Instance.new("PointLight")
		light.Name = "StormLanternLight"
		light.Color = Color3.fromRGB(255, 195, 108)
		light.Brightness = if isFinish then 2.1 else 1.75
		light.Range = 28
		light.Shadows = false -- Bắt buộc tắt bóng động để giữ vững 60 FPS trên điện thoại!
		light.Parent = bulb
	end
end

-- Dựng trụ cổng vòm & pháo giấy confetti nhiều màu chúc mừng tại vạch đích 500M
local function attachFinishArchConfetti(parentFolder: Folder, finishArch: Part, cpZ: number)
	for sideIdx, sideX in ipairs({ -14.2, 14.2 }) do
		local sideTag = if sideIdx == 1 then "L" else "R"
		makePart({
			Name = "FinishArchPillar_" .. sideTag,
			Size = Vector3.new(2.0, 14.5, 2.0),
			Position = Vector3.new(sideX, 6.25, cpZ),
			Color = Color3.fromRGB(245, 200, 65),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = parentFolder,
		})
	end

	local warmConfetti = Instance.new("ParticleEmitter")
	warmConfetti.Name = "FinishConfettiEmitter"
	warmConfetti.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 85, 95)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 220, 65)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 110, 225)),
	})
	warmConfetti.Size = NumberSequence.new(0.45, 0.3)
	warmConfetti.Squash = NumberSequence.new(-0.45, 0.45)
	warmConfetti.Lifetime = NumberRange.new(2.2, 3.5)
	warmConfetti.Rate = 18
	warmConfetti.Speed = NumberRange.new(4, 9)
	warmConfetti.SpreadAngle = Vector2.new(45, 45)
	warmConfetti.Acceleration = Vector3.new(0, -14, 0)
	warmConfetti.Drag = 1.6
	warmConfetti.Rotation = NumberRange.new(0, 360)
	warmConfetti.RotSpeed = NumberRange.new(-220, 220)
	warmConfetti.LightEmission = 0.25
	warmConfetti.EmissionDirection = Enum.NormalId.Bottom
	warmConfetti.Shape = Enum.ParticleEmitterShape.Box
	warmConfetti.Parent = finishArch

	local coolConfetti = Instance.new("ParticleEmitter")
	coolConfetti.Name = "FinishConfettiEmitter_Cool"
	coolConfetti.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(70, 235, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(95, 245, 130)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(165, 145, 255)),
	})
	coolConfetti.Size = NumberSequence.new(0.42, 0.28)
	coolConfetti.Squash = NumberSequence.new(-0.45, 0.45)
	coolConfetti.Lifetime = NumberRange.new(2.2, 3.5)
	coolConfetti.Rate = 18
	coolConfetti.Speed = NumberRange.new(4, 9)
	coolConfetti.SpreadAngle = Vector2.new(45, 45)
	coolConfetti.Acceleration = Vector3.new(0, -14, 0)
	coolConfetti.Drag = 1.6
	coolConfetti.Rotation = NumberRange.new(0, 360)
	coolConfetti.RotSpeed = NumberRange.new(-220, 220)
	coolConfetti.LightEmission = 0.25
	coolConfetti.EmissionDirection = Enum.NormalId.Bottom
	coolConfetti.Shape = Enum.ParticleEmitterShape.Box
	coolConfetti.Parent = finishArch
end

-- Dựng 2 Đệm Bạt Lò Xo màu vàng Neon bên mép khó Chặng 2 & Chặng 4 để người chơi bật nhảy vượt chướng ngại vật
local function buildBouncePads(bounceFolder: Folder)
	local padCfg = GameConfig.HAZARDS.BouncePads
	local padSize = padCfg.PadSize

	for idx, loc in ipairs(padCfg.Locations) do
		makePart({
			Name = loc.Name .. "_Rim",
			Size = Vector3.new(padSize.X + 0.9, 0.55, padSize.Z + 0.9),
			Position = Vector3.new(loc.Position.X, 0.25, loc.Position.Z),
			Color = Color3.fromRGB(42, 46, 56),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = bounceFolder,
		})

		local pad = makePart({
			Name = loc.Name,
			Size = padSize,
			Position = loc.Position,
			Color = Color3.fromRGB(255, 228, 45),
			Material = Enum.Material.Neon,
			Anchored = true,
			CanCollide = true,
			CastShadow = false,
			Parent = bounceFolder,
		})
		pad:SetAttribute("IsBouncePad", true)
		pad:SetAttribute("PadIndex", idx)
		pad:SetAttribute("UpwardVelocity", padCfg.UpwardVelocity)
		pad:SetAttribute("ForwardVelocity", padCfg.ForwardVelocity)

		local bb = Instance.new("BillboardGui")
		bb.Name = "BouncePadHint"
		bb.Size = UDim2.fromOffset(135, 32)
		bb.StudsOffset = Vector3.new(0, 2.8, 0)
		bb.MaxDistance = 95
		bb.Parent = pad

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(35, 30, 12)
		lbl.BackgroundTransparency = 0.2
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.fromRGB(255, 235, 85)
		lbl.Text = "BOUNCE >>"
		lbl.Parent = bb
	end
end

-- Dựng Bảng Điện Tử Vinh Danh 3D (SurfaceGui) tại mép phải StartDepotPlatform (X = 16, Z = 8), 5 hàng tạo sẵn không cấp phát lại
local function buildDepotLeaderboardBoard(staticFolder: Folder)
	local boardPos = Vector3.new(16, 5.6, 8)
	local lookTarget = Vector3.new(0, 5.6, 18) -- Xoay mặt Front (-Z) hướng thẳng về CarrierSpawn và ActiveCargoCrate
	local boardCFrame = CFrame.lookAt(boardPos, lookTarget)

	local board = makePart({
		Name = "DepotLeaderboardBoard",
		Size = Vector3.new(12.6, 8.2, 0.8),
		CFrame = boardCFrame,
		Color = Color3.fromRGB(24, 30, 42),
		Material = Enum.Material.Metal,
		Anchored = true,
		CanCollide = true,
		CastShadow = false,
		Parent = staticFolder,
	})

	-- 2 chân trụ & viền đỉnh phát sáng trang trí (CanCollide = false)
	for sideIdx, offsetX in ipairs({ -5.2, 5.2 }) do
		makePart({
			Name = "DepotLeaderboardLeg_" .. tostring(sideIdx),
			Size = Vector3.new(0.75, 5.6, 0.75),
			CFrame = boardCFrame * CFrame.new(offsetX, -2.8, 0.1),
			Color = Color3.fromRGB(52, 58, 70),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = staticFolder,
		})
	end

	makePart({
		Name = "DepotLeaderboardTrim",
		Size = Vector3.new(13.0, 0.45, 0.95),
		CFrame = boardCFrame * CFrame.new(0, 4.3, 0),
		Color = Color3.fromRGB(255, 205, 65),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = staticFolder,
	})

	local sGui = Instance.new("SurfaceGui")
	sGui.Name = "DepotLeaderboardGui"
	sGui.Face = Enum.NormalId.Front
	sGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sGui.CanvasSize = Vector2.new(640, 420)
	sGui.LightInfluence = 0
	sGui.MaxDistance = 125
	sGui.Parent = board

	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "BoardRoot"
	rootFrame.Size = UDim2.fromScale(1, 1)
	rootFrame.BackgroundColor3 = Color3.fromRGB(16, 21, 32)
	rootFrame.BorderSizePixel = 0
	rootFrame.Parent = sGui

	local header = Instance.new("TextLabel")
	header.Name = "HeaderTitle"
	header.Position = UDim2.fromOffset(14, 10)
	header.Size = UDim2.new(1, -28, 0, 36)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBlack
	header.TextSize = 24
	header.TextColor3 = Color3.fromRGB(255, 222, 85)
	header.Text = "SUMMIT 500M CARRIER LEADERBOARD"
	header.Parent = rootFrame

	local subHeader = Instance.new("TextLabel")
	subHeader.Name = "SubHeader"
	subHeader.Position = UDim2.fromOffset(14, 46)
	subHeader.Size = UDim2.new(1, -28, 0, 22)
	subHeader.BackgroundTransparency = 1
	subHeader.Font = Enum.Font.GothamBold
	subHeader.TextSize = 14
	subHeader.TextColor3 = Color3.fromRGB(135, 215, 255)
	subHeader.Text = "TOP 5 IN SERVER  •  500M DELIVERIES & SPEEDRUN PB"
	subHeader.Parent = rootFrame

	local colBar = Instance.new("Frame")
	colBar.Name = "ColumnHeader"
	colBar.Position = UDim2.fromOffset(16, 76)
	colBar.Size = UDim2.new(1, -32, 0, 30)
	colBar.BackgroundColor3 = Color3.fromRGB(28, 36, 52)
	colBar.BorderSizePixel = 0
	colBar.Parent = rootFrame

	local function addHeaderCell(text: string, xPos: number, width: number, align: Enum.TextXAlignment)
		local l = Instance.new("TextLabel")
		l.Position = UDim2.fromOffset(xPos, 0)
		l.Size = UDim2.new(0, width, 1, 0)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBlack
		l.TextSize = 13
		l.TextXAlignment = align
		l.TextColor3 = Color3.fromRGB(175, 195, 225)
		l.Text = text
		l.Parent = colBar
	end

	addHeaderCell("RANK", 8, 56, Enum.TextXAlignment.Center)
	addHeaderCell("CARRIER", 72, 286, Enum.TextXAlignment.Left)
	addHeaderCell("500M WINS", 364, 128, Enum.TextXAlignment.Center)
	addHeaderCell("RECORD", 498, 102, Enum.TextXAlignment.Right)

	local rowsFolder = Instance.new("Frame")
	rowsFolder.Name = "RowsContainer"
	rowsFolder.Position = UDim2.fromOffset(16, 114)
	rowsFolder.Size = UDim2.new(1, -32, 1, -128)
	rowsFolder.BackgroundTransparency = 1
	rowsFolder.Parent = rootFrame

	local rankColors = {
		Color3.fromRGB(255, 215, 65),
		Color3.fromRGB(215, 225, 240),
		Color3.fromRGB(235, 155, 85),
		Color3.fromRGB(145, 185, 225),
		Color3.fromRGB(145, 185, 225),
	}

	for rank = 1, 5 do
		local row = Instance.new("Frame")
		row.Name = "Row_" .. tostring(rank)
		row.Position = UDim2.fromOffset(0, (rank - 1) * 58)
		row.Size = UDim2.new(1, 0, 0, 52)
		row.BackgroundColor3 = if rank == 1
			then Color3.fromRGB(48, 42, 24)
			elseif rank % 2 == 0 then Color3.fromRGB(24, 30, 44)
			else Color3.fromRGB(20, 26, 38)
		row.BorderSizePixel = 0
		row.Parent = rowsFolder

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = row

		local rankLbl = Instance.new("TextLabel")
		rankLbl.Name = "RankLbl"
		rankLbl.Position = UDim2.fromOffset(8, 0)
		rankLbl.Size = UDim2.new(0, 56, 1, 0)
		rankLbl.BackgroundTransparency = 1
		rankLbl.Font = Enum.Font.GothamBlack
		rankLbl.TextSize = 20
		rankLbl.TextColor3 = rankColors[rank]
		rankLbl.Text = "#" .. tostring(rank)
		rankLbl.Parent = row

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Name = "NameLbl"
		nameLbl.Position = UDim2.fromOffset(72, 0)
		nameLbl.Size = UDim2.new(0, 286, 1, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 18
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.RichText = true
		nameLbl.TextColor3 = Color3.fromRGB(150, 165, 190)
		nameLbl.Text = "Waiting for Carrier..."
		nameLbl.Parent = row

		local delivLbl = Instance.new("TextLabel")
		delivLbl.Name = "DeliveriesLbl"
		delivLbl.Position = UDim2.fromOffset(364, 0)
		delivLbl.Size = UDim2.new(0, 128, 1, 0)
		delivLbl.BackgroundTransparency = 1
		delivLbl.Font = Enum.Font.GothamBlack
		delivLbl.TextSize = 18
		delivLbl.TextColor3 = Color3.fromRGB(110, 240, 150)
		delivLbl.Text = "—"
		delivLbl.Parent = row

		local metersLbl = Instance.new("TextLabel")
		metersLbl.Name = "BestMetersLbl"
		metersLbl.Position = UDim2.fromOffset(498, 0)
		metersLbl.Size = UDim2.new(0, 102, 1, 0)
		metersLbl.BackgroundTransparency = 1
		metersLbl.Font = Enum.Font.GothamBold
		metersLbl.TextSize = 18
		metersLbl.TextXAlignment = Enum.TextXAlignment.Right
		metersLbl.TextColor3 = Color3.fromRGB(135, 225, 255)
		metersLbl.Text = "—"
		metersLbl.Parent = row
	end
end

function CourseBuilder.UpdateDepotLeaderboard(courseFolder: Folder, entries: { LeaderboardEntry })
	local trackSegments = courseFolder:FindFirstChild("TrackSegments")
	local board = if trackSegments then trackSegments:FindFirstChild("DepotLeaderboardBoard") else nil
	local sGui = if board then board:FindFirstChild("DepotLeaderboardGui") else nil
	local rootFrame = if sGui then sGui:FindFirstChild("BoardRoot") else nil
	local rowsContainer = if rootFrame then rootFrame:FindFirstChild("RowsContainer") else nil
	if not rowsContainer then
		return
	end

	for rank = 1, 5 do
		local row = rowsContainer:FindFirstChild("Row_" .. tostring(rank))
		if row then
			local nameLbl = row:FindFirstChild("NameLbl") :: TextLabel?
			local delivLbl = row:FindFirstChild("DeliveriesLbl") :: TextLabel?
			local metersLbl = row:FindFirstChild("BestMetersLbl") :: TextLabel?
			local entry = entries[rank]

			if entry then
				local safeName = escapeRichText(entry.DisplayName)
				local displayText = if entry.IsVIP
					then '<font color="#FFD737"><b>[VIP]</b></font> ' .. safeName
					else safeName
				local nameColor = if entry.IsVIP
					then Color3.fromRGB(255, 240, 175)
					else Color3.fromRGB(235, 242, 255)
				local delivText = string.format("%d wins", entry.DeliveriesCompleted)
				local hasSpeedrun = entry.BestRunSeconds ~= nil and entry.BestRunSeconds > 0
				local metersText = if hasSpeedrun and entry.BestRunSeconds
					then formatSpeedrunTime(entry.BestRunSeconds)
					else string.format("%dM", math.floor(entry.BestMeters))
				local metersColor = if hasSpeedrun
					then Color3.fromRGB(255, 224, 95)
					else Color3.fromRGB(135, 225, 255)

				if nameLbl then
					if nameLbl.Text ~= displayText then
						nameLbl.Text = displayText
					end
					if nameLbl.TextColor3 ~= nameColor then
						nameLbl.TextColor3 = nameColor
					end
				end
				if delivLbl and delivLbl.Text ~= delivText then
					delivLbl.Text = delivText
				end
				if metersLbl then
					if metersLbl.Text ~= metersText then
						metersLbl.Text = metersText
					end
					if metersLbl.TextColor3 ~= metersColor then
						metersLbl.TextColor3 = metersColor
					end
				end
			else
				local mutedColor = Color3.fromRGB(130, 145, 170)
				if nameLbl then
					if nameLbl.Text ~= "Waiting for Carrier..." then
						nameLbl.Text = "Waiting for Carrier..."
					end
					if nameLbl.TextColor3 ~= mutedColor then
						nameLbl.TextColor3 = mutedColor
					end
				end
				if delivLbl and delivLbl.Text ~= "—" then
					delivLbl.Text = "—"
				end
				if metersLbl then
					if metersLbl.Text ~= "—" then
						metersLbl.Text = "—"
					end
					local defaultMeterColor = Color3.fromRGB(135, 225, 255)
					if metersLbl.TextColor3 ~= defaultMeterColor then
						metersLbl.TextColor3 = defaultMeterColor
					end
				end
			end
		end
	end
end

local function attachSign(parent: Instance, text: string, bg: Color3)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(240, 56)
	gui.StudsOffset = Vector3.new(0, 5.2, 0)
	gui.MaxDistance = 200
	gui.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = bg
	lbl.BackgroundTransparency = 0.15
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(255, 245, 215)
	lbl.Text = text
	lbl.Parent = gui
end

function CourseBuilder.SetupLighting()
	Lighting.ClockTime = 16.2 -- Ánh nắng chiều vàng rực trên đỉnh núi cực bắt mắt cho clip Roblox Moments & TikTok!
	Lighting.Brightness = 2.15
	Lighting.Ambient = Color3.fromRGB(98, 108, 130)
	Lighting.OutdoorAmbient = Color3.fromRGB(126, 136, 156)
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.85
	Lighting.EnvironmentSpecularScale = 0.72
	Lighting:SetAttribute("RunStormMode", false)
	Lighting:SetAttribute("RunModifierId", "Normal")

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Density = 0.26
	atmo.Offset = 0.18
	atmo.Color = Color3.fromRGB(205, 220, 248)
	atmo.Decay = Color3.fromRGB(138, 152, 190)
	atmo.Glare = 0.18
	atmo.Haze = 1.2
	atmo.Parent = Lighting

	local colorGrade = (Lighting:FindFirstChild("MountainColorGrade") :: ColorCorrectionEffect?) or Instance.new("ColorCorrectionEffect")
	colorGrade.Name = "MountainColorGrade"
	colorGrade.Brightness = 0.02
	colorGrade.Contrast = 0.09
	colorGrade.Saturation = 0.15
	colorGrade.TintColor = Color3.fromRGB(255, 248, 236)
	colorGrade.Enabled = true
	colorGrade.Parent = Lighting

	local sunRays = (Lighting:FindFirstChild("MountainSunRays") :: SunRaysEffect?) or Instance.new("SunRaysEffect")
	sunRays.Name = "MountainSunRays"
	sunRays.Intensity = 0.095
	sunRays.Spread = 0.68
	sunRays.Enabled = true
	sunRays.Parent = Lighting

	local bloom = (Lighting:FindFirstChild("MountainBloom") :: BloomEffect?) or Instance.new("BloomEffect")
	bloom.Name = "MountainBloom"
	bloom.Intensity = 0.26
	bloom.Size = 20
	bloom.Threshold = 1.48
	bloom.Enabled = true
	bloom.Parent = Lighting

	local dof = (Lighting:FindFirstChild("MountainDOF") :: DepthOfFieldEffect?) or Instance.new("DepthOfFieldEffect")
	dof.Name = "MountainDOF"
	dof.FarIntensity = 0.14
	dof.FocusDistance = 58
	dof.InFocusRadius = 115
	dof.NearIntensity = 0
	dof.Enabled = true
	dof.Parent = Lighting

	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		local clouds = (terrain:FindFirstChild("MountainValleyClouds") :: Clouds?) or Instance.new("Clouds")
		clouds.Name = "MountainValleyClouds"
		clouds.Cover = 0.56
		clouds.Density = 0.48
		clouds.Color = Color3.fromRGB(255, 240, 222)
		clouds.Enabled = true
		clouds.Parent = terrain
	end
end

-- Dựng dãy núi đá Low-Poly & biển mây dưới vực (CanCollide=false, CastShadow=false, cách mép đường >= 40 studs -> 0 ảnh hưởng vật lý & giữ 60 FPS Mobile!)
local function buildMountainScenery(sceneryFolder: Folder)
	local function addWedge(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
		local w = Instance.new("WedgePart")
		w.Name = name
		w.Size = size
		w.CFrame = cf
		w.Color = color
		w.Material = material
		w.Anchored = true
		w.CanCollide = false
		w.CanQuery = false
		w.CanTouch = false
		w.CastShadow = false
		w.TopSurface = Enum.SurfaceType.Smooth
		w.BottomSurface = Enum.SurfaceType.Smooth
		w.Parent = sceneryFolder
	end

	for sliceIdx = 1, 12 do
		local zPos = 90 - (sliceIdx - 1) * 150
		local isSnowZone = zPos <= -560
		local isSummitZone = zPos <= -1180

		local rockColor = if isSummitZone
			then Color3.fromRGB(76, 86, 114)
			elseif isSnowZone then Color3.fromRGB(92, 106, 128)
			else Color3.fromRGB(118, 96, 86)
		local capColor = if isSnowZone
			then Color3.fromRGB(238, 246, 255)
			else Color3.fromRGB(142, 118, 98)
		local capMaterial = if isSnowZone then Enum.Material.Snow else Enum.Material.Slate

		for _, side in ipairs({ -1, 1 }) do
			local sideSeed = if side > 0 then 11 else 5
			local distX = 86 + ((sliceIdx * 17 + sideSeed) % 30) -- 86..115 studs từ tâm đường
			local widthX = 34 + ((sliceIdx * 13 + sideSeed) % 16) -- 34..49 studs -> mép trong luôn >= 61 studs (rất xa mặt cầu +-17)
			local depthZ = 56 + ((sliceIdx * 19 + sideSeed) % 28)
			local heightY = 110 + ((sliceIdx * 29 + sideSeed) % 72)
			local baseBottomY = -125
			local centerY = baseBottomY + heightY * 0.5
			local yaw = if side < 0 then math.rad(90) else math.rad(-90)

			local peakTag = string.format("MountainPeak_%d_%s", sliceIdx, if side < 0 then "L" else "R")
			addWedge(
				peakTag,
				Vector3.new(depthZ, heightY, widthX),
				CFrame.new(side * distX, centerY, zPos) * CFrame.Angles(0, yaw, 0),
				rockColor,
				Enum.Material.Slate
			)

			local capH = math.floor(heightY * 0.32)
			local capW = math.floor(widthX * 0.62)
			local capD = math.floor(depthZ * 0.66)
			local topY = baseBottomY + heightY
			addWedge(
				peakTag .. "_Cap",
				Vector3.new(capD, capH, capW),
				CFrame.new(side * (distX + 4), topY + capH * 0.34, zPos) * CFrame.Angles(0, yaw, 0),
				capColor,
				capMaterial
			)
		end
	end

	-- 3 Đỉnh núi biểu tượng phía sau vạch đích 500M (Z <= -1635, tạo khung hình đỉnh đèo hoành tráng từ ngay Trạm 0M!)
	addWedge(
		"SummitHeroPeak_L",
		Vector3.new(90, 210, 74),
		CFrame.new(-74, -22, -1635) * CFrame.Angles(0, math.rad(130), 0),
		Color3.fromRGB(72, 82, 112),
		Enum.Material.Slate
	)
	addWedge(
		"SummitHeroPeak_L_Cap",
		Vector3.new(54, 68, 44),
		CFrame.new(-76, 108, -1635) * CFrame.Angles(0, math.rad(130), 0),
		Color3.fromRGB(246, 244, 252),
		Enum.Material.Snow
	)
	addWedge(
		"SummitHeroPeak_R",
		Vector3.new(92, 225, 76),
		CFrame.new(74, -18, -1645) * CFrame.Angles(0, math.rad(-130), 0),
		Color3.fromRGB(70, 80, 110),
		Enum.Material.Slate
	)
	addWedge(
		"SummitHeroPeak_R_Cap",
		Vector3.new(56, 74, 46),
		CFrame.new(76, 118, -1645) * CFrame.Angles(0, math.rad(-130), 0),
		Color3.fromRGB(246, 244, 252),
		Enum.Material.Snow
	)
	addWedge(
		"SummitHeroPeak_Center",
		Vector3.new(130, 270, 105),
		CFrame.new(0, 6, -1740) * CFrame.Angles(0, math.pi, 0),
		Color3.fromRGB(64, 74, 106),
		Enum.Material.Slate
	)
	addWedge(
		"SummitHeroPeak_Center_Cap",
		Vector3.new(82, 92, 66),
		CFrame.new(0, 168, -1742) * CFrame.Angles(0, math.pi, 0),
		Color3.fromRGB(252, 246, 240),
		Enum.Material.Snow
	)

	-- Lớp biển mây mù nhẹ sâu dưới đáy vực (Y = -68, dưới FallVoidY = -36 nên không ảnh hưởng rơi vực)
	for cloudIdx = 1, 8 do
		local cz = 60 - (cloudIdx - 1) * 230
		makePart({
			Name = "ValleyMistDeck_" .. tostring(cloudIdx),
			Size = Vector3.new(340, 4, 210),
			Position = Vector3.new(0, -68 - (cloudIdx % 2) * 5, cz),
			Color = Color3.fromRGB(235, 240, 252),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.42,
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = sceneryFolder,
		})
	end

	-- Trang trí Low-Poly 3D toàn tuyến (CanCollide=false, CastShadow=false -> tạo ấn tượng 5 giây đầu mà vẫn giữ 60 FPS Mobile!)
	local function addDecorPart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, trans: number?): Part
		return makePart({
			Name = name,
			Size = size,
			CFrame = cf,
			Color = color,
			Material = material,
			Transparency = trans or 0,
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = sceneryFolder,
		})
	end

	local function addPineTree(tag: string, basePos: Vector3, scale: number, snowy: boolean)
		local trunkH = 4.2 * scale
		addDecorPart(
			tag .. "_Trunk",
			Vector3.new(1.2 * scale, trunkH, 1.2 * scale),
			CFrame.new(basePos + Vector3.new(0, trunkH * 0.5, 0)),
			Color3.fromRGB(108, 74, 48),
			Enum.Material.Wood
		)
		local leafCol = if snowy then Color3.fromRGB(64, 118, 108) else Color3.fromRGB(48, 118, 66)
		local topCol = if snowy then Color3.fromRGB(236, 246, 255) else Color3.fromRGB(66, 148, 82)
		for tier = 1, 3 do
			local w = (5.4 - (tier - 1) * 1.45) * scale
			local h = (2.8 - (tier - 1) * 0.25) * scale
			local yOff = trunkH + (tier - 1) * (2.1 * scale)
			addDecorPart(
				tag .. "_Leaf_" .. tostring(tier),
				Vector3.new(w, h, w),
				CFrame.new(basePos + Vector3.new(0, yOff, 0)) * CFrame.Angles(0, math.rad(tier * 22), 0),
				if tier == 3 then topCol else leafCol,
				if tier == 3 and snowy then Enum.Material.Snow else Enum.Material.Grass
			)
		end
	end

	-- A. Cổng Kho Hàng SHIPPER EXPRESS tại phía sau Trạm 0M (Z = 31.5, không cản Spawn Z = 22 hay đường kéo)
	for _, side in ipairs({ -1, 1 }) do
		addDecorPart(
			"DepotWarehousePillar_" .. (if side < 0 then "L" else "R"),
			Vector3.new(2.4, 15, 2.4),
			CFrame.new(side * 14.5, 7.5, 31.5),
			Color3.fromRGB(58, 66, 82),
			Enum.Material.Metal
		)
		-- Cụm thùng gỗ xếp chồng trang trí ở 2 góc sau sân xuất phát
		addDecorPart(
			"DepotPropCrateA_" .. (if side < 0 then "L" else "R"),
			Vector3.new(3.2, 3.2, 3.2),
			CFrame.new(side * 18.6, 1.63, 27.6) * CFrame.Angles(0, math.rad(side * 14), 0),
			Color3.fromRGB(184, 128, 68),
			Enum.Material.WoodPlanks
		)
		addDecorPart(
			"DepotPropCrateB_" .. (if side < 0 then "L" else "R"),
			Vector3.new(2.4, 2.4, 2.4),
			CFrame.new(side * 18.2, 4.43, 27.9) * CFrame.Angles(0, math.rad(-side * 18), 0),
			Color3.fromRGB(205, 148, 76),
			Enum.Material.WoodPlanks
		)
	end
	local depotBeam = addDecorPart(
		"DepotWarehouseBeam",
		Vector3.new(32, 2.8, 3.2),
		CFrame.new(0, 14.8, 31.5),
		Color3.fromRGB(218, 62, 48),
		Enum.Material.SmoothPlastic
	)
	attachSign(depotBeam, "SHIPPER EXPRESS — 500M DEATH PASS!", Color3.fromRGB(165, 34, 26))
	addWedge(
		"DepotRoof_L",
		Vector3.new(4.4, 3.6, 17),
		CFrame.new(-8.5, 18.0, 31.5) * CFrame.Angles(0, math.rad(-90), 0),
		Color3.fromRGB(235, 175, 48),
		Enum.Material.SmoothPlastic
	)
	addWedge(
		"DepotRoof_R",
		Vector3.new(4.4, 3.6, 17),
		CFrame.new(8.5, 18.0, 31.5) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(235, 175, 48),
		Enum.Material.SmoothPlastic
	)
	local depotLight = Instance.new("PointLight")
	depotLight.Color = Color3.fromRGB(255, 222, 145)
	depotLight.Brightness = 1.6
	depotLight.Range = 32
	depotLight.Shadows = false
	depotLight.Parent = depotBeam

	-- Mũi tên dẫn hướng phát sáng trên mặt sân Trạm 0M chỉ thẳng ra Cầu Treo (Y = +0.06 tránh Z-fighting)
	for arrowIdx = 1, 3 do
		local az = 12 - (arrowIdx - 1) * 9
		addDecorPart(
			"DepotGuideStripe_" .. tostring(arrowIdx),
			Vector3.new(5.6 - arrowIdx * 0.6, 0.06, 2.2),
			CFrame.new(0, 0.06, az),
			Color3.fromRGB(255, 214, 72),
			Enum.Material.Neon,
			0.25
		)
	end

	-- B. Rừng thông Low-Poly hai bên Trạm 0M & mỗi đảo Checkpoint 100M..500M
	addPineTree("DepotPine_FL", Vector3.new(-20.2, 0.03, 18.5), 1.05, false)
	addPineTree("DepotPine_FR", Vector3.new(20.2, 0.03, 18.5), 1.15, false)
	addPineTree("DepotPine_BL", Vector3.new(-20.0, 0.03, 32.5), 1.25, false)
	addPineTree("DepotPine_BR", Vector3.new(20.0, 0.03, 32.5), 1.2, false)
	for cpIdx = 1, 5 do
		local cpZ = -cpIdx * GameConfig.CHECKPOINT_INTERVAL_M * GameConfig.STUDS_PER_METER
		local snowyTree = cpIdx >= 3
		addPineTree("CpPine_" .. tostring(cpIdx) .. "_L", Vector3.new(-15.0, 0.03, cpZ + 13.8), 0.92, snowyTree)
		addPineTree("CpPine_" .. tostring(cpIdx) .. "_R", Vector3.new(15.0, 0.03, cpZ + 13.8), 0.96, snowyTree)
	end

	-- C. Chặng 2: Chân trụ thép cho 4 cổng Búa Quả Lắc & đèn báo nguy hiểm Neon (đặt ngoài mép +-12.8)
	for hIdx = 1, 4 do
		local hz = -345 - (hIdx - 1) * 62
		for _, side in ipairs({ -1, 1 }) do
			addDecorPart(
				string.format("HammerPillar_%d_%s", hIdx, if side < 0 then "L" else "R"),
				Vector3.new(1.8, 18.5, 2.0),
				CFrame.new(side * 12.9, 8.2, hz),
				Color3.fromRGB(62, 68, 78),
				Enum.Material.Metal
			)
			addDecorPart(
				string.format("HammerBeacon_%d_%s", hIdx, if side < 0 then "L" else "R"),
				Vector3.new(1.4, 1.4, 1.4),
				CFrame.new(side * 12.9, 17.8, hz),
				Color3.fromRGB(255, 78, 58),
				Enum.Material.Neon
			)
		end
	end

	-- D. Chặng 3: Tinh thể băng phát sáng hai bên Sàn Băng (-632 -> -736)
	for cIdx = 1, 4 do
		local cz = -632 - (cIdx - 1) * 34
		for _, side in ipairs({ -1, 1 }) do
			addDecorPart(
				string.format("IceCrystal_%d_%s", cIdx, if side < 0 then "L" else "R"),
				Vector3.new(2.2, 6.2 + (cIdx % 2) * 1.8, 2.2),
				CFrame.new(side * 13.4, 2.2, cz) * CFrame.Angles(math.rad(side * 14), math.rad(cIdx * 28), math.rad(-side * 18)),
				Color3.fromRGB(130, 232, 255),
				Enum.Material.Neon,
				0.22
			)
		end
	end

	-- E. Chặng 4: Vạch cảnh báo công trường vàng-cam dọc mép sàn Thanh Quét Xoay (-920 -> -1180)
	for _, side in ipairs({ -1, 1 }) do
		addDecorPart(
			"Stage4HazardTrim_" .. (if side < 0 then "L" else "R"),
			Vector3.new(0.85, 0.08, 266),
			CFrame.new(side * 11.4, 0.04, -1050),
			Color3.fromRGB(245, 182, 42),
			Enum.Material.Neon,
			0.18
		)
	end

	-- F. Chặng 5: Hàng cờ hiệu đỉnh đèo & Bục Cúp Vàng Vinh Quang phía sau Đích 500M
	for fIdx = 1, 6 do
		local fz = -1235 - (fIdx - 1) * 46
		for _, side in ipairs({ -1, 1 }) do
			addDecorPart(
				string.format("SummitFlagPole_%d_%s", fIdx, if side < 0 then "L" else "R"),
				Vector3.new(0.45, 8.5, 0.45),
				CFrame.new(side * 14.4, 4.25, fz),
				Color3.fromRGB(218, 224, 236),
				Enum.Material.Metal
			)
			addDecorPart(
				string.format("SummitFlagCloth_%d_%s", fIdx, if side < 0 then "L" else "R"),
				Vector3.new(2.6, 1.5, 0.2),
				CFrame.new(side * 13.0, 7.6, fz),
				if fIdx % 2 == 0 then Color3.fromRGB(255, 210, 62) else Color3.fromRGB(72, 238, 148),
				Enum.Material.Neon,
				0.12
			)
		end
	end

	-- Bục Cúp Vàng Vinh Quang đặt sát mép sau đảo 500M (Z = -1513.5, không cản kéo thùng!)
	addDecorPart(
		"SummitTrophyPedestal",
		Vector3.new(7.5, 2.2, 5.2),
		CFrame.new(0, 1.13, -1513.5),
		Color3.fromRGB(238, 242, 250),
		Enum.Material.Marble
	)
	local trophyCup = addDecorPart(
		"SummitGoldenTrophy",
		Vector3.new(2.8, 4.2, 2.8),
		CFrame.new(0, 4.3, -1513.5) * CFrame.Angles(0, math.rad(45), 0),
		Color3.fromRGB(255, 218, 62),
		Enum.Material.Neon
	)
	addDecorPart(
		"SummitTrophyCrown",
		Vector3.new(4.2, 1.1, 4.2),
		CFrame.new(0, 6.7, -1513.5) * CFrame.Angles(0, math.rad(22), 0),
		Color3.fromRGB(255, 242, 138),
		Enum.Material.Neon
	)
	local trophyLight = Instance.new("PointLight")
	trophyLight.Color = Color3.fromRGB(255, 225, 110)
	trophyLight.Brightness = 2.0
	trophyLight.Range = 28
	trophyLight.Shadows = false
	trophyLight.Parent = trophyCup

	-- Vòng Hào Quang Neon xoay mượt quanh Cúp Vàng 500M (Client xoay ở cấp VỪA & CAO)
	local trophyHalo = addDecorPart(
		"SummitTrophyHalo",
		Vector3.new(6.8, 0.35, 6.8),
		CFrame.new(0, 5.2, -1513.5) * CFrame.Angles(math.rad(16), 0, math.rad(12)),
		Color3.fromRGB(95, 248, 225),
		Enum.Material.Neon,
		0.18
	)
	trophyHalo:SetAttribute("DetailTier", "Medium")

	-- Thảm Vinh Quang Đỏ-Vàng dẫn vào Bục Cúp 500M (Y = +0.055 trên mặt đảo CP5 Y = +0.03, 0 Z-fighting)
	addDecorPart(
		"SummitVictoryCarpet",
		Vector3.new(6.2, 0.05, 18.0),
		CFrame.new(0, 0.055, -1501.5),
		Color3.fromRGB(192, 38, 52),
		Enum.Material.Fabric
	)
	for _, side in ipairs({ -1, 1 }) do
		addDecorPart(
			"SummitCarpetTrim_" .. (if side < 0 then "L" else "R"),
			Vector3.new(0.42, 0.06, 18.0),
			CFrame.new(side * 3.15, 0.06, -1501.5),
			Color3.fromRGB(255, 214, 72),
			Enum.Material.Neon,
			0.15
		)
	end

	-- G. Xe Tải Giao Hàng Stylized đậu tại góc phải sau Trạm 0M (X = 12.2, Z = 25.2, CanCollide=false -> không cản spawn/kéo!)
	local truckPivot = CFrame.new(12.2, 0.03, 25.2) * CFrame.Angles(0, math.rad(14), 0)
	local function addTruckPart(name: string, size: Vector3, localCf: CFrame, col: Color3, mat: Enum.Material, trans: number?)
		local p = addDecorPart(name, size, truckPivot * localCf, col, mat, trans)
		p:SetAttribute("DetailTier", "Medium")
		return p
	end
	addTruckPart("DeliveryTruck_CargoBox", Vector3.new(4.6, 3.8, 5.6), CFrame.new(0, 3.0, 1.3), Color3.fromRGB(238, 242, 248), Enum.Material.SmoothPlastic)
	addTruckPart("DeliveryTruck_Stripe", Vector3.new(4.72, 0.72, 5.4), CFrame.new(0, 3.1, 1.3), Color3.fromRGB(224, 62, 46), Enum.Material.Neon, 0.12)
	addTruckPart("DeliveryTruck_Cab", Vector3.new(4.2, 2.9, 2.7), CFrame.new(0, 2.55, -2.8), Color3.fromRGB(235, 172, 42), Enum.Material.SmoothPlastic)
	addTruckPart("DeliveryTruck_Windshield", Vector3.new(3.7, 1.35, 0.25), CFrame.new(0, 3.1, -4.16), Color3.fromRGB(82, 165, 225), Enum.Material.Glass, 0.2)
	for _, side in ipairs({ -1, 1 }) do
		addTruckPart("DeliveryTruck_Headlight_" .. (if side < 0 then "L" else "R"), Vector3.new(0.75, 0.5, 0.22), CFrame.new(side * 1.4, 1.85, -4.18), Color3.fromRGB(255, 242, 165), Enum.Material.Neon)
		for _, wz in ipairs({ -2.7, 2.5 }) do
			local wheel = addTruckPart(
				string.format("DeliveryTruck_Wheel_%s_%d", if side < 0 then "L" else "R", if wz < 0 then 1 else 2),
				Vector3.new(0.7, 1.7, 1.7),
				CFrame.new(side * 2.25, 0.85, wz),
				Color3.fromRGB(34, 38, 46),
				Enum.Material.Rubber
			)
			wheel.Shape = Enum.PartType.Cylinder
		end
	end

	-- H. Tầng Chi Tiết Đồ Họa CAO (DetailTier = "High" — Client tự ẩn tức thì ở cấp THẤP/VỪA để giữ 60 FPS máy RAM 2GB!)
	local function addHighPart(name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, trans: number?): Part
		local p = addDecorPart(name, size, cf, col, mat, trans)
		p:SetAttribute("DetailTier", "High")
		p:SetAttribute("BaseTransparency", trans or 0)
		return p
	end

	-- H1. Thanh ván gỗ nổi & Đèn lồng dây cáp trên Cầu Treo Chặng 1 (-22 -> -272)
	for plankIdx = 1, 18 do
		local pz = -22 - (plankIdx - 1) * 14.5
		addHighPart(
			"Stage1CrossPlank_" .. tostring(plankIdx),
			Vector3.new(18.5, 0.06, 1.35),
			CFrame.new(0, 0.03, pz),
			if plankIdx % 2 == 0 then Color3.fromRGB(168, 118, 72) else Color3.fromRGB(128, 86, 52),
			Enum.Material.WoodPlanks
		)
		if plankIdx % 2 == 1 then
			for _, side in ipairs({ -1, 1 }) do
				addHighPart(
					string.format("BridgeLantern_%d_%s", plankIdx, if side < 0 then "L" else "R"),
					Vector3.new(0.85, 1.15, 0.85),
					CFrame.new(side * 9.5, 5.2, pz),
					Color3.fromRGB(255, 214, 110),
					Enum.Material.Neon,
					0.1
				)
			end
		end
	end

	-- H2. Cụm tinh thể băng phụ tạo dáng pha lê đa chóp dọc Chặng 3
	for cIdx = 1, 4 do
		local cz = -632 - (cIdx - 1) * 34
		for _, side in ipairs({ -1, 1 }) do
			addHighPart(
				string.format("IceCrystalSub_%d_%s", cIdx, if side < 0 then "L" else "R"),
				Vector3.new(1.5, 4.2, 1.5),
				CFrame.new(side * 14.6, 1.5, cz + 2.4) * CFrame.Angles(math.rad(-side * 22), math.rad(cIdx * 35), math.rad(side * 26)),
				Color3.fromRGB(190, 245, 255),
				Enum.Material.Neon,
				0.26
			)
		end
	end

	-- H3. Cụm mây 3D phồng bồng bềnh đa khối dưới vực (|X| = 40..66, Y = -18..-34 — giống hẳn thumbnail 3D!)
	for clIdx = 1, 12 do
		local cz = 15 - (clIdx - 1) * 138
		local side = if clIdx % 2 == 0 then 1 else -1
		local baseX = side * (44 + (clIdx * 7) % 20)
		local baseY = -20 - (clIdx % 3) * 6
		addHighPart("StylizedCloudA_" .. tostring(clIdx), Vector3.new(22, 6.5, 16), CFrame.new(baseX, baseY, cz), Color3.fromRGB(246, 248, 255), Enum.Material.SmoothPlastic, 0.16)
		addHighPart("StylizedCloudB_" .. tostring(clIdx), Vector3.new(15, 7.8, 12), CFrame.new(baseX + side * 6, baseY + 2.6, cz - 4), Color3.fromRGB(255, 252, 248), Enum.Material.SmoothPlastic, 0.14)
		addHighPart("StylizedCloudC_" .. tostring(clIdx), Vector3.new(14, 5.2, 11), CFrame.new(baseX - side * 5, baseY + 1.2, cz + 5), Color3.fromRGB(238, 244, 255), Enum.Material.SmoothPlastic, 0.22)
	end

	-- H4. Khinh Khí Cầu Vinh Quang 500M lơ lửng phía sau Đích (X = 28, Y = 54, Z = -1575)
	local balloonAnchor = addHighPart("SummitHotAirBalloon", Vector3.new(16, 16, 16), CFrame.new(28, 56, -1575), Color3.fromRGB(235, 72, 64), Enum.Material.SmoothPlastic, 0)
	balloonAnchor.Shape = Enum.PartType.Ball
	local balloonBand = addHighPart("SummitBalloonBand", Vector3.new(4.2, 16.6, 16.6), CFrame.new(28, 56, -1575) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromRGB(255, 214, 68), Enum.Material.Neon, 0.12)
	balloonBand.Shape = Enum.PartType.Cylinder
	addHighPart("SummitBalloonBasket", Vector3.new(4.2, 3.2, 4.2), CFrame.new(28, 43.5, -1575), Color3.fromRGB(148, 98, 56), Enum.Material.WoodPlanks, 0)

	-- H5. 3 Vùng Hạt Thời Tiết 3D Nhẹ (Bụi nắng vàng Trạm 0M + Tuyết rơi Chặng 3 & Chặng 5 — Client tự chỉnh Rate 0 / 0.45x / 1x!)
	local function addWeatherZone(name: string, pos: Vector3, size: Vector3, color: ColorSequence, baseRate: number, speed: NumberRange, sizeSeq: NumberSequence)
		local zone = addDecorPart(name, size, CFrame.new(pos), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
		local em = Instance.new("ParticleEmitter")
		em.Name = "AmbientWeatherEmitter"
		em.Color = color
		em.Size = sizeSeq
		em.Rate = baseRate
		em.Lifetime = NumberRange.new(3.5, 5.5)
		em.Speed = speed
		em.LightEmission = 0.65
		em.EmissionDirection = Enum.NormalId.Bottom
		em.SpreadAngle = Vector2.new(28, 28)
		em.Parent = zone
		em:SetAttribute("BaseRate", baseRate)
		em:SetAttribute("AmbientVfx", true)
	end
	addWeatherZone(
		"WeatherZone_GoldenDepot",
		Vector3.new(0, 18, -30),
		Vector3.new(38, 1, 120),
		ColorSequence.new(Color3.fromRGB(255, 232, 128), Color3.fromRGB(255, 198, 92)),
		10,
		NumberRange.new(1.5, 3.2),
		NumberSequence.new(0.28, 0.08)
	)
	addWeatherZone(
		"WeatherZone_AlpineSnow",
		Vector3.new(0, 22, -745),
		Vector3.new(34, 1, 240),
		ColorSequence.new(Color3.fromRGB(235, 248, 255), Color3.fromRGB(190, 232, 255)),
		18,
		NumberRange.new(4.5, 8.0),
		NumberSequence.new(0.32, 0.14)
	)
	addWeatherZone(
		"WeatherZone_SummitSnow",
		Vector3.new(0, 24, -1380),
		Vector3.new(36, 1, 220),
		ColorSequence.new(Color3.fromRGB(255, 250, 242), Color3.fromRGB(215, 238, 255)),
		16,
		NumberRange.new(4.0, 7.5),
		NumberSequence.new(0.34, 0.14)
	)
end

-- Dựng Trụ Bật / Tắt Chế Độ Đèo Bão Tố (Hardcore x1.5 Xu) tại mép trái sân xuất phát (X = -15, Z = 8)
local function buildStormModeConsole(staticFolder: Folder)
	local base = makePart({
		Name = "StormModeConsole",
		Size = Vector3.new(3.6, 3.6, 3.6),
		Position = Vector3.new(-15, 1.8, 8),
		Color = Color3.fromRGB(48, 56, 74),
		Material = Enum.Material.Metal,
		Anchored = true,
		CanCollide = true,
		CastShadow = false,
		Parent = staticFolder,
	})

	local crystal = makePart({
		Name = "StormModeBeacon",
		Size = Vector3.new(2.2, 2.8, 2.2),
		Position = Vector3.new(-15, 5.2, 8),
		Color = Color3.fromRGB(85, 205, 255),
		Material = Enum.Material.Neon,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = staticFolder,
	})

	local light = Instance.new("PointLight")
	light.Name = "StormBeaconLight"
	light.Color = Color3.fromRGB(85, 205, 255)
	light.Brightness = 1.6
	light.Range = 20
	light.Shadows = false
	light.Parent = crystal

	local bb = Instance.new("BillboardGui")
	bb.Name = "StormModeSign"
	bb.Size = UDim2.fromOffset(230, 56)
	bb.StudsOffset = Vector3.new(0, 3.4, 0)
	bb.MaxDistance = 120
	bb.Parent = crystal

	local lbl = Instance.new("TextLabel")
	lbl.Name = "SignText"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(22, 34, 54)
	lbl.BackgroundTransparency = 0.16
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(145, 230, 255)
	lbl.Text = "STORM MODE: OFF\nHold [E] for Hardcore x1.5 Coins!"
	lbl.Parent = bb

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ToggleStormModePrompt"
	prompt.ActionText = "Toggle Storm Mode (x1.5 Coins)"
	prompt.ObjectText = "Hardcore Storm Beacon"
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = base
end

-- Dựng Trụ Đổi Hợp Đồng Kiện Hàng tại Trạm 0M (X = -9.5, Z = 15) để người chơi chọn ngay 1 trong 5 kiện hàng
local function buildCargoSelectorConsole(staticFolder: Folder)
	local base = makePart({
		Name = "CargoSelectorConsole",
		Size = Vector3.new(3.4, 3.2, 3.4),
		Position = Vector3.new(-9.5, 1.6, 15),
		Color = Color3.fromRGB(54, 62, 76),
		Material = Enum.Material.Metal,
		Anchored = true,
		CanCollide = true,
		CastShadow = false,
		Parent = staticFolder,
	})

	local holo = makePart({
		Name = "CargoSelectorHolo",
		Size = Vector3.new(2.0, 2.0, 2.0),
		Position = Vector3.new(-9.5, 4.6, 15),
		Color = Color3.fromRGB(255, 200, 75),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = staticFolder,
	})

	local bb = Instance.new("BillboardGui")
	bb.Name = "CargoSelectorSign"
	bb.Size = UDim2.fromOffset(230, 56)
	bb.StudsOffset = Vector3.new(0, 2.8, 0)
	bb.MaxDistance = 120
	bb.Parent = holo

	local lbl = Instance.new("TextLabel")
	lbl.Name = "SignText"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(28, 32, 44)
	lbl.BackgroundTransparency = 0.16
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(255, 228, 115)
	lbl.Text = "CARGO CONTRACT\nPress [E] to swap 5 Cargo Types!"
	lbl.Parent = bb

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ToggleCargoTypePrompt"
	prompt.ActionText = "Swap Cargo Type (5 Types)"
	prompt.ObjectText = "Cargo Contract Console"
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Parent = base
end

function CourseBuilder.UpdateCargoSelectorSign(courseFolder: Folder, spec: GameConfig.CargoTypeSpec)
	local trackSegments = courseFolder:FindFirstChild("TrackSegments")
	local holo = if trackSegments then trackSegments:FindFirstChild("CargoSelectorHolo") :: BasePart? else nil
	if not holo then
		return
	end
	holo.Color = spec.Color
	local sign = holo:FindFirstChild("CargoSelectorSign")
	local lbl = if sign then sign:FindFirstChild("SignText") :: TextLabel? else nil
	if lbl then
		local fuseInfo = if spec.FuseSeconds then string.format(" | BOMB %ds", math.floor(spec.FuseSeconds)) else ""
		lbl.Text = string.format("ACTIVE CARGO: %s\nBase Reward: %d Coins%s", spec.DisplayName, spec.BaseRewardCoins, fuseInfo)
	end
end

function CourseBuilder.SetStormModeVisuals(courseFolder: Folder, enabled: boolean)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local colorGrade = Lighting:FindFirstChild("MountainColorGrade") :: ColorCorrectionEffect?
	local sunRays = Lighting:FindFirstChild("MountainSunRays") :: SunRaysEffect?
	local bloom = Lighting:FindFirstChild("MountainBloom") :: BloomEffect?
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	local clouds = if terrain then terrain:FindFirstChild("MountainValleyClouds") :: Clouds? else nil
	if enabled then
		Lighting.ClockTime = 19.2
		Lighting.Brightness = 1.65
		Lighting.Ambient = Color3.fromRGB(78, 62, 108)
		Lighting.OutdoorAmbient = Color3.fromRGB(92, 74, 128)
		if atmo then
			atmo.Density = 0.42
			atmo.Color = Color3.fromRGB(165, 130, 225)
			atmo.Decay = Color3.fromRGB(95, 70, 140)
		end
		if colorGrade then
			colorGrade.TintColor = Color3.fromRGB(236, 222, 255)
			colorGrade.Contrast = 0.14
			colorGrade.Saturation = 0.18
		end
		if sunRays then
			sunRays.Intensity = 0.025
		end
		if bloom then
			bloom.Intensity = 0.36
			bloom.Size = 22
			bloom.Threshold = 1.35
		end
		if clouds then
			clouds.Cover = 0.84
			clouds.Density = 0.78
			clouds.Color = Color3.fromRGB(142, 120, 178)
		end
	else
		CourseBuilder.SetupLighting()
	end

	local trackSegments = courseFolder:FindFirstChild("TrackSegments")
	local beacon = if trackSegments then trackSegments:FindFirstChild("StormModeBeacon") :: BasePart? else nil
	if beacon then
		local col = if enabled then Color3.fromRGB(235, 75, 255) else Color3.fromRGB(85, 205, 255)
		beacon.Color = col
		local light = beacon:FindFirstChild("StormBeaconLight") :: PointLight?
		if light then
			light.Color = col
		end
		local sign = beacon:FindFirstChild("StormModeSign")
		local lbl = if sign then sign:FindFirstChild("SignText") :: TextLabel? else nil
		if lbl then
			lbl.Text = if enabled
				then "STORM MODE: ACTIVE!\n(Stronger Wind & Boulders | x1.5 Coins!)"
				else "STORM MODE: OFF\nHold [E] for Hardcore x1.5 Coins!"
			lbl.BackgroundColor3 = if enabled then Color3.fromRGB(74, 22, 86) else Color3.fromRGB(22, 34, 54)
			lbl.TextColor3 = if enabled then Color3.fromRGB(255, 210, 255) else Color3.fromRGB(145, 230, 255)
		end
	end
end

function CourseBuilder.ApplyAtmosphereForRun(courseFolder: Folder, stormEnabled: boolean, modifierId: string?)
	local resolvedModId = modifierId or "Normal"
	CourseBuilder.SetStormModeVisuals(courseFolder, stormEnabled)
	Lighting:SetAttribute("RunStormMode", stormEnabled)
	Lighting:SetAttribute("RunModifierId", resolvedModId)
	Lighting:SetAttribute("AtmosphereRevision", (tonumber(Lighting:GetAttribute("AtmosphereRevision")) or 0) + 1)
	if stormEnabled then
		return
	end
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local bloom = Lighting:FindFirstChild("MountainBloom") :: BloomEffect?
	local colorGrade = Lighting:FindFirstChild("MountainColorGrade") :: ColorCorrectionEffect?
	if resolvedModId == "GoldenRush" then
		Lighting.ClockTime = 16.9
		Lighting.Brightness = 2.45
		if atmo then
			atmo.Color = Color3.fromRGB(255, 226, 160)
			atmo.Decay = Color3.fromRGB(215, 160, 88)
		end
		if bloom then
			bloom.Intensity = 0.34
		end
		if colorGrade then
			colorGrade.TintColor = Color3.fromRGB(255, 242, 206)
			colorGrade.Saturation = 0.22
		end
	elseif resolvedModId == "LowGravity" then
		Lighting.ClockTime = 18.1
		Lighting.Brightness = 1.9
		if atmo then
			atmo.Color = Color3.fromRGB(165, 205, 255)
			atmo.Decay = Color3.fromRGB(92, 125, 195)
		end
		if colorGrade then
			colorGrade.TintColor = Color3.fromRGB(224, 236, 255)
			colorGrade.Saturation = 0.18
		end
	elseif resolvedModId == "SlipperyChaos" then
		Lighting.ClockTime = 14.5
		Lighting.Brightness = 2.15
		if atmo then
			atmo.Density = 0.32
			atmo.Color = Color3.fromRGB(185, 232, 255)
		end
		if colorGrade then
			colorGrade.TintColor = Color3.fromRGB(228, 246, 255)
			colorGrade.Saturation = 0.16
		end
	elseif resolvedModId == "MeteorShower" then
		Lighting.ClockTime = 17.6
		Lighting.Brightness = 1.85
		if atmo then
			atmo.Color = Color3.fromRGB(255, 175, 138)
			atmo.Decay = Color3.fromRGB(155, 86, 72)
		end
		if colorGrade then
			colorGrade.TintColor = Color3.fromRGB(255, 226, 214)
			colorGrade.Saturation = 0.2
		end
	end
end

-- Đổi màu cổng vòm, mặt đảo & 2 đèn bão Trạm Checkpoint 1..4 từ vàng sang xanh ngọc khi đội mở khóa (và reset về vàng khi qua chuyến mới!)
function CourseBuilder.SyncUnlockedCheckpoints(courseFolder: Folder, unlockedMaxIdx: number, burstIdx: number?)
	local checkpoints = courseFolder:FindFirstChild("Checkpoints")
	if not checkpoints then
		return
	end

	for cpIdx = 1, 4 do
		local unlocked = cpIdx <= unlockedMaxIdx
		local pad = checkpoints:FindFirstChild("CheckpointPad_" .. tostring(cpIdx))
		if pad and pad:IsA("BasePart") then
			local targetPadCol = if unlocked then Color3.fromRGB(46, 158, 152) else Color3.fromRGB(65, 125, 185)
			if pad.Color ~= targetPadCol then
				pad.Color = targetPadCol
			end
		end

		local arch = checkpoints:FindFirstChild("CheckpointArch_" .. tostring(cpIdx))
		if arch and arch:IsA("BasePart") then
			local targetArchCol = if unlocked then Color3.fromRGB(75, 245, 210) else Color3.fromRGB(255, 210, 85)
			if arch.Color ~= targetArchCol then
				arch.Color = targetArchCol
			end
			if unlocked and burstIdx == cpIdx then
				local spark = arch:FindFirstChild("CheckpointUnlockSpark")
				if spark and spark:IsA("ParticleEmitter") then
					spark:Emit(24)
				end
			end
		end

		for _, sideTag in ipairs({ "L", "R" }) do
			local bulb = checkpoints:FindFirstChild(string.format("StormLanternBulb_%d_%s", cpIdx, sideTag))
			if bulb and bulb:IsA("BasePart") then
				local targetBulbCol = if unlocked then Color3.fromRGB(95, 248, 225) else Color3.fromRGB(255, 192, 95)
				if bulb.Color ~= targetBulbCol then
					bulb.Color = targetBulbCol
				end
				local light = bulb:FindFirstChild("StormLanternLight")
				if light and light:IsA("PointLight") then
					local targetLightCol = if unlocked then Color3.fromRGB(95, 248, 225) else Color3.fromRGB(255, 195, 108)
					if light.Color ~= targetLightCol then
						light.Color = targetLightCol
					end
				end
			end
		end
	end
end

function CourseBuilder.BuildCourse(forceRebuild: boolean?): Folder
	CourseBuilder.SetupLighting()

	local existing = Workspace:FindFirstChild("DeliveryCourse") :: Folder?
	if existing and forceRebuild == true then
		existing:Destroy()
		existing = nil
	end
	if existing then
		-- Tương thích ngược cho map tự bung trong Studio: chỉ bổ sung các trụ/thư mục mới nếu thiếu, không ghi đè trang trí sẵn
		local existingStatic = existing:FindFirstChild("TrackSegments") :: Folder?
		if existingStatic then
			if not existingStatic:FindFirstChild("DepotLeaderboardBoard") then
				buildDepotLeaderboardBoard(existingStatic)
			end
			if not existingStatic:FindFirstChild("StormModeConsole") then
				buildStormModeConsole(existingStatic)
			end
			if not existingStatic:FindFirstChild("CargoSelectorConsole") then
				buildCargoSelectorConsole(existingStatic)
			end
		end
		if not existing:FindFirstChild("BouncePads") then
			local bp = Instance.new("Folder")
			bp.Name = "BouncePads"
			bp.Parent = existing
			buildBouncePads(bp)
		end
		if not existing:FindFirstChild("DynamicHazards") then
			local dh = Instance.new("Folder")
			dh.Name = "DynamicHazards"
			dh.Parent = existing
		end
		if not existing:FindFirstChild("GlassBridgeTiles") then
			local gb = Instance.new("Folder")
			gb.Name = "GlassBridgeTiles"
			gb.Parent = existing
		end
		if not existing:FindFirstChild("MountainScenery") then
			local ms = Instance.new("Folder")
			ms.Name = "MountainScenery"
			ms.Parent = existing
			buildMountainScenery(ms)
		end
		return existing
	end

	local course = Instance.new("Folder")
	course.Name = "DeliveryCourse"
	course.Parent = Workspace

	local staticFolder = Instance.new("Folder")
	staticFolder.Name = "TrackSegments"
	staticFolder.Parent = course

	local hazardsFolder = Instance.new("Folder")
	hazardsFolder.Name = "MovingHazards"
	hazardsFolder.Parent = course

	local checkpointsFolder = Instance.new("Folder")
	checkpointsFolder.Name = "Checkpoints"
	checkpointsFolder.Parent = course

	local bouncePadsFolder = Instance.new("Folder")
	bouncePadsFolder.Name = "BouncePads"
	bouncePadsFolder.Parent = course

	local dynamicHazardsFolder = Instance.new("Folder")
	dynamicHazardsFolder.Name = "DynamicHazards"
	dynamicHazardsFolder.Parent = course

	local glassBridgeFolder = Instance.new("Folder")
	glassBridgeFolder.Name = "GlassBridgeTiles"
	glassBridgeFolder.Parent = course

	local sceneryFolder = Instance.new("Folder")
	sceneryFolder.Name = "MountainScenery"
	sceneryFolder.Parent = course

	-- 0. Sân Trạm Giao Nhận Xuất Phát (mặt trên Y = +0.03 tránh Z-fighting tại mối nối Cầu Treo!)
	makePart({
		Name = "StartDepotPlatform",
		Size = Vector3.new(44, 3, 46),
		Position = Vector3.new(0, -1.47, 12),
		Color = Color3.fromRGB(82, 92, 108),
		Material = Enum.Material.Concrete,
		Parent = staticFolder,
	})

	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "CarrierSpawn"
	spawnLoc.Anchored = true
	spawnLoc.Neutral = true
	spawnLoc.Size = Vector3.new(12, 1, 12)
	spawnLoc.Position = Vector3.new(0, 0.5, 22)
	spawnLoc.Color = Color3.fromRGB(75, 185, 115)
	spawnLoc.Material = Enum.Material.Neon
	spawnLoc.Transparency = 0.35
	spawnLoc.Parent = staticFolder

	buildDepotLeaderboardBoard(staticFolder)
	buildStormModeConsole(staticFolder)
	buildCargoSelectorConsole(staticFolder)

	-- Chặng 1 (0M -> 100M | Z: 0 -> -300): Cầu Treo Gỗ Hẹp Gió Tạt
	makePart({
		Name = "Stage1_PlankBridge",
		Size = Vector3.new(18, 2, 278),
		Position = Vector3.new(0, -1.0, -148),
		Color = Color3.fromRGB(145, 102, 62),
		Material = Enum.Material.WoodPlanks,
		Parent = staticFolder,
	})
	buildStage1BridgeDecor(staticFolder)

	-- Chặng 2 (100M -> 200M | Z: -300 -> -600): Đường Đá & 4 Búa Đập Quả Lắc
	makePart({
		Name = "Stage2_StoneCauseway",
		Size = Vector3.new(24, 2, 270),
		Position = Vector3.new(0, -1.0, -450),
		Color = Color3.fromRGB(110, 112, 120),
		Material = Enum.Material.Slate,
		Parent = staticFolder,
	})

	for hIdx = 1, 4 do
		local hz = -345 - (hIdx - 1) * 62
		makePart({
			Name = "HammerArch_" .. tostring(hIdx),
			Size = Vector3.new(26, 1.5, 2),
			Position = Vector3.new(0, 17, hz),
			Color = Color3.fromRGB(65, 68, 76),
			Material = Enum.Material.Metal,
			Parent = staticFolder,
		})
		local hammer = makePart({
			Name = "PendulumHammer_" .. tostring(hIdx),
			Size = Vector3.new(6.5, 4.2, 4.2),
			Position = Vector3.new(0, 3.6, hz),
			Color = Color3.fromRGB(215, 55, 48),
			Material = Enum.Material.Metal,
			Parent = hazardsFolder,
		})
		hammer:SetAttribute("HazardKind", "Pendulum")
		hammer:SetAttribute("BaseZ", hz)
		hammer:SetAttribute("PhaseOffset", hIdx * 1.35)
	end

	-- Chặng 3 (200M -> 300M | Z: -600 -> -900): Sàn Băng Trơn (-615 -> -755) + Cầu Kính Vỡ Update 1.1 (-755 -> -885)!
	local iceRoad = makePart({
		Name = "Stage3_SlipperyIce",
		Size = Vector3.new(24, 2, 140),
		Position = Vector3.new(0, -1.0, -685),
		Color = Color3.fromRGB(165, 225, 250),
		Material = Enum.Material.Ice,
		Parent = staticFolder,
	})
	iceRoad.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0.03, 0.2, 100, 1)

	-- Khung trang trí mép Cầu Kính Vỡ (CanCollide = false) & biển báo Update 1.1
	for sideIdx, railX in ipairs({ -12.3, 12.3 }) do
		makePart({
			Name = "GlassBridgeRail_" .. tostring(sideIdx),
			Size = Vector3.new(0.6, 1.8, 130),
			Position = Vector3.new(railX, 0.2, -820),
			Color = Color3.fromRGB(95, 195, 240),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = staticFolder,
		})
	end

	local glassBannerAnchor = makePart({
		Name = "GlassBridgeEntranceArch",
		Size = Vector3.new(24, 1.4, 1.4),
		Position = Vector3.new(0, 11.5, -755),
		Color = Color3.fromRGB(115, 230, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = staticFolder,
	})
	attachSign(
		glassBannerAnchor,
		"CRACKING GLASS BRIDGE — KEEP RUNNING, DON'T STOP!",
		Color3.fromRGB(22, 82, 118)
	)

	-- 21 tấm kính cường lực nứt vỡ theo thời gian (7 hàng x 3 làn, mặt trên Y = 0.0 phẳng tuyệt đối)
	local gCfg = GameConfig.HAZARDS.GlassBridge
	for rowIdx = 1, gCfg.Rows do
		local tileZ = gCfg.StartZ - (rowIdx - 1) * gCfg.RowSpacingZ
		for laneIdx, laneX in ipairs(gCfg.LanesX) do
			local tile = makePart({
				Name = string.format("GlassTile_%d_%d", rowIdx, laneIdx),
				Size = gCfg.TileSize,
				Position = Vector3.new(laneX, -0.8, tileZ),
				Color = Color3.fromRGB(150, 232, 255),
				Material = Enum.Material.Glass,
				Transparency = 0.32,
				Anchored = true,
				CanCollide = true,
				CastShadow = false,
				Parent = glassBridgeFolder,
			})
			tile.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0.22, 0.15, 1, 1)
			tile:SetAttribute("IsGlassTile", true)

			local shards = Instance.new("ParticleEmitter")
			shards.Name = "GlassShatterFX"
			shards.Enabled = false
			shards.Color = ColorSequence.new(Color3.fromRGB(205, 248, 255), Color3.fromRGB(115, 210, 255))
			shards.Size = NumberSequence.new(0.45, 0.12)
			shards.Lifetime = NumberRange.new(0.35, 0.65)
			shards.Speed = NumberRange.new(8, 16)
			shards.SpreadAngle = Vector2.new(75, 75)
			shards.Acceleration = Vector3.new(0, -32, 0)
			shards.EmissionDirection = Enum.NormalId.Top
			shards.Parent = tile
		end
	end

	-- Chặng 4 (300M -> 400M | Z: -900 -> -1200): Sàn Đấu & 4 Thanh Quét Xoay Liên Hoàn
	makePart({
		Name = "Stage4_SweeperDeck",
		Size = Vector3.new(26, 2, 270),
		Position = Vector3.new(0, -1.0, -1050),
		Color = Color3.fromRGB(92, 85, 112),
		Material = Enum.Material.Concrete,
		Parent = staticFolder,
	})

	for sIdx = 1, 4 do
		local sz = -945 - (sIdx - 1) * 62
		local bar = makePart({
			Name = "SpinningSweeper_" .. tostring(sIdx),
			Size = Vector3.new(21, 1.8, 1.8),
			Position = Vector3.new(0, 2.0, sz),
			Color = Color3.fromRGB(245, 165, 35),
			Material = Enum.Material.Neon,
			Parent = hazardsFolder,
		})
		bar:SetAttribute("HazardKind", "Spinner")
		bar:SetAttribute("BaseZ", sz)
		bar:SetAttribute("SpinSpeed", if sIdx % 2 == 0 then 2.1 else -2.1)
	end

	-- Chặng 5 (400M -> 500M | Z: -1200 -> -1500): Dốc Đích Đỉnh Đèo & Cổng Vinh Quang 500M (Z: -1215 -> -1485)
	makePart({
		Name = "Stage5_SummitApproach",
		Size = Vector3.new(28, 2, 270),
		Position = Vector3.new(0, -1.0, -1350),
		Color = Color3.fromRGB(78, 115, 88),
		Material = Enum.Material.Concrete,
		Parent = staticFolder,
	})

	-- Dựng 5 Đảo Trạm Checkpoint mỗi 100M (mặt trên Y = +0.03 triệt tiêu 100% Z-fighting tại các mối nối!)
	for cpIdx = 1, 5 do
		local meters = cpIdx * GameConfig.CHECKPOINT_INTERVAL_M
		local cpZ = -meters * GameConfig.STUDS_PER_METER
		local isFinish = (cpIdx == 5)

		local pad = makePart({
			Name = "CheckpointPad_" .. tostring(cpIdx),
			Size = Vector3.new(34, 2.0, 34),
			Position = Vector3.new(0, -0.97, cpZ),
			Color = if isFinish then Color3.fromRGB(55, 185, 95) else Color3.fromRGB(65, 125, 185),
			Material = Enum.Material.Concrete,
			Parent = checkpointsFolder,
		})
		pad:SetAttribute("CheckpointIndex", cpIdx)
		pad:SetAttribute("CheckpointMeters", meters)

		local arch = makePart({
			Name = "CheckpointArch_" .. tostring(cpIdx),
			Size = Vector3.new(30, 2.6, 2.6),
			Position = Vector3.new(0, 13.5, cpZ),
			Color = if isFinish then Color3.fromRGB(95, 250, 135) else Color3.fromRGB(255, 210, 85),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = checkpointsFolder,
		})
		attachSign(
			arch,
			if isFinish then "FINISH 500M — SUMMIT DELIVERY STATION!" else string.format("CHECKPOINT %dM (#%d)", meters, cpIdx),
			if isFinish then Color3.fromRGB(25, 120, 55) else Color3.fromRGB(30, 65, 115)
		)
		buildCheckpointLanterns(checkpointsFolder, cpIdx, cpZ, isFinish)
		if isFinish then
			attachFinishArchConfetti(checkpointsFolder, arch, cpZ)
		else
			-- Pháo sáng 1 phát khi vừa mở khóa Trạm Checkpoint 100M..400M (Enabled = false -> 0 chi phí FPS lúc bình thường!)
			local spark = Instance.new("ParticleEmitter")
			spark.Name = "CheckpointUnlockSpark"
			spark.Enabled = false
			spark.Color = ColorSequence.new(Color3.fromRGB(95, 250, 225), Color3.fromRGB(255, 235, 110))
			spark.Size = NumberSequence.new(0.45, 0.1)
			spark.LightEmission = 0.85
			spark.Lifetime = NumberRange.new(0.55, 1.05)
			spark.Speed = NumberRange.new(8, 18)
			spark.SpreadAngle = Vector2.new(75, 75)
			spark.Acceleration = Vector3.new(0, -24, 0)
			spark.EmissionDirection = Enum.NormalId.Bottom
			spark.Shape = Enum.ParticleEmitterShape.Box
			spark.Parent = arch
		end
	end

	buildBouncePads(bouncePadsFolder)
	buildMountainScenery(sceneryFolder)

	return course
end

return CourseBuilder
