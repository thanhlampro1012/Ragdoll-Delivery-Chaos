--!strict
-- src/client/HudLayout.luau
-- Pure HUD layout calculator for Ragdoll Delivery Chaos (no Roblox globals; tested in Lune).

export type Rect = { x: number, y: number, w: number, h: number }

export type Layout = {
	compact: boolean,
	topBar: Rect,
	topActionButtons: { Rect },
	utilityRow: Rect,
	bottomRow: Rect,
	shopModal: Rect,
	settingsModal: Rect,
	questModal: Rect,
	titleCard: Rect,
	minTap: number,
}

local HudLayout = {}

local MARGIN = 8
HudLayout.MIN_TAP = 44

local function rect(x: number, y: number, w: number, h: number): Rect
	return {
		x = math.floor(x + 0.5),
		y = math.floor(y + 0.5),
		w = math.floor(w + 0.5),
		h = math.floor(h + 0.5),
	}
end

local function centerModal(vw: number, vh: number, insetTop: number, maxW: number, maxH: number): Rect
	local minY = insetTop + 4
	local availH = math.max(180, vh - minY - 8)
	local w = math.min(vw - 16, maxW)
	local h = math.min(availH, maxH)
	local y = minY + math.floor((availH - h) / 2)
	return rect((vw - w) / 2, y, w, h)
end

function HudLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y
end

function HudLayout.compute(vw: number, vh: number, _touch: boolean, insetTop: number): Layout
	local compact = vw < 520
	local topY = insetTop + 6
	local barW = math.min(vw - MARGIN * 2, 495)
	local barH = 92
	local topPanel = rect((vw - barW) / 2, topY, barW, barH)

	local topActionButtons: { Rect } = {
		rect(barW - 98, 4, HudLayout.MIN_TAP, HudLayout.MIN_TAP),
		rect(barW - 48, 4, HudLayout.MIN_TAP, HudLayout.MIN_TAP),
	}

	local botW = math.min(vw - MARGIN * 2, 396)
	local botH = 44
	local bottomRow = rect((vw - botW) / 2, vh - botH - MARGIN, botW, botH)

	local utilH = 28
	local utilityRow = rect((vw - botW) / 2, bottomRow.y - utilH - 6, botW, utilH)

	local shopModal = centerModal(vw, vh, insetTop, 445, 336)
	local settingsModal = centerModal(vw, vh, insetTop, 420, 286)
	local questModal = centerModal(vw, vh, insetTop, 445, 310)
	local titleCard = centerModal(vw, vh, insetTop, 430, 264)

	return {
		compact = compact,
		topBar = topPanel,
		topActionButtons = topActionButtons,
		utilityRow = utilityRow,
		bottomRow = bottomRow,
		shopModal = shopModal,
		settingsModal = settingsModal,
		questModal = questModal,
		titleCard = titleCard,
		minTap = HudLayout.MIN_TAP,
	}
end

return HudLayout
