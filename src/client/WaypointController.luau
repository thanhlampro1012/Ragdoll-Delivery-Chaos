--!strict
-- src/client/WaypointController.luau
-- 3D distance-aware BillboardGui waypoints attached to anchored Workspace proxies
-- (NEVER parented directly to ActiveCargoCrate so crate destruction never locks Parent).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Locale = require(Shared:WaitForChild("Locale"))

local WaypointController = {}

local crateProxy: Part? = nil
local crateGui: BillboardGui? = nil
local crateLbl: TextLabel? = nil

local goalProxy: Part? = nil
local goalGui: BillboardGui? = nil
local goalLbl: TextLabel? = nil

local function makeProxyBeacon(proxyName: string, guiName: string, width: number, col: Color3): (Part, BillboardGui, TextLabel)
	local existing = Workspace:FindFirstChild(proxyName)
	if existing then
		existing:Destroy()
	end
	local proxy = Instance.new("Part")
	proxy.Name = proxyName
	proxy.Size = Vector3.new(0.2, 0.2, 0.2)
	proxy.Anchored = true
	proxy.CanCollide = false
	proxy.CanQuery = false
	proxy.CanTouch = false
	proxy.CastShadow = false
	proxy.Transparency = 1
	proxy.Position = Vector3.zero
	proxy.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Name = guiName
	bb.Size = UDim2.new(0, width, 0, 28)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 600
	bb.Enabled = false
	bb.Parent = proxy

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	lbl.BackgroundTransparency = 0.18
	lbl.TextColor3 = col
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Text = ""
	lbl.Parent = bb

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = lbl

	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = 1.5
	s.Parent = lbl

	local cap = Instance.new("UITextSizeConstraint")
	cap.MinTextSize = 9
	cap.MaxTextSize = 13
	cap.Parent = lbl

	return proxy, bb, lbl
end

local function ensureProxies()
	if not crateProxy or not crateProxy.Parent or not crateGui or not crateLbl then
		crateProxy, crateGui, crateLbl = makeProxyBeacon(
			"WaypointCrateProxy",
			"WpCargoCrate3D",
			148,
			Color3.fromRGB(255, 220, 85)
		)
	end
	if not goalProxy or not goalProxy.Parent or not goalGui or not goalLbl then
		goalProxy, goalGui, goalLbl = makeProxyBeacon(
			"WaypointGoalProxy",
			"WpNextCheckpoint3D",
			164,
			Color3.fromRGB(95, 235, 255)
		)
	end
end

local function getPlayerPos(): Vector3?
	local lp = Players.LocalPlayer
	local char = if lp then lp.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	return nil
end

local function setBeaconAppearance(lbl: TextLabel, text: string, color: Color3)
	lbl.Text = text
	lbl.TextColor3 = color
	local st = lbl:FindFirstChildOfClass("UIStroke")
	if st then
		st.Color = color
	end
end

function WaypointController.cleanup()
	if crateProxy and crateProxy.Parent then
		crateProxy:Destroy()
	end
	if goalProxy and goalProxy.Parent then
		goalProxy:Destroy()
	end
	crateProxy = nil
	crateGui = nil
	crateLbl = nil
	goalProxy = nil
	goalGui = nil
	goalLbl = nil
end

function WaypointController.update(
	lang: Locale.LangCode,
	checkpointMeters: number,
	isTethered: boolean,
	isFinished: boolean,
	hidden: boolean,
	reduceMotion: boolean
)
	ensureProxies()
	local cProxy = crateProxy
	local cGui = crateGui
	local cLbl = crateLbl
	local gProxy = goalProxy
	local gGui = goalGui
	local gLbl = goalLbl
	if not (cProxy and cGui and cLbl and gProxy and gGui and gLbl) then
		return
	end
	if hidden or isFinished then
		cGui.Enabled = false
		gGui.Enabled = false
		return
	end

	local bobY = if reduceMotion then 0 else math.sin(os.clock() * 3.0) * 0.45
	local myPos = getPlayerPos()

	-- Cargo crate waypoint (visible only while player is NOT tethered)
	local crate = Workspace:FindFirstChild("ActiveCargoCrate")
	if (not isTethered) and crate and crate:IsA("BasePart") and crate.Position.Y > -3 and crate:GetAttribute("DeliveryFinished") ~= true then
		cProxy.Position = crate.Position + Vector3.new(0, 4.6 + bobY, 0)
		local baseText = Locale.Pick(lang, "CARGO", "KIỆN HÀNG")
		if myPos then
			local dist = math.floor((crate.Position - myPos).Magnitude + 0.5)
			baseText ..= " · " .. tostring(dist) .. "m"
		end
		setBeaconAppearance(cLbl, baseText, Color3.fromRGB(255, 220, 85))
		cGui.Enabled = true
	else
		cGui.Enabled = false
	end

	-- Next checkpoint / Summit 500M waypoint
	local nextIdx = math.clamp(math.floor(checkpointMeters / 100) + 1, 1, 5)
	local course = Workspace:FindFirstChild("DeliveryCourse")
	local checkpoints = if course then course:FindFirstChild("Checkpoints") else nil
	local pad = if checkpoints then checkpoints:FindFirstChild("CheckpointPad_" .. tostring(nextIdx)) else nil
	if pad and pad:IsA("BasePart") then
		gProxy.Position = pad.Position + Vector3.new(0, 8.0 + bobY, 0)
		local isSummit = nextIdx == 5
		local goalText = if isSummit
			then Locale.Pick(lang, "SUMMIT 500M", "ĐỈNH ĐÈO 500M")
			else Locale.Pick(
				lang,
				"NEXT CP " .. tostring(nextIdx * 100) .. "M",
				"TRẠM " .. tostring(nextIdx * 100) .. "M"
			)
		if myPos then
			local dist = math.floor((pad.Position - myPos).Magnitude + 0.5)
			goalText ..= " · " .. tostring(dist) .. "m"
		end
		local goalCol = if isSummit then Color3.fromRGB(95, 250, 145) else Color3.fromRGB(95, 235, 255)
		setBeaconAppearance(gLbl, goalText, goalCol)
		gGui.Enabled = true
	else
		gGui.Enabled = false
	end
end

return WaypointController
