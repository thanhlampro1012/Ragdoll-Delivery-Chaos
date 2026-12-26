--!strict
-- Giao diện Mobile-First HUD cho Game 07 (v2.3 Cross-Audited):
-- Tối ưu vùng an toàn cho cần điều khiển cảm ứng Mobile (390px gọn giữa màn hình), hiển thị trực tiếp số dư Xu Giao Hàng,
-- đồng bộ trạng thái đã mua trang bị F2P/VIP và phím tắt [R] / [Q] / [G] nhất quán.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Locale = require(Shared:WaitForChild("Locale"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))
local HudLayout = require(script.Parent:WaitForChild("HudLayout"))
local WaypointController = require(script.Parent:WaitForChild("WaypointController"))

local currentLang: Locale.LangCode = Locale.GetClientLang()
local function L(enText: string, viText: string): string
	return if currentLang == "vi" then viText else enText
end

local gui = Instance.new("ScreenGui")
gui.Name = "RagdollDeliveryHUD"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local uiScale = Instance.new("UIScale")
uiScale.Parent = gui

local settingsModal: Frame? = nil
local titleCardRef: Frame? = nil

local function refreshResponsiveScale()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local minRatio = math.min(vp.X / 920, vp.Y / 520)
	uiScale.Scale = math.clamp(minRatio, 0.72, 1.05)

	local layout = HudLayout.compute(vp.X / uiScale.Scale, vp.Y / uiScale.Scale, UserInputService.TouchEnabled, 0)
	if settingsModal then
		settingsModal.Size = UDim2.fromOffset(layout.settingsModal.w, layout.settingsModal.h)
	end
	if titleCardRef then
		titleCardRef.Size = UDim2.fromOffset(layout.titleCard.w, layout.titleCard.h)
	end
end

local cameraConn: RBXScriptConnection? = nil
local function bindCameraViewport()
	if cameraConn then
		cameraConn:Disconnect()
		cameraConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		refreshResponsiveScale()
		cameraConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshResponsiveScale)
	end
end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport)
bindCameraViewport()

local function addCorner(obj: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = obj
end

local function clampAutoText(lbl: TextLabel | TextButton, minSz: number, maxSz: number)
	lbl.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MinTextSize = minSz
	c.MaxTextSize = maxSz
	c.Parent = lbl
end

local function formatRunClock(sec: number, showTenths: boolean): string
	local tenths = math.floor(math.max(0, sec) * 10 + 0.5)
	local mins = math.floor(tenths / 600)
	local remTenths = tenths % 600
	local secs = math.floor(remTenths / 10)
	if showTenths then
		return string.format("%02d:%02d.%d", mins, secs, remTenths % 10)
	end
	return string.format("%02d:%02d", mins, secs)
end

-- 1. Khung Tiến Độ 500M Cạnh Trên + Thanh Mini-Map 5 Chặng Trực Quan
local topBar = Instance.new("Frame")
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 8)
topBar.Size = UDim2.fromOffset(495, 92)
topBar.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
topBar.BackgroundTransparency = 0.14
topBar.Parent = gui
addCorner(topBar, 12)

local topStroke = Instance.new("UIStroke")
topStroke.Color = Color3.fromRGB(245, 185, 65)
topStroke.Thickness = 1.5
topStroke.Parent = topBar

local headerLbl = Instance.new("TextLabel")
headerLbl.Position = UDim2.fromOffset(12, 5)
headerLbl.Size = UDim2.new(1, -198, 0, 25)
headerLbl.BackgroundTransparency = 1
headerLbl.Font = Enum.Font.GothamBold
headerLbl.TextColor3 = Color3.fromRGB(255, 225, 105)
headerLbl.Text = L("0 / 500M  |  Stage 1: Windy Rope Bridge", "ĐỘ CAO: 0 / 500M  |  Chặng 1: Cầu Treo Gió Tạt")
headerLbl.Parent = topBar
clampAutoText(headerLbl, 9, 14)

-- Nút Cài Đặt & Trợ Năng (Âm lượng BGM/SFX, Giảm chuyển động, Đồ họa, Ngôn ngữ)
local btnSettings = Instance.new("TextButton")
btnSettings.Name = "SettingsBtn"
btnSettings.AnchorPoint = Vector2.new(1, 0)
btnSettings.Position = UDim2.new(1, -150, 0, 6)
btnSettings.Size = UDim2.fromOffset(28, 22)
btnSettings.BackgroundColor3 = Color3.fromRGB(64, 78, 106)
btnSettings.Font = Enum.Font.GothamBlack
btnSettings.TextSize = 10
btnSettings.TextColor3 = Color3.fromRGB(238, 246, 255)
btnSettings.Text = L("SET", "CÀI")
btnSettings.Parent = topBar
addCorner(btnSettings, 6)

-- Nút Chuyển Ngôn Ngữ Quốc Tế (EN / VI) ngay trên TopBar
local btnLang = Instance.new("TextButton")
btnLang.Name = "LanguageToggleBtn"
btnLang.AnchorPoint = Vector2.new(1, 0)
btnLang.Position = UDim2.new(1, -118, 0, 6)
btnLang.Size = UDim2.fromOffset(28, 22)
btnLang.BackgroundColor3 = Color3.fromRGB(58, 72, 118)
btnLang.Font = Enum.Font.GothamBlack
btnLang.TextSize = 10
btnLang.TextColor3 = Color3.fromRGB(240, 246, 255)
btnLang.Text = if currentLang == "vi" then "VI" else "EN"
btnLang.Parent = topBar
addCorner(btnLang, 6)

-- Nút Đổi Đồ Họa 3 Cấp Bậc (LOW/MED/HIGH | THẤP/VỪA/CAO) ngay cạnh [?], phím tắt PC [V]
local btnGraphics = Instance.new("TextButton")
btnGraphics.Name = "GraphicsTierBtn"
btnGraphics.AnchorPoint = Vector2.new(1, 0)
btnGraphics.Position = UDim2.new(1, -74, 0, 6)
btnGraphics.Size = UDim2.fromOffset(40, 22)
btnGraphics.BackgroundColor3 = Color3.fromRGB(42, 118, 148)
btnGraphics.Font = Enum.Font.GothamBlack
btnGraphics.TextSize = 10
btnGraphics.TextColor3 = Color3.fromRGB(238, 248, 255)
btnGraphics.Text = Locale.GraphicsShort("Medium", currentLang)
btnGraphics.Parent = topBar
addCorner(btnGraphics, 6)

-- Nút [?] mở lại Thẻ Hướng Dẫn Nhanh 3 Bước bất cứ lúc nào (cách btnGraphics 4px và nút LOA 4px)
local btnQuickGuide = Instance.new("TextButton")
btnQuickGuide.Name = "QuickGuideBtn"
btnQuickGuide.AnchorPoint = Vector2.new(1, 0)
btnQuickGuide.Position = UDim2.new(1, -48, 0, 6)
btnQuickGuide.Size = UDim2.fromOffset(22, 22)
btnQuickGuide.BackgroundColor3 = Color3.fromRGB(48, 76, 128)
btnQuickGuide.Font = Enum.Font.GothamBlack
btnQuickGuide.TextSize = 11
btnQuickGuide.TextColor3 = Color3.fromRGB(225, 242, 255)
btnQuickGuide.Text = "?"
btnQuickGuide.Parent = topBar
addCorner(btnQuickGuide, 6)

-- Nút Tắt / Mở Âm Thanh (SFX) gọn ở góc phải TopBar (dùng chữ ASCII/VN sạch, tránh ô vuông thiếu glyph trên Android)
local btnMuteSfx = Instance.new("TextButton")
btnMuteSfx.Name = "MuteSfxBtn"
btnMuteSfx.AnchorPoint = Vector2.new(1, 0)
btnMuteSfx.Position = UDim2.new(1, -8, 0, 6)
btnMuteSfx.Size = UDim2.fromOffset(36, 22)
btnMuteSfx.BackgroundColor3 = Color3.fromRGB(38, 92, 68)
btnMuteSfx.Font = Enum.Font.GothamBlack
btnMuteSfx.TextSize = 10
btnMuteSfx.TextColor3 = Color3.fromRGB(220, 255, 232)
btnMuteSfx.Text = L("ON", "LOA")
btnMuteSfx.Parent = topBar
addCorner(btnMuteSfx, 6)

type MutedSoundEntry = {
	Volume: number,
	Conn: RBXScriptConnection,
}
local audioMode = 0 -- 0 = LOA (Nhạc + Gió + SFX), 1 = SFX (Chỉ hiệu ứng), 2 = TẮT (Im lặng)
local isSfxMuted = false
local isStormAmbient = false
local bgmVolumeScale = 1.0
local sfxVolumeScale = 1.0
local reduceMotion = false
localPlayer:SetAttribute("BgmVolumeScale", bgmVolumeScale)
localPlayer:SetAttribute("SfxVolumeScale", sfxVolumeScale)
localPlayer:SetAttribute("ReduceMotion", reduceMotion)
local mutedSounds: { [Sound]: MutedSoundEntry } = {}

-- Âm thanh gió núi nền dịu nhẹ, nhạc nền BGM phiêu lưu & hiệu ứng chạm UI tái sử dụng (2D trong SoundService -> 0 Instance.new mỗi khung!)
local existingAmbientWind = SoundService:FindFirstChild("AmbientMountainWind")
if existingAmbientWind then
	existingAmbientWind:Destroy()
end
local ambientWindSound = Instance.new("Sound")
ambientWindSound.Name = "AmbientMountainWind"
ambientWindSound.SoundId = GameConfig.SOUNDS.WindGust
ambientWindSound.Looped = true
ambientWindSound.PlaybackSpeed = 0.55
ambientWindSound.Volume = 0.05
ambientWindSound.Parent = SoundService
ambientWindSound:Play()

local existingBgm = SoundService:FindFirstChild("DeliveryBackgroundMusic")
if existingBgm then
	existingBgm:Destroy()
end
local bgmSound = Instance.new("Sound")
bgmSound.Name = "DeliveryBackgroundMusic"
bgmSound.SoundId = GameConfig.SOUNDS.BackgroundMusic
bgmSound.Looped = true
bgmSound.PlaybackSpeed = 1.0
bgmSound.Volume = 0.20
bgmSound.Parent = SoundService
bgmSound:Play()

local existingUiSfx = SoundService:FindFirstChild("DeliveryUIFeedback")
if existingUiSfx then
	existingUiSfx:Destroy()
end
local uiFeedbackSound = Instance.new("Sound")
uiFeedbackSound.Name = "DeliveryUIFeedback"
uiFeedbackSound.SoundId = GameConfig.SOUNDS.CheckpointChime
uiFeedbackSound.Volume = 0.22
uiFeedbackSound.Parent = SoundService

local function playUiFeedback(pitch: number?, volume: number?)
	if isSfxMuted or sfxVolumeScale <= 0 then
		return
	end
	uiFeedbackSound.PlaybackSpeed = pitch or 1.45
	uiFeedbackSound.Volume = (volume or 0.20) * sfxVolumeScale
	uiFeedbackSound:Play()
end

local function refreshAmbientWind()
	if audioMode ~= 0 then
		ambientWindSound.Volume = 0
		bgmSound.Volume = 0
	elseif isStormAmbient then
		ambientWindSound.Volume = 0.115 * sfxVolumeScale
		ambientWindSound.PlaybackSpeed = 0.82
		bgmSound.Volume = 0.22 * bgmVolumeScale
		bgmSound.PlaybackSpeed = 1.08
	else
		ambientWindSound.Volume = 0.05 * sfxVolumeScale
		ambientWindSound.PlaybackSpeed = 0.55
		bgmSound.Volume = 0.20 * bgmVolumeScale
		bgmSound.PlaybackSpeed = 1.0
	end
end

local function muteSingleSound(snd: Sound)
	if mutedSounds[snd] then
		snd.Volume = 0
		return
	end
	local origVol = snd.Volume
	local conn = snd.Destroying:Connect(function()
		mutedSounds[snd] = nil
	end)
	mutedSounds[snd] = {
		Volume = origVol,
		Conn = conn,
	}
	snd.Volume = 0
end

Workspace.DescendantAdded:Connect(function(inst: Instance)
	if isSfxMuted and inst:IsA("Sound") then
		muteSingleSound(inst)
	end
end)

local function syncAudioButtonLabel()
	if audioMode == 0 then
		btnMuteSfx.Text = L("ON", "LOA")
		btnMuteSfx.BackgroundColor3 = Color3.fromRGB(38, 92, 68)
		btnMuteSfx.TextColor3 = Color3.fromRGB(220, 255, 232)
	elseif audioMode == 1 then
		btnMuteSfx.Text = "SFX"
		btnMuteSfx.BackgroundColor3 = Color3.fromRGB(48, 86, 138)
		btnMuteSfx.TextColor3 = Color3.fromRGB(215, 238, 255)
	else
		btnMuteSfx.Text = L("OFF", "TẮT")
		btnMuteSfx.BackgroundColor3 = Color3.fromRGB(132, 46, 52)
		btnMuteSfx.TextColor3 = Color3.fromRGB(255, 215, 215)
	end
end

btnMuteSfx.Activated:Connect(function()
	audioMode = (audioMode + 1) % 3
	isSfxMuted = (audioMode == 2)
	if audioMode == 0 then
		for snd, entry in pairs(mutedSounds) do
			entry.Conn:Disconnect()
			if snd.Parent then
				snd.Volume = entry.Volume
			end
		end
		table.clear(mutedSounds)
		playUiFeedback(1.5, 0.18)
	elseif audioMode == 1 then
		playUiFeedback(1.3, 0.16)
	else
		for _, desc in ipairs(Workspace:GetDescendants()) do
			if desc:IsA("Sound") then
				muteSingleSound(desc)
			end
		end
	end
	syncAudioButtonLabel()
	refreshAmbientWind()
end)

local crateIntegrityLbl = Instance.new("TextLabel")
crateIntegrityLbl.Position = UDim2.fromOffset(10, 36)
crateIntegrityLbl.Size = UDim2.fromOffset(156, 30)
crateIntegrityLbl.BackgroundColor3 = Color3.fromRGB(32, 38, 50)
crateIntegrityLbl.Font = Enum.Font.GothamBold
crateIntegrityLbl.TextColor3 = Color3.fromRGB(115, 240, 150)
crateIntegrityLbl.Text = L("CRATE: 100%", "THÙNG: 100%")
crateIntegrityLbl.Parent = topBar
addCorner(crateIntegrityLbl, 7)
clampAutoText(crateIntegrityLbl, 9, 12)

local crewBonusLbl = Instance.new("TextLabel")
crewBonusLbl.Position = UDim2.fromOffset(172, 36)
crewBonusLbl.Size = UDim2.fromOffset(175, 30)
crewBonusLbl.BackgroundColor3 = Color3.fromRGB(32, 38, 50)
crewBonusLbl.Font = Enum.Font.GothamBold
crewBonusLbl.TextSize = 12
crewBonusLbl.TextColor3 = Color3.fromRGB(125, 215, 255)
crewBonusLbl.Text = L("CREW: 0/4 (CP: 0M)", "KHIÊNG: 0/4 (Trạm: 0M)")
crewBonusLbl.Parent = topBar
addCorner(crewBonusLbl, 7)

local coinsHudLbl = Instance.new("TextLabel")
coinsHudLbl.Position = UDim2.fromOffset(353, 36)
coinsHudLbl.Size = UDim2.fromOffset(132, 30)
coinsHudLbl.BackgroundColor3 = Color3.fromRGB(44, 38, 24)
coinsHudLbl.Font = Enum.Font.GothamBold
coinsHudLbl.TextSize = 12
coinsHudLbl.TextColor3 = Color3.fromRGB(255, 215, 75)
coinsHudLbl.Text = L("COINS: 60", "XU: 60")
coinsHudLbl.Parent = topBar
addCorner(coinsHudLbl, 7)

-- Thanh Mini-Map 5 Chặng (0M -> 500M với 5 chốt sáng Checkpoint & con trỏ kiện hàng trượt theo thời gian thực)
local routeTrack = Instance.new("Frame")
routeTrack.Name = "RouteMiniMapTrack"
routeTrack.Position = UDim2.fromOffset(12, 74)
routeTrack.Size = UDim2.new(1, -24, 0, 10)
routeTrack.BackgroundColor3 = Color3.fromRGB(30, 36, 52)
routeTrack.BorderSizePixel = 0
routeTrack.Parent = topBar
addCorner(routeTrack, 5)

local routeFill = Instance.new("Frame")
routeFill.Name = "RouteFill"
routeFill.Size = UDim2.fromScale(0, 1)
routeFill.BackgroundColor3 = Color3.fromRGB(75, 215, 255)
routeFill.BorderSizePixel = 0
routeFill.Parent = routeTrack
addCorner(routeFill, 5)

local cpDotList: { Frame } = {}
for cpIdx = 1, 5 do
	local dot = Instance.new("Frame")
	dot.Name = "CheckpointDot_" .. tostring(cpIdx)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(cpIdx * 0.2, 0, 0.5, 0)
	dot.Size = if cpIdx == 5 then UDim2.fromOffset(12, 12) else UDim2.fromOffset(9, 9)
	dot.BackgroundColor3 = Color3.fromRGB(72, 84, 110)
	dot.BorderSizePixel = 0
	dot.ZIndex = 2
	dot.Parent = routeTrack
	addCorner(dot, 6)
	cpDotList[cpIdx] = dot
end

local cratePin = Instance.new("Frame")
cratePin.Name = "CratePinMarker"
cratePin.AnchorPoint = Vector2.new(0.5, 0.5)
cratePin.Position = UDim2.new(0, 0, 0.5, 0)
cratePin.Size = UDim2.fromOffset(13, 13)
cratePin.BackgroundColor3 = Color3.fromRGB(255, 222, 65)
cratePin.BorderSizePixel = 0
cratePin.ZIndex = 3
cratePin.Parent = routeTrack
addCorner(cratePin, 7)

-- Chấm vị trí cá nhân màu trắng-ngọc giúp thấy ngay mình đang đi trước hay tụt sau kiện hàng trên đèo 500M
local playerPin = Instance.new("Frame")
playerPin.Name = "PlayerPinMarker"
playerPin.AnchorPoint = Vector2.new(0.5, 0.5)
playerPin.Position = UDim2.new(0, 0, 0.5, 0)
playerPin.Size = UDim2.fromOffset(9, 9)
playerPin.BackgroundColor3 = Color3.fromRGB(245, 252, 255)
playerPin.BorderSizePixel = 0
playerPin.Visible = false
playerPin.ZIndex = 4
playerPin.Parent = routeTrack
addCorner(playerPin, 5)

local playerPinStroke = Instance.new("UIStroke")
playerPinStroke.Color = Color3.fromRGB(35, 220, 255)
playerPinStroke.Thickness = 1.6
playerPinStroke.Parent = playerPin

-- 1B. Khung La Bàn Mũi Tên Cảnh Báo Gió Đèo Trực Quan (Ngay dưới TopBar, tối ưu Mobile)
local windCompassFrame = Instance.new("Frame")
windCompassFrame.Name = "WindCompassAlertFrame"
windCompassFrame.AnchorPoint = Vector2.new(0.5, 0)
windCompassFrame.Position = UDim2.new(0.5, 0, 0, 104)
windCompassFrame.Size = UDim2.fromOffset(406, 40)
windCompassFrame.BackgroundColor3 = Color3.fromRGB(45, 24, 14)
windCompassFrame.BackgroundTransparency = 0.08
windCompassFrame.Visible = false
windCompassFrame.Parent = gui
addCorner(windCompassFrame, 10)

local windCompassStroke = Instance.new("UIStroke")
windCompassStroke.Color = Color3.fromRGB(255, 205, 55)
windCompassStroke.Thickness = 2.4
windCompassStroke.Parent = windCompassFrame

local windCompassLbl = Instance.new("TextLabel")
windCompassLbl.Name = "WindCompassText"
windCompassLbl.Size = UDim2.new(1, -16, 1, 0)
windCompassLbl.Position = UDim2.fromOffset(8, 0)
windCompassLbl.BackgroundTransparency = 1
windCompassLbl.Font = Enum.Font.GothamBlack
windCompassLbl.TextSize = 15
windCompassLbl.TextScaled = false
windCompassLbl.TextColor3 = Color3.fromRGB(255, 235, 110)
windCompassLbl.Text = L("<<< WIND BLOWING LEFT (2s)", "<<< GIÓ SẮP TẠT TRÁI (2s)")
windCompassLbl.Parent = windCompassFrame

-- 2. Banner Sự Kiện Hài Hước / Cảnh Báo Gió Đèo
local bannerLbl = Instance.new("TextLabel")
bannerLbl.AnchorPoint = Vector2.new(0.5, 0)
bannerLbl.Position = UDim2.new(0.5, 0, 0, 106)
bannerLbl.Size = UDim2.fromOffset(510, 38)
bannerLbl.BackgroundColor3 = Color3.fromRGB(24, 22, 32)
bannerLbl.BackgroundTransparency = 0.18
bannerLbl.Font = Enum.Font.GothamBold
bannerLbl.TextSize = 13
bannerLbl.TextWrapped = true
bannerLbl.TextColor3 = Color3.fromRGB(255, 230, 125)
bannerLbl.Text = L(
	"WELCOME TO " .. Locale.UpdateTitle("en") .. "! Redeem [UPDATE11] for +100 Coins & press [R] to hook!",
	"CHÀO MỪNG " .. Locale.UpdateTitle("vi") .. "! Nhập mã [UPDATE11] nhận +100 Xu & bấm [R] móc dây!"
)
bannerLbl.Parent = gui
addCorner(bannerLbl, 8)

local alertToken = 0
local function showBanner(msg: string, col: Color3?)
	alertToken += 1
	local cur = alertToken
	bannerLbl.Visible = true
	bannerLbl.Text = msg
	bannerLbl.TextColor3 = col or Color3.fromRGB(255, 230, 125)
	task.delay(5.2, function()
		if alertToken == cur then
			bannerLbl.Visible = false
		end
	end)
end

-- Tự ẩn lời chào mặc định sau 6.5s phòng trường hợp điện thoại tải chậm lỡ gói GameBannerAlert đầu tiên
task.delay(6.5, function()
	if alertToken == 0 then
		bannerLbl.Visible = false
	end
end)

local function syncBannerOffset()
	bannerLbl.Position = if windCompassFrame.Visible
		then UDim2.new(0.5, 0, 0, 150)
		else UDim2.new(0.5, 0, 0, 106)
end

-- 3. Cụm 4 Nút Hành Động Gọn Giữa Dưới (Rộng 396px để không chạm nút Nhảy & Cần Di Chuyển Mobile hai góc!)
local bottomRow = Instance.new("Frame")
bottomRow.AnchorPoint = Vector2.new(0.5, 1)
bottomRow.Position = UDim2.new(0.5, 0, 1, -14)
bottomRow.Size = UDim2.fromOffset(396, 44)
bottomRow.BackgroundTransparency = 1
bottomRow.Parent = gui

local function makeBtn(idx: number, title: string, bg: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Position = UDim2.new((idx - 1) * 0.25, 3, 0, 0)
	b.Size = UDim2.new(0.25, -6, 1, 0)
	b.BackgroundColor3 = bg
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.TextWrapped = true
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Text = title
	b.Parent = bottomRow
	addCorner(b, 9)
	return b
end

local btnRope = makeBtn(1, L("HOOK ROPE [R]", "MÓC DÂY [R]"), Color3.fromRGB(215, 140, 35))
local btnJetpack = makeBtn(2, L("JETPACK [Q]", "PHẢN LỰC [Q]"), Color3.fromRGB(45, 140, 195))
local btnTroll = makeBtn(3, L("SHOVE (1) [G]", "ĐẨY BẠN (1) [G]"), Color3.fromRGB(145, 55, 195))
local btnShop = makeBtn(4, L("SHOP", "CỬA HÀNG"), Color3.fromRGB(50, 145, 90))

-- 3B. Thanh Tiện Ích & Hô Hiệu Co-op 1 Chạm (Rộng 396px khớp cụm đáy, an toàn tuyệt đối cho cảm ứng Mobile!)
local utilityRow = Instance.new("Frame")
utilityRow.Name = "UtilityPillRow"
utilityRow.AnchorPoint = Vector2.new(0.5, 1)
utilityRow.Position = UDim2.new(0.5, 0, 1, -64)
utilityRow.Size = UDim2.fromOffset(396, 28)
utilityRow.BackgroundTransparency = 1
utilityRow.Parent = gui

local btnQuests = Instance.new("TextButton")
btnQuests.Name = "DailyQuestsBtn"
btnQuests.Position = UDim2.fromOffset(0, 0)
btnQuests.Size = UDim2.fromOffset(102, 28)
btnQuests.BackgroundColor3 = Color3.fromRGB(36, 98, 145)
btnQuests.Font = Enum.Font.GothamBold
btnQuests.TextSize = 10
btnQuests.TextColor3 = Color3.fromRGB(255, 255, 255)
btnQuests.Text = L("QUESTS (0/3)", "NHIỆM VỤ (0/3)")
btnQuests.Parent = utilityRow
addCorner(btnQuests, 8)

local btnInvite = Instance.new("TextButton")
btnInvite.Name = "InviteFriendBtn"
btnInvite.Position = UDim2.fromOffset(106, 0)
btnInvite.Size = UDim2.fromOffset(84, 28)
btnInvite.BackgroundColor3 = Color3.fromRGB(62, 118, 205)
btnInvite.Font = Enum.Font.GothamBold
btnInvite.TextSize = 10
btnInvite.TextColor3 = Color3.fromRGB(255, 255, 255)
btnInvite.Text = L("INVITE +25%", "MỜI +25%")
btnInvite.Parent = utilityRow
addCorner(btnInvite, 8)

local calloutButtons: { [string]: TextButton } = {}
local calloutBgColors: { [string]: Color3 } = {
	Callout_Go = Color3.fromRGB(30, 138, 82),
	Callout_Stop = Color3.fromRGB(178, 128, 24),
	Callout_Help = Color3.fromRGB(185, 52, 68),
}
for cIdx, cId in ipairs(GameConfig.CALLOUT_ORDER) do
	local cSpec = GameConfig.CALLOUTS[cId]
	if cSpec then
		local cbBtn = Instance.new("TextButton")
		cbBtn.Name = "CalloutBtn_" .. cId
		cbBtn.Position = UDim2.fromOffset(196 + (cIdx - 1) * 68, 0)
		cbBtn.Size = UDim2.fromOffset(64, 28)
		cbBtn.BackgroundColor3 = calloutBgColors[cId] or Color3.fromRGB(58, 72, 96)
		cbBtn.Font = Enum.Font.GothamBlack
		cbBtn.TextSize = 10
		cbBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		cbBtn.Text = Locale.CalloutButton(cId, currentLang)
		cbBtn.Parent = utilityRow
		addCorner(cbBtn, 8)
		calloutButtons[cId] = cbBtn
	end
end

-- 4. Bảng Shop F2P Xu Giao Hàng, Skin Dây, Giftcode & Gói VIP Robux (ZIndex = 8 tránh bị chốt Mini-Map topBar đè trên Mobile!)
local shopModal = Instance.new("Frame")
shopModal.AnchorPoint = Vector2.new(0.5, 0.5)
shopModal.Position = UDim2.new(0.5, 0, 0.5, 8)
shopModal.Size = UDim2.fromOffset(445, 304)
shopModal.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
shopModal.Visible = false
shopModal.ZIndex = 8
shopModal.Parent = gui
addCorner(shopModal, 14)

local modalStroke = Instance.new("UIStroke")
modalStroke.Color = Color3.fromRGB(245, 185, 65)
modalStroke.Thickness = 1.5
modalStroke.Parent = shopModal

local shopTitle = Instance.new("TextLabel")
shopTitle.Position = UDim2.fromOffset(14, 0)
shopTitle.Size = UDim2.new(1, -56, 0, 36)
shopTitle.BackgroundTransparency = 1
shopTitle.Font = Enum.Font.GothamBold
shopTitle.TextSize = 14
shopTitle.TextXAlignment = Enum.TextXAlignment.Left
shopTitle.TextColor3 = Color3.fromRGB(255, 220, 105)
shopTitle.Text = L("CARRIER SHOP  |  Balance: 60 Coins", "CỬA HÀNG SHIPPER  |  Số dư: 60 Xu")
shopTitle.ZIndex = 9
shopTitle.Parent = shopModal

local closeBtn = Instance.new("TextButton")
closeBtn.AnchorPoint = Vector2.new(1, 0)
closeBtn.Position = UDim2.new(1, -8, 0, 6)
closeBtn.Size = UDim2.fromOffset(30, 26)
closeBtn.BackgroundColor3 = Color3.fromRGB(185, 55, 55)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 14
closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeBtn.Text = "X"
closeBtn.ZIndex = 9
closeBtn.Parent = shopModal
addCorner(closeBtn, 7)

-- Ô Nhập Giftcode Cộng Đồng ngay trên đầu Cửa Hàng Shipper
local giftcodeRow = Instance.new("Frame")
giftcodeRow.Name = "GiftcodeRow"
giftcodeRow.Position = UDim2.fromOffset(12, 38)
giftcodeRow.Size = UDim2.new(1, -24, 0, 32)
giftcodeRow.BackgroundTransparency = 1
giftcodeRow.ZIndex = 9
giftcodeRow.Parent = shopModal

local codeBox = Instance.new("TextBox")
codeBox.Name = "GiftcodeInput"
codeBox.Position = UDim2.fromOffset(0, 0)
codeBox.Size = UDim2.new(1, -104, 1, 0)
codeBox.BackgroundColor3 = Color3.fromRGB(28, 34, 46)
codeBox.Font = Enum.Font.GothamBold
codeBox.TextSize = 12
codeBox.TextColor3 = Color3.fromRGB(255, 245, 210)
codeBox.PlaceholderColor3 = Color3.fromRGB(145, 160, 185)
codeBox.PlaceholderText = L("Enter Giftcode (e.g. UPDATE11, SHIPPER500)...", "Nhập Giftcode (VD: UPDATE11, SHIPPER500)...")
codeBox.Text = ""
codeBox.ClearTextOnFocus = false
codeBox.ZIndex = 10
codeBox.Parent = giftcodeRow
addCorner(codeBox, 8)

local codeBoxStroke = Instance.new("UIStroke")
codeBoxStroke.Color = Color3.fromRGB(80, 125, 175)
codeBoxStroke.Thickness = 1.2
codeBoxStroke.Parent = codeBox

local redeemBtn = Instance.new("TextButton")
redeemBtn.Name = "RedeemGiftcodeBtn"
redeemBtn.AnchorPoint = Vector2.new(1, 0)
redeemBtn.Position = UDim2.new(1, 0, 0, 0)
redeemBtn.Size = UDim2.fromOffset(96, 32)
redeemBtn.BackgroundColor3 = Color3.fromRGB(40, 165, 98)
redeemBtn.Font = Enum.Font.GothamBlack
redeemBtn.TextSize = 12
redeemBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
redeemBtn.Text = L("REDEEM", "NHẬN QUÀ")
redeemBtn.ZIndex = 10
redeemBtn.Parent = giftcodeRow
addCorner(redeemBtn, 8)

local function submitGiftcode()
	local raw = codeBox.Text
	if raw ~= "" then
		RemotesInit.GetEvent("RedeemCodeRequest"):FireServer(raw)
		codeBox.Text = ""
	end
end

redeemBtn.Activated:Connect(submitGiftcode)
codeBox.FocusLost:Connect(function(enterPressed: boolean)
	if enterPressed then
		submitGiftcode()
	end
end)
closeBtn.Activated:Connect(function()
	codeBox:ReleaseFocus()
	shopModal.Visible = false
end)

local scroll = Instance.new("ScrollingFrame")
scroll.Position = UDim2.fromOffset(12, 78)
scroll.Size = UDim2.new(1, -24, 1, -88)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 5
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.CanvasSize = UDim2.fromOffset(0, 0)
scroll.ZIndex = 9
scroll.Parent = shopModal

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 6)
listLayout.Parent = scroll

local scrollPad = Instance.new("UIPadding")
scrollPad.PaddingBottom = UDim.new(0, 8)
scrollPad.Parent = scroll

local function addSectionHeader(title: string): TextLabel
	local h = Instance.new("TextLabel")
	h.Size = UDim2.new(1, -8, 0, 22)
	h.BackgroundTransparency = 1
	h.Font = Enum.Font.GothamBlack
	h.TextSize = 11
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.TextColor3 = Color3.fromRGB(165, 200, 235)
	h.Text = title
	h.ZIndex = 9
	h.Parent = scroll
	return h
end

local function addRow(txt: string, bg: Color3, cb: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -8, 0, 35)
	b.BackgroundColor3 = bg
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextWrapped = true
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Text = txt
	b.ZIndex = 10
	b.Parent = scroll
	addCorner(b, 8)
	b.Activated:Connect(function()
		cb()
	end)
	return b
end

local secUpgradesHdr = addSectionHeader("")

local rowGloves = addRow("", Color3.fromRGB(45, 115, 130), function()
	playUiFeedback(1.6, 0.18)
	RemotesInit.GetEvent("BuyUpgradeRequest"):FireServer("MagnetGloves")
end)

local rowBoots = addRow("", Color3.fromRGB(65, 120, 75), function()
	playUiFeedback(1.6, 0.18)
	RemotesInit.GetEvent("BuyUpgradeRequest"):FireServer("SpikedBoots")
end)

local rowBubble = addRow("", Color3.fromRGB(95, 95, 145), function()
	playUiFeedback(1.55, 0.18)
	RemotesInit.GetEvent("BuyUpgradeRequest"):FireServer("BubbleWrapPatch")
end)

local rowLuckyCharm = addRow("", Color3.fromRGB(165, 118, 32), function()
	playUiFeedback(1.65, 0.20)
	RemotesInit.GetEvent("BuyUpgradeRequest"):FireServer("LuckyCharm")
end)

local secRopeSkinsHdr = addSectionHeader("")

local shopPreviewCams: { { Cam: Camera, Dist: number, Height: number, Phase: number } } = {}

local function addPreviewRow(
	bg: Color3,
	buildModelFn: (WorldModel) -> (),
	phase: number,
	cb: () -> ()
): (TextButton, TextLabel)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -8, 0, 46)
	b.BackgroundColor3 = bg
	b.Text = ""
	b.AutoButtonColor = true
	b.ZIndex = 10
	b.Parent = scroll
	addCorner(b, 8)

	local vp = Instance.new("ViewportFrame")
	vp.Position = UDim2.fromOffset(5, 4)
	vp.Size = UDim2.fromOffset(44, 38)
	vp.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(185, 200, 225)
	vp.LightColor = Color3.fromRGB(255, 250, 240)
	vp.LightDirection = Vector3.new(-1, -1.2, -1)
	vp.ZIndex = 11
	vp.Parent = b
	addCorner(vp, 6)

	local wm = Instance.new("WorldModel")
	wm.Parent = vp
	buildModelFn(wm)

	local cam = Instance.new("Camera")
	cam.FieldOfView = 42
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 1.4, 4.2), Vector3.zero)
	cam.Parent = vp
	vp.CurrentCamera = cam
	table.insert(shopPreviewCams, { Cam = cam, Dist = 4.2, Height = 1.35, Phase = phase })

	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.fromOffset(55, 2)
	lbl.Size = UDim2.new(1, -63, 1, -4)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	lbl.TextWrapped = true
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.Text = ""
	lbl.ZIndex = 11
	lbl.Parent = b

	b.Activated:Connect(function()
		cb()
	end)
	return b, lbl
end

local ropeSkinButtons: { [string]: TextButton } = {}
local ropeSkinLabels: { [string]: TextLabel } = {}
local ropeSkinBgColors: { [string]: Color3 } = {
	Default = Color3.fromRGB(115, 86, 52),
	ElectricCyan = Color3.fromRGB(22, 122, 155),
	MagmaOrange = Color3.fromRGB(172, 74, 24),
	NeonEmerald = Color3.fromRGB(24, 132, 78),
	GoldenVIP = Color3.fromRGB(172, 132, 26),
}

for rIdx, skinId in ipairs(GameConfig.ROPE_SKIN_ORDER) do
	local skinSpec = GameConfig.ROPE_SKINS[skinId]
	if skinSpec then
		local targetSkinId = skinId
		local btn, lbl = addPreviewRow(ropeSkinBgColors[skinId] or Color3.fromRGB(65, 85, 110), function(wm: WorldModel)
			local cratePart = Instance.new("Part")
			cratePart.Size = Vector3.new(1.35, 1.15, 1.35)
			cratePart.Anchored = true
			cratePart.Material = Enum.Material.WoodPlanks
			cratePart.Color = Color3.fromRGB(218, 174, 92)
			cratePart.CFrame = CFrame.new(-0.35, -0.1, 0)
			cratePart.Parent = wm

			local ropeMat = if skinSpec.LightEmission > 0 then Enum.Material.Neon else Enum.Material.Fabric
			local seg1 = Instance.new("Part")
			seg1.Shape = Enum.PartType.Cylinder
			seg1.Size = Vector3.new(1.5, 0.24, 0.24)
			seg1.Anchored = true
			seg1.Material = ropeMat
			seg1.Color = skinSpec.ColorStart
			seg1.CFrame = CFrame.new(0.55, 0.22, 0.35) * CFrame.Angles(0, math.rad(-18), math.rad(14))
			seg1.Parent = wm

			local seg2 = Instance.new("Part")
			seg2.Shape = Enum.PartType.Cylinder
			seg2.Size = Vector3.new(1.5, 0.24, 0.24)
			seg2.Anchored = true
			seg2.Material = ropeMat
			seg2.Color = skinSpec.ColorEnd
			seg2.CFrame = CFrame.new(0.55, -0.34, -0.35) * CFrame.Angles(0, math.rad(18), math.rad(-12))
			seg2.Parent = wm
		end, rIdx * 0.7, function()
			playUiFeedback(1.6, 0.18)
			RemotesInit.GetEvent("RopeSkinRequest"):FireServer(targetSkinId)
		end)
		ropeSkinButtons[skinId] = btn
		ropeSkinLabels[skinId] = lbl
	end
end

local secTrailsHdr = addSectionHeader("")

local trailButtons: { [string]: TextButton } = {}
local trailLabels: { [string]: TextLabel } = {}
local trailBgColors: { [string]: Color3 } = {
	None = Color3.fromRGB(66, 76, 94),
	CloudMist = Color3.fromRGB(64, 118, 156),
	CyberBolt = Color3.fromRGB(32, 114, 175),
	SolarFlame = Color3.fromRGB(178, 84, 28),
	GalaxyStar = Color3.fromRGB(118, 56, 172),
	RainbowSummit = Color3.fromRGB(165, 58, 126),
}

for tIdx, trailId in ipairs(GameConfig.CARRIER_TRAIL_ORDER) do
	local tSpec = GameConfig.CARRIER_TRAILS[trailId]
	if tSpec then
		local targetTrailId = trailId
		local btn, lbl = addPreviewRow(trailBgColors[trailId] or Color3.fromRGB(72, 86, 118), function(wm: WorldModel)
			local isNone = (trailId == "None")
			local mat = if isNone then Enum.Material.SmoothPlastic else Enum.Material.Neon
			local cols = { tSpec.ColorStart, tSpec.ColorMid or tSpec.ColorStart, tSpec.ColorEnd }
			for idx = 1, 3 do
				local bar = Instance.new("Part")
				bar.Size = Vector3.new(2.2 - (idx - 1) * 0.35, 0.24, 0.42)
				bar.Anchored = true
				bar.Material = mat
				bar.Color = cols[idx]
				bar.Transparency = if isNone then 0.45 else (idx - 1) * 0.14
				bar.CFrame = CFrame.new((idx - 2) * 0.25, (2 - idx) * 0.42, (idx - 2) * 0.35) * CFrame.Angles(0, math.rad(16), 0)
				bar.Parent = wm
			end
		end, tIdx * 0.9, function()
			playUiFeedback(1.68, 0.20)
			RemotesInit.GetEvent("RopeSkinRequest"):FireServer("Trail:" .. targetTrailId)
		end)
		trailButtons[trailId] = btn
		trailLabels[trailId] = lbl
	end
end

local secRobuxHdr = addSectionHeader("")

local rowTrollPack = addRow("", Color3.fromRGB(150, 55, 195), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Product", "TrollBananaPack")
end)

local rowShieldPack = addRow("", Color3.fromRGB(45, 145, 165), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Product", "InstantCrateShield")
end)

local rowHeliPack = addRow("", Color3.fromRGB(195, 125, 35), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Product", "HelicopterSkipStage")
end)

local rowJetpack = addRow("", Color3.fromRGB(45, 120, 195), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Gamepass", "JetpackSavePass")
end)

local rowVIP = addRow("", Color3.fromRGB(185, 140, 30), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Gamepass", "GoldenRopeVIP")
end)

local rowHelmet = addRow("", Color3.fromRGB(115, 75, 65), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Gamepass", "HeavyHelmetPass")
end)

-- 4B. Bảng Tổng Kết Hợp Đồng Đỉnh Đèo 500M (Delivery Summary Card trong 10s nghỉ chuyển chuyến)
local summaryCard = Instance.new("Frame")
summaryCard.Name = "DeliverySummaryCard"
summaryCard.AnchorPoint = Vector2.new(0.5, 0.5)
summaryCard.Position = UDim2.fromScale(0.5, 0.48)
summaryCard.Size = UDim2.fromOffset(432, 266)
summaryCard.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
summaryCard.BackgroundTransparency = 0.05
summaryCard.Visible = false
summaryCard.ZIndex = 10
summaryCard.Parent = gui
addCorner(summaryCard, 16)

local summaryStroke = Instance.new("UIStroke")
summaryStroke.Color = Color3.fromRGB(255, 215, 70)
summaryStroke.Thickness = 2.4
summaryStroke.Parent = summaryCard

local summaryHeader = Instance.new("TextLabel")
summaryHeader.Position = UDim2.fromOffset(14, 10)
summaryHeader.Size = UDim2.new(1, -54, 0, 32)
summaryHeader.BackgroundTransparency = 1
summaryHeader.Font = Enum.Font.GothamBlack
summaryHeader.TextSize = 17
summaryHeader.TextXAlignment = Enum.TextXAlignment.Left
summaryHeader.TextColor3 = Color3.fromRGB(100, 248, 150)
summaryHeader.Text = L("500M SUMMIT DELIVERY COMPLETE!", "HỢP ĐỒNG ĐỈNH ĐÈO 500M HOÀN TẤT!")
summaryHeader.ZIndex = 11
summaryHeader.Parent = summaryCard

local summaryCloseBtn = Instance.new("TextButton")
summaryCloseBtn.AnchorPoint = Vector2.new(1, 0)
summaryCloseBtn.Position = UDim2.new(1, -10, 0, 10)
summaryCloseBtn.Size = UDim2.fromOffset(28, 26)
summaryCloseBtn.BackgroundColor3 = Color3.fromRGB(70, 82, 105)
summaryCloseBtn.Font = Enum.Font.GothamBold
summaryCloseBtn.TextSize = 13
summaryCloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
summaryCloseBtn.Text = "X"
summaryCloseBtn.ZIndex = 11
summaryCloseBtn.Parent = summaryCard
addCorner(summaryCloseBtn, 7)
summaryCloseBtn.Activated:Connect(function()
	summaryCard.Visible = false
end)

local summaryCargoLbl = Instance.new("TextLabel")
summaryCargoLbl.Position = UDim2.fromOffset(14, 46)
summaryCargoLbl.Size = UDim2.new(1, -28, 0, 34)
summaryCargoLbl.BackgroundColor3 = Color3.fromRGB(28, 36, 52)
summaryCargoLbl.Font = Enum.Font.GothamBold
summaryCargoLbl.TextColor3 = Color3.fromRGB(255, 232, 125)
summaryCargoLbl.Text = L("Delivered: Volatile Nitro Crate", "Kiện hàng đã giao: Thùng Nitro Dễ Nổ")
summaryCargoLbl.ZIndex = 11
summaryCargoLbl.Parent = summaryCard
addCorner(summaryCargoLbl, 9)
clampAutoText(summaryCargoLbl, 10, 14)

local summaryCoopLbl = Instance.new("TextLabel")
summaryCoopLbl.Position = UDim2.fromOffset(14, 88)
summaryCoopLbl.Size = UDim2.new(0.5, -18, 0, 52)
summaryCoopLbl.BackgroundColor3 = Color3.fromRGB(24, 44, 62)
summaryCoopLbl.Font = Enum.Font.GothamBold
summaryCoopLbl.TextWrapped = true
summaryCoopLbl.TextColor3 = Color3.fromRGB(125, 230, 255)
summaryCoopLbl.Text = L("Crew: 1/4 | Co-op x1.00\nTime: 00:00.0", "Móc dây: 1/4 | Co-op x1.00\nThời gian: 00:00.0")
summaryCoopLbl.ZIndex = 11
summaryCoopLbl.Parent = summaryCard
addCorner(summaryCoopLbl, 9)
clampAutoText(summaryCoopLbl, 9, 13)

local summaryRewardLbl = Instance.new("TextLabel")
summaryRewardLbl.Position = UDim2.new(0.5, 4, 0, 88)
summaryRewardLbl.Size = UDim2.new(0.5, -18, 0, 52)
summaryRewardLbl.BackgroundColor3 = Color3.fromRGB(54, 44, 20)
summaryRewardLbl.Font = Enum.Font.GothamBlack
summaryRewardLbl.TextWrapped = true
summaryRewardLbl.TextColor3 = Color3.fromRGB(255, 220, 75)
summaryRewardLbl.Text = L("TOTAL REWARD\n+145 Delivery Coins", "TỔNG THƯỞNG\n+145 Xu Giao Hàng")
summaryRewardLbl.ZIndex = 11
summaryRewardLbl.Parent = summaryCard
addCorner(summaryRewardLbl, 9)
clampAutoText(summaryRewardLbl, 10, 14)

local summaryCrewBox = Instance.new("TextLabel")
summaryCrewBox.Position = UDim2.fromOffset(14, 148)
summaryCrewBox.Size = UDim2.new(1, -28, 0, 72)
summaryCrewBox.BackgroundColor3 = Color3.fromRGB(24, 30, 44)
summaryCrewBox.Font = Enum.Font.GothamBold
summaryCrewBox.TextSize = 12
summaryCrewBox.TextWrapped = true
summaryCrewBox.TextColor3 = Color3.fromRGB(220, 236, 255)
summaryCrewBox.Text = L("SQUAD CONTRIBUTORS:\n—", "THÀNH VIÊN GÓP CÔNG:\n—")
summaryCrewBox.ZIndex = 11
summaryCrewBox.Parent = summaryCard
addCorner(summaryCrewBox, 9)

local summaryFooterLbl = Instance.new("TextLabel")
summaryFooterLbl.Position = UDim2.fromOffset(14, 228)
summaryFooterLbl.Size = UDim2.new(1, -28, 0, 28)
summaryFooterLbl.BackgroundTransparency = 1
summaryFooterLbl.Font = Enum.Font.GothamBold
summaryFooterLbl.TextSize = 12
summaryFooterLbl.TextColor3 = Color3.fromRGB(165, 225, 255)
summaryFooterLbl.Text = L("Preparing next cargo at 0M Depot (10s)...", "Đang chuẩn bị kiện hàng mới tại Trạm 0M (10s)...")
summaryFooterLbl.ZIndex = 11
summaryFooterLbl.Parent = summaryCard

-- 4C. Bảng Nhiệm Vụ Hàng Ngày & Thành Tích Huy Hiệu (ScrollingFrame gọn cho Mobile)
local questModal = Instance.new("Frame")
questModal.Name = "DailyQuestsModal"
questModal.AnchorPoint = Vector2.new(0.5, 0.5)
questModal.Position = UDim2.new(0.5, 0, 0.5, 8)
questModal.Size = UDim2.fromOffset(442, 304)
questModal.BackgroundColor3 = Color3.fromRGB(18, 24, 36)
questModal.Visible = false
questModal.ZIndex = 8
questModal.Parent = gui
addCorner(questModal, 14)

local questStroke = Instance.new("UIStroke")
questStroke.Color = Color3.fromRGB(95, 220, 255)
questStroke.Thickness = 1.6
questStroke.Parent = questModal

local questTitle = Instance.new("TextLabel")
questTitle.Position = UDim2.fromOffset(14, 0)
questTitle.Size = UDim2.new(1, -56, 0, 38)
questTitle.BackgroundTransparency = 1
questTitle.Font = Enum.Font.GothamBlack
questTitle.TextSize = 14
questTitle.TextXAlignment = Enum.TextXAlignment.Left
questTitle.TextColor3 = Color3.fromRGB(125, 232, 255)
questTitle.Text = L("DAILY QUESTS, LOGIN & ACHIEVEMENTS", "NHIỆM VỤ NGÀY & THÀNH TÍCH HUY HIỆU")
questTitle.ZIndex = 9
questTitle.Parent = questModal

local questCloseBtn = Instance.new("TextButton")
questCloseBtn.AnchorPoint = Vector2.new(1, 0)
questCloseBtn.Position = UDim2.new(1, -8, 0, 6)
questCloseBtn.Size = UDim2.fromOffset(30, 26)
questCloseBtn.BackgroundColor3 = Color3.fromRGB(185, 55, 55)
questCloseBtn.Font = Enum.Font.GothamBold
questCloseBtn.TextSize = 14
questCloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
questCloseBtn.Text = "X"
questCloseBtn.ZIndex = 9
questCloseBtn.Parent = questModal
addCorner(questCloseBtn, 7)
questCloseBtn.Activated:Connect(function()
	questModal.Visible = false
end)

local questScroll = Instance.new("ScrollingFrame")
questScroll.Position = UDim2.fromOffset(12, 42)
questScroll.Size = UDim2.new(1, -24, 1, -52)
questScroll.BackgroundTransparency = 1
questScroll.BorderSizePixel = 0
questScroll.ScrollBarThickness = 5
questScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
questScroll.CanvasSize = UDim2.fromOffset(0, 0)
questScroll.ZIndex = 9
questScroll.Parent = questModal

local questLayout = Instance.new("UIListLayout")
questLayout.Padding = UDim.new(0, 6)
questLayout.Parent = questScroll

local questScrollPad = Instance.new("UIPadding")
questScrollPad.PaddingBottom = UDim.new(0, 8)
questScrollPad.Parent = questScroll

local function addQuestSectionLabel(txt: string, col: Color3): TextLabel
	local h = Instance.new("TextLabel")
	h.Size = UDim2.new(1, -8, 0, 22)
	h.BackgroundTransparency = 1
	h.Font = Enum.Font.GothamBlack
	h.TextSize = 11
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.TextTruncate = Enum.TextTruncate.AtEnd
	h.TextColor3 = col
	h.Text = txt
	h.ZIndex = 9
	h.Parent = questScroll
	return h
end

local qSecLoginHdr = addQuestSectionLabel("", Color3.fromRGB(255, 222, 85))

local loginCard = Instance.new("Frame")
loginCard.Name = "DailyLoginCard"
loginCard.Size = UDim2.new(1, -8, 0, 102)
loginCard.BackgroundColor3 = Color3.fromRGB(26, 32, 48)
loginCard.ZIndex = 9
loginCard.Parent = questScroll
addCorner(loginCard, 10)

local loginHeaderLbl = Instance.new("TextLabel")
loginHeaderLbl.Position = UDim2.fromOffset(10, 6)
loginHeaderLbl.Size = UDim2.new(1, -124, 0, 24)
loginHeaderLbl.BackgroundTransparency = 1
loginHeaderLbl.Font = Enum.Font.GothamBold
loginHeaderLbl.TextSize = 12
loginHeaderLbl.TextXAlignment = Enum.TextXAlignment.Left
loginHeaderLbl.TextColor3 = Color3.fromRGB(255, 232, 130)
loginHeaderLbl.Text = L("Daily login streak: 0 / 7 days", "Điểm danh liên tiếp: 0 / 7 ngày")
loginHeaderLbl.ZIndex = 10
loginHeaderLbl.Parent = loginCard

local loginClaimBtn = Instance.new("TextButton")
loginClaimBtn.Name = "DailyLoginClaimBtn"
loginClaimBtn.AnchorPoint = Vector2.new(1, 0)
loginClaimBtn.Position = UDim2.new(1, -8, 0, 5)
loginClaimBtn.Size = UDim2.fromOffset(106, 28)
loginClaimBtn.BackgroundColor3 = Color3.fromRGB(42, 178, 96)
loginClaimBtn.Font = Enum.Font.GothamBlack
loginClaimBtn.TextSize = 11
loginClaimBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
loginClaimBtn.Text = L("CLAIM DAY 1", "NHẬN NGÀY 1")
loginClaimBtn.ZIndex = 10
loginClaimBtn.Parent = loginCard
addCorner(loginClaimBtn, 8)
loginClaimBtn.Activated:Connect(function()
	RemotesInit.GetEvent("QuestClaimRequest"):FireServer("DailyLogin")
end)

local loginDaysRow = Instance.new("Frame")
loginDaysRow.Position = UDim2.fromOffset(8, 38)
loginDaysRow.Size = UDim2.new(1, -16, 0, 56)
loginDaysRow.BackgroundTransparency = 1
loginDaysRow.ZIndex = 10
loginDaysRow.Parent = loginCard

type LoginDayTileUI = {
	Box: Frame,
	Stroke: UIStroke,
	DayLbl: TextLabel,
	RewardLbl: TextLabel,
}
local loginDayTiles: { LoginDayTileUI } = {}
local totalLoginDays = math.max(1, #GameConfig.DAILY_LOGIN_REWARDS)

for dIdx, dSpec in ipairs(GameConfig.DAILY_LOGIN_REWARDS) do
	local box = Instance.new("Frame")
	box.Name = "LoginDay_" .. tostring(dIdx)
	box.Position = UDim2.new((dIdx - 1) / totalLoginDays, 2, 0, 0)
	box.Size = UDim2.new(1 / totalLoginDays, -4, 1, 0)
	box.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
	box.ZIndex = 10
	box.Parent = loginDaysRow
	addCorner(box, 7)

	local tileStroke = Instance.new("UIStroke")
	tileStroke.Color = Color3.fromRGB(65, 78, 102)
	tileStroke.Thickness = 1.2
	tileStroke.Parent = box

	local dLbl = Instance.new("TextLabel")
	dLbl.Position = UDim2.fromOffset(2, 4)
	dLbl.Size = UDim2.new(1, -4, 0, 18)
	dLbl.BackgroundTransparency = 1
	dLbl.Font = Enum.Font.GothamBlack
	dLbl.TextSize = 10
	dLbl.TextColor3 = Color3.fromRGB(185, 210, 240)
	dLbl.Text = L("D", "N") .. tostring(dSpec.Day)
	dLbl.ZIndex = 11
	dLbl.Parent = box

	local rLbl = Instance.new("TextLabel")
	rLbl.Position = UDim2.fromOffset(2, 24)
	rLbl.Size = UDim2.new(1, -4, 0, 26)
	rLbl.BackgroundTransparency = 1
	rLbl.Font = Enum.Font.GothamBold
	rLbl.TextColor3 = Color3.fromRGB(255, 230, 120)
	rLbl.Text = dSpec.ShortLabel
	rLbl.ZIndex = 11
	rLbl.Parent = box
	clampAutoText(rLbl, 8, 10)

	loginDayTiles[dIdx] = {
		Box = box,
		Stroke = tileStroke,
		DayLbl = dLbl,
		RewardLbl = rLbl,
	}
end

local qSecDailyHdr = addQuestSectionLabel("", Color3.fromRGB(135, 220, 255))

type QuestRowUI = {
	TitleLbl: TextLabel,
	ProgressLbl: TextLabel,
	ClaimBtn: TextButton,
}
local questRowUIs: { [string]: QuestRowUI } = {}

for _, qId in ipairs(GameConfig.DAILY_QUEST_ORDER) do
	local qSpec = GameConfig.DAILY_QUESTS[qId]
	if qSpec then
		local card = Instance.new("Frame")
		card.Name = "QuestRow_" .. qId
		card.Size = UDim2.new(1, -8, 0, 62)
		card.BackgroundColor3 = Color3.fromRGB(26, 34, 48)
		card.ZIndex = 9
		card.Parent = questScroll
		addCorner(card, 10)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(10, 6)
		titleLbl.Size = UDim2.new(1, -124, 0, 24)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.GothamBold
		titleLbl.TextSize = 13
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = Color3.fromRGB(240, 246, 255)
		titleLbl.Text = qSpec.Title
		titleLbl.ZIndex = 10
		titleLbl.Parent = card

		local progLbl = Instance.new("TextLabel")
		progLbl.Position = UDim2.fromOffset(10, 32)
		progLbl.Size = UDim2.new(1, -124, 0, 22)
		progLbl.BackgroundTransparency = 1
		progLbl.Font = Enum.Font.GothamBold
		progLbl.TextSize = 11
		progLbl.TextXAlignment = Enum.TextXAlignment.Left
		progLbl.TextColor3 = Color3.fromRGB(145, 215, 255)
		progLbl.Text = string.format(
			L("Progress: 0 / %d %s  |  Reward: +%d Coins", "Tiến độ: 0 / %d %s  |  Thưởng: +%d Xu"),
			qSpec.Target,
			Locale.QuestUnit(qId, currentLang),
			qSpec.RewardCoins
		)
		progLbl.ZIndex = 10
		progLbl.Parent = card

		local claimBtn = Instance.new("TextButton")
		claimBtn.AnchorPoint = Vector2.new(1, 0.5)
		claimBtn.Position = UDim2.new(1, -8, 0.5, 0)
		claimBtn.Size = UDim2.fromOffset(102, 38)
		claimBtn.BackgroundColor3 = Color3.fromRGB(58, 68, 86)
		claimBtn.Font = Enum.Font.GothamBlack
		claimBtn.TextSize = 11
		claimBtn.TextWrapped = true
		claimBtn.TextColor3 = Color3.fromRGB(220, 230, 245)
		claimBtn.Text = L("IN PROGRESS", "ĐANG LÀM")
		claimBtn.ZIndex = 10
		claimBtn.Parent = card
		addCorner(claimBtn, 8)

		local targetQuestId = qId
		claimBtn.Activated:Connect(function()
			RemotesInit.GetEvent("QuestClaimRequest"):FireServer(targetQuestId)
		end)

		questRowUIs[qId] = {
			TitleLbl = titleLbl,
			ProgressLbl = progLbl,
			ClaimBtn = claimBtn,
		}
	end
end

local qSecAchHdr = addQuestSectionLabel("", Color3.fromRGB(255, 220, 95))

type AchievementRowUI = {
	TitleLbl: TextLabel,
	DescLbl: TextLabel,
	StatusLbl: TextLabel,
}
local achievementRowUIs: { [string]: AchievementRowUI } = {}

for _, achId in ipairs(GameConfig.ACHIEVEMENT_ORDER) do
	local aSpec = GameConfig.ACHIEVEMENTS[achId]
	if aSpec then
		local card = Instance.new("Frame")
		card.Name = "AchievementRow_" .. achId
		card.Size = UDim2.new(1, -8, 0, 56)
		card.BackgroundColor3 = Color3.fromRGB(28, 30, 42)
		card.ZIndex = 9
		card.Parent = questScroll
		addCorner(card, 10)

		local aTitle = Instance.new("TextLabel")
		aTitle.Position = UDim2.fromOffset(10, 5)
		aTitle.Size = UDim2.new(1, -112, 0, 22)
		aTitle.BackgroundTransparency = 1
		aTitle.Font = Enum.Font.GothamBold
		aTitle.TextSize = 12
		aTitle.TextXAlignment = Enum.TextXAlignment.Left
		aTitle.TextTruncate = Enum.TextTruncate.AtEnd
		aTitle.TextColor3 = Color3.fromRGB(255, 232, 130)
		aTitle.Text = aSpec.Title
		aTitle.ZIndex = 10
		aTitle.Parent = card

		local aDesc = Instance.new("TextLabel")
		aDesc.Position = UDim2.fromOffset(10, 28)
		aDesc.Size = UDim2.new(1, -112, 0, 22)
		aDesc.BackgroundTransparency = 1
		aDesc.Font = Enum.Font.GothamMedium
		aDesc.TextXAlignment = Enum.TextXAlignment.Left
		aDesc.TextColor3 = Color3.fromRGB(185, 200, 225)
		aDesc.Text = string.format("%s (+%d %s)", Locale.AchievementDesc(achId, currentLang), aSpec.RewardCoins, L("Coins", "Xu"))
		aDesc.ZIndex = 10
		aDesc.Parent = card
		clampAutoText(aDesc, 9, 11)

		local statusLbl = Instance.new("TextLabel")
		statusLbl.AnchorPoint = Vector2.new(1, 0.5)
		statusLbl.Position = UDim2.new(1, -8, 0.5, 0)
		statusLbl.Size = UDim2.fromOffset(92, 32)
		statusLbl.BackgroundColor3 = Color3.fromRGB(48, 54, 68)
		statusLbl.Font = Enum.Font.GothamBlack
		statusLbl.TextSize = 11
		statusLbl.TextColor3 = Color3.fromRGB(175, 190, 215)
		statusLbl.Text = L("LOCKED", "CHƯA ĐẠT")
		statusLbl.ZIndex = 10
		statusLbl.Parent = card
		addCorner(statusLbl, 8)

		achievementRowUIs[achId] = {
			TitleLbl = aTitle,
			DescLbl = aDesc,
			StatusLbl = statusLbl,
		}
	end
end

local qSecProfileHdr = addQuestSectionLabel("", Color3.fromRGB(165, 240, 200))

local profileCard = Instance.new("Frame")
profileCard.Name = "ShipperProfileCard"
profileCard.Size = UDim2.new(1, -8, 0, 84)
profileCard.BackgroundColor3 = Color3.fromRGB(24, 34, 48)
profileCard.ZIndex = 9
profileCard.Parent = questScroll
addCorner(profileCard, 10)

local profileRankLbl = Instance.new("TextLabel")
profileRankLbl.Position = UDim2.fromOffset(10, 6)
profileRankLbl.Size = UDim2.new(1, -20, 0, 22)
profileRankLbl.BackgroundTransparency = 1
profileRankLbl.Font = Enum.Font.GothamBlack
profileRankLbl.TextXAlignment = Enum.TextXAlignment.Left
profileRankLbl.TextColor3 = Color3.fromRGB(255, 230, 120)
profileRankLbl.Text = L("Rank: ", "Cấp bậc: ") .. Locale.RankTitle(1, currentLang)
profileRankLbl.ZIndex = 10
profileRankLbl.Parent = profileCard
clampAutoText(profileRankLbl, 9, 12)

local profileStatsRow = Instance.new("Frame")
profileStatsRow.Position = UDim2.fromOffset(8, 32)
profileStatsRow.Size = UDim2.new(1, -16, 0, 44)
profileStatsRow.BackgroundTransparency = 1
profileStatsRow.ZIndex = 10
profileStatsRow.Parent = profileCard

local function makeStatTile(slotIdx: number, title: string, initVal: string, valCol: Color3): (TextLabel, TextLabel)
	local box = Instance.new("Frame")
	box.Position = UDim2.new((slotIdx - 1) * 0.25, 2, 0, 0)
	box.Size = UDim2.new(0.25, -4, 1, 0)
	box.BackgroundColor3 = Color3.fromRGB(32, 42, 60)
	box.ZIndex = 10
	box.Parent = profileStatsRow
	addCorner(box, 7)

	local tLbl = Instance.new("TextLabel")
	tLbl.Position = UDim2.fromOffset(2, 3)
	tLbl.Size = UDim2.new(1, -4, 0, 14)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.GothamBold
	tLbl.TextColor3 = Color3.fromRGB(165, 190, 220)
	tLbl.Text = title
	tLbl.ZIndex = 11
	tLbl.Parent = box
	clampAutoText(tLbl, 7, 9)

	local vLbl = Instance.new("TextLabel")
	vLbl.Position = UDim2.fromOffset(2, 18)
	vLbl.Size = UDim2.new(1, -4, 0, 22)
	vLbl.BackgroundTransparency = 1
	vLbl.Font = Enum.Font.GothamBlack
	vLbl.TextColor3 = valCol
	vLbl.Text = initVal
	vLbl.ZIndex = 11
	vLbl.Parent = box
	clampAutoText(vLbl, 9, 13)
	return vLbl, tLbl
end

local statDeliveriesVal, statDeliveriesTitle = makeStatTile(1, "500M WINS", "0", Color3.fromRGB(110, 245, 155))
local statBestMetersVal, statBestMetersTitle = makeStatTile(2, "BEST DIST", "0M", Color3.fromRGB(125, 225, 255))
local statBestRunVal, statBestRunTitle = makeStatTile(3, "SPEEDRUN PB", "—", Color3.fromRGB(255, 222, 85))
local statRescuesVal, statRescuesTitle = makeStatTile(4, "RESCUES", "0", Color3.fromRGB(95, 245, 225))

-- 4D. Thẻ Hướng Dẫn Tân Thủ 1 Lần (3 bước cực gọn cho người mới, 1 chạm đóng & tự ẩn ngay khi móc dây!)
local onboardingCard = Instance.new("Frame")
onboardingCard.Name = "OnboardingQuickStartCard"
onboardingCard.AnchorPoint = Vector2.new(0.5, 0.5)
onboardingCard.Position = UDim2.fromScale(0.5, 0.48)
onboardingCard.Size = UDim2.fromOffset(420, 258)
onboardingCard.BackgroundColor3 = Color3.fromRGB(18, 24, 36)
onboardingCard.BackgroundTransparency = 0.04
onboardingCard.Visible = false
onboardingCard.ZIndex = 12
onboardingCard.Parent = gui
addCorner(onboardingCard, 14)

local onboardingStroke = Instance.new("UIStroke")
onboardingStroke.Color = Color3.fromRGB(255, 210, 75)
onboardingStroke.Thickness = 2
onboardingStroke.Parent = onboardingCard

local onboardingTitle = Instance.new("TextLabel")
onboardingTitle.Position = UDim2.fromOffset(14, 10)
onboardingTitle.Size = UDim2.new(1, -28, 0, 24)
onboardingTitle.BackgroundTransparency = 1
onboardingTitle.Font = Enum.Font.GothamBlack
onboardingTitle.TextColor3 = Color3.fromRGB(255, 225, 95)
onboardingTitle.Text = L("QUICK START GUIDE (3 STEPS)", "HƯỚNG DẪN SHIPPER TÂN THỦ (3 BƯỚC)")
onboardingTitle.ZIndex = 13
onboardingTitle.Parent = onboardingCard
clampAutoText(onboardingTitle, 11, 15)

local onboardingSub = Instance.new("TextLabel")
onboardingSub.Position = UDim2.fromOffset(14, 33)
onboardingSub.Size = UDim2.new(1, -28, 0, 18)
onboardingSub.BackgroundTransparency = 1
onboardingSub.Font = Enum.Font.GothamMedium
onboardingSub.TextColor3 = Color3.fromRGB(175, 205, 235)
onboardingSub.Text = L("Team up to haul Cargo to the 500M Summit for Delivery Coins!", "Phối hợp kéo Kiện Hàng lên Đỉnh Đèo 500M để nhận Xu Giao Hàng!")
onboardingSub.ZIndex = 13
onboardingSub.Parent = onboardingCard
clampAutoText(onboardingSub, 9, 12)

local function addGuideStepRow(idx: number, badgeText: string, badgeCol: Color3, bodyText: string): (TextLabel, TextLabel)
	local row = Instance.new("Frame")
	row.Position = UDim2.fromOffset(14, 58 + (idx - 1) * 48)
	row.Size = UDim2.new(1, -28, 0, 42)
	row.BackgroundColor3 = Color3.fromRGB(28, 36, 52)
	row.ZIndex = 13
	row.Parent = onboardingCard
	addCorner(row, 9)

	local badge = Instance.new("TextLabel")
	badge.Position = UDim2.fromOffset(6, 7)
	badge.Size = UDim2.fromOffset(88, 28)
	badge.BackgroundColor3 = badgeCol
	badge.Font = Enum.Font.GothamBlack
	badge.TextColor3 = Color3.fromRGB(18, 22, 30)
	badge.Text = badgeText
	badge.ZIndex = 14
	badge.Parent = row
	addCorner(badge, 7)
	clampAutoText(badge, 8, 11)

	local body = Instance.new("TextLabel")
	body.Position = UDim2.fromOffset(102, 4)
	body.Size = UDim2.new(1, -108, 1, -8)
	body.BackgroundTransparency = 1
	body.Font = Enum.Font.GothamMedium
	body.TextColor3 = Color3.fromRGB(235, 242, 255)
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.Text = bodyText
	body.ZIndex = 14
	body.Parent = row
	clampAutoText(body, 9, 11)
	return badge, body
end

local guideBadge1, guideBody1 = addGuideStepRow(1, "", Color3.fromRGB(85, 225, 255), "")
local guideBadge2, guideBody2 = addGuideStepRow(2, "", Color3.fromRGB(255, 210, 75), "")
local guideBadge3, guideBody3 = addGuideStepRow(3, "", Color3.fromRGB(95, 245, 175), "")

local btnStartGuide = Instance.new("TextButton")
btnStartGuide.Name = "DismissOnboardingBtn"
btnStartGuide.AnchorPoint = Vector2.new(0.5, 1)
btnStartGuide.Position = UDim2.new(0.5, 0, 1, -10)
btnStartGuide.Size = UDim2.new(1, -28, 0, 38)
btnStartGuide.BackgroundColor3 = Color3.fromRGB(40, 180, 102)
btnStartGuide.Font = Enum.Font.GothamBlack
btnStartGuide.TextColor3 = Color3.fromRGB(245, 255, 248)
btnStartGuide.Text = L("START HAULING!", "BẮT ĐẦU KHIÊNG NGAY!")
btnStartGuide.ZIndex = 13
btnStartGuide.Parent = onboardingCard
addCorner(btnStartGuide, 10)
clampAutoText(btnStartGuide, 11, 14)

local onboardingGuideAutoShown = false
local onboardingGuideDismissed = false

-- 4E. Cài Đặt & Trợ Năng (SettingsModal, ZIndex = 14)
local setModal = Instance.new("Frame")
setModal.Name = "PlayerSettingsModal"
setModal.AnchorPoint = Vector2.new(0.5, 0.5)
setModal.Position = UDim2.new(0.5, 0, 0.5, 8)
setModal.Size = UDim2.fromOffset(420, 286)
setModal.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
setModal.BackgroundTransparency = 0.04
setModal.Visible = false
setModal.ZIndex = 14
setModal.Parent = gui
settingsModal = setModal
addCorner(setModal, 14)

local setStroke = Instance.new("UIStroke")
setStroke.Color = Color3.fromRGB(115, 195, 255)
setStroke.Thickness = 1.8
setStroke.Parent = setModal

local setTitle = Instance.new("TextLabel")
setTitle.Position = UDim2.fromOffset(14, 0)
setTitle.Size = UDim2.new(1, -56, 0, 38)
setTitle.BackgroundTransparency = 1
setTitle.Font = Enum.Font.GothamBlack
setTitle.TextSize = 14
setTitle.TextXAlignment = Enum.TextXAlignment.Left
setTitle.TextColor3 = Color3.fromRGB(185, 228, 255)
setTitle.Text = L("SETTINGS & ACCESSIBILITY", "CÀI ĐẶT & TRỢ NĂNG")
setTitle.ZIndex = 15
setTitle.Parent = setModal

local setCloseBtn = Instance.new("TextButton")
setCloseBtn.AnchorPoint = Vector2.new(1, 0)
setCloseBtn.Position = UDim2.new(1, -8, 0, 6)
setCloseBtn.Size = UDim2.fromOffset(30, 26)
setCloseBtn.BackgroundColor3 = Color3.fromRGB(185, 55, 55)
setCloseBtn.Font = Enum.Font.GothamBold
setCloseBtn.TextSize = 14
setCloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
setCloseBtn.Text = "X"
setCloseBtn.ZIndex = 15
setCloseBtn.Parent = setModal
addCorner(setCloseBtn, 7)
setCloseBtn.Activated:Connect(function()
	setModal.Visible = false
end)

local function makeSettingsRow(rowIdx: number): Frame
	local f = Instance.new("Frame")
	f.Position = UDim2.fromOffset(14, 46 + (rowIdx - 1) * 56)
	f.Size = UDim2.new(1, -28, 0, 48)
	f.BackgroundColor3 = Color3.fromRGB(26, 34, 50)
	f.ZIndex = 15
	f.Parent = setModal
	addCorner(f, 9)
	return f
end

local bgmRow = makeSettingsRow(1)
local setBgmLbl = Instance.new("TextLabel")
setBgmLbl.Position = UDim2.fromOffset(12, 0)
setBgmLbl.Size = UDim2.new(0.46, 0, 1, 0)
setBgmLbl.BackgroundTransparency = 1
setBgmLbl.Font = Enum.Font.GothamBold
setBgmLbl.TextSize = 12
setBgmLbl.TextXAlignment = Enum.TextXAlignment.Left
setBgmLbl.TextColor3 = Color3.fromRGB(230, 240, 255)
setBgmLbl.Text = L("Music (BGM)", "Nhạc Nền (BGM)")
setBgmLbl.ZIndex = 16
setBgmLbl.Parent = bgmRow

local btnBgmDown = Instance.new("TextButton")
btnBgmDown.Position = UDim2.new(0.48, 0, 0.5, -16)
btnBgmDown.Size = UDim2.fromOffset(48, 32)
btnBgmDown.BackgroundColor3 = Color3.fromRGB(58, 72, 102)
btnBgmDown.Font = Enum.Font.GothamBlack
btnBgmDown.TextSize = 12
btnBgmDown.TextColor3 = Color3.fromRGB(255, 255, 255)
btnBgmDown.Text = "-25%"
btnBgmDown.ZIndex = 16
btnBgmDown.Parent = bgmRow
addCorner(btnBgmDown, 7)

local setBgmVal = Instance.new("TextLabel")
setBgmVal.Position = UDim2.new(0.48, 52, 0, 0)
setBgmVal.Size = UDim2.new(0.52, -108, 1, 0)
setBgmVal.BackgroundTransparency = 1
setBgmVal.Font = Enum.Font.GothamBlack
setBgmVal.TextSize = 13
setBgmVal.TextColor3 = Color3.fromRGB(125, 235, 255)
setBgmVal.Text = "100%"
setBgmVal.ZIndex = 16
setBgmVal.Parent = bgmRow

local btnBgmUp = Instance.new("TextButton")
btnBgmUp.AnchorPoint = Vector2.new(1, 0.5)
btnBgmUp.Position = UDim2.new(1, -8, 0.5, 0)
btnBgmUp.Size = UDim2.fromOffset(48, 32)
btnBgmUp.BackgroundColor3 = Color3.fromRGB(48, 118, 152)
btnBgmUp.Font = Enum.Font.GothamBlack
btnBgmUp.TextSize = 12
btnBgmUp.TextColor3 = Color3.fromRGB(255, 255, 255)
btnBgmUp.Text = "+25%"
btnBgmUp.ZIndex = 16
btnBgmUp.Parent = bgmRow
addCorner(btnBgmUp, 7)

local sfxRow = makeSettingsRow(2)
local setSfxLbl = Instance.new("TextLabel")
setSfxLbl.Position = UDim2.fromOffset(12, 0)
setSfxLbl.Size = UDim2.new(0.46, 0, 1, 0)
setSfxLbl.BackgroundTransparency = 1
setSfxLbl.Font = Enum.Font.GothamBold
setSfxLbl.TextSize = 12
setSfxLbl.TextXAlignment = Enum.TextXAlignment.Left
setSfxLbl.TextColor3 = Color3.fromRGB(230, 240, 255)
setSfxLbl.Text = L("Effects (SFX)", "Hiệu Ứng (SFX)")
setSfxLbl.ZIndex = 16
setSfxLbl.Parent = sfxRow

local btnSfxDown = Instance.new("TextButton")
btnSfxDown.Position = UDim2.new(0.48, 0, 0.5, -16)
btnSfxDown.Size = UDim2.fromOffset(48, 32)
btnSfxDown.BackgroundColor3 = Color3.fromRGB(58, 72, 102)
btnSfxDown.Font = Enum.Font.GothamBlack
btnSfxDown.TextSize = 12
btnSfxDown.TextColor3 = Color3.fromRGB(255, 255, 255)
btnSfxDown.Text = "-25%"
btnSfxDown.ZIndex = 16
btnSfxDown.Parent = sfxRow
addCorner(btnSfxDown, 7)

local setSfxVal = Instance.new("TextLabel")
setSfxVal.Position = UDim2.new(0.48, 52, 0, 0)
setSfxVal.Size = UDim2.new(0.52, -108, 1, 0)
setSfxVal.BackgroundTransparency = 1
setSfxVal.Font = Enum.Font.GothamBlack
setSfxVal.TextSize = 13
setSfxVal.TextColor3 = Color3.fromRGB(125, 235, 255)
setSfxVal.Text = "100%"
setSfxVal.ZIndex = 16
setSfxVal.Parent = sfxRow

local btnSfxUp = Instance.new("TextButton")
btnSfxUp.AnchorPoint = Vector2.new(1, 0.5)
btnSfxUp.Position = UDim2.new(1, -8, 0.5, 0)
btnSfxUp.Size = UDim2.fromOffset(48, 32)
btnSfxUp.BackgroundColor3 = Color3.fromRGB(48, 118, 152)
btnSfxUp.Font = Enum.Font.GothamBlack
btnSfxUp.TextSize = 12
btnSfxUp.TextColor3 = Color3.fromRGB(255, 255, 255)
btnSfxUp.Text = "+25%"
btnSfxUp.ZIndex = 16
btnSfxUp.Parent = sfxRow
addCorner(btnSfxUp, 7)

local motionRow = makeSettingsRow(3)
local setMotionLbl = Instance.new("TextLabel")
setMotionLbl.Position = UDim2.fromOffset(12, 0)
setMotionLbl.Size = UDim2.new(0.62, 0, 1, 0)
setMotionLbl.BackgroundTransparency = 1
setMotionLbl.Font = Enum.Font.GothamBold
setMotionLbl.TextSize = 12
setMotionLbl.TextXAlignment = Enum.TextXAlignment.Left
setMotionLbl.TextColor3 = Color3.fromRGB(230, 240, 255)
setMotionLbl.Text = L("Reduce Motion (Camera/Spin)", "Giảm Chuyển Động (Rung/Xoay)")
setMotionLbl.ZIndex = 16
setMotionLbl.Parent = motionRow

local btnReduceMotion = Instance.new("TextButton")
btnReduceMotion.AnchorPoint = Vector2.new(1, 0.5)
btnReduceMotion.Position = UDim2.new(1, -8, 0.5, 0)
btnReduceMotion.Size = UDim2.fromOffset(92, 32)
btnReduceMotion.BackgroundColor3 = Color3.fromRGB(64, 76, 98)
btnReduceMotion.Font = Enum.Font.GothamBlack
btnReduceMotion.TextSize = 12
btnReduceMotion.TextColor3 = Color3.fromRGB(240, 248, 255)
btnReduceMotion.Text = L("OFF", "TẮT")
btnReduceMotion.ZIndex = 16
btnReduceMotion.Parent = motionRow
addCorner(btnReduceMotion, 7)

local quickRow = makeSettingsRow(4)
local btnSetGraphics = Instance.new("TextButton")
btnSetGraphics.Position = UDim2.fromOffset(8, 8)
btnSetGraphics.Size = UDim2.new(0.5, -12, 0, 32)
btnSetGraphics.BackgroundColor3 = Color3.fromRGB(42, 118, 148)
btnSetGraphics.Font = Enum.Font.GothamBlack
btnSetGraphics.TextSize = 11
btnSetGraphics.TextColor3 = Color3.fromRGB(240, 248, 255)
btnSetGraphics.Text = ""
btnSetGraphics.ZIndex = 16
btnSetGraphics.Parent = quickRow
addCorner(btnSetGraphics, 7)

local btnSetLang = Instance.new("TextButton")
btnSetLang.Position = UDim2.new(0.5, 4, 0, 8)
btnSetLang.Size = UDim2.new(0.5, -12, 0, 32)
btnSetLang.BackgroundColor3 = Color3.fromRGB(58, 72, 118)
btnSetLang.Font = Enum.Font.GothamBlack
btnSetLang.TextSize = 11
btnSetLang.TextColor3 = Color3.fromRGB(240, 248, 255)
btnSetLang.Text = ""
btnSetLang.ZIndex = 16
btnSetLang.Parent = quickRow
addCorner(btnSetLang, 7)

local function syncSettingsModalUi()
	setBgmVal.Text = string.format("%d%%", math.floor(bgmVolumeScale * 100 + 0.5))
	setSfxVal.Text = string.format("%d%%", math.floor(sfxVolumeScale * 100 + 0.5))
	btnReduceMotion.Text = if reduceMotion then L("ON", "BẬT") else L("OFF", "TẮT")
	btnReduceMotion.BackgroundColor3 = if reduceMotion then Color3.fromRGB(42, 158, 96) else Color3.fromRGB(64, 76, 98)
	local defaultTier = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		then "Medium"
		else "High"
	local tierId = tostring(localPlayer:GetAttribute("GraphicsTier") or defaultTier)
	btnSetGraphics.Text = L("GFX: ", "ĐỒ HỌA: ") .. Locale.GraphicsShort(tierId, currentLang)
	btnSetLang.Text = L("LANG: ", "NGÔN NGỮ: ") .. (if currentLang == "vi" then "TIẾNG VIỆT" else "ENGLISH")
end

btnBgmDown.Activated:Connect(function()
	bgmVolumeScale = math.clamp(math.floor((bgmVolumeScale - 0.25) * 100 + 0.5) / 100, 0, 1)
	localPlayer:SetAttribute("BgmVolumeScale", bgmVolumeScale)
	refreshAmbientWind()
	syncSettingsModalUi()
end)
btnBgmUp.Activated:Connect(function()
	bgmVolumeScale = math.clamp(math.floor((bgmVolumeScale + 0.25) * 100 + 0.5) / 100, 0, 1)
	localPlayer:SetAttribute("BgmVolumeScale", bgmVolumeScale)
	refreshAmbientWind()
	syncSettingsModalUi()
end)
btnSfxDown.Activated:Connect(function()
	sfxVolumeScale = math.clamp(math.floor((sfxVolumeScale - 0.25) * 100 + 0.5) / 100, 0, 1)
	localPlayer:SetAttribute("SfxVolumeScale", sfxVolumeScale)
	refreshAmbientWind()
	syncSettingsModalUi()
	if sfxVolumeScale > 0 then
		playUiFeedback(1.4, 0.16)
	end
end)
btnSfxUp.Activated:Connect(function()
	sfxVolumeScale = math.clamp(math.floor((sfxVolumeScale + 0.25) * 100 + 0.5) / 100, 0, 1)
	localPlayer:SetAttribute("SfxVolumeScale", sfxVolumeScale)
	refreshAmbientWind()
	syncSettingsModalUi()
	playUiFeedback(1.5, 0.16)
end)
btnReduceMotion.Activated:Connect(function()
	reduceMotion = not reduceMotion
	localPlayer:SetAttribute("ReduceMotion", reduceMotion)
	syncSettingsModalUi()
	playUiFeedback(1.45, 0.16)
end)

-- 4F. Màn Hình Chào Song Ngữ (TitleOverlay, ZIndex = 30 — mở khóa khi đồng bộ xong hoặc sau 5s)
local titleReady = false
local titleOverlay = Instance.new("Frame")
titleOverlay.Name = "TitleOverlay"
titleOverlay.Size = UDim2.fromScale(1, 1)
titleOverlay.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
titleOverlay.BackgroundTransparency = 0.12
titleOverlay.Active = true
titleOverlay.ZIndex = 30
titleOverlay.Parent = gui

local titleCard = Instance.new("Frame")
titleCard.Name = "TitleCard"
titleCard.AnchorPoint = Vector2.new(0.5, 0.5)
titleCard.Position = UDim2.fromScale(0.5, 0.5)
titleCard.Size = UDim2.fromOffset(430, 276)
titleCard.BackgroundColor3 = Color3.fromRGB(18, 24, 36)
titleCard.ZIndex = 31
titleCard.Parent = titleOverlay
titleCardRef = titleCard
addCorner(titleCard, 16)

local titleCardStroke = Instance.new("UIStroke")
titleCardStroke.Color = Color3.fromRGB(255, 205, 72)
titleCardStroke.Thickness = 2.4
titleCardStroke.Parent = titleCard

local titleLangBtn = Instance.new("TextButton")
titleLangBtn.Name = "TitleLangToggleBtn"
titleLangBtn.AnchorPoint = Vector2.new(1, 0)
titleLangBtn.Position = UDim2.new(1, -12, 0, 10)
titleLangBtn.Size = UDim2.fromOffset(64, 44)
titleLangBtn.BackgroundColor3 = Color3.fromRGB(58, 72, 118)
titleLangBtn.Font = Enum.Font.GothamBlack
titleLangBtn.TextSize = 11
titleLangBtn.TextColor3 = Color3.fromRGB(240, 248, 255)
titleLangBtn.Text = if currentLang == "vi" then "VI" else "EN"
titleLangBtn.ZIndex = 32
titleLangBtn.Parent = titleCard
addCorner(titleLangBtn, 7)

local titleHeading = Instance.new("TextLabel")
titleHeading.Position = UDim2.fromOffset(18, 56)
titleHeading.Size = UDim2.new(1, -36, 0, 44)
titleHeading.BackgroundTransparency = 1
titleHeading.Font = Enum.Font.GothamBlack
titleHeading.TextColor3 = Color3.fromRGB(255, 222, 88)
titleHeading.Text = "RAGDOLL DELIVERY CHAOS"
titleHeading.ZIndex = 32
titleHeading.Parent = titleCard
clampAutoText(titleHeading, 16, 26)

local titleSub = Instance.new("TextLabel")
titleSub.Position = UDim2.fromOffset(22, 102)
titleSub.Size = UDim2.new(1, -44, 0, 46)
titleSub.BackgroundTransparency = 1
titleSub.Font = Enum.Font.GothamMedium
titleSub.TextWrapped = true
titleSub.TextColor3 = Color3.fromRGB(210, 228, 250)
titleSub.Text = L("Haul volatile cargo 500M up the cliff with friends!", "Cùng đội khiêng kiện hàng 500M lên Đỉnh Đèo Tử Thần!")
titleSub.ZIndex = 32
titleSub.Parent = titleCard
clampAutoText(titleSub, 11, 14)

local titleStatus = Instance.new("TextLabel")
titleStatus.Position = UDim2.fromOffset(22, 154)
titleStatus.Size = UDim2.new(1, -44, 0, 24)
titleStatus.BackgroundTransparency = 1
titleStatus.Font = Enum.Font.GothamBold
titleStatus.TextColor3 = Color3.fromRGB(125, 232, 255)
titleStatus.Text = L("Syncing carrier profile...", "Đang đồng bộ hồ sơ Shipper...")
titleStatus.ZIndex = 32
titleStatus.Parent = titleCard
clampAutoText(titleStatus, 10, 13)

local titlePlayBtn = Instance.new("TextButton")
titlePlayBtn.Name = "TitlePlayBtn"
titlePlayBtn.AnchorPoint = Vector2.new(0.5, 1)
titlePlayBtn.Position = UDim2.new(0.5, 0, 1, -22)
titlePlayBtn.Size = UDim2.new(1, -56, 0, 48)
titlePlayBtn.BackgroundColor3 = Color3.fromRGB(66, 80, 104)
titlePlayBtn.Font = Enum.Font.GothamBlack
titlePlayBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
titlePlayBtn.Text = L("LOADING...", "ĐANG TẢI...")
titlePlayBtn.ZIndex = 32
titlePlayBtn.Parent = titleCard
addCorner(titlePlayBtn, 12)
clampAutoText(titlePlayBtn, 14, 18)

local function syncTitleUi()
	titleLangBtn.Text = if currentLang == "vi" then "VI" else "EN"
	titleSub.Text = L("Haul volatile cargo 500M up the cliff with friends!", "Cùng đội khiêng kiện hàng 500M lên Đỉnh Đèo Tử Thần!")
	if titleReady then
		titleStatus.Text = L("Ready to haul!", "Sẵn sàng lên đèo!")
		titleStatus.TextColor3 = Color3.fromRGB(115, 250, 155)
		titlePlayBtn.Text = L("PLAY NOW", "CHƠI NGAY")
		titlePlayBtn.BackgroundColor3 = Color3.fromRGB(40, 180, 102)
	else
		titleStatus.Text = L("Syncing carrier profile...", "Đang đồng bộ hồ sơ Shipper...")
		titleStatus.TextColor3 = Color3.fromRGB(125, 232, 255)
		titlePlayBtn.Text = L("LOADING...", "ĐANG TẢI...")
		titlePlayBtn.BackgroundColor3 = Color3.fromRGB(66, 80, 104)
	end
end

local function unlockTitleOverlay()
	if not titleReady then
		titleReady = true
		syncTitleUi()
	end
end

task.delay(5, unlockTitleOverlay)

local lastCheckpointMeters = 0
local lastIsFinished = false

titlePlayBtn.Activated:Connect(function()
	if not titleReady then
		return
	end
	titleOverlay.Visible = false
	playUiFeedback(1.5, 0.22)
	WaypointController.update(
		currentLang,
		lastCheckpointMeters,
		localPlayer:GetAttribute("IsTethered") == true,
		lastIsFinished,
		false,
		reduceMotion
	)
end)

refreshResponsiveScale()

local function dismissOnboardingGuide()
	onboardingGuideDismissed = true
	onboardingCard.Visible = false
end

btnStartGuide.Activated:Connect(function()
	dismissOnboardingGuide()
end)

-- 5. Nút bấm & Phím tắt PC
local actionRemote = RemotesInit.GetEvent("CarrierActionRequest")

btnRope.Activated:Connect(function()
	dismissOnboardingGuide()
	actionRemote:FireServer("ToggleRope")
end)
btnJetpack.Activated:Connect(function()
	actionRemote:FireServer("JetpackSave")
end)
btnTroll.Activated:Connect(function()
	actionRemote:FireServer("TrollShove")
end)
local function toggleShopModal()
	local nextVisible = not shopModal.Visible
	playUiFeedback(if nextVisible then 1.48 else 1.2, 0.16)
	if not nextVisible then
		codeBox:ReleaseFocus()
	end
	shopModal.Visible = nextVisible
	if nextVisible then
		questModal.Visible = false
		setModal.Visible = false
		summaryCard.Visible = false
		dismissOnboardingGuide()
	end
end

local function toggleQuestModal()
	local nextVisible = not questModal.Visible
	playUiFeedback(if nextVisible then 1.48 else 1.2, 0.16)
	questModal.Visible = nextVisible
	if nextVisible then
		codeBox:ReleaseFocus()
		shopModal.Visible = false
		setModal.Visible = false
		summaryCard.Visible = false
		dismissOnboardingGuide()
	end
end

local function toggleSettingsModal()
	local nextVisible = not setModal.Visible
	playUiFeedback(if nextVisible then 1.48 else 1.2, 0.16)
	setModal.Visible = nextVisible
	if nextVisible then
		codeBox:ReleaseFocus()
		shopModal.Visible = false
		questModal.Visible = false
		summaryCard.Visible = false
		dismissOnboardingGuide()
		syncSettingsModalUi()
	end
end

btnSettings.Activated:Connect(toggleSettingsModal)

btnQuickGuide.Activated:Connect(function()
	onboardingGuideAutoShown = true
	local nextVisible = not onboardingCard.Visible
	onboardingCard.Visible = nextVisible
	if nextVisible then
		codeBox:ReleaseFocus()
		shopModal.Visible = false
		questModal.Visible = false
		setModal.Visible = false
		summaryCard.Visible = false
	else
		onboardingGuideDismissed = true
	end
end)

local function syncGraphicsButton()
	local defaultTier = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		then "Medium"
		else "High"
	local tierId = tostring(localPlayer:GetAttribute("GraphicsTier") or defaultTier)
	local spec = GameConfig.GRAPHICS_TIERS[tierId] or GameConfig.GRAPHICS_TIERS.Medium
	btnGraphics.Text = Locale.GraphicsShort(spec.Id, currentLang)
	btnGraphics.BackgroundColor3 = spec.ButtonColor
end

local function cycleGraphicsTier()
	local defaultTier = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		then "Medium"
		else "High"
	local curTier = tostring(localPlayer:GetAttribute("GraphicsTier") or defaultTier)
	local curIdx = table.find(GameConfig.GRAPHICS_TIER_ORDER, curTier) or 2
	local nextIdx = (curIdx % #GameConfig.GRAPHICS_TIER_ORDER) + 1
	local nextTier = GameConfig.GRAPHICS_TIER_ORDER[nextIdx]
	local nextSpec = GameConfig.GRAPHICS_TIERS[nextTier]
	localPlayer:SetAttribute("GraphicsTier", nextTier)
	syncGraphicsButton()
	playUiFeedback(1.42, 0.16)
	if nextSpec then
		local alertCol = if nextTier == "High"
			then Color3.fromRGB(255, 222, 85)
			elseif nextTier == "Medium" then Color3.fromRGB(110, 232, 255)
			else Color3.fromRGB(175, 245, 195)
		showBanner(L("GRAPHICS: ", "ĐỒ HỌA: ") .. Locale.GraphicsDesc(nextTier, currentLang), alertCol)
	end
end

btnGraphics.Activated:Connect(cycleGraphicsTier)
btnSetGraphics.Activated:Connect(function()
	cycleGraphicsTier()
	syncSettingsModalUi()
end)
localPlayer:GetAttributeChangedSignal("GraphicsTier"):Connect(function()
	syncGraphicsButton()
	syncSettingsModalUi()
end)
syncGraphicsButton()

btnShop.Activated:Connect(toggleShopModal)
btnQuests.Activated:Connect(toggleQuestModal)
btnInvite.Activated:Connect(function()
	task.spawn(function()
		local okCan, canInvite = pcall(function()
			return SocialService:CanSendGameInviteAsync(localPlayer)
		end)
		if okCan and canInvite then
			pcall(function()
				SocialService:PromptGameInvite(localPlayer)
			end)
		else
			showBanner(
				L(
					"Invite friends into your server for +25% Delivery Coins per extra carrier hooked!",
					"Mời bạn bè vào chung phòng để nhận +25% Xu Giao Hàng cho mỗi người cùng móc dây!"
				),
				Color3.fromRGB(125, 225, 255)
			)
		end
	end)
end)

local calloutReadyAtClock = 0
local calloutUiToken = 0
local function triggerQuickCallout(calloutId: string)
	local now = os.clock()
	if now < calloutReadyAtClock then
		return
	end
	calloutReadyAtClock = now + GameConfig.CALLOUT_COOLDOWN_SECONDS
	calloutUiToken += 1
	local cur = calloutUiToken
	actionRemote:FireServer(calloutId)
	for _, btn in pairs(calloutButtons) do
		btn.BackgroundTransparency = 0.48
	end
	task.delay(GameConfig.CALLOUT_COOLDOWN_SECONDS, function()
		if calloutUiToken == cur then
			for _, btn in pairs(calloutButtons) do
				btn.BackgroundTransparency = 0
			end
		end
	end)
end

for cId, cBtn in pairs(calloutButtons) do
	local targetCallout = cId
	cBtn.Activated:Connect(function()
		triggerQuickCallout(targetCallout)
	end)
end

UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
	if gp or titleOverlay.Visible then
		return
	end
	if input.KeyCode == Enum.KeyCode.R then
		dismissOnboardingGuide()
		actionRemote:FireServer("ToggleRope")
	elseif input.KeyCode == Enum.KeyCode.Q then
		actionRemote:FireServer("JetpackSave")
	elseif input.KeyCode == Enum.KeyCode.G then
		actionRemote:FireServer("TrollShove")
	elseif input.KeyCode == Enum.KeyCode.Z then
		triggerQuickCallout("Callout_Go")
	elseif input.KeyCode == Enum.KeyCode.X then
		triggerQuickCallout("Callout_Stop")
	elseif input.KeyCode == Enum.KeyCode.C then
		triggerQuickCallout("Callout_Help")
	elseif input.KeyCode == Enum.KeyCode.B then
		toggleShopModal()
	elseif input.KeyCode == Enum.KeyCode.M then
		toggleQuestModal()
	elseif input.KeyCode == Enum.KeyCode.V then
		cycleGraphicsTier()
	elseif input.KeyCode == Enum.KeyCode.H then
		onboardingGuideAutoShown = true
		local nextVisible = not onboardingCard.Visible
		onboardingCard.Visible = nextVisible
		if nextVisible then
			codeBox:ReleaseFocus()
			shopModal.Visible = false
			questModal.Visible = false
			summaryCard.Visible = false
		else
			onboardingGuideDismissed = true
		end
	elseif input.KeyCode == Enum.KeyCode.Escape then
		if onboardingCard.Visible then
			dismissOnboardingGuide()
		elseif setModal.Visible then
			setModal.Visible = false
		elseif shopModal.Visible then
			codeBox:ReleaseFocus()
			shopModal.Visible = false
		elseif questModal.Visible then
			questModal.Visible = false
		end
	end
end)

-- 6. Đồng bộ dữ liệu từ Server & Polling dự phòng từ leaderstats
local lastKnownCoins = 60
local lastPerksPayload: { [string]: unknown }? = nil

local function syncCoinsLabel(val: number)
	lastKnownCoins = val
	coinsHudLbl.Text = string.format(L("COINS: %d", "XU: %d"), val)
	shopTitle.Text = string.format(L("CARRIER SHOP  |  Balance: %d Coins", "CỬA HÀNG SHIPPER  |  Số dư: %d Xu"), val)
end

local function applyStaticLocalization()
	btnLang.Text = if currentLang == "vi" then "VI" else "EN"
	btnSettings.Text = L("SET", "CÀI")
	setTitle.Text = L("SETTINGS & ACCESSIBILITY", "CÀI ĐẶT & TRỢ NĂNG")
	setBgmLbl.Text = L("Music (BGM)", "Nhạc Nền (BGM)")
	setSfxLbl.Text = L("Effects (SFX)", "Hiệu Ứng (SFX)")
	setMotionLbl.Text = L("Reduce Motion (Camera/Spin)", "Giảm Chuyển Động (Rung/Xoay)")
	syncSettingsModalUi()
	syncTitleUi()
	syncAudioButtonLabel()
	syncGraphicsButton()
	syncCoinsLabel(lastKnownCoins)
	btnShop.Text = L("SHOP", "CỬA HÀNG")
	btnInvite.Text = L("INVITE +25%", "MỜI +25%")
	for cId, cBtn in pairs(calloutButtons) do
		cBtn.Text = Locale.CalloutButton(cId, currentLang)
	end

	codeBox.PlaceholderText = L("Enter Giftcode (e.g. UPDATE11, SHIPPER500)...", "Nhập Giftcode (VD: UPDATE11, SHIPPER500)...")
	redeemBtn.Text = L("REDEEM", "NHẬN QUÀ")
	secUpgradesHdr.Text = L("CARRIER UPGRADES (DELIVERY COINS)", "NÂNG CẤP SHIPPER BẰNG XU GIAO HÀNG")
	secRopeSkinsHdr.Text = L("CUSTOM ROPE SKINS", "BỘ SƯU TẬP HIỆU ỨNG DÂY THỪNG CÁ NHÂN")
	secTrailsHdr.Text = L("3D CARRIER TRAILS (LONG-TERM GRIND)", "VỆT CHẠY 3D CÁ NHÂN (CÀY XU DÀI HẠN)")
	secRobuxHdr.Text = L("ROBUX BOOSTS & VIP PASSES", "GÓI HỖ TRỢ & ĐẶC QUYỀN ROBUX")
	rowBubble.Text = string.format(L("[110 C] %s", "[XU: 110] %s"), Locale.UpgradeName("BubbleWrapPatch", currentLang))
	rowTrollPack.Text = L("[HOT - ROBUX] +3 Troll Shove Shockwaves [G]", "[HOT - ROBUX] Nhận +3 Lượt Sóng Đẩy Trêu Bạn Bè [G]")
	rowShieldPack.Text = L("[ROBUX] 100% Repair & 10s Invincible Shield", "[ROBUX] Hàn Đầy 100% Thùng & Khiên Bất Tử 10 Giây")
	rowHeliPack.Text = L("[ROBUX] Helicopter Airlift to Next 100M Checkpoint", "[ROBUX] Trực Thăng Cẩu Đội Tới Trạm 100M Kế Tiếp")

	summaryHeader.Text = L("500M SUMMIT DELIVERY COMPLETE!", "HỢP ĐỒNG ĐỈNH ĐÈO 500M HOÀN TẤT!")
	questTitle.Text = L("DAILY QUESTS, LOGIN & ACHIEVEMENTS", "NHIỆM VỤ NGÀY & THÀNH TÍCH HUY HIỆU")
	qSecLoginHdr.Text = L("7-DAY DAILY LOGIN REWARDS (COINS & SHOVES [G])", "QUÀ ĐIỂM DANH 7 NGÀY (NHẬN XU & LƯỢT ĐẨY BẠN [G])")
	qSecDailyHdr.Text = L("DAILY QUESTS (RESETS DAILY UTC)", "NHIỆM VỤ HÀNG NGÀY (LÀM MỚI MỖI NGÀY)")
	qSecAchHdr.Text = L("PERMANENT ACHIEVEMENTS & BADGES", "THÀNH TÍCH & HUY HIỆU VĨNH VIỄN (TỰ ĐỘNG THƯỞNG XU)")
	qSecProfileHdr.Text = L("CARRIER PROFILE (SAVED FOREVER)", "HỒ SƠ SHIPPER CÁ NHÂN (LƯU VĨNH VIỄN)")

	for dIdx, dSpec in ipairs(GameConfig.DAILY_LOGIN_REWARDS) do
		local tile = loginDayTiles[dIdx]
		if tile then
			tile.DayLbl.Text = L("D", "N") .. tostring(dSpec.Day)
			tile.RewardLbl.Text = if dSpec.TrollCharges > 0
				then string.format("%d+%dG", dSpec.Coins, dSpec.TrollCharges)
				else string.format("%d %s", dSpec.Coins, L("C", "Xu"))
		end
	end
	for _, qId in ipairs(GameConfig.DAILY_QUEST_ORDER) do
		local uiRow = questRowUIs[qId]
		if uiRow then
			uiRow.TitleLbl.Text = Locale.QuestTitle(qId, currentLang)
		end
	end
	for _, achId in ipairs(GameConfig.ACHIEVEMENT_ORDER) do
		local aRow = achievementRowUIs[achId]
		local aSpec = GameConfig.ACHIEVEMENTS[achId]
		if aRow and aSpec then
			aRow.TitleLbl.Text = Locale.AchievementTitle(achId, currentLang)
			aRow.DescLbl.Text = string.format("%s (+%d %s)", Locale.AchievementDesc(achId, currentLang), aSpec.RewardCoins, L("Coins", "Xu"))
		end
	end

	statDeliveriesTitle.Text = L("500M WINS", "CHUYẾN 500M")
	statBestMetersTitle.Text = L("BEST DIST", "KỶ LỤC MÉT")
	statBestRunTitle.Text = "SPEEDRUN PB"
	statRescuesTitle.Text = L("RESCUES", "CỨU ĐỒNG ĐỘI")

	onboardingTitle.Text = L("QUICK START GUIDE (3 STEPS)", "HƯỚNG DẪN SHIPPER TÂN THỦ (3 BƯỚC)")
	onboardingSub.Text = L("Team up to haul Cargo to the 500M Summit for Delivery Coins!", "Phối hợp kéo Kiện Hàng lên Đỉnh Đèo 500M để nhận Xu Giao Hàng!")
	guideBadge1.Text = L("1. HOOK [R]", "1. MÓC DÂY [R]")
	guideBody1.Text = L("Walk near Cargo at 0M Depot and press [R] to hook your rope (+25% Coins per teammate!).", "Lại gần Kiện Hàng tại Trạm 0M, bấm [R] để móc dây kéo cùng đội (+25% Xu mỗi thành viên!).")
	guideBadge2.Text = L("2. CLIMB 500M", "2. VƯỢT 500M")
	guideBody2.Text = L("Watch the Wind Compass, dodge Hammers/Glass/Boulders & unlock Checkpoints every 100M!", "Canh mũi tên Gió Đèo, né Búa/Cầu Kính/Đá Lăn & lưu trạm Checkpoint mỗi 100M.")
	guideBadge3.Text = L("3. SAVE [Q]", "3. CỨU NGUY [Q]")
	guideBody3.Text = L("Press [E] near falling teammates for Clutch Rescue (+15 Coins) or blast [Q] Jetpack!", "Chạm đồng đội sắp rơi vực để Quăng Dây Cứu (+15 Xu) hoặc dùng [Q] Balô Phản Lực!")
	btnStartGuide.Text = L("START HAULING!", "BẮT ĐẦU KHIÊNG NGAY!")
end

task.spawn(function()
	local ls = localPlayer:WaitForChild("leaderstats", 15)
	local coinsVal = if ls then ls:WaitForChild("Coins", 10) :: IntValue? else nil
	if coinsVal then
		syncCoinsLabel(coinsVal.Value)
		coinsVal.Changed:Connect(syncCoinsLabel)
	end
end)

local cachedTrollCharges: number? = nil
local trollReadyAtClock = 0
local hasJetpackOwned = false

local function applyPerksToUi(perks: { [string]: unknown })
	hasJetpackOwned = perks.HasJetpack == true
	local charges = tonumber(perks.TrollCharges) or 0
	if cachedTrollCharges ~= nil and charges < cachedTrollCharges then
		trollReadyAtClock = os.clock() + GameConfig.RAGDOLL.TrollCooldownSeconds
	end
	cachedTrollCharges = charges
	if os.clock() >= trollReadyAtClock then
		btnTroll.Text = string.format(L("SHOVE (%d) [G]", "ĐẨY BẠN (%d) [G]"), charges)
		btnTroll.BackgroundColor3 = Color3.fromRGB(145, 55, 195)
	end
	if typeof(perks.Coins) == "number" then
		syncCoinsLabel(math.floor(perks.Coins))
	end

	local coinTag = L("C", "XU")
	rowGloves.Text = if perks.HasGloves == true
		then L("[EQUIPPED] Magnet Gloves (+25% Pull Force)", "[ĐÃ TRANG BỊ] Găng Tay Nam Châm (+25% Lực Kéo)")
		else string.format("[%s: 150] %s", coinTag, Locale.UpgradeName("MagnetGloves", currentLang))
	rowBoots.Text = if perks.HasBoots == true
		then L("[EQUIPPED] Spiked Boots (1.25s Recovery)", "[ĐÃ TRANG BỊ] Giày Đinh Leo Đèo (Đứng Dậy 1.25s)")
		else string.format("[%s: 220] %s", coinTag, Locale.UpgradeName("SpikedBoots", currentLang))
	rowLuckyCharm.Text = if perks.HasLuckyCharm == true
		then L("[EQUIPPED] Lucky Carrier Charm (+15% Coins)", "[ĐÃ TRANG BỊ] Bùa May Mắn Shipper (+15% Xu Vĩnh Viễn)")
		else string.format("[%s: 600] %s", coinTag, Locale.UpgradeName("LuckyCharm", currentLang))
	rowJetpack.Text = if perks.HasJetpack == true
		then L("[OWNED] Emergency Jetpack [Q]", "[ĐÃ MỞ KHÓA] Balô Phản Lực Cứu Nguy [Q]")
		else L("[PASS] Emergency Jetpack [Q] (Escape Cliff Falls!)", "[PASS] Balô Phản Lực Cứu Nguy [Q] (Thoát Rơi Vực!)")
	rowVIP.Text = if perks.HasVIP == true
		then L("[OWNED] Golden VIP Rope (x1.5 Coins)", "[ĐÃ MỞ KHÓA] Dây Thừng Vàng VIP (x1.5 Xu)")
		else L("[PASS] Golden VIP Rope (x1.5 Coins & Gold Tag)", "[PASS] Dây Thừng Vàng VIP (x1.5 Xu & Bảng Tên Vàng)")
	rowHelmet.Text = if perks.HasHelmet == true
		then L("[OWNED] Heavy Safety Helmet (-40% Knockback)", "[ĐÃ MỞ KHÓA] Mũ Bảo Hộ Chống Văng (-40%)")
		else L("[PASS] Heavy Safety Helmet (-40% Hammer Knockback)", "[PASS] Mũ Bảo Hộ Chống Văng (-40% Lực Hất Búa Đập)")

	-- Đồng bộ trạng thái Bộ Sưu Tập Hiệu Ứng Dây Thừng cá nhân (Mở khóa / Trang bị / Đang dùng)
	local unlockedMap: { [string]: unknown } = if typeof(perks.UnlockedRopeSkins) == "table"
		then (perks.UnlockedRopeSkins :: { [string]: unknown })
		else {}
	local equippedSkin = if typeof(perks.EquippedRopeSkin) == "string" then perks.EquippedRopeSkin else "Default"
	local hasVIP = perks.HasVIP == true

	for _, skinId in ipairs(GameConfig.ROPE_SKIN_ORDER) do
		local lbl = ropeSkinLabels[skinId]
		local skinSpec = GameConfig.ROPE_SKINS[skinId]
		if lbl and skinSpec then
			local skinName = Locale.RopeSkinName(skinId, currentLang)
			local isUnlocked = (skinId == "Default")
				or (skinSpec.RequiresVIP and hasVIP)
				or (unlockedMap[skinId] == true)
			if equippedSkin == skinId and isUnlocked then
				lbl.Text = L("[EQUIPPED] ", "[ĐANG DÙNG] ") .. skinName
			elseif isUnlocked then
				lbl.Text = L("[EQUIP] ", "[TRANG BỊ] ") .. skinName
			elseif skinSpec.RequiresVIP then
				lbl.Text = "[VIP] " .. skinName .. L(" (VIP Pass)", " (Mở qua Gói VIP)")
			else
				lbl.Text = string.format("[%s: %d] %s", coinTag, skinSpec.CostCoins, skinName)
			end
		end
	end

	-- Đồng bộ trạng thái Kho Vệt Chạy 3D Cá Nhân (Carrier Trails)
	local unlockedTrailMap: { [string]: unknown } = if typeof(perks.UnlockedTrails) == "table"
		then (perks.UnlockedTrails :: { [string]: unknown })
		else {}
	local equippedTrail = if typeof(perks.EquippedTrail) == "string" then perks.EquippedTrail else "None"
	for _, trailId in ipairs(GameConfig.CARRIER_TRAIL_ORDER) do
		local tLbl = trailLabels[trailId]
		local tSpec = GameConfig.CARRIER_TRAILS[trailId]
		if tLbl and tSpec then
			local tName = Locale.TrailName(trailId, currentLang)
			local isOwned = (trailId == "None") or (unlockedTrailMap[trailId] == true)
			if equippedTrail == trailId and isOwned then
				tLbl.Text = L("[EQUIPPED] ", "[ĐANG DÙNG] ") .. tName
			elseif isOwned then
				tLbl.Text = L("[EQUIP] ", "[TRANG BỊ] ") .. tName
			else
				tLbl.Text = string.format("[%s: %d] %s", coinTag, tSpec.CostCoins, tName)
			end
		end
	end

	-- Đồng bộ tiến độ & trạng thái nhận thưởng Nhiệm Vụ Hàng Ngày
	local qProgMap: { [string]: unknown } = if typeof(perks.DailyQuestProgress) == "table"
		then (perks.DailyQuestProgress :: { [string]: unknown })
		else {}
	local qClaimMap: { [string]: unknown } = if typeof(perks.DailyQuestClaimed) == "table"
		then (perks.DailyQuestClaimed :: { [string]: unknown })
		else {}
	local claimableCount = 0
	local claimedCount = 0

	for _, qId in ipairs(GameConfig.DAILY_QUEST_ORDER) do
		local uiRow = questRowUIs[qId]
		local qSpec = GameConfig.DAILY_QUESTS[qId]
		if uiRow and qSpec then
			local prog = math.min(qSpec.Target, tonumber(qProgMap[qId]) or 0)
			local claimed = qClaimMap[qId] == true
			uiRow.ProgressLbl.Text = string.format(
				L("Progress: %d / %d %s  |  Reward: +%d Coins", "Tiến độ: %d / %d %s  |  Thưởng: +%d Xu"),
				prog,
				qSpec.Target,
				Locale.QuestUnit(qId, currentLang),
				qSpec.RewardCoins
			)
			if claimed then
				claimedCount += 1
				uiRow.ClaimBtn.Text = L("CLAIMED", "ĐÃ NHẬN")
				uiRow.ClaimBtn.BackgroundColor3 = Color3.fromRGB(45, 88, 66)
				uiRow.ClaimBtn.TextColor3 = Color3.fromRGB(165, 235, 190)
			elseif prog >= qSpec.Target then
				claimableCount += 1
				uiRow.ClaimBtn.Text = string.format(L("CLAIM +%d C", "NHẬN +%d XU"), qSpec.RewardCoins)
				uiRow.ClaimBtn.BackgroundColor3 = Color3.fromRGB(42, 178, 96)
				uiRow.ClaimBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			else
				uiRow.ClaimBtn.Text = L("IN PROGRESS", "ĐANG LÀM")
				uiRow.ClaimBtn.BackgroundColor3 = Color3.fromRGB(58, 68, 86)
				uiRow.ClaimBtn.TextColor3 = Color3.fromRGB(210, 222, 240)
			end
		end
	end

	-- Đồng bộ trạng thái Quà Điểm Danh 7 Ngày Liên Tiếp
	local canClaimLogin = perks.DailyLoginCanClaim == true
	local loginDay = math.clamp(tonumber(perks.DailyLoginDay) or 1, 1, totalLoginDays)
	local loginClaimedCount = math.clamp(tonumber(perks.DailyLoginClaimedCount) or 0, 0, totalLoginDays)

	loginHeaderLbl.Text = string.format(
		L("Daily login streak: %d / %d days", "Điểm danh liên tiếp: %d / %d ngày"),
		loginClaimedCount,
		totalLoginDays
	)
	if canClaimLogin then
		loginClaimBtn.Text = string.format(L("CLAIM DAY %d", "NHẬN NGÀY %d"), loginDay)
		loginClaimBtn.BackgroundColor3 = Color3.fromRGB(42, 178, 96)
		loginClaimBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	else
		loginClaimBtn.Text = L("CLAIMED", "ĐÃ NHẬN")
		loginClaimBtn.BackgroundColor3 = Color3.fromRGB(45, 88, 66)
		loginClaimBtn.TextColor3 = Color3.fromRGB(165, 235, 190)
	end

	for dIdx, tile in ipairs(loginDayTiles) do
		if dIdx <= loginClaimedCount then
			tile.Box.BackgroundColor3 = Color3.fromRGB(32, 74, 54)
			tile.Stroke.Color = Color3.fromRGB(80, 215, 130)
			tile.Stroke.Thickness = 1.4
			tile.DayLbl.TextColor3 = Color3.fromRGB(145, 245, 175)
		elseif canClaimLogin and dIdx == loginDay then
			tile.Box.BackgroundColor3 = Color3.fromRGB(76, 58, 22)
			tile.Stroke.Color = Color3.fromRGB(255, 220, 70)
			tile.Stroke.Thickness = 2.2
			tile.DayLbl.TextColor3 = Color3.fromRGB(255, 240, 145)
		else
			tile.Box.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
			tile.Stroke.Color = Color3.fromRGB(65, 78, 102)
			tile.Stroke.Thickness = 1.2
			tile.DayLbl.TextColor3 = Color3.fromRGB(175, 195, 220)
		end
	end

	local totalClaimable = claimableCount + (if canClaimLogin then 1 else 0)
	if totalClaimable > 0 then
		btnQuests.Text = string.format(L("CLAIM (%d)", "NHẬN QUÀ (%d)"), totalClaimable)
		btnQuests.BackgroundColor3 = Color3.fromRGB(42, 175, 95)
	else
		btnQuests.Text = string.format(L("QUESTS (%d/%d)", "NHIỆM VỤ (%d/%d)"), claimedCount, #GameConfig.DAILY_QUEST_ORDER)
		btnQuests.BackgroundColor3 = Color3.fromRGB(36, 98, 145)
	end

	-- Đồng bộ trạng thái Thành Tích & Huy Hiệu Vĩnh Viễn
	local achMap: { [string]: unknown } = if typeof(perks.UnlockedAchievements) == "table"
		then (perks.UnlockedAchievements :: { [string]: unknown })
		else {}
	local rescuesDone = tonumber(perks.RescuesCompleted) or 0
	for _, achId in ipairs(GameConfig.ACHIEVEMENT_ORDER) do
		local aRow = achievementRowUIs[achId]
		local aSpec = GameConfig.ACHIEVEMENTS[achId]
		if aRow and aSpec then
			local baseDesc = Locale.AchievementDesc(achId, currentLang)
			if achId == "GuardianAngel" then
				aRow.DescLbl.Text = string.format("%s (%d/5) (+%d %s)", baseDesc, math.min(5, rescuesDone), aSpec.RewardCoins, L("Coins", "Xu"))
			else
				aRow.DescLbl.Text = string.format("%s (+%d %s)", baseDesc, aSpec.RewardCoins, L("Coins", "Xu"))
			end
			if achMap[achId] == true then
				aRow.StatusLbl.Text = L("★ UNLOCKED", "★ ĐÃ ĐẠT")
				aRow.StatusLbl.BackgroundColor3 = Color3.fromRGB(165, 125, 24)
				aRow.StatusLbl.TextColor3 = Color3.fromRGB(255, 245, 195)
			else
				aRow.StatusLbl.Text = L("LOCKED", "CHƯA ĐẠT")
				aRow.StatusLbl.BackgroundColor3 = Color3.fromRGB(48, 54, 68)
				aRow.StatusLbl.TextColor3 = Color3.fromRGB(175, 190, 215)
			end
		end
	end
	-- Đồng bộ Thẻ Hồ Sơ Shipper Cá Nhân (Cấp bậc, Số chuyến, Kỷ lục Mét, Speedrun PB & Cứu Đồng Đội)
	local deliveriesDone = math.max(0, math.floor(tonumber(perks.DeliveriesCompleted) or 0))
	local bestMetersDone = math.max(0, math.floor(tonumber(perks.BestMeters) or 0))
	local bestRunSec = tonumber(perks.BestRunSeconds) or 0
	local rankTitle = Locale.RankTitle(deliveriesDone, currentLang)
	local vipTag = if hasVIP then "[VIP] " else ""
	profileRankLbl.Text = string.format(L("Rank: %s%s", "Cấp bậc: %s%s"), vipTag, rankTitle)
	profileRankLbl.TextColor3 = if hasVIP then Color3.fromRGB(255, 222, 75) else Color3.fromRGB(215, 238, 255)
	statDeliveriesVal.Text = tostring(deliveriesDone)
	statBestMetersVal.Text = string.format("%dM", bestMetersDone)
	statBestRunVal.Text = if bestRunSec > 0 then formatRunClock(bestRunSec, true) else "—"
	statRescuesVal.Text = tostring(rescuesDone)

	-- Chỉ tự mở Thẻ Hướng Dẫn 1 lần cho người chơi mới tinh (chưa hoàn thành chuyến nào & chưa móc dây)
	if not onboardingGuideAutoShown and not onboardingGuideDismissed and not titleOverlay.Visible then
		onboardingGuideAutoShown = true
		if
			deliveriesDone == 0
			and bestMetersDone < 100
			and localPlayer:GetAttribute("IsTethered") ~= true
			and not shopModal.Visible
			and not questModal.Visible
			and not setModal.Visible
			and not summaryCard.Visible
		then
			onboardingCard.Visible = true
		end
	end
end

local function switchLanguage()
	currentLang = if currentLang == "vi" then "en" else "vi"
	localPlayer:SetAttribute("Lang", currentLang)
	actionRemote:FireServer("SetLang_" .. currentLang)
	playUiFeedback(1.5, 0.16)
	applyStaticLocalization()
	if lastPerksPayload then
		applyPerksToUi(lastPerksPayload)
	end
	WaypointController.update(
		currentLang,
		lastCheckpointMeters,
		localPlayer:GetAttribute("IsTethered") == true,
		lastIsFinished,
		titleOverlay.Visible,
		reduceMotion
	)
	showBanner(
		if currentLang == "vi" then "Đã chuyển ngôn ngữ sang TIẾNG VIỆT (VI)!" else "Switched language to ENGLISH (Global)!",
		Color3.fromRGB(130, 230, 255)
	)
end

btnLang.Activated:Connect(switchLanguage)
btnSetLang.Activated:Connect(switchLanguage)
titleLangBtn.Activated:Connect(switchLanguage)

applyStaticLocalization()

RemotesInit.GetEvent("PlayerPerksSync").OnClientEvent:Connect(function(perks: { [string]: unknown })
	unlockTitleOverlay()
	lastPerksPayload = perks
	applyPerksToUi(perks)
end)

RemotesInit.GetEvent("DeliveryStateUpdate").OnClientEvent:Connect(function(snap: { [string]: unknown })
	unlockTitleOverlay()
	local isStorm = snap.IsStormMode == true
	if isStorm ~= isStormAmbient then
		isStormAmbient = isStorm
		refreshAmbientWind()
	end
	local modId = if typeof(snap.ModifierId) == "string" then snap.ModifierId else "Normal"
	local modTag = Locale.ModifierShortTag(modId, currentLang)
	local modSpec = GameConfig.RUN_MODIFIERS[modId]
	local modePrefix = ""
	if isStorm then
		modePrefix ..= L("[STORM x1.5] ", "[BÃO TỐ x1.5] ")
	end
	if modTag ~= "" then
		modePrefix ..= "[" .. modTag .. "] "
	end
	local runSec = tonumber(snap.RunSeconds) or 0
	local timerSuffix = if snap.RunTimerStarted == true or runSec > 0
		then "  |  " .. formatRunClock(runSec, false)
		else ""
	local metersVal = tonumber(snap.Meters) or 0
	local targetM = math.max(1, tonumber(snap.TargetMeters) or 500)
	local integrityPct = tonumber(snap.IntegrityPct) or 0
	local carriersCount = tonumber(snap.CarriersCount) or 0
	local cpMeters = tonumber(snap.CheckpointMeters) or 0
	local stageIdx = tonumber(snap.StageIndex) or 1
	local stageText = Locale.StageTitle(stageIdx, currentLang)
	headerLbl.Text = string.format("%s%d / %dM  |  %s%s", modePrefix, math.floor(metersVal), targetM, stageText, timerSuffix)
	topStroke.Color = if isStorm
		then Color3.fromRGB(225, 95, 255)
		elseif modSpec and modId ~= "Normal" then modSpec.Color
		else Color3.fromRGB(245, 185, 65)

	-- Cập nhật thanh Mini-Map 5 chặng & 5 chốt Checkpoint
	local ratio = math.clamp(metersVal / targetM, 0, 1)
	routeFill.Size = UDim2.fromScale(ratio, 1)
	routeFill.BackgroundColor3 = if isStorm then Color3.fromRGB(225, 95, 255) else Color3.fromRGB(75, 215, 255)
	cratePin.Position = UDim2.new(ratio, 0, 0.5, 0)

	local pChar = localPlayer.Character
	local pRoot = if pChar then pChar:FindFirstChild("HumanoidRootPart") else nil
	local pHum = if pChar then pChar:FindFirstChildOfClass("Humanoid") else nil
	if pRoot and pRoot:IsA("BasePart") and pHum and pHum.Health > 0 then
		local pMeters = math.clamp((4 - pRoot.Position.Z) / GameConfig.STUDS_PER_METER, 0, targetM)
		playerPin.Position = UDim2.new(pMeters / targetM, 0, 0.5, 0)
		playerPin.Visible = true
	else
		playerPin.Visible = false
	end

	local finished = snap.IsFinished == true
	lastCheckpointMeters = cpMeters
	lastIsFinished = finished
	WaypointController.update(
		currentLang,
		lastCheckpointMeters,
		localPlayer:GetAttribute("IsTethered") == true,
		lastIsFinished,
		titleOverlay.Visible,
		reduceMotion
	)
	for cpIdx = 1, 5 do
		local dot = cpDotList[cpIdx]
		if dot then
			local reached = (cpMeters >= cpIdx * 100) or (cpIdx == 5 and finished)
			dot.BackgroundColor3 = if reached
				then (if cpIdx == 5 then Color3.fromRGB(95, 250, 140) else Color3.fromRGB(95, 235, 255))
				else Color3.fromRGB(72, 84, 110)
		end
	end

	local bombSec = tonumber(snap.BombSeconds)
	local shieldSec = tonumber(snap.ShieldSeconds) or 0
	if finished then
		crateIntegrityLbl.Text = string.format(L("DELIVERED! (%d%%)", "VỀ ĐÍCH! (%d%%)"), integrityPct)
		crateIntegrityLbl.TextColor3 = Color3.fromRGB(95, 250, 145)
	elseif shieldSec > 0 then
		crateIntegrityLbl.Text = string.format(L("SHIELD: %ds | %d%%", "KHIÊN: %ds | %d%%"), shieldSec, integrityPct)
		crateIntegrityLbl.TextColor3 = Color3.fromRGB(95, 245, 255)
	elseif bombSec ~= nil then
		local urgentBomb = snap.BombArmed == true and bombSec <= 10
		crateIntegrityLbl.Text = string.format(L("BOMB: %ds | %d%%", "BOM: %ds | %d%%"), bombSec, integrityPct)
		crateIntegrityLbl.TextColor3 = if urgentBomb or integrityPct <= 30
			then Color3.fromRGB(255, 80, 80)
			else Color3.fromRGB(255, 185, 115)
	else
		crateIntegrityLbl.Text = string.format(L("CRATE: %d%%", "THÙNG: %d%%"), integrityPct)
		crateIntegrityLbl.TextColor3 = if integrityPct <= 30
			then Color3.fromRGB(255, 80, 80)
			else Color3.fromRGB(115, 240, 150)
	end
	crewBonusLbl.Text = string.format(L("CREW: %d/4 (CP: %dM)", "KHIÊNG: %d/4 (Trạm: %dM)"), carriersCount, cpMeters)

	local tethered = localPlayer:GetAttribute("IsTethered") == true
	btnRope.Text = if tethered then L("UNHOOK [R]", "THÁO DÂY [R]") else L("HOOK ROPE [R]", "MÓC DÂY [R]")
	btnRope.BackgroundColor3 = if tethered then Color3.fromRGB(55, 165, 95) else Color3.fromRGB(215, 140, 35)

	-- Hiển thị đếm ngược hồi chiêu trực quan ngay trên nút Phản Lực [Q] và Đẩy Bạn [G] (tần suất 5Hz gọn nhẹ)
	local now = os.clock()
	local jpReadyAt = tonumber(localPlayer:GetAttribute("JetpackReadyAt")) or 0
	if jpReadyAt > now then
		btnJetpack.Text = string.format(L("JETPACK (%ds)", "PHẢN LỰC (%ds)"), math.ceil(jpReadyAt - now))
		btnJetpack.BackgroundColor3 = Color3.fromRGB(48, 74, 98)
	else
		local inDangerEdge = false
		if hasJetpackOwned and pRoot and pRoot:IsA("BasePart") and pHum and pHum.Health > 0 then
			local rx = math.abs(pRoot.Position.X)
			local ry = pRoot.Position.Y
			local rz = pRoot.Position.Z
			local nearestCpZ = math.floor((rz / 300) + 0.5) * 300
			local onCheckpointPad = (nearestCpZ <= -300 and nearestCpZ >= -1500)
				and math.abs(rz - nearestCpZ) <= 17
				and rx <= 15.5
			local onDepotPad = (rz >= -11 and rx <= 19.0)
			inDangerEdge = (ry < -1.2) or (not onDepotPad and not onCheckpointPad and rx >= 11.5)
		end
		if inDangerEdge then
			local pulse = (math.floor(now * 5) % 2) == 0
			btnJetpack.Text = L("SAVE NOW [Q]!", "CỨU NGAY [Q]!")
			btnJetpack.BackgroundColor3 = if pulse then Color3.fromRGB(255, 195, 40) else Color3.fromRGB(30, 230, 225)
		else
			btnJetpack.Text = L("JETPACK [Q]", "PHẢN LỰC [Q]")
			btnJetpack.BackgroundColor3 = if hasJetpackOwned
				then Color3.fromRGB(28, 165, 215)
				else Color3.fromRGB(54, 108, 148)
		end
	end

	if trollReadyAtClock > now then
		btnTroll.Text = string.format(L("SHOVE (%ds)", "ĐẨY BẠN (%ds)"), math.ceil(trollReadyAtClock - now))
		btnTroll.BackgroundColor3 = Color3.fromRGB(82, 52, 102)
	else
		btnTroll.Text = string.format(L("SHOVE (%d) [G]", "ĐẨY BẠN (%d) [G]"), cachedTrollCharges or 1)
		btnTroll.BackgroundColor3 = Color3.fromRGB(145, 55, 195)
	end
end)

RemotesInit.GetEvent("GameBannerAlert").OnClientEvent:Connect(showBanner)

-- 7. Mũi Tên La Bàn Gió Đèo Nhấp Nháy Trực Quan (Cảnh báo sớm 2s -> Gió đang thổi -> Tự ẩn)
local windCompassToken = 0
local function setWindCompassVisible(visible: boolean)
	windCompassFrame.Visible = visible
	syncBannerOffset()
end

local function formatWindWarnText(dir: number, remainSec: number): string
	local sec = math.max(1, remainSec)
	if dir < 0 then
		return string.format(L("<<< WIND BLOWING LEFT (%ds)", "<<< GIÓ SẮP TẠT TRÁI (%ds)"), sec)
	else
		return string.format(L("WIND BLOWING RIGHT (%ds) >>>", "GIÓ SẮP TẠT PHẢI (%ds) >>>"), sec)
	end
end

RemotesInit.GetEvent("WindAlertEvent").OnClientEvent:Connect(function(phase: string, dir: number, duration: number?)
	windCompassToken += 1
	local cur = windCompassToken

	if phase == "Clear" or dir == 0 then
		setWindCompassVisible(false)
		return
	end

	local totalDur = if typeof(duration) == "number" and duration > 0 then duration else 2.0
	setWindCompassVisible(true)

	if phase == "Warn" then
		local startClock = os.clock()
		windCompassLbl.Text = formatWindWarnText(dir, math.ceil(totalDur))

		task.spawn(function()
			local flash = false
			while windCompassToken == cur do
				local elapsed = os.clock() - startClock
				if elapsed >= (totalDur + 0.5) then
					setWindCompassVisible(false)
					break
				end
				local remainSec = math.ceil(math.max(0.1, totalDur - elapsed))
				windCompassLbl.Text = formatWindWarnText(dir, remainSec)
				flash = not flash
				if flash then
					windCompassFrame.BackgroundColor3 = Color3.fromRGB(165, 58, 22)
					windCompassStroke.Color = Color3.fromRGB(255, 235, 95)
					windCompassLbl.TextColor3 = Color3.fromRGB(255, 250, 200)
				else
					windCompassFrame.BackgroundColor3 = Color3.fromRGB(52, 26, 16)
					windCompassStroke.Color = Color3.fromRGB(255, 115, 45)
					windCompassLbl.TextColor3 = Color3.fromRGB(255, 205, 85)
				end
				task.wait(0.18)
			end
		end)
	elseif phase == "Gust" then
		local gustText = if dir < 0
			then L("<<< WIND GUST LEFT! HOLD ON! <<<", "<<< GIÓ ĐANG TẠT TRÁI! GHÌ CHẶT! <<<")
			else L(">>> WIND GUST RIGHT! HOLD ON! >>>", ">>> GIÓ ĐANG TẠT PHẢI! GHÌ CHẶT! >>>")
		windCompassLbl.Text = gustText

		local startClock = os.clock()
		task.spawn(function()
			local flash = false
			while windCompassToken == cur do
				if (os.clock() - startClock) >= totalDur then
					setWindCompassVisible(false)
					break
				end
				flash = not flash
				if flash then
					windCompassFrame.BackgroundColor3 = Color3.fromRGB(18, 95, 145)
					windCompassStroke.Color = Color3.fromRGB(125, 240, 255)
					windCompassLbl.TextColor3 = Color3.fromRGB(235, 252, 255)
				else
					windCompassFrame.BackgroundColor3 = Color3.fromRGB(16, 48, 82)
					windCompassStroke.Color = Color3.fromRGB(55, 185, 255)
					windCompassLbl.TextColor3 = Color3.fromRGB(145, 230, 255)
				end
				task.wait(0.12)
			end
		end)
	end
end)

-- 8. Bảng Tổng Kết Hợp Đồng Đỉnh Đèo 500M (Hiển thị suốt 10s nghỉ & tự đóng khi xuất kho kiện hàng mới)
local summaryToken = 0
RemotesInit.GetEvent("DeliverySummaryEvent").OnClientEvent:Connect(function(payload: { [string]: unknown })
	summaryToken += 1
	local cur = summaryToken

	if typeof(payload) ~= "table" or payload.Action == "Hide" then
		summaryCard.Visible = false
		return
	end

	local cargoId = if typeof(payload.CargoId) == "string" then payload.CargoId else ""
	local cargoName = if cargoId ~= ""
		then Locale.CargoName(cargoId, currentLang)
		else tostring(payload.CargoName or L("Summit Cargo", "Kiện Hàng Đỉnh Đèo"))
	local carriers = tonumber(payload.CarriersCount) or 0
	local coopMult = tonumber(payload.CoopMultiplier) or 1.0
	local totalReward = tonumber(payload.TotalReward) or 0
	local hasVIP = payload.HasVIP == true
	local isStorm = payload.IsStormMode == true
	local modIdSummary = if typeof(payload.ModifierId) == "string" then payload.ModifierId else "Normal"
	local modTagSummary = Locale.ModifierShortTag(modIdSummary, currentLang)
	local modMultSummary = tonumber(payload.ModifierMultiplier) or 1.0
	local isPerfect = payload.IsPerfectDelivery == true
	local runSeconds = tonumber(payload.RunSeconds) or 0
	local bestRunSeconds = tonumber(payload.BestRunSeconds) or 0
	local isNewBestRun = payload.IsNewBestRun == true
	local usedAirLift = payload.UsedAirLift == true
	local intermissionSec = tonumber(payload.IntermissionSeconds) or GameConfig.INTERMISSION_SECONDS

	local namesList: { string } = {}
	if typeof(payload.Contributors) == "table" then
		for _, n in ipairs(payload.Contributors :: { unknown }) do
			if typeof(n) == "string" then
				table.insert(namesList, n)
			end
		end
	end
	local crewStr = if #namesList > 0 then table.concat(namesList, "  •  ") else localPlayer.DisplayName

	local rewardTag = L("TOTAL REWARD", "TỔNG THƯỞNG")
	if hasVIP then
		rewardTag ..= " (VIP)"
	end
	if isPerfect then
		rewardTag ..= L(" ★FLAWLESS", " ★HOÀN HẢO")
	end

	local timeLine = if usedAirLift
		then string.format(L("Time: %s (Airlift)", "Giờ: %s (Trực Thăng)"), formatRunClock(runSeconds, true))
		elseif isNewBestRun then string.format(L("Time: %s ★NEW PB!", "Giờ: %s ★KỶ LỤC MỚI!"), formatRunClock(runSeconds, true))
		elseif bestRunSeconds > 0 then string.format(L("Time: %s (PB: %s)", "Giờ: %s (PB: %s)"), formatRunClock(runSeconds, true), formatRunClock(bestRunSeconds, true))
		else string.format(L("Time: %s", "Thời gian: %s"), formatRunClock(runSeconds, true))

	local summaryPrefix = ""
	if isStorm then
		summaryPrefix ..= L("[STORM x1.5] ", "[BÃO TỐ x1.5] ")
	end
	if modMultSummary > 1.0 and modTagSummary ~= "" then
		summaryPrefix ..= "[" .. modTagSummary .. "] "
	end
	if summaryPrefix == "" then
		summaryPrefix = L("Delivered: ", "Kiện hàng đã giao: ")
	end
	summaryCargoLbl.Text = summaryPrefix .. cargoName
	summaryCoopLbl.Text = string.format(L("Crew: %d/4 | Co-op x%.2f\n%s", "Móc dây: %d/4 | Co-op x%.2f\n%s"), carriers, coopMult, timeLine)
	summaryCoopLbl.TextColor3 = if isNewBestRun then Color3.fromRGB(255, 232, 105) else Color3.fromRGB(125, 230, 255)
	summaryRewardLbl.Text = string.format(L("%s\n+%d Delivery Coins", "%s\n+%d Xu Giao Hàng"), rewardTag, totalReward)
	summaryCrewBox.Text = L("SQUAD CONTRIBUTORS:\n", "THÀNH VIÊN GÓP CÔNG:\n") .. crewStr
	codeBox:ReleaseFocus()
	shopModal.Visible = false
	questModal.Visible = false
	dismissOnboardingGuide()
	summaryCard.Visible = true
	playUiFeedback(1.18, 0.28)

	local startClock = os.clock()
	task.spawn(function()
		while summaryToken == cur and summaryCard.Visible do
			local remain = math.max(0, math.ceil(intermissionSec - (os.clock() - startClock)))
			summaryFooterLbl.Text = string.format(
				L("New cargo spawning at 0M Depot in %ds...", "Kiện hàng mới xuất kho tại Trạm 0M sau %ds..."),
				remain
			)
			if remain <= 0 then
				break
			end
			task.wait(0.25)
		end
	end)
end)

-- Xoay nhẹ preview 3D trong Shop (chỉ chạy khi shop mở & không bật Giảm Chuyển Động)
local previewAngle = 0
RunService.RenderStepped:Connect(function(dt: number)
	if shopModal.Visible and not reduceMotion then
		previewAngle += math.min(dt, 0.05) * 1.15
		for _, entry in ipairs(shopPreviewCams) do
			if entry.Cam.Parent then
				local a = previewAngle + entry.Phase
				entry.Cam.CFrame = CFrame.lookAt(
					Vector3.new(math.sin(a) * entry.Dist, entry.Height, math.cos(a) * entry.Dist),
					Vector3.zero
				)
			end
		end
	end
end)

-- Cập nhật Waypoint 3D mỗi 0.25s để khoảng cách & vị trí kiện hàng luôn mượt
task.spawn(function()
	while gui.Parent do
		WaypointController.update(
			currentLang,
			lastCheckpointMeters,
			localPlayer:GetAttribute("IsTethered") == true,
			lastIsFinished,
			titleOverlay.Visible,
			reduceMotion
		)
		task.wait(0.25)
	end
end)

-- Chủ động yêu cầu Server đồng bộ Perks/Skin/Nhiệm Vụ/Huy Hiệu ngay khi HUD khởi tạo xong (tránh hụt gói trên máy yếu)
actionRemote:FireServer("RequestSync")
