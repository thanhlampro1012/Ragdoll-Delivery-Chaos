--!strict
-- Cấu hình cân bằng trung tâm cho Game 07: Khiêng Hàng Vật Lý Co-op (Ragdoll Delivery Chaos)
-- Phiên bản v2.3 Cross-Audited Hardened (Tối ưu thuật toán Recommended For You 28 ngày & Roblox Moments)

local GameConfig = {}

GameConfig.UPDATE_TITLE = "Update 1.3 - Biến Thể Đèo, Vệt Chạy 3D & Kho Hàng 0M"

-- 1. Thông số đường đèo vận chuyển 500M (3 studs = 1.0 Mét hiển thị; Tổng chiều dài = 1,500 studs theo trục -Z)
GameConfig.STUDS_PER_METER = 3.0
GameConfig.TARGET_DISTANCE_M = 500
GameConfig.CHECKPOINT_INTERVAL_M = 100
GameConfig.MAX_CARRIERS_PER_CRATE = 4
GameConfig.ROPE_BASE_LENGTH = 14.0
GameConfig.ROPE_GLOVE_BONUS = 3.5
GameConfig.ROPE_SNAP_OVERSTRETCH = 7.5 -- Quá ngưỡng này dây tự tuột an toàn thay vì giật lag vật lý
GameConfig.INTERMISSION_SECONDS = 10

-- 2. Vật lý Kiện Hàng & Lực Kéo Lò Xo Giảm Chấn (Server Damped Spring-Rope Physics)
GameConfig.CRATE = {
	BaseMaxIntegrity = 100,
	SafeFollowSlackStuds = 5.2, -- Khoảng cách đệm an toàn để thùng không húc vào gót chân người kéo
	SoloTargetSpeed = 17.5, -- 1 người kéo Solo vẫn di chuyển ổn định ở tốc độ người đi bộ
	BonusSpeedPerExtraCarrier = 2.2, -- Mỗi đồng đội phụ kéo tăng tốc mượt mà lên tới ~24.1 studs/s
	DampingGainKP = 5.0, -- Hệ số điều tốc tỷ lệ F = m * kP * (v_desired - v_current)
	MaxPullForceBase = 16500, -- Giới hạn lực kéo cơ sở (nhân lũy thừa 0.75 theo số người để không văng thùng)
	MaxHorizontalSpeed = 25.0,
	ImpactDeltaVThreshold = 24.0, -- Ngưỡng giảm tốc đột ngột (Delta-V) khi va đập tường/búa mới trừ máu thùng
	ImpactDamageScale = 0.62,
	HazardDirectHitDamage = 24.0, -- Sát thương cố định mỗi lần bị Búa/Thanh Quét đập trúng (có hồi chiêu 0.85s)
	VoidFallY = -28, -- Rơi khỏi cầu treo xuống vực -> Nổ và hồi về Checkpoint gần nhất!
	PerfectDeliveryMinPct = 80, -- Giao hàng lên 500M còn >= 80% Độ Bền -> Thưởng Hoàn Hảo +20% Xu!
	PerfectDeliveryMultiplier = 1.20,
}

-- 2B. Chế Độ Đèo Bão Tố (Hardcore Storm Mode tại Trạm 0M -> +50% Xu Giao Hàng)
GameConfig.STORM_MODE = {
	RewardMultiplier = 1.5,
	MaxToggleMeters = 25, -- Chỉ cho phép bật/tắt trước khi rời Trạm 0M quá 25M để chống gian lận x1.5 Xu phút chót!
	ToggleCooldownSeconds = 2.5,
	WindCycleSeconds = 6.5, -- Gió thổi nhanh hơn (bình thường 9.0s, vẫn cảnh báo trước 2.0s)
	WindForceMultiplier = 1.32,
	PendulumSpeedMultiplier = 1.25,
	SpinnerSpeedMultiplier = 1.22,
	BoulderIntervalMultiplier = 0.72,
	BoulderSpeedMultiplier = 1.20,
}

-- 2C. 5 Biến Thể Chuyến Hàng Ngẫu Nhiên (Dynamic Run Modifiers — Tạo bất ngờ & giá trị chơi lại vô hạn mỗi chuyến 500M!)
export type RunModifierSpec = {
	Id: string,
	DisplayName: string,
	ShortTag: string,
	Description: string,
	RewardMultiplier: number,
	Weight: number,
	Gravity: number,
	WindForceMultiplier: number,
	SlipperyBrakeScale: number,
	EnableMeteors: boolean,
	Color: Color3,
}

GameConfig.RUN_MODIFIER_ORDER = { "Normal", "LowGravity", "GoldenRush", "SlipperyChaos", "MeteorShower" } :: { string }

GameConfig.RUN_MODIFIERS = {
	Normal = {
		Id = "Normal",
		DisplayName = "Nắng Chiều Đẹp Trời",
		ShortTag = "",
		Description = "Thời tiết tiêu chuẩn, lý tưởng để phá kỷ lục Speedrun!",
		RewardMultiplier = 1.0,
		Weight = 35,
		Gravity = 196.2,
		WindForceMultiplier = 1.0,
		SlipperyBrakeScale = 1.0,
		EnableMeteors = false,
		Color = Color3.fromRGB(245, 185, 65),
	},
	LowGravity = {
		Id = "LowGravity",
		DisplayName = "Trọng Lực Mặt Trăng",
		ShortTag = "MẶT TRĂNG x1.25",
		Description = "Trọng lực giảm mạnh! Nhảy siêu cao & thùng nảy bồng bềnh (+25% Xu)!",
		RewardMultiplier = 1.25,
		Weight = 20,
		Gravity = 128.0,
		WindForceMultiplier = 0.88,
		SlipperyBrakeScale = 1.0,
		EnableMeteors = false,
		Color = Color3.fromRGB(130, 195, 255),
	},
	GoldenRush = {
		Id = "GoldenRush",
		DisplayName = "Giờ Vàng Săn Xu",
		ShortTag = "GIỜ VÀNG x1.5",
		Description = "Đợt giao hàng siêu giá trị! Cộng thẳng x1.5 Xu Giao Hàng ở Đích 500M!",
		RewardMultiplier = 1.50,
		Weight = 15,
		Gravity = 196.2,
		WindForceMultiplier = 1.05,
		SlipperyBrakeScale = 1.0,
		EnableMeteors = false,
		Color = Color3.fromRGB(255, 222, 62),
	},
	SlipperyChaos = {
		Id = "SlipperyChaos",
		DisplayName = "Băng Giá Tràn Đèo",
		ShortTag = "BĂNG GIÁ x1.35",
		Description = "Thùng hàng trượt mượt khắp 5 chặng & gió mạnh hơn (+35% Xu)!",
		RewardMultiplier = 1.35,
		Weight = 15,
		Gravity = 196.2,
		WindForceMultiplier = 1.15,
		SlipperyBrakeScale = 0.25,
		EnableMeteors = false,
		Color = Color3.fromRGB(115, 238, 255),
	},
	MeteorShower = {
		Id = "MeteorShower",
		DisplayName = "Mưa Thiên Thạch",
		ShortTag = "THIÊN THẠCH x1.4",
		Description = "Né vòng tròn đỏ cảnh báo thiên thạch rơi dọc đường đèo (+40% Xu)!",
		RewardMultiplier = 1.40,
		Weight = 15,
		Gravity = 196.2,
		WindForceMultiplier = 1.0,
		SlipperyBrakeScale = 1.0,
		EnableMeteors = true,
		Color = Color3.fromRGB(255, 118, 72),
	},
} :: { [string]: RunModifierSpec }

-- 3. Cơ chế Té Ngã Vật Lý Hài Hước (Ragdoll Tumble) & Đẩy Bạn Bè [G]
GameConfig.RAGDOLL = {
	DefaultDuration = 2.0,
	BootsReducedDuration = 1.25, -- Sở hữu Giày Đinh Chống Trượt đứng dậy nhanh hơn!
	HelmetKnockbackMultiplier = 0.60, -- Mũ Bảo Hộ giảm 40% lực hất văng xuống vực
	TrollShoveRadius = 14.0,
	TrollShoveImpulse = 54.0,
	TrollCooldownSeconds = 12.0,
	JetpackUpwardImpulse = 68.0,
	JetpackForwardBoost = -18.0,
	JetpackCooldownSeconds = 9.0,
}

-- 3B. Cơ chế Quăng Dây Cứu Đồng Đội Sắp Rơi Vực (Teammate Rescue Tether - Không dùng RopeConstraint giữa 2 Client)
GameConfig.RESCUE = {
	EdgeThresholdX = 6.5, -- Trượt sát mép cầu |X| >= 6.5 studs hoặc đang ngã Ragdoll sẽ hiện nút cứu khẩn cấp
	MaxActivationDistance = 13.0,
	BeamDuration = 0.9, -- Thời gian hiển thị tia Beam xanh ngọc cứu hộ
	RewardCoins = 15, -- Thưởng nóng +15 Xu Giao Hàng tinh thần đồng đội cho người cứu
	StreakStepBonusCoins = 5, -- Mỗi lần cứu liên tiếp trong cùng chuyến +5 Xu (tối đa +10 Xu = 25 Xu/lần)
	MaxStreakBonusCoins = 10,
	CooldownSeconds = 6.0, -- Hồi chiêu chống farm Xu liên tục trên cùng một đồng đội
	PullFlightTime = 0.45, -- Thời gian bay vòng cung kéo đồng đội vọt về vị trí an toàn
}

GameConfig.MILESTONE_RECORD_BONUS_COINS = 10 -- Thưởng thêm +10 Xu khi lần đầu phá kỷ lục cá nhân mốc 100M..400M!

-- 3C. Đá Tảng Lăn Đỉnh Đèo Chặng 5 (415M -> 490M) & Đệm Bạt Lò Xo Vượt Nhanh (Chặng 2 & Chặng 4)
export type BouncePadLocationSpec = {
	Name: string,
	Position: Vector3,
}

GameConfig.HAZARDS = {
	CrateDirectHitCooldown = 0.85,
	PlayerHazardHitCooldown = 1.6,
	RollingBoulder = {
		TriggerZoneZ = -1220, -- Nằm hoàn toàn ngoài mép đảo an toàn Checkpoint 400M (-1217) để người nghỉ không bị đá cán!
		SpawnIntervalSeconds = 6.5, -- Chu kỳ sinh 1 khối cầu đá lăn mỗi 6.5 giây
		DiameterStuds = 5.2, -- Đường kính khối cầu đá 5.2 studs
		LanesX = { -9, 0, 9 } :: { number }, -- 3 làn X ngẫu nhiên trên Dốc Đích Chặng 5
		StartZ = -1482, -- Thả ngay trước cổng Đích 500M (không chui vào trong đảo Đích -1483)
		EndZ = -1220, -- Dừng sạch ngay trước đảo Checkpoint 400M (-1217)
		RollSpeedStudsPerSec = 42.0, -- Quãng đường 262 studs / 42 ≈ 6.24s, dọn sạch trước mốc Debris 8.0s
		LifetimeSeconds = 8.0, -- Chốt chặn Debris:AddItem(..., 8.0) chống rò rỉ bộ nhớ
		PlayerKnockbackImpulse = 58.0,
		CrateKnockbackSpeed = 34.0,
		BannerAlertCooldown = 18.0,
	},
	BouncePads = {
		UpwardVelocity = 62.0, -- Đỉnh nhảy ~12.8 studs: vọt qua đầu Búa Quả Lắc & Thanh Quét mà không chạm vòm khung
		ForwardVelocity = -34.0, -- Lướt tới trước ~21.5 studs theo hướng -Z vượt gọn chướng ngại vật
		CooldownSeconds = 1.15,
		PadSize = Vector3.new(5.2, 0.9, 5.2),
		Locations = {
			{ Name = "BouncePad_Stage2", Position = Vector3.new(8.4, 0.45, -396) }, -- Mép khó Chặng 2 (trước Búa #2)
			{ Name = "BouncePad_Stage4", Position = Vector3.new(-9.4, 0.45, -996) }, -- Mép khó Chặng 4 (trước Thanh Quét #2)
		} :: { BouncePadLocationSpec },
	},
	GlassBridge = {
		CrackDurationSeconds = 1.45, -- Nứt cảnh báo 1.45s (Solo tốc độ 17.5 studs/s đi hết ô 18.4 studs trong ~1.05s)
		RespawnSeconds = 4.0, -- Kính tự tái tạo sau 4 giây để cả Solo lẫn Co-op không bao giờ bị kẹt đường
		Rows = 7,
		LanesX = { -8.0, 0.0, 8.0 } :: { number },
		StartZ = -764.3,
		RowSpacingZ = 18.6,
		TileSize = Vector3.new(7.8, 1.6, 18.4),
	},
}

-- 4. Danh sách 5 Loại Kiện Hàng Luân Phiên Theo Chuyến (Có thuộc tính đàn hồi vật lý & cơ chế đặc trưng riêng)
export type CargoTypeSpec = {
	Id: string,
	DisplayName: string,
	BaseRewardCoins: number,
	MaxIntegrity: number,
	Elasticity: number,
	Friction: number,
	Color: Color3,
	Material: Enum.Material,
	Size: Vector3,
	ImpactPitch: number,
	FuseSeconds: number?,
}

GameConfig.CARGO_TYPES = {
	{
		Id = "NitroBarrelCrate",
		DisplayName = "Thùng Nitro Dễ Nổ",
		BaseRewardCoins = 145,
		MaxIntegrity = 100,
		Elasticity = 0.18,
		Friction = 0.38,
		Color = Color3.fromRGB(225, 65, 45),
		Material = Enum.Material.Metal,
		Size = Vector3.new(4.2, 3.6, 4.2),
		ImpactPitch = 0.95,
	},
	{
		Id = "CrystalCore",
		DisplayName = "Lõi Pha Lê Dị Giới",
		BaseRewardCoins = 180,
		MaxIntegrity = 95,
		Elasticity = 0.25,
		Friction = 0.32,
		Color = Color3.fromRGB(85, 210, 255),
		Material = Enum.Material.Neon,
		Size = Vector3.new(3.8, 4.0, 3.8),
		ImpactPitch = 1.55,
	},
	{
		Id = "RoyalGoldSafe",
		DisplayName = "Két Vàng Hoàng Gia",
		BaseRewardCoins = 230,
		MaxIntegrity = 130,
		Elasticity = 0.10,
		Friction = 0.45,
		Color = Color3.fromRGB(245, 195, 55),
		Material = Enum.Material.DiamondPlate,
		Size = Vector3.new(4.6, 3.8, 4.4),
		ImpactPitch = 0.62,
	},
	{
		Id = "SlimeBioTank",
		DisplayName = "Bình Slime Đàn Hồi",
		BaseRewardCoins = 165,
		MaxIntegrity = 115,
		Elasticity = 0.68, -- Nảy tưng tưng đúng chất Bình Slime Đàn Hồi!
		Friction = 0.30,
		Color = Color3.fromRGB(105, 235, 115),
		Material = Enum.Material.SmoothPlastic,
		Size = Vector3.new(4.2, 3.8, 4.2),
		ImpactPitch = 1.32,
	},
	{
		Id = "TimeBombCrate",
		DisplayName = "Kiện Hàng Bom Hẹn Giờ",
		BaseRewardCoins = 260, -- Thưởng cao nhất 260 Xu khi chạy đua hẹn giờ qua từng trạm 100M!
		MaxIntegrity = 105,
		Elasticity = 0.22,
		Friction = 0.34,
		Color = Color3.fromRGB(255, 55, 85),
		Material = Enum.Material.Neon,
		Size = Vector3.new(4.1, 3.7, 4.1),
		ImpactPitch = 1.18,
		FuseSeconds = 48.0, -- 48s mỗi chặng 100M, tự nạp lại đầy khi mở trạm Checkpoint mới!
	},
} :: { CargoTypeSpec }

-- 5. Tên 5 Phân Đoạn Địa Hình Vật Lý (0M -> 500M)
GameConfig.STAGE_ZONES = {
	{ StartM = 0, EndM = 100, Title = "Chặng 1: Cầu Treo Gió Tạt" },
	{ StartM = 100, EndM = 200, Title = "Chặng 2: Thung Lũng Búa Đập Vật Lý" },
	{ StartM = 200, EndM = 300, Title = "Chặng 3: Sàn Băng Trơn & Cầu Kính Vỡ" },
	{ StartM = 300, EndM = 400, Title = "Chặng 4: Trục Quét Xoay Liên Hoàn" },
	{ StartM = 400, EndM = 500, Title = "Chặng 5: Dốc Đích Đỉnh Đèo 500M" },
}

-- 6. Cửa Hàng Nâng Cấp Vĩnh Viễn & Tiêu Hao Bằng Xu Giao Hàng (F2P Economy Loop)
export type UpgradeSpec = {
	Id: string,
	DisplayName: string,
	CostCoins: number,
	IsConsumable: boolean,
	Description: string,
}

GameConfig.UPGRADES = {
	MagnetGloves = {
		Id = "MagnetGloves",
		DisplayName = "Găng Tay Nam Châm (+25% Lực Kéo & Dây Dài)",
		CostCoins = 150,
		IsConsumable = false,
		Description = "Tăng lực kéo kiện hàng và tăng chiều dài dây thừng an toàn thêm +3.5 studs.",
	},
	SpikedBoots = {
		Id = "SpikedBoots",
		DisplayName = "Giày Đinh Leo Đèo (+Tốc Chạy & Đứng Dậy 1.25s)",
		CostCoins = 220,
		IsConsumable = false,
		Description = "Chạy nhanh hơn trên băng trơn và giảm thời gian nằm ngã Ragdoll xuống 1.25s.",
	},
	BubbleWrapPatch = {
		Id = "BubbleWrapPatch",
		DisplayName = "Bọc Bong Bóng Chống Sốc (+50% Độ Bền Thùng)",
		CostCoins = 110,
		IsConsumable = true,
		Description = "Dán bọc khí hồi ngay +50% Độ Nguyên Vẹn cho kiện hàng đang khiêng.",
	},
	LuckyCharm = {
		Id = "LuckyCharm",
		DisplayName = "Bùa May Mắn Shipper (+15% Xu Vĩnh Viễn)",
		CostCoins = 600,
		IsConsumable = false,
		Description = "Cộng vĩnh viễn +15% Xu Giao Hàng ở mọi Trạm Checkpoint, cứu đồng đội và Đích 500M (cộng dồn VIP!).",
	},
} :: { [string]: UpgradeSpec }

-- 6B. Bộ Sưu Tập Hiệu Ứng Dây Thừng Cá Nhân (Meta-Progression F2P bằng Xu Giao Hàng + Dây Vàng VIP)
export type RopeSkinSpec = {
	Id: string,
	DisplayName: string,
	CostCoins: number,
	RequiresVIP: boolean,
	ColorStart: Color3,
	ColorEnd: Color3,
	LightEmission: number,
}

GameConfig.ROPE_SKIN_ORDER = { "Default", "ElectricCyan", "MagmaOrange", "NeonEmerald", "GoldenVIP" } :: { string }

GameConfig.ROPE_SKINS = {
	Default = {
		Id = "Default",
		DisplayName = "Dây Thừng Cổ Điển",
		CostCoins = 0,
		RequiresVIP = false,
		ColorStart = Color3.fromRGB(215, 165, 95),
		ColorEnd = Color3.fromRGB(190, 140, 75),
		LightEmission = 0,
	},
	ElectricCyan = {
		Id = "ElectricCyan",
		DisplayName = "Dây Điện Từ Xanh",
		CostCoins = 180,
		RequiresVIP = false,
		ColorStart = Color3.fromRGB(45, 225, 255),
		ColorEnd = Color3.fromRGB(145, 248, 255),
		LightEmission = 0.75,
	},
	MagmaOrange = {
		Id = "MagmaOrange",
		DisplayName = "Dây Dung Nham Lửa",
		CostCoins = 320,
		RequiresVIP = false,
		ColorStart = Color3.fromRGB(255, 110, 25),
		ColorEnd = Color3.fromRGB(255, 205, 55),
		LightEmission = 0.8,
	},
	NeonEmerald = {
		Id = "NeonEmerald",
		DisplayName = "Dây Ngọc Lục Bảo",
		CostCoins = 500,
		RequiresVIP = false,
		ColorStart = Color3.fromRGB(35, 245, 130),
		ColorEnd = Color3.fromRGB(140, 255, 190),
		LightEmission = 0.85,
	},
	GoldenVIP = {
		Id = "GoldenVIP",
		DisplayName = "Dây Vàng VIP Hoàng Kim",
		CostCoins = 0,
		RequiresVIP = true,
		ColorStart = Color3.fromRGB(255, 215, 55),
		ColorEnd = Color3.fromRGB(255, 245, 150),
		LightEmission = 0.7,
	},
} :: { [string]: RopeSkinSpec }

-- 6B2. Kho Vệt Chạy 3D Cá Nhân (Carrier Trails — Mục tiêu cày Xu dài hạn D7–D28, 100% GPU native 60 FPS!)
export type CarrierTrailSpec = {
	Id: string,
	DisplayName: string,
	CostCoins: number,
	ColorStart: Color3,
	ColorMid: Color3?,
	ColorEnd: Color3,
	IsRainbow: boolean?,
}

GameConfig.CARRIER_TRAIL_ORDER = {
	"None",
	"CloudMist",
	"CyberBolt",
	"SolarFlame",
	"GalaxyStar",
	"RainbowSummit",
} :: { string }

GameConfig.CARRIER_TRAILS = {
	None = {
		Id = "None",
		DisplayName = "Tắt Vệt Chạy",
		CostCoins = 0,
		ColorStart = Color3.fromRGB(165, 175, 195),
		ColorEnd = Color3.fromRGB(140, 150, 170),
	},
	CloudMist = {
		Id = "CloudMist",
		DisplayName = "Vệt Mây Trắng Đỉnh Đèo",
		CostCoins = 250,
		ColorStart = Color3.fromRGB(245, 250, 255),
		ColorEnd = Color3.fromRGB(155, 222, 255),
	},
	CyberBolt = {
		Id = "CyberBolt",
		DisplayName = "Vệt Tia Chớp Điện Từ",
		CostCoins = 450,
		ColorStart = Color3.fromRGB(45, 245, 255),
		ColorMid = Color3.fromRGB(70, 155, 255),
		ColorEnd = Color3.fromRGB(150, 95, 255),
	},
	SolarFlame = {
		Id = "SolarFlame",
		DisplayName = "Vệt Lửa Hoàng Hôn",
		CostCoins = 750,
		ColorStart = Color3.fromRGB(255, 238, 90),
		ColorMid = Color3.fromRGB(255, 145, 42),
		ColorEnd = Color3.fromRGB(245, 58, 52),
	},
	GalaxyStar = {
		Id = "GalaxyStar",
		DisplayName = "Vệt Ngân Hà Tím",
		CostCoins = 1200,
		ColorStart = Color3.fromRGB(245, 125, 255),
		ColorMid = Color3.fromRGB(145, 85, 255),
		ColorEnd = Color3.fromRGB(75, 210, 255),
	},
	RainbowSummit = {
		Id = "RainbowSummit",
		DisplayName = "Vệt Cầu Vồng Huyền Thoại",
		CostCoins = 2000,
		ColorStart = Color3.fromRGB(255, 85, 95),
		ColorMid = Color3.fromRGB(95, 245, 155),
		ColorEnd = Color3.fromRGB(130, 135, 255),
		IsRainbow = true,
	},
} :: { [string]: CarrierTrailSpec }

-- 6C. Hệ Thống Giftcode Cộng Đồng (Kiểm tra Server & lưu RedeemedCodes trong DataStore)
export type GiftcodeSpec = {
	RewardType: string,
	Amount: number,
	Description: string,
}

GameConfig.GIFTCODES = {
	SHIPPER500 = {
		RewardType = "Coins",
		Amount = 120,
		Description = "+120 Xu Giao Hàng",
	},
	TROLLBRO = {
		RewardType = "TrollCharges",
		Amount = 2,
		Description = "+2 Lượt Đẩy Bạn Bè [G]",
	},
	UPDATE11 = {
		RewardType = "Coins",
		Amount = 100,
		Description = "+100 Xu Giao Hàng (Quà Update 1.1)",
	},
} :: { [string]: GiftcodeSpec }

-- 6D. Nhiệm Vụ Hàng Ngày (Daily Quests - Tự làm mới theo ngày UTC để giữ chân D1/D7/D28)
export type DailyQuestSpec = {
	Id: string,
	Title: string,
	Target: number,
	RewardCoins: number,
	UnitLabel: string,
}

GameConfig.DAILY_QUEST_ORDER = { "Reach300M", "TeamRescueOrWin", "CompleteDelivery" } :: { string }

GameConfig.DAILY_QUESTS = {
	Reach300M = {
		Id = "Reach300M",
		Title = "Vượt mốc 300M Đèo Tử Thần",
		Target = 300,
		RewardCoins = 90,
		UnitLabel = "M",
	},
	TeamRescueOrWin = {
		Id = "TeamRescueOrWin",
		Title = "Cứu đồng đội hoặc về đích 500M",
		Target = 2,
		RewardCoins = 110,
		UnitLabel = "lần",
	},
	CompleteDelivery = {
		Id = "CompleteDelivery",
		Title = "Hoàn thành 1 chuyến Đỉnh Đèo 500M",
		Target = 1,
		RewardCoins = 130,
		UnitLabel = "chuyến",
	},
} :: { [string]: DailyQuestSpec }

-- 6D2. Quà Điểm Danh 7 Ngày Liên Tiếp (Daily Login Streak - Giữ chân D1/D7, tự xoay vòng sau Ngày 7)
export type DailyLoginRewardSpec = {
	Day: number,
	Coins: number,
	TrollCharges: number,
	ShortLabel: string,
}

GameConfig.DAILY_LOGIN_REWARDS = {
	{ Day = 1, Coins = 50, TrollCharges = 0, ShortLabel = "50 Xu" },
	{ Day = 2, Coins = 75, TrollCharges = 0, ShortLabel = "75 Xu" },
	{ Day = 3, Coins = 90, TrollCharges = 1, ShortLabel = "90+1G" },
	{ Day = 4, Coins = 110, TrollCharges = 0, ShortLabel = "110 Xu" },
	{ Day = 5, Coins = 140, TrollCharges = 0, ShortLabel = "140 Xu" },
	{ Day = 6, Coins = 170, TrollCharges = 0, ShortLabel = "170 Xu" },
	{ Day = 7, Coins = 250, TrollCharges = 2, ShortLabel = "250+2G" },
} :: { DailyLoginRewardSpec }

-- 6D3. Hô Hiệu Co-op Nhanh 1 Chạm Cho Mobile & PC (Bong bóng nổi 3D trên đầu nhân vật, chống spam 2.5s)
export type CalloutSpec = {
	Id: string,
	ButtonText: string,
	BubbleText: string,
	Color: Color3,
	Pitch: number,
}

GameConfig.CALLOUT_COOLDOWN_SECONDS = 2.5
GameConfig.CALLOUT_ORDER = { "Callout_Go", "Callout_Stop", "Callout_Help" } :: { string }

GameConfig.CALLOUTS = {
	Callout_Go = {
		Id = "Callout_Go",
		ButtonText = "TIẾN!",
		BubbleText = "KÉO TIẾN LÊN!!",
		Color = Color3.fromRGB(75, 240, 145),
		Pitch = 1.28,
	},
	Callout_Stop = {
		Id = "Callout_Stop",
		ButtonText = "DỪNG!",
		BubbleText = "DỪNG LẠI!! BẪY!!",
		Color = Color3.fromRGB(255, 212, 65),
		Pitch = 0.94,
	},
	Callout_Help = {
		Id = "Callout_Help",
		ButtonText = "CỨU!",
		BubbleText = "CỨU TÔI VỚI!!",
		Color = Color3.fromRGB(255, 92, 112),
		Pitch = 1.55,
	},
} :: { [string]: CalloutSpec }

-- 6E. Hệ Thống Thành Tích & Huy Hiệu Vĩnh Viễn (Lưu DataStore + tự gọi BadgeService khi có RobloxBadgeId > 0)
export type AchievementSpec = {
	Id: string,
	Title: string,
	Description: string,
	RewardCoins: number,
	RobloxBadgeId: number,
}

GameConfig.ACHIEVEMENT_ORDER = { "FirstSummit500M", "StormSurvivor", "GuardianAngel", "PerfectShipper" } :: { string }

GameConfig.ACHIEVEMENTS = {
	FirstSummit500M = {
		Id = "FirstSummit500M",
		Title = "Chinh Phục Đỉnh Đèo 500M",
		Description = "Hoàn thành chuyến giao hàng 500M đầu tiên",
		RewardCoins = 100,
		RobloxBadgeId = 0,
	},
	StormSurvivor = {
		Id = "StormSurvivor",
		Title = "Vượt Đèo Bão Tố Hardcore",
		Description = "Giao hàng tới 500M trong Chế Độ Đèo Bão Tố",
		RewardCoins = 180,
		RobloxBadgeId = 0,
	},
	GuardianAngel = {
		Id = "GuardianAngel",
		Title = "Thiên Thần Quăng Dây",
		Description = "Kéo cứu đồng đội thoát vực đủ 5 lần",
		RewardCoins = 120,
		RobloxBadgeId = 0,
	},
	PerfectShipper = {
		Id = "PerfectShipper",
		Title = "Shipper Hoàn Hảo",
		Description = "Về đích 500M giữ nguyên độ bền thùng >= 80%",
		RewardCoins = 120,
		RobloxBadgeId = 0,
	},
} :: { [string]: AchievementSpec }

-- 7. Hệ thống Cấp Bậc Shipper 3D Trên Đầu Nhân Vật
GameConfig.CARRIER_RANKS = {
	{ MinDeliveries = 20, Title = "Huyền Thoại Shipper Đèo Tử Thần" },
	{ MinDeliveries = 8, Title = "Tổ Trưởng Khuân Vác" },
	{ MinDeliveries = 2, Title = "Shipper Chuyên Nghiệp" },
	{ MinDeliveries = 0, Title = "Thực Tập Sinh Khuân Vác" },
}

-- 7B. 3 Cấp Bậc Đồ Họa Tối Ưu Máy Yếu -> 9.5+ Cinematic (Chuyển nóng 1 chạm phía Client, 0 lag spike!)
export type GraphicsTierSpec = {
	Id: string,
	ShortLabel: string,
	DisplayName: string,
	GlobalShadows: boolean,
	EnableColorGrade: boolean,
	EnableBloom: boolean,
	BloomScale: number,
	EnableSunRays: boolean,
	SunRaysScale: number,
	EnableDOF: boolean,
	EnableClouds: boolean,
	AtmosphereScale: number,
	ShowHighDetailParts: boolean,
	AmbientVfxRateScale: number,
	AnimateDecor: boolean,
	EnvReflectScale: number,
	ButtonColor: Color3,
}

GameConfig.GRAPHICS_TIER_ORDER = { "Low", "Medium", "High" } :: { string }

GameConfig.GRAPHICS_TIERS = {
	Low = {
		Id = "Low",
		ShortLabel = "THẤP",
		DisplayName = "THẤP (Siêu Mượt 60 FPS — Tối Ưu Máy RAM 2GB)",
		GlobalShadows = false,
		EnableColorGrade = false,
		EnableBloom = false,
		BloomScale = 0,
		EnableSunRays = false,
		SunRaysScale = 0,
		EnableDOF = false,
		EnableClouds = false,
		AtmosphereScale = 0.55,
		ShowHighDetailParts = false,
		AmbientVfxRateScale = 0,
		AnimateDecor = false,
		EnvReflectScale = 0.25,
		ButtonColor = Color3.fromRGB(74, 88, 108),
	},
	Medium = {
		Id = "Medium",
		ShortLabel = "VỪA",
		DisplayName = "VỪA (Cân Bằng Đẹp & Mát Máy Cho Mobile)",
		GlobalShadows = true,
		EnableColorGrade = true,
		EnableBloom = true,
		BloomScale = 0.72,
		EnableSunRays = true,
		SunRaysScale = 0.65,
		EnableDOF = false,
		EnableClouds = true,
		AtmosphereScale = 0.85,
		ShowHighDetailParts = false,
		AmbientVfxRateScale = 0.45,
		AnimateDecor = true,
		EnvReflectScale = 0.65,
		ButtonColor = Color3.fromRGB(42, 118, 148),
	},
	High = {
		Id = "High",
		ShortLabel = "CAO",
		DisplayName = "CAO (9.5+ Cinematic: Đổ Bóng, Tuyết, Mây 3D & DOF)",
		GlobalShadows = true,
		EnableColorGrade = true,
		EnableBloom = true,
		BloomScale = 1.0,
		EnableSunRays = true,
		SunRaysScale = 1.0,
		EnableDOF = true,
		EnableClouds = true,
		AtmosphereScale = 1.0,
		ShowHighDetailParts = true,
		AmbientVfxRateScale = 1.0,
		AnimateDecor = true,
		EnvReflectScale = 1.0,
		ButtonColor = Color3.fromRGB(168, 116, 28),
	},
} :: { [string]: GraphicsTierSpec }

-- 8. Bảng Âm Thanh 3D & Nhạc Nền BGM (Official Roblox APM Library)
GameConfig.SOUNDS = {
	RopeSnap = "rbxassetid://9119713951",
	RagdollBonk = "rbxassetid://9114487369",
	CrateExplosion = "rbxassetid://9114221580",
	CheckpointChime = "rbxassetid://9114488653",
	WindGust = "rbxassetid://9114223996",
	BackgroundMusic = "rbxassetid://1837879082", -- "Paradise Falls" (Roblox APM Library — vui tươi, phiêu lưu; có thể đổi 1 dòng tại đây)
}

return GameConfig
