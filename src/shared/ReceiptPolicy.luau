--!strict
-- Chính sách giao dịch biên lai thuần cho Ragdoll Delivery Chaos (dùng chung cho server và unit test Lune).

local ReceiptPolicy = {}

export type Decision = "PurchaseGranted" | "NotProcessedYet"

export type ChargeLedger = {
	charges: number,
	reserved: number,
	receipts: { [string]: boolean },
}

-- Tách lượt đang chờ lưu bền vững khỏi lượt người chơi được phép sử dụng ngay.
function ReceiptPolicy.availableCharges(totalCharges: number, reservedCharges: number): number
	local safeTotal = if totalCharges == totalCharges then math.max(0, math.floor(totalCharges)) else 0
	local safeReserved = if reservedCharges == reservedCharges then math.max(0, math.floor(reservedCharges)) else 0
	return math.max(0, safeTotal - safeReserved)
end

-- Chỉ mở quyền dùng lượt sau khi biên lai và số lượt mới đã được lưu bền vững; nếu lưu lỗi luôn hoàn nguyên 100%.
function ReceiptPolicy.processPersistentGrant(
	ledger: ChargeLedger,
	purchaseId: string,
	delta: number,
	saveFn: () -> boolean
): Decision
	if purchaseId == "" or delta <= 0 then
		return "NotProcessedYet"
	end
	if ledger.receipts[purchaseId] == true then
		return if saveFn() then "PurchaseGranted" else "NotProcessedYet"
	end
	ledger.reserved += delta
	ledger.charges += delta
	ledger.receipts[purchaseId] = true
	local savedOk = saveFn()
	if savedOk then
		ledger.reserved = math.max(0, ledger.reserved - delta)
		return "PurchaseGranted"
	end
	ledger.charges = math.max(0, ledger.charges - delta)
	ledger.receipts[purchaseId] = nil
	ledger.reserved = math.max(0, ledger.reserved - delta)
	return "NotProcessedYet"
end

-- Với hiệu ứng tức thời trong phiên: ghi bền vững biên lai trước khi kích hiệu ứng; lưu lỗi không kích và không trừ Robux.
function ReceiptPolicy.processInstantReward(
	ledger: ChargeLedger,
	purchaseId: string,
	saveFn: () -> boolean,
	applyEffectFn: () -> boolean
): Decision
	if purchaseId == "" then
		return "NotProcessedYet"
	end
	if ledger.receipts[purchaseId] == true then
		return if saveFn() then "PurchaseGranted" else "NotProcessedYet"
	end
	ledger.receipts[purchaseId] = true
	if not saveFn() then
		ledger.receipts[purchaseId] = nil
		return "NotProcessedYet"
	end
	local applied = applyEffectFn()
	if not applied then
		ledger.receipts[purchaseId] = nil
		saveFn()
		return "NotProcessedYet"
	end
	return "PurchaseGranted"
end

return ReceiptPolicy
