local SS = StormScore
local Style = SS.Style
-- Settings window in Oathbreaker's layout: sidebar with pages, switches and steppers, changelog page

local SIDEBAR_W, PAGE_TOP, ROW_H, LOG_ROW_H, LOG_HEAD_H = 140, 44, 44, 50, 28
local W, H = 580, 484
local ICON = "Interface\\Icons\\Ability_Shaman_Stormstrike"

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function step(key, by, lo, hi)
	return function(d)
		local s = SS.Settings()
		s[key] = clamp(s[key] + d * by, lo, hi)
		SS.OnSettingsChanged()
	end
end

local PAGES = {
	{ name = "BiS-Liste", open = function() SS.OpenSettings() SS.Bis.Show() end }, -- a window of its own, instead of this one
	{ name = "Tooltip", gap = true,
		{ key = "tooltip", title = "StormScore im Tooltip", text = "Aus: StormScore schreibt nichts mehr in Item-Tooltips" },
		{ key = "tipENH", title = "Enhancement (Leveln)", text = "Wie viel Prozent besser oder schlechter" },
		{ key = "tipRAID", title = "Raid 60", text = "Gewinn in DPS an einem Boss, dazu der Platz auf der BiS-Liste" },
		{ key = "tipDUNGEON", title = "Dungeon", text = "Gewinn in DPS gegen drei Gegner, dazu der Platz" },
		{ key = "tipRESTO", title = "Restoration", text = "Wie viel Prozent besser oder schlechter" },
		{ key = "tipCompare", title = "Auch am getragenen Item", text = "Die Vergleichs-Tooltips daneben" },
		{ key = "tipAlways", title = "Details immer zeigen", text = "Aus: nur mit gedrückter Shift-Taste" },
		{ key = "tipStats", title = "Details: Stats umrechnen", text = "Zum Beispiel Stärke in Angriffskraft" },
		{ key = "tipBasis", title = "Details: Basis nennen", text = "Woher die Zahlen kommen" },
		{ key = "tipHint", title = "Hinweis auf Shift", text = "Die Zeile „Shift: Details“" },
	},
	{ name = "Pfeile & Icon",
		{ key = "arrowENH", title = "Pfeile für Enhancement", text = "Blau. Mit „Raid 60 statt Leveln“ zählen die Raid-60-Werte" },
		{ key = "arrowRESTO", title = "Pfeile für Restoration", text = "Grün" },
		{ key = "bags", title = "In den Taschen", text = "Pfeile auf den Items in Baganator" },
		{ key = "loot", title = "Beim Würfeln", text = "Kleines Feld neben dem Loot-Fenster" },
		{ key = "quest", title = "Bei Quest-Belohnungen", text = "Pfeile auf den Belohnungen" },
		{ key = "minimap", title = "Minimap-Icon", text = "Links: Auswertung, rechts: Einstellungen, Shift: BiS-Liste" },
	},
	{ name = "Auktionshaus",
		{ key = "autoOpen", title = "Upgrade-Fenster", text = "Öffnet sich automatisch am Auktionshaus" },
		{ key = "raid", title = "Raid 60 statt Leveln", text = "Pfeile und Auktionshaus rechnen mit den Raid-60-Werten" },
		{ title = "Mindest-Upgrade", text = "So viel besser muss ein Item sein (Lvl 60: eher 1 %)",
			value = function() return ("%.1f %%"):format(SS.Settings().minPct * 100) end, change = step("minPct", 0.005, 0.005, 0.10) },
		{ title = "Preis pro 1 % Upgrade", text = "Größere Upgrades dürfen deutlich mehr kosten",
			value = function() return Style.Money(SS.Settings().goldAt1) end, change = step("goldAt1", 5000, 5000, 200000) },
		{ title = "Höchstpreis", text = "Nie teurer als das, egal wie groß das Upgrade",
			value = function() return Style.Money(SS.Settings().cap) end, change = step("cap", 50000, 50000, 5000000) },
		{ title = "Items pro Slot", text = "Alternativen, falls das günstigste schon weg ist",
			value = function() return tostring(SS.Settings().perSlot) end, change = step("perSlot", 1, 1, 5) },
		{ key = "levelAhead", title = "Ein Level voraus", text = "Auch Items, die du erst nächstes Level tragen kannst" },
		{ title = "Level-Untergrenze", text = "Items, die so viele Level unter deinem liegen, werden übersprungen (schneller)",
			value = function() local n = SS.Settings().levelBelow return n > 0 and (n .. " Level") or "aus" end,
			change = step("levelBelow", 5, 0, 60) },
	},
	{ name = "Changelog", log = true, gap = true },
}
for i, page in ipairs(SS.Report.PAGES) do table.insert(PAGES, i, page) end

-- the upgrade window re-runs once the settings close, not on every click
local dirty = false
function SS.OnSettingsChanged()
	dirty = true
	SS.ApplyMinimap()
	if SS.OnScoresChanged then SS.OnScoresChanged() end -- bag arrows
end
local function applyChanges()
	if not dirty then return end
	dirty = false
	if SS.Window and SS.Window.SettingsChanged then SS.Window:SettingsChanged() end
end

local function settingRow(parent, top, height, title, text)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(height)
	row:SetPoint("TOPLEFT", 0, -top)
	row:SetPoint("TOPRIGHT", 0, -top)
	Style.Hairline(row, "BOTTOMLEFT", "BOTTOMRIGHT", 0):SetAlpha(0.5)
	local heading = Style.Font(row, 13)
	heading:SetPoint("TOPLEFT", 18, -8)
	heading:SetText(title)
	local detail = Style.Font(row, 11, 0.45)
	detail:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -3)
	detail:SetPoint("RIGHT", row, "RIGHT", -120, 0)
	detail:SetJustifyH("LEFT")
	detail:SetText(text)
	return row
end

local function switchRow(f, row, key)
	local toggle = Style.Toggle(row)
	toggle:SetScript("OnClick", function()
		local s = SS.Settings()
		s[key] = not s[key]
		f.PaintSwitches()
		SS.Preview.Hover(key)
		SS.OnSettingsChanged()
	end)
	toggle:HookScript("OnEnter", function() SS.Preview.Hover(key) end)
	toggle:HookScript("OnLeave", function() SS.Preview.Hover() end)
	f.switches[#f.switches + 1] = { key = key, toggle = toggle }
end

local function fillPage(f, page, items)
	local top = 0
	for _, item in ipairs(items) do
		local row = settingRow(page, top, ROW_H, item.title, item.text)
		if item.key then switchRow(f, row, item.key)
		else f.steppers[#f.steppers + 1] = Style.Stepper(row, item.value, item.change) end
		top = top + ROW_H
	end
end

local function fillChangelog(f, page)
	local scroll, child, update = Style.Scroll(page, W - SIDEBAR_W - 2, LOG_ROW_H)
	scroll:SetAllPoints(page)
	local top = 0
	for _, release in ipairs(SS.CHANGELOG or {}) do
		local version = Style.Font(child, 13)
		version:SetPoint("TOPLEFT", 18, -(top + 9))
		version:SetText(release.version)
		f.versions[#f.versions + 1] = version
		top = top + LOG_HEAD_H
		for _, item in ipairs(release) do
			local row = settingRow(child, top, LOG_ROW_H, item.title, item.text)
			if item.key then switchRow(f, row, item.key) end
			top = top + LOG_ROW_H
		end
	end
	child:SetHeight(math.max(top, 1))
	return update
end

local function buildPage(f, items)
	local page = CreateFrame("Frame", nil, f)
	page:SetPoint("TOPLEFT", SIDEBAR_W + 1, -PAGE_TOP)
	page:SetPoint("BOTTOMRIGHT", -1, 1)
	Style.Hairline(page, "TOPLEFT", "TOPRIGHT", 0)
	f.pages[items.name] = page
	if items.build then page.Refresh = items.build(page)
	elseif items.log then page.Refresh = fillChangelog(f, page)
	else fillPage(f, page, items) end
end

local function create()
	local f = CreateFrame("Frame", "StormScoreSettings", UIParent)
	f:SetSize(W, H)
	f:SetPoint("CENTER", 0, 40)
	f:SetFrameStrata("DIALOG")
	f:SetFrameLevel(60)
	Style.Movable(f)
	tinsert(UISpecialFrames, f:GetName())
	f:SetScript("OnHide", applyChanges)
	Style.Panel(f)

	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetSize(22, 22)
	icon:SetPoint("TOPLEFT", 12, -14)
	icon:SetTexture(ICON)
	local heading = Style.Font(f, 14)
	heading:SetPoint("LEFT", icon, "RIGHT", 8, 0)
	heading:SetText("StormScore")
	local divider = f:CreateTexture(nil, "ARTWORK")
	divider:SetWidth(1)
	divider:SetPoint("TOPLEFT", SIDEBAR_W, -3)
	divider:SetPoint("BOTTOMLEFT", SIDEBAR_W, 1)
	divider:SetColorTexture(1, 1, 1, 0.07)
	f.pageTitle = Style.Font(f, 16)
	f.pageTitle:SetPoint("TOPLEFT", SIDEBAR_W + 19, -15)
	Style.Close(f, function() f:Hide() end):SetPoint("TOPRIGHT", -16, -16)

	f.switches, f.steppers, f.pages, f.tabs, f.versions = {}, {}, {}, {}, {}

	function f.PaintSwitches()
		for _, sw in ipairs(f.switches) do sw.toggle.Paint(SS.Settings()[sw.key]) end
	end

	function f.ShowPage(name)
		f.current = name
		f.pageTitle:SetText(name)
		local r, g, b = Style.Accent()
		for pageName, page in pairs(f.pages) do
			local on = pageName == name
			page:SetShown(on)
			local tab = f.tabs[pageName]
			tab.fill:SetShown(on)
			tab.mark:SetShown(on)
			tab.mark:SetColorTexture(r, g, b, 1)
			tab.label:SetTextColor(1, 1, 1, on and 1 or 0.55)
		end
		SS.Preview.Attach(f, name == "Tooltip")
		if f.pages[name].Refresh then f.pages[name].Refresh() end
	end

	local y = 50
	for _, items in ipairs(PAGES) do
		if items.gap then y = y + 14 end -- numbers, settings and changelog stand a little apart
		local tab = CreateFrame("Button", nil, f)
		tab:SetSize(SIDEBAR_W - 1, 28)
		tab:SetPoint("TOPLEFT", 1, -y)
		tab.fill = tab:CreateTexture(nil, "BACKGROUND")
		tab.fill:SetAllPoints()
		tab.fill:SetColorTexture(1, 1, 1, 0.05)
		tab.mark = tab:CreateTexture(nil, "ARTWORK")
		tab.mark:SetWidth(2)
		tab.mark:SetPoint("TOPLEFT")
		tab.mark:SetPoint("BOTTOMLEFT")
		tab.label = Style.Font(tab, 13, 0.55)
		tab.label:SetPoint("LEFT", 14, 0)
		tab.label:SetText(items.name)
		tab:SetScript("OnClick", items.open or function() f.ShowPage(items.name) end)
		f.tabs[items.name] = tab
		y = y + 28
		if items.open then
			tab.fill:Hide()
			tab.mark:Hide()
		else buildPage(f, items) end
	end

	function f.Refresh()
		f.PaintAccent()
		for _, show in ipairs(f.steppers) do show() end
		for _, v in ipairs(f.versions) do v:SetTextColor(Style.Accent()) end
		f.PaintSwitches()
		f.ShowPage(f.current or PAGES[1].name)
	end
	f:Hide()
	return f
end

local frame
function SS.OpenSettings(page)
	frame = frame or create()
	if frame:IsShown() and (not page or page == frame.current) then frame:Hide() return end
	if page then frame.current = page end
	frame.Refresh()
	frame:Show()
end

-- a fight was recorded: repaint the open window
function SS.RefreshSettings()
	if frame and frame:IsShown() then frame.Refresh() end
end
