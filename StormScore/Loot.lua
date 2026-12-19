local SS = StormScore
local NAME = { ENH = "Enhancement", RESTO = "Restoration" }

local function pctText(x)
	local s = ("%+.1f %%"):format(x * 100)
	return (x < -0.0005 and "|cffff4040" or "|cff1eff00") .. s .. "|r"
end

-- Small panel next to a group-loot roll frame: per spec chevrons + %, and what it replaces.
local function GetPanel(lootFrame)
	if lootFrame.stormScore then return lootFrame.stormScore end
	local p = CreateFrame("Frame", nil, lootFrame, "BackdropTemplate")
	p:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	p:SetBackdropColor(0.04, 0.05, 0.10, 0.95)
	p:SetPoint("LEFT", lootFrame, "RIGHT", 4, 0)
	p.rows = {}
	for _, spec in ipairs(SS.SPECS) do
		local row = CreateFrame("Frame", nil, p)
		row:SetSize(200, 18)
		row.chev = SS.Chevrons:New(row, 1)
		row.chev:SetPoint("LEFT", 0, 0)
		row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.text:SetPoint("LEFT", 28, 0)
		p.rows[spec] = row
	end
	p.vs = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	lootFrame.stormScore = p
	return p
end

local function OnLootShow(lootFrame)
	local s = SS.Settings()
	local link = s.loot and lootFrame.rollID and GetLootRollItemLink(lootFrame.rollID)
	local levels, res = SS.Chevrons:LevelsFor(link)
	local p = GetPanel(lootFrame)
	if not (levels and (s.arrowENH or s.arrowRESTO)) then p:Hide() return end
	local width, y = 0, 6
	for _, spec in ipairs(SS.SPECS) do
		local row = p.rows[spec]
		local only = { [spec] = levels[spec] }
		row.chev:SetLevels(only)
		row.chev:Show() -- keep alignment even with 0 chevrons
		local raid = SS.Raid.Spec(spec) == "RAID" and res.RAID
		row.text:SetText(raid and SS.Raid.DPS(raid.dps) .. " Raid 60" or ("%s %s"):format(pctText(res[spec].totalPct), NAME[spec]))
		if levels[spec] == 0 then row.text:SetTextColor(0.62, 0.62, 0.62) else row.text:SetTextColor(1, 1, 1) end
		row:SetShown(s["arrow" .. spec])
		if row:IsShown() then
			row:SetPoint("TOPLEFT", 8, -y)
			y, width = y + 18, math.max(width, row.text:GetStringWidth() + 30)
		end
	end
	local olds = res.ENH.oldLinks
	p.vs:SetPoint("TOPLEFT", 30, -y)
	p.vs:SetText(#olds > 0 and ("vs. " .. table.concat(olds, " + ")) or "vs. leerer Slot")
	width = math.max(width, p.vs:GetStringWidth() + 38)
	p:SetSize(width + 8, y + 22)
	p:Show()
end

local function Hook()
	for i = 1, 4 do
		local f = _G["GroupLootFrame" .. i]
		if f and not f.stormScoreHooked then
			f.stormScoreHooked = true
			f:HookScript("OnShow", OnLootShow)
		end
	end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", Hook)
