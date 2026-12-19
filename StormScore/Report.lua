local SS = StormScore
local Style = SS.Style
-- The pages of the settings window that show numbers: damage shares, what a stat is worth, the last auction run.
-- Each entry is { name, build(page) }; build returns the function that repaints the page.
local Report = { MAIN = "Schaden & Heilung" }
SS.Report = Report

local W, PAD = 438, 18
local TYPES = { -- damage types in the order of the strip
	{ "physical", "Körperlich", 0.80, 0.68, 0.50 }, { "nature", "Natur", 0.30, 0.60, 0.95 }, { "fire", "Feuer", 0.93, 0.45, 0.20 },
	{ "frost", "Frost", 0.45, 0.82, 0.92 }, { "other", "Sonstiges", 0.55, 0.55, 0.55 },
}
local COLOR = { heal = { 0.30, 0.78, 0.45 } }
for _, t in ipairs(TYPES) do COLOR[t[1]] = { t[3], t[4], t[5] } end
local GOOD, MEDIUM, WEAK = { 0.30, 0.78, 0.45 }, { 0.90, 0.72, 0.30 }, { 0.50, 0.50, 0.50 }

local function label(parent, size, alpha, y)
	local fs = Style.Font(parent, size, alpha)
	fs:SetPoint("TOPLEFT", PAD, -y)
	fs:SetPoint("RIGHT", -PAD, 0)
	fs:SetJustifyH("LEFT")
	return fs
end

-- Scrolling list, rows look like a damage meter's. Returns paint(rows, top) with rows of
-- { name, value, size = 0..1, color, icon, detail, tip = text on hover } or { header = text }
local function barList(page, rowH, bottom)
	local scroll, child, update = Style.Scroll(page, W, rowH)
	local pool = {}
	return function(rows, top)
		scroll:ClearAllPoints()
		scroll:SetPoint("TOPLEFT", 0, -top)
		scroll:SetPoint("BOTTOMRIGHT", 0, bottom)
		for _, row in ipairs(pool) do row:Hide() end
		for i, data in ipairs(rows) do
			local row = pool[i]
			if not row then
				row = CreateFrame("Frame", nil, child)
				row:SetHeight(rowH)
				row:SetPoint("TOPLEFT", 0, -(i - 1) * rowH)
				row:SetPoint("TOPRIGHT", 0, -(i - 1) * rowH)
				row.name, row.detail, row.value = Style.Font(row, 13), Style.Font(row, 10, 0.45), Style.Font(row, 13)
				row.value:SetPoint("RIGHT", -PAD - 8, 0)
				row.icon = row:CreateTexture(nil, "ARTWORK")
				row.icon:SetSize(rowH - 4, rowH - 4)
				row.icon:SetPoint("LEFT", PAD, 0)
				row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
				row.track, row.bar = row:CreateTexture(nil, "BACKGROUND"), row:CreateTexture(nil, "BORDER")
				row:SetScript("OnEnter", function(self)
					if not self.tip then return end
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:SetText(self.title, 1, 1, 1)
					GameTooltip:AddLine(self.tip, 0.8, 0.8, 0.8, true)
					GameTooltip:Show()
				end)
				row:SetScript("OnLeave", function() GameTooltip:Hide() end)
				pool[i] = row
			end
			local left = PAD + (data.icon and rowH - 2 or 0)
			row.title, row.tip = data.name, data.tip
			row:EnableMouse(data.tip ~= nil)
			row.icon:SetShown(data.icon ~= nil)
			if data.icon then row.icon:SetTexture(data.icon) end
			row.name:ClearAllPoints()
			row.name:SetPoint("LEFT", data.size and left + 8 or PAD, data.detail and 7 or 0)
			row.name:SetText(data.name or "")
			row.detail:ClearAllPoints()
			row.detail:SetPoint("LEFT", PAD, data.header and -4 or -8)
			row.detail:SetText(data.header or data.detail or "")
			row.value:SetText(data.value or "")
			for _, t in ipairs({ row.track, row.bar }) do
				t:ClearAllPoints()
				t:SetPoint("LEFT", left, 0)
				t:SetHeight(rowH - 4)
			end
			row.track:SetShown(data.size ~= nil)
			row.track:SetWidth(W - PAD - left)
			row.track:SetColorTexture(1, 1, 1, 0.03)
			row.bar:SetShown((data.size or 0) > 0)
			row.bar:SetWidth(math.max(1, (W - PAD - left) * (data.size or 0)))
			local c = data.color or WEAK
			row.bar:SetColorTexture(c[1], c[2], c[3], 0.5)
			row:Show()
		end
		child:SetHeight(math.max(#rows * rowH, 1))
		update()
	end
end

-- Damage and healing -------------------------------------------------------------------

-- The summary of a spec (default: the one played), on another class that of the saved shaman; nil without one
function Report.Data(spec)
	local snap, isSelf = SS.Snapshot:Target()
	if not snap then return end
	spec = spec or snap.spec
	if isSelf then return SS.Shares:Summary(spec) end
	local data = SS.Snapshot:Run(snap, function() return SS.Shares:Summary(spec) end)
	data.of = snap.name
	return data
end

function Report.Headline(data)
	local who = data.of and data.of .. ": " or ""
	if not data.fights then return who .. "Standardwerte, noch zu wenig eigene Kämpfe" end
	return ("%s%d %s pro Kampf, aus %d Kämpfen auf Level %s"):format(who, data.perSecond + 0.5, data.spec == "ENH" and "DPS" or "HPS", data.fights, data.levels)
end

local function damagePage(page)
	local spec
	local buttons, refresh = {}, nil
	for i, s in ipairs({ { "ENH", "Schaden (Enhancement)" }, { "RESTO", "Heilung (Restoration)" } }) do
		local b = Style.Button(page, s[2], 196, 24)
		b:SetPoint("TOPLEFT", PAD + (i - 1) * 206, -12)
		b:SetScript("OnClick", function() spec = s[1]; refresh() end)
		b.mark = b:CreateTexture(nil, "ARTWORK")
		b.mark:SetHeight(2)
		b.mark:SetPoint("BOTTOMLEFT")
		b.mark:SetPoint("BOTTOMRIGHT")
		buttons[s[1]] = b
	end
	local big = Style.Font(page, 24)
	big:SetPoint("TOPLEFT", PAD, -46)
	local head = Style.Font(page, 12, 0.6)
	head:SetPoint("BOTTOMLEFT", big, "BOTTOMRIGHT", 8, 3)
	-- one strip for all damage, split by type, with its legend below
	local legend, strip = label(page, 11, 0.9, 94), {}
	for i, t in ipairs(TYPES) do
		strip[i] = page:CreateTexture(nil, "ARTWORK")
		strip[i]:SetHeight(8)
		strip[i]:SetColorTexture(t[3], t[4], t[5], 0.9)
	end
	local function paintStrip(rows)
		local sums, x, words = {}, PAD, {}
		for _, row in ipairs(rows) do sums[row.kind] = (sums[row.kind] or 0) + row.share end
		for i, t in ipairs(TYPES) do
			local share = sums[t[1]] or 0
			strip[i]:SetShown(share > 0)
			if share > 0 then
				strip[i]:ClearAllPoints()
				strip[i]:SetPoint("TOPLEFT", x, -80)
				strip[i]:SetWidth(math.max(1, (W - 2 * PAD) * share))
				x = x + (W - 2 * PAD) * share
				if share >= 0.005 then words[#words + 1] = ("|cff%02x%02x%02x%s %.0f %%|r"):format(t[3] * 255, t[4] * 255, t[5] * 255, t[2], share * 100) end
			end
		end
		legend:SetText(table.concat(words, "    "))
	end
	local paint = barList(page, 28, 44)
	local progress = Style.Font(page, 11, 0.45)
	progress:SetPoint("BOTTOMLEFT", PAD, 16)
	Style.Hairline(page, "BOTTOMLEFT", "BOTTOMRIGHT", 43)

	local reset = Style.Button(page, "Kampfdaten löschen", 160, 24)
	reset:SetPoint("BOTTOMRIGHT", -PAD, 9)
	reset:SetScript("OnClick", function()
		if not reset.sure then
			reset.sure = true
			reset.label:SetText("Wirklich löschen?")
			return
		end
		SS.ResetFights()
		refresh()
	end)

	refresh = function()
		local data = Report.Data(spec)
		reset.sure = nil
		reset.label:SetText("Kampfdaten löschen")
		reset:SetShown(not SS.Snapshot:IsAlt())
		if not data then
			big:SetText("")
			head:SetText("Noch kein Schamane gespeichert. Logg dich einmal mit ihm ein.")
			progress:SetText("")
			paintStrip({})
			return paint({}, 80)
		end
		spec = data.spec
		local r, g, b = Style.Accent()
		for s, button in pairs(buttons) do
			button.mark:SetColorTexture(r, g, b, 1)
			button.mark:SetShown(s == spec)
		end
		big:SetText(data.fights and ("%d"):format(data.perSecond + 0.5) or "")
		big:SetTextColor(r, g, b)
		head:SetText(data.fights and ("%s pro Kampf, %d Kämpfe auf Level %s%s"):format(spec == "ENH" and "DPS" or "HPS", data.fights, data.levels, data.of and " (" .. data.of .. ")" or "")
			or Report.Headline(data))
		progress:SetText(data.collected < data.needed and ("Level %s: %d von %d Kämpfen gesammelt"):format(data.currentLevels, data.collected, data.needed) or "")
		local rows, most = {}, data.rows[1] and data.rows[1].share or 1
		for i, row in ipairs(data.rows) do
			local known = SS.CLASS.spells[row.name]
			row.kind = known and known[1] or "other"
			rows[i] = { name = row.name, value = ("%.1f %%"):format(row.share * 100), size = row.share / most, color = spec == "RESTO" and COLOR.heal or COLOR[row.kind],
				icon = known and "Interface\\Icons\\" .. known[2] or (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(row.name)) or "Interface\\Icons\\INV_Misc_QuestionMark",
				tip = row.fights and ("Kam in %d von %d Kämpfen vor.\nDie Item-Wertung rechnet mit %.1f %%, dem typischen Anteil pro Kampf."):format(row.fights, data.fights, row.median * 100) or "Standardwert" }
		end
		paintStrip(spec == "ENH" and data.rows or {})
		paint(rows, spec == "ENH" and 116 or 80)
	end
	return refresh
end

-- What a stat is worth -------------------------------------------------------------------

local WEIGHTS = {
	{ "DPS pro 1 %, bei der Waffe pro 1 Waffen-DPS", "MeleeDps", "Waffen-DPS", "HitRating", "Trefferchance", "ExpertiseRating", "Waffenkunde", "CritRating", "Kritische Treffer", "HasteRating", "Tempo" },
	{ "DPS pro Punkt", "Intellect", "Intelligenz", "Strength", "Stärke", "SpellDamage", "Zauberschaden",
		"Agility", "Beweglichkeit", "Ap", "Angriffskraft", "Mp5", "Mana alle 5 Sek.", "Spirit", "Willenskraft" },
}

local function weightsPage(page)
	local head, sub = label(page, 12, 0.9, 12), label(page, 11, 0.45, 29)
	head:SetText("Raid 60, gemessen mit WoWSims")
	local paint = barList(page, 25, 4)
	return function()
		local w, at = SS.Raid.Weights()
		sub:SetText(SS.Raid.BasisText(at))
		local rows = {}
		for _, group in ipairs(WEIGHTS) do
			local list, most = {}, 0
			for i = 2, #group, 2 do
				local v = w[group[i]] or 0
				most = math.max(most, v)
				list[#list + 1] = { name = group[i + 1], v = v, value = ("%.2f"):format(v) }
			end
			table.sort(list, function(a, b) return a.v > b.v end)
			rows[#rows + 1] = { header = group[1] }
			for _, row in ipairs(list) do
				row.size = most > 0 and math.max(row.v, 0) / most or 0
				row.color = row.size >= 0.66 and GOOD or row.size >= 0.33 and MEDIUM or WEAK
				rows[#rows + 1] = row
			end
		end
		paint(rows, 50)
	end
end

-- The last auction run ---------------------------------------------------------------------

local function auctionPage(page)
	local head = label(page, 12, 0.9, 12)
	local paint = barList(page, 38, 8)
	return function()
		local rows = SS.Market:StatsRows()
		head:SetText(rows and "Warum Items in der Liste landen oder nicht" or "Noch keine Auswertung. Öffne das Auktionshaus.")
		paint(rows or {}, 36)
	end
end

Report.PAGES = {
	{ name = Report.MAIN, build = damagePage },
	{ name = "Werte pro Stat", build = weightsPage },
	{ name = "Letzte AH-Suche", build = auctionPage },
}
