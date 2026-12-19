local SS = StormScore
local Style = SS.Style
-- A sample tooltip next to the tooltip settings. It is drawn by the real tooltip code, so it always shows what the
-- switches do; hovering a switch marks its lines, and shows them faded while the switch is off.
local Preview = {}
SS.Preview = Preview

local W, LINE, PAD = 370, 15, 16
local STRIKE = { kind = "ability", spell = "Stormstrike", pct = 10 }
local STATS = { ITEM_MOD_STRENGTH_SHORT = 16, ITEM_MOD_AGILITY_SHORT = 8, ITEM_MOD_INTELLECT_SHORT = 12 }
local function sample(score, total, keyShare, keyLabel, effects)
	return { score = score, totalPct = total, keyShare = keyShare, keyLabel = keyLabel, fights = 193, bracketText = "55–57", source = "live", effects = effects, stats = STATS, oldLinks = {} }
end
local RES = {
	ENH = sample(31.4, 0.034, 0.097, "SS", { { effect = STRIKE, value = 0.0097 } }),
	RESTO = sample(12.1, -0.012, 0.65, "HW", {}),
	RAID = { dps = 8.3, dungeon = 11.9, rank = 1, dungeonRank = 3, totalPct = 0.03, effects = { { effect = STRIKE, value = 5.9 } } },
}
local TITLES = { "NORMAL", "MIT SHIFT", "AM GETRAGENEN ITEM" }

local function lines(detail, compare)
	local out = {}
	if not SS.TooltipShows(compare) then return out end
	local tip = { Show = function() end }
	function tip:AddLine(text, r, g, b) if text ~= " " then out[#out + 1] = { text, "", { r or 1, g or 1, b or 1 }, { 1, 1, 1 } } end end
	function tip:AddDoubleLine(left, right, r, g, b, r2, g2, b2) out[#out + 1] = { left, right, { r or 1, g or 1, b or 1 }, { r2 or 1, g2 or 1, b2 or 1 } } end
	SS.FillTooltip(tip, nil, RES, detail, compare)
	return out
end

-- the three tooltips, with one setting changed for the moment if key is given
local function render(key, value)
	local s = SS.Settings()
	local old = key and s[key]
	if key then s[key] = value end
	local ok, blocks = pcall(function()
		return { lines(s.tipAlways, false), not s.tipAlways and lines(true, false) or false, lines(false, true) }
	end)
	if key then s[key] = old end
	if not ok then error(blocks, 0) end
	return blocks
end

-- What to draw: blocks of lines, and the lines that belong to the hovered switch; faded: that switch is off
function Preview.Plan(key)
	local now = render()
	if not key or (key == "tipAlways" and not SS.Settings()[key]) then return now, {}, false end
	local on = SS.Settings()[key]
	local other = render(key, not on)
	local full, less, marked = on and now or other, on and other or now, {}
	for i, block in ipairs(full) do
		local rest = {}
		for _, line in ipairs(less[i] or {}) do rest[line[1] .. line[2]] = true end
		for _, line in ipairs(block or {}) do if not rest[line[1] .. line[2]] then marked[line] = true end end
	end
	return full, marked, not on
end

local frame
local function create(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetWidth(W)
	f:EnableMouse(true)
	Style.Panel(f)
	local title = Style.Font(f, 14)
	title:SetPoint("TOPLEFT", PAD, -14)
	title:SetText("Vorschau")
	local hint = Style.Font(f, 11, 0.45)
	hint:SetPoint("BOTTOMLEFT", PAD, 10)
	hint:SetText("Fahr über einen Schalter: Seine Zeilen leuchten auf.")
	f.rows = {}
	return f
end

local function paint(key)
	local blocks, marked, faded = Preview.Plan(key)
	local n, y = 0, 38
	local r, g, b = Style.Accent()
	local function put(left, right, color, color2, mark)
		n = n + 1
		local row = frame.rows[n]
		if not row then
			row = CreateFrame("Frame", nil, frame)
			row:SetHeight(LINE)
			row.wash = row:CreateTexture(nil, "BACKGROUND")
			row.wash:SetAllPoints()
			row.left, row.right = Style.Font(row, 11), Style.Font(row, 11)
			row.left:SetPoint("LEFT", 8, 0)
			row.right:SetPoint("RIGHT", -8, 0)
			frame.rows[n] = row
		end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", PAD - 8, -y)
		row:SetPoint("TOPRIGHT", 8 - PAD, -y)
		row.left:SetText(left)
		row.left:SetTextColor(color[1], color[2], color[3], color[4] or 1)
		row.right:SetText(right)
		row.right:SetTextColor(color2[1], color2[2], color2[3])
		row.wash:SetColorTexture(r, g, b, faded and 0.08 or 0.22)
		row.wash:SetShown(mark or false)
		row:SetAlpha(mark and faded and 0.45 or 1)
		row:Show()
		y = y + LINE
	end
	local white, dim = { 1, 1, 1 }, { 1, 1, 1, 0.4 }
	for i, block in ipairs(blocks) do
		if block then
			put(TITLES[i], "", dim, white)
			if #block == 0 then put("StormScore schreibt hier nichts.", "", dim, white)
			else put("Gürtel des Sturms", "Beispiel", { 0, 0.44, 0.87 }, { 0.5, 0.5, 0.5 }) end
			for _, line in ipairs(block) do put(line[1], line[2], line[3], line[4], marked[line]) end
			y = y + 10
		end
	end
	for i = n + 1, #frame.rows do frame.rows[i]:Hide() end
end

local hovered
function Preview.Hover(key)
	hovered = key
	if frame and frame:IsShown() then paint(key) end
end

-- docks to the settings window, on the side that has room
function Preview.Attach(window, shown)
	if not shown then
		if frame then frame:Hide() end
		return
	end
	frame = frame or create(window)
	frame:ClearAllPoints()
	local right = (window:GetRight() or 0) + W + 6 <= (UIParent:GetRight() or math.huge)
	frame:SetPoint("TOP" .. (right and "LEFT" or "RIGHT"), window, "TOP" .. (right and "RIGHT" or "LEFT"), right and 6 or -6, 0)
	frame:SetPoint("BOTTOM" .. (right and "LEFT" or "RIGHT"), window, "BOTTOM" .. (right and "RIGHT" or "LEFT"), right and 6 or -6, 0)
	frame.PaintAccent()
	frame:Show()
	paint(hovered)
end
