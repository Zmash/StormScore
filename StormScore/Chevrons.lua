local SS = StormScore
local Chevrons = {}
SS.Chevrons = Chevrons

Chevrons.COLOR = { ENH = { 0.25, 0.63, 1.00 }, RESTO = { 0.25, 0.86, 0.35 } }
Chevrons.THRESHOLDS = { 0.01, 0.02, 0.03 } -- levels 1, 2, 3

-- Textures: white body + black outline, tinted per spec. Level 1/2 = chevrons, level 3 = one bold chevron (same height as 2).
local TEX = "Interface\\AddOns\\StormScore\\Media\\Chevron"
local LEVEL3 = "Interface\\AddOns\\StormScore\\Media\\Level3" -- one bold chevron
local CS, STEP = 12, 5 -- chevron size and vertical step, in UI units at scale 1

function SS.UpgradeLevel(pct)
	local level = 0
	-- round like the tooltip (0.1 %), so "+1.0%" never shows without an arrow
	pct = pct and math.floor(pct * 1000 + 0.5) / 1000
	for i, t in ipairs(Chevrons.THRESHOLDS) do
		if pct and pct >= t - 1e-9 then level = i end
	end
	return level
end

local function NewColumn(f, s)
	local col = { tex = {} }
	col.arrow = f:CreateTexture(nil, "OVERLAY", nil, 7)
	col.arrow:SetTexture(LEVEL3)
	col.arrow:SetSize(CS * s, (CS + STEP) * s)
	for k = 1, 2 do
		local t = f:CreateTexture(nil, "OVERLAY", nil, 7)
		t:SetTexture(TEX)
		t:SetSize(CS * s, CS * s)
		col.tex[k] = t
	end
	return col
end

local function PlaceColumn(f, col, xRight, level, c)
	local s = f.scale
	local count = level >= 3 and 0 or level
	col.arrow:SetShown(level >= 3)
	if level >= 3 then
		col.arrow:ClearAllPoints()
		col.arrow:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", xRight, 0)
		col.arrow:SetVertexColor(c[1], c[2], c[3], 1)
	end
	for k, t in ipairs(col.tex) do
		t:SetShown(k <= count)
		if k <= count then
			t:ClearAllPoints()
			t:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", xRight, (k - 1) * STEP * s)
			t:SetVertexColor(c[1], c[2], c[3], 1)
		end
	end
end

-- Widget with up to 2 columns (ENH left, RESTO right), packed to the right edge.
function Chevrons:New(parent, scale)
	scale = scale or 1
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(CS * 2 * scale, (CS + STEP) * scale)
	f.scale = scale
	f.cols = { ENH = NewColumn(f, scale), RESTO = NewColumn(f, scale) }
	f.SetLevels = Chevrons.SetLevels
	return f
end

-- levels = { ENH = 0..3, RESTO = 0..3 }; returns true if anything is shown
function Chevrons.SetLevels(f, levels)
	local s = f.scale
	local e, r = levels.ENH or 0, levels.RESTO or 0
	local right, left = CS * 2 * s, CS * s
	PlaceColumn(f, f.cols.ENH, (r > 0) and left or right, e, Chevrons.COLOR.ENH)
	PlaceColumn(f, f.cols.RESTO, right, r, Chevrons.COLOR.RESTO)
	local shown = e > 0 or r > 0
	f:SetShown(shown)
	return shown
end

-- Levels for an item link (0 for a spec whose arrows are switched off), or nil if it can't be compared (yet)
function Chevrons:LevelsFor(link)
	local res = link and SS.Score:Compare(link)
	if not res then return nil end
	local enh = res[SS.Raid.Spec("ENH")] or res.ENH
	local s = SS.Settings()
	return { ENH = s.arrowENH and SS.UpgradeLevel(enh.totalPct) or 0, RESTO = s.arrowRESTO and SS.UpgradeLevel(res.RESTO.totalPct) or 0 }, res
end
