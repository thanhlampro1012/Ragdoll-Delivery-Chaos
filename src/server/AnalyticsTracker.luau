--!strict
-- Theo dõi Phễu Tân Thủ 4 bước & Dòng chảy kinh tế Xu Giao Hàng trên Roblox Creator Hub (AnalyticsService).
-- Toàn bộ lời gọi AnalyticsService đều bọc pcall và tự động bỏ qua an toàn khi chạy trong Roblox Studio.

local RunService = game:GetService("RunService")

local analyticsService: AnalyticsService? = nil
pcall(function()
	analyticsService = game:GetService("AnalyticsService")
end)

local AnalyticsTracker = {}

local CURRENCY_NAME = "Xu Giao Hang"

local ONBOARDING_STEPS: { [number]: string } = {
	[1] = "JoinedDepot",
	[2] = "FirstRopeHooked",
	[3] = "ReachedCheckpoint100M",
	[4] = "CompletedFirst500M",
}

local loggedStepsByPlayer: { [Player]: { [number]: boolean } } = {}

function AnalyticsTracker.CleanupPlayer(player: Player)
	loggedStepsByPlayer[player] = nil
end

function AnalyticsTracker.LogOnboardingStep(player: Player, step: number, persistedFlags: { [string]: boolean }?)
	local stepName = ONBOARDING_STEPS[step]
	if not stepName then
		return
	end

	local memSteps = loggedStepsByPlayer[player]
	if not memSteps then
		memSteps = {}
		loggedStepsByPlayer[player] = memSteps
	end

	local stepKey = tostring(step)
	if memSteps[step] == true or (persistedFlags ~= nil and persistedFlags[stepKey] == true) then
		memSteps[step] = true
		return
	end

	memSteps[step] = true
	if persistedFlags then
		persistedFlags[stepKey] = true
	end

	if RunService:IsStudio() then
		return
	end

	local svc = analyticsService
	if not svc then
		return
	end

	pcall(function()
		svc:LogOnboardingFunnelStepEvent(player, step, stepName)
	end)
end

function AnalyticsTracker.LogCoinSource(
	player: Player,
	amount: number,
	endingBalance: number,
	itemSku: string?,
	transactionType: string?
)
	local cleanAmount = math.floor(amount)
	if cleanAmount <= 0 or RunService:IsStudio() then
		return
	end

	local svc = analyticsService
	if not svc then
		return
	end

	local cleanBalance = math.max(0, math.floor(endingBalance))
	local txType = transactionType or Enum.AnalyticsEconomyTransactionType.Gameplay.Name
	pcall(function()
		svc:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Source,
			CURRENCY_NAME,
			cleanAmount,
			cleanBalance,
			txType,
			itemSku
		)
	end)
end

function AnalyticsTracker.LogCoinSink(
	player: Player,
	amount: number,
	endingBalance: number,
	itemSku: string?,
	transactionType: string?
)
	local cleanAmount = math.floor(amount)
	if cleanAmount <= 0 or RunService:IsStudio() then
		return
	end

	local svc = analyticsService
	if not svc then
		return
	end

	local cleanBalance = math.max(0, math.floor(endingBalance))
	local txType = transactionType or Enum.AnalyticsEconomyTransactionType.Shop.Name
	pcall(function()
		svc:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Sink,
			CURRENCY_NAME,
			cleanAmount,
			cleanBalance,
			txType,
			itemSku
		)
	end)
end

return AnalyticsTracker
