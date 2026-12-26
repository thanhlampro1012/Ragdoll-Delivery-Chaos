--!strict
-- tests/run.luau - Pure HudLayout unit tests (run via: lune run tests/run.luau)

local HudLayout = require("../src/client/HudLayout")
local ReceiptPolicy = require("../src/shared/ReceiptPolicy")

local passed = 0
local failed = 0
local failures: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(err))
	end
end

local function expect(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local SIZES = {
	{ 320, 568 },
	{ 360, 740 },
	{ 392, 844 },
	{ 844, 390 },
	{ 740, 360 },
	{ 768, 1024 },
	{ 1024, 768 },
	{ 1366, 768 },
	{ 1920, 1080 },
}
local INSETS = { 0, 36, 58 }

local function inside(r: HudLayout.Rect, x0: number, y0: number, w: number, h: number): boolean
	return r.x >= x0 and r.y >= y0 and r.x + r.w <= w and r.y + r.h <= h
end

test("HudLayout: main panels fit inside viewport (9 sizes x touch x 3 insets) & mobile widths match", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				expect(L.topBar.y >= inset, tag .. " topBar overlaps Roblox topbar")
				expect(L.utilityRow.w == L.bottomRow.w and L.bottomRow.w <= 420, tag .. " bottom/utility width mismatch")
				for _, r in ipairs({ L.topBar, L.utilityRow, L.bottomRow }) do
					expect(inside(r, 0, inset, w, h), tag .. string.format(" panel out (%d,%d,%d,%d)", r.x, r.y, r.w, r.h))
				end
			end
		end
	end
end)

test("HudLayout: topActionButtons has 2 rects >= 44px inside topBar and non-overlapping", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				expect(#L.topActionButtons == 2, tag .. " must have exactly 2 topActionButtons")
				for i, b in ipairs(L.topActionButtons) do
					expect(b.w >= 44 and b.h >= 44, tag .. " button < 44px")
					expect(inside(b, 0, 0, L.topBar.w, L.topBar.h), tag .. " button outside topBar")
					for j = i + 1, #L.topActionButtons do
						expect(not HudLayout.overlaps(b, L.topActionButtons[j]), tag .. " buttons overlap")
					end
				end
			end
		end
	end
end)

test("HudLayout: topBar, utilityRow and bottomRow do not overlap", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				local stack = { L.topBar, L.utilityRow, L.bottomRow }
				for i = 1, #stack do
					for j = i + 1, #stack do
						expect(not HudLayout.overlaps(stack[i], stack[j]), tag .. string.format(" stack[%d] overlaps stack[%d]", i, j))
					end
				end
			end
		end
	end
end)

test("HudLayout: all 4 modals fit inside [0..vw, insetTop..vh] with height >= 180", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				for _, m in ipairs({ L.shopModal, L.settingsModal, L.questModal, L.titleCard }) do
					expect(inside(m, 0, inset, w, h), tag .. string.format(" modal out (%d,%d,%d,%d)", m.x, m.y, m.w, m.h))
					expect(m.h >= 180, tag .. string.format(" modal too short (%d)", m.h))
				end
			end
		end
	end
end)

test("ReceiptPolicy: luu loi rollback chinh xac va chan tieu luot dang cho xac nhan", function()
	local ledger: ReceiptPolicy.ChargeLedger = { charges = 1, reserved = 0, receipts = {} }
	local availableDuringSave = -1
	local decFail = ReceiptPolicy.processPersistentGrant(ledger, "rcpt_001", 3, function()
		availableDuringSave = ReceiptPolicy.availableCharges(ledger.charges, ledger.reserved)
		return false -- mo phong DataStore loi
	end)
	expect(decFail == "NotProcessedYet", "luu loi phai tra NotProcessedYet")
	expect(availableDuringSave == 1, "trong luc dang luu khong duoc phep tieu 3 luot chua xac nhan")
	expect(ledger.charges == 1 and ledger.reserved == 0, "luu loi phai rollback ve dung 1 luot cu")
	expect(ledger.receipts["rcpt_001"] == nil, "luu loi phai huy danh dau receipt")
end)

test("ReceiptPolicy: luu thanh cong va replay cung ma tra PurchaseGranted nhung khong cong lan 2", function()
	local ledger: ReceiptPolicy.ChargeLedger = { charges = 1, reserved = 0, receipts = {} }
	local decOk = ReceiptPolicy.processPersistentGrant(ledger, "rcpt_002", 3, function()
		return true
	end)
	expect(decOk == "PurchaseGranted", "luu thanh cong phai tra PurchaseGranted")
	expect(ledger.charges == 4 and ledger.reserved == 0, "tong luot phai la 4")

	-- Gia lap nguoi choi da dung 2 luot, sau do Roblox replay lai cung ma rcpt_002
	ledger.charges -= 2
	local decReplay = ReceiptPolicy.processPersistentGrant(ledger, "rcpt_002", 3, function()
		return true
	end)
	expect(decReplay == "PurchaseGranted", "replay cung ma phai tra PurchaseGranted")
	expect(ledger.charges == 2, "replay khong duoc cong luot lan 2; da dung 2 + con lai 2 = 4")
end)

test("ReceiptPolicy: hieu ung tuc thoi chi kich hoat sau khi luu ben vung bien lai", function()
	local ledger: ReceiptPolicy.ChargeLedger = { charges = 0, reserved = 0, receipts = {} }
	local effectCalls = 0
	local decFail = ReceiptPolicy.processInstantReward(ledger, "rcpt_inst_1", function()
		return false
	end, function()
		effectCalls += 1
		return true
	end)
	expect(decFail == "NotProcessedYet" and effectCalls == 0, "luu bien lai loi thi khong duoc kich hieu ung")

	local decOk = ReceiptPolicy.processInstantReward(ledger, "rcpt_inst_1", function()
		return true
	end, function()
		effectCalls += 1
		return true
	end)
	expect(decOk == "PurchaseGranted" and effectCalls == 1, "luu thanh cong kich dung 1 lan")

	local decReplay = ReceiptPolicy.processInstantReward(ledger, "rcpt_inst_1", function()
		return true
	end, function()
		effectCalls += 1
		return true
	end)
	expect(decReplay == "PurchaseGranted" and effectCalls == 1, "replay khong kich hieu ung lan 2")
end)

print(string.format("Luau tests: %d passed, %d failed", passed, failed))
for _, f in ipairs(failures) do
	print("  FAIL " .. f)
end
if failed > 0 then
	error(string.format("%d test(s) failed", failed))
end
