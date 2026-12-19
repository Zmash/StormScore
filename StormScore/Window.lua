local SS = StormScore
local Style = SS.Style
local Window = {}
SS.Window = Window

local W, ROW_H, LABEL_H, MAX_LIST_H = 360, 40, 22, 420
local SPEC_NAME = { ENH = "Enhancement", RESTO = "Restoration", RAID = "Raid 60" }
local ICON = "Interface\\Icons\\Ability_Shaman_Stormstrike"
local CALLER = "StormScore"

local frame, last -- last result, for the shopping list

local function ago(sec)
	if not sec then return "unbekannt" end
	if sec < 3600 then return ("%d min"):format(math.max(1, math.floor(sec / 60))) end
	return ("%d h"):format(math.floor(sec / 3600))
end
local function itemName(link) return link and link:match("%[(.-)%]") or "leerer Slot" end

-- Rows -------------------------------------------------------------------------------

local function newRow(parent)
	local row = CreateFrame("Button", nil, parent)
	row:SetHeight(ROW_H)
	row.hover = row:CreateTexture(nil, "BACKGROUND")
	row.hover:SetAllPoints()
	row.hover:SetColorTexture(1, 1, 1, 0.04)
	row.hover:Hide()
	Style.Hairline(row, "BOTTOMLEFT", "BOTTOMRIGHT", 0):SetAlpha(0.5)
	row.border = row:CreateTexture(nil, "ARTWORK")
	row.border:SetSize(32, 32)
	row.border:SetPoint("LEFT", 14, 0)
	row.icon = row:CreateTexture(nil, "OVERLAY")
	row.icon:SetPoint("TOPLEFT", row.border, 1, -1)
	row.icon:SetPoint("BOTTOMRIGHT", row.border, -1, 1)
	row.price = Style.Font(row, 11)
	row.price:SetPoint("TOPRIGHT", -14, -21)
	row.pct = Style.Font(row, 13)
	row.pct:SetPoint("TOPRIGHT", -14, -5)
	row.chev = SS.Chevrons:New(row, 0.8)
	row.chev:SetPoint("RIGHT", row.pct, "LEFT", -3, 1)
	row.name = Style.Font(row, 13)
	row.name:SetPoint("TOPLEFT", row.border, "TOPRIGHT", 9, -1)
	row.name:SetPoint("RIGHT", row, "RIGHT", -112, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.detail = Style.Font(row, 11, 0.45)
	row.detail:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
	row.detail:SetPoint("RIGHT", row, "RIGHT", -112, 0)
	row.detail:SetJustifyH("LEFT")
	row.detail:SetWordWrap(false)
	row:SetScript("OnEnter", function(self)
		self.hover:Show()
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink(self.data.link)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function(self) self.hover:Hide(); GameTooltip:Hide() end)
	row:SetScript("OnClick", function(self)
		local api = Auctionator and Auctionator.API and Auctionator.API.v1
		if api and api.MultiSearchExact then api.MultiSearchExact(CALLER, { self.data.name })
		else SS:Print("Auctionator fehlt, Suche nicht möglich.") end
	end)
	return row
end

local function paintRow(row, r, res)
	row.data = r
	local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[r.quality or 1]
	local qr, qg, qb = q and q.r or 1, q and q.g or 1, q and q.b or 1
	row.border:SetColorTexture(qr, qg, qb, 0.9)
	row.icon:SetTexture(r.icon)
	row.name:SetText(r.name)
	row.name:SetTextColor(qr, qg, qb)
	local parts = { "ersetzt " .. itemName(r.old) }
	if res.source == "live" then parts[#parts + 1] = r.count == 1 and "1 Angebot" or (r.count .. " Angebote") end
	if r.reqLevel and r.reqLevel > res.target.level then parts[#parts + 1] = "ab Lvl " .. r.reqLevel end
	row.detail:SetText(table.concat(parts, " · "))
	row.pct:SetText(r.dps and SS.Raid.DPS(r.dps) or ("+%.1f %%"):format(r.pct * 100))
	row.pct:SetTextColor(0.12, 1, 0)
	row.price:SetText(Style.Money(r.price))
	row.chev:SetLevels({ [res.target.spec == "RAID" and "ENH" or res.target.spec] = SS.UpgradeLevel(r.pct) })
	row:Show()
end

-- Frame --------------------------------------------------------------------------------

-- Forever runs the modern AH (AuctionHouseFrame); AuctionFrame is the classic one
local function AuctionHost()
	if AuctionHouseFrame and AuctionHouseFrame:IsShown() then return AuctionHouseFrame end
	if AuctionFrame and AuctionFrame:IsShown() then return AuctionFrame end
end

local function create()
	local f = CreateFrame("Frame", "StormScoreUpgrades", UIParent)
	f:SetWidth(W)
	f:SetFrameStrata("HIGH")
	Style.Movable(f)
	-- remember where it was dragged, relative to the AH, and stay docked there so it follows the AH
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local ah = AuctionHost()
		if not ah then return end
		local s, as = self:GetEffectiveScale(), ah:GetEffectiveScale()
		local x, y = self:GetLeft() - ah:GetRight() * as / s, self:GetTop() - ah:GetTop() * as / s
		StormScoreAccount.windowOffset = { x = x, y = y }
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", ah, "TOPRIGHT", x, y)
	end)
	Style.Panel(f)

	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetSize(22, 22)
	icon:SetPoint("TOPLEFT", 14, -14)
	icon:SetTexture(ICON)
	local title = Style.Font(f, 14)
	title:SetPoint("LEFT", icon, "RIGHT", 9, 0)
	title:SetText("Upgrades")
	local close = Style.Close(f, function() f:Hide() end)
	close:SetPoint("TOPRIGHT", -16, -19)
	local gear = CreateFrame("Button", nil, f)
	gear:SetSize(16, 16)
	gear:SetPoint("RIGHT", close, "LEFT", -12, 0)
	gear.icon = gear:CreateTexture(nil, "OVERLAY")
	gear.icon:SetAllPoints()
	gear.icon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
	gear.icon:SetAlpha(0.7)
	gear:SetScript("OnEnter", function(self) self.icon:SetAlpha(1) end)
	gear:SetScript("OnLeave", function(self) self.icon:SetAlpha(0.7) end)
	gear:SetScript("OnClick", function() SS.OpenSettings("Auktionshaus") end)

	f.sub = Style.Font(f, 11, 0.45)
	f.sub:SetPoint("TOPLEFT", 14, -44)
	f.sub:SetPoint("RIGHT", -14, 0)
	f.sub:SetJustifyH("LEFT")
	f.status = Style.Font(f, 11, 0.45)
	f.status:SetPoint("TOPLEFT", f.sub, "BOTTOMLEFT", 0, -3)
	f.status:SetPoint("RIGHT", -14, 0)
	f.status:SetJustifyH("LEFT")
	Style.Hairline(f, "TOPLEFT", "TOPRIGHT", -80)

	f.banner = CreateFrame("Frame", nil, f)
	f.banner:SetPoint("TOPLEFT", 14, -88)
	f.banner:SetPoint("TOPRIGHT", -14, -88)
	f.banner:SetHeight(46)
	local bbg = f.banner:CreateTexture(nil, "BACKGROUND")
	bbg:SetAllPoints()
	bbg:SetColorTexture(1, 0.78, 0.3, 0.06)
	Style.Border(f.banner, 0.12)
	f.banner.text = Style.Font(f.banner, 11)
	f.banner.text:SetPoint("TOPLEFT", 8, -6)
	f.banner.text:SetPoint("BOTTOMRIGHT", -8, 6)
	f.banner.text:SetJustifyH("LEFT")
	f.banner.text:SetJustifyV("TOP")
	f.banner.text:SetTextColor(1, 0.82, 0.48)

	f.scroll, f.list, f.updateScroll = Style.Scroll(f, W - 2, ROW_H) -- visible scrollbar, like the BiS window
	f.empty = Style.Font(f.list, 12, 0.6)
	f.empty:SetPoint("TOPLEFT", 14, -14)
	f.empty:SetPoint("RIGHT", -14, 0)
	f.empty:SetJustifyH("LEFT")

	Style.Hairline(f, "BOTTOMLEFT", "BOTTOMRIGHT", 50)
	local list = Style.Button(f, "Alle als Einkaufsliste", (W - 38) / 2)
	list:SetPoint("BOTTOMLEFT", 14, 11)
	list:SetScript("OnClick", function() Window:ShoppingList() end)
	local again = Style.Button(f, "Neu berechnen", (W - 38) / 2)
	again:SetPoint("BOTTOMRIGHT", -14, 11)
	again:SetScript("OnClick", function() Window:Recompute(true) end)

	f.rows, f.labels = {}, {}
	f:Hide()
	return f
end

-- lays out list content (height h) under the header, banner optional
local function layout(listH, banner)
	local top = banner and 142 or 88
	frame.banner:SetShown(banner)
	frame.scroll:ClearAllPoints()
	frame.scroll:SetPoint("TOPLEFT", 1, -top)
	frame.scroll:SetPoint("TOPRIGHT", -1, -top)
	local h = math.min(math.max(listH, 44), MAX_LIST_H)
	frame.scroll:SetHeight(h)
	frame.list:SetHeight(math.max(listH, 1))
	frame.scroll:SetVerticalScroll(0)
	frame.updateScroll()
	frame:SetHeight(top + h + 54)
end

local function clearList()
	for _, r in ipairs(frame.rows) do r:Hide() end
	for _, l in ipairs(frame.labels) do l:Hide() end
	frame.empty:Hide()
end

local function subLine(target, isSelf)
	local s = ("für |cffffffff%s|r · Lvl %d · %s"):format(target.name, target.level, SPEC_NAME[target.spec] or target.spec)
	if not isSelf then s = s .. (" (gespeichert vor %s)"):format(ago(time() - target.time)) end
	return s
end

local function render(res, reason)
	last = res
	clearList()
	if not res then
		frame.sub:SetText("")
		frame.status:SetText("")
		frame.empty:SetText(reason)
		frame.empty:Show()
		layout(44, false)
		return
	end
	frame.sub:SetText(subLine(res.target, res.isSelf))
	local hits = 0
	for _, g in ipairs(res.groups) do hits = hits + #g.rows end
	frame.status:SetText((res.source == "live" and ("Live-Scan vor %s · %d Upgrades"):format(ago(res.age), hits)
		or ("Auctionator-Preise · %d Upgrades"):format(hits)) .. (" · %d geprüft"):format(res.evaluated)
		-- better items that only failed the price rule: says why the list is short
		.. ((res.tooExpensive or 0) > 0 and (" · %d zu teuer"):format(res.tooExpensive) or ""))
	local banner = res.source == "db"
	if banner then
		local when = res.age and ("Preise von vor %s"):format(ago(res.age)) or "Preise aus Auctionators Datenbank"
		frame.banner.text:SetText(when .. ", manches ist vielleicht schon verkauft. Für aktuelle Preise den Komplettscan in Auctionator starten.")
	end
	local y, ri, li = 4, 0, 0
	for _, g in ipairs(res.groups) do
		li = li + 1
		local label = frame.labels[li]
		if not label then
			label = Style.Font(frame.list, 10, 0.45)
			frame.labels[li] = label
		end
		label:ClearAllPoints()
		label:SetPoint("TOPLEFT", 14, -(y + 8))
		label:SetText(g.group:upper())
		label:Show()
		y = y + LABEL_H
		for _, r in ipairs(g.rows) do
			ri = ri + 1
			local row = frame.rows[ri] or newRow(frame.list)
			frame.rows[ri] = row
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 0, -y)
			row:SetPoint("TOPRIGHT", 0, -y)
			paintRow(row, r, res)
			y = y + ROW_H
		end
	end
	if hits == 0 then
		frame.empty:SetText("Keine Upgrades im Rahmen deiner Einstellungen.")
		frame.empty:Show()
		y = 44
	end
	layout(y + 4, banner)
end

-- API ------------------------------------------------------------------------------------

function Window:Recompute(force)
	if not (frame and frame:IsShown()) then return end
	local source = SS.Market:LiveSource() or SS.Market:DBSource()
	frame.status:SetText("rechne …")
	SS.Market:Run(source, render, force)
end

function Window:Show()
	frame = frame or create()
	frame:ClearAllPoints()
	local ah = AuctionHost()
	if ah then
		local o = StormScoreAccount.windowOffset or { x = 4, y = 0 }
		frame:SetPoint("TOPLEFT", ah, "TOPRIGHT", o.x, o.y)
	else
		frame:SetPoint("CENTER", 300, 60)
	end
	frame.PaintAccent()
	frame:Show()
	if not last then layout(44, false) end
	self:Recompute()
end

function Window:Hide() if frame then frame:Hide() end end
function Window:IsShown() return frame and frame:IsShown() or false end
function Window:Toggle()
	if frame and frame:IsShown() then self:Hide() else self:Show() end
end
function Window:SettingsChanged() self:Recompute() end

function Window:ShoppingList()
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and api.CreateShoppingList and last) then return SS:Print("Auctionator fehlt oder keine Liste.") end
	local terms = {}
	for _, g in ipairs(last.groups) do
		for _, r in ipairs(g.rows) do
			local ok, term = pcall(api.ConvertToSearchString, CALLER, { searchString = r.name, isExact = true })
			terms[#terms + 1] = ok and term or r.name
		end
	end
	api.CreateShoppingList(CALLER, "StormScore Upgrades", terms)
	SS:Print(("Einkaufsliste „StormScore Upgrades“ mit %d Items angelegt."):format(#terms))
end

SS.Market.onUpdate = function(kind)
	if kind == "progress" then
		local p = SS.Market.progress
		if frame and frame:IsShown() and p then frame.status:SetText(("rechne … %d/%d"):format(p.done, p.total)) end
	elseif kind == "scan" then
		if frame and frame:IsShown() then Window:Recompute()
		elseif SS.Settings().autoOpen then Window:Show() end
	end
end

local f = CreateFrame("Frame")
f:RegisterEvent("AUCTION_HOUSE_SHOW")
f:RegisterEvent("AUCTION_HOUSE_CLOSED")
f:SetScript("OnEvent", function(_, event)
	if event == "AUCTION_HOUSE_CLOSED" then Window:Hide() return end
	-- the AH frame is laid out a frame later
	if SS.Settings().autoOpen then C_Timer.After(0, function() Window:Show() end) end
end)
