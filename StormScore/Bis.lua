local SS = StormScore
local Style = SS.Style
-- The BiS window: per slot what is worth getting, per dungeon what is worth farming, measured against the worn gear.
-- The item values come from the sim (BisData.lua); everything here is about the gear you wear right now.
local Bis = {}
SS.Bis = Bis

Bis.CATS = {
	{ "dungeon", "Dungeon", { 0.35, 0.65, 1 } }, { "quest", "Quest", { 1, 0.82, 0.25 } }, { "reals", "Reals", { 0.80, 0.50, 1 } },
	{ "buy", "AH", { 0.45, 0.85, 0.45 } }, { "t05", "T0.5", { 1, 0.55, 0.25 } }, { "rep", "Ruf", { 0.75, 0.75, 0.75 } },
	{ "raid", "Raid", { 1, 0.40, 0.40 } }, -- switched off they do not count for the place in the tooltip either
}
local CAT = {}
for _, c in ipairs(Bis.CATS) do CAT[c[1]] = c end

-- id -> entry, for the worn items
local known = {}
for _, slot in ipairs(SS.BIS.slots) do for _, item in ipairs(slot) do known[item.id] = item end end
for id, v in pairs(SS.BIS.other) do known[id] = { dps = v[1], hit = v[2], aoe = v[3], suffix = v[4] } end

-- "raid" (one boss) or "dungeon" (pulls of three); the tooltip asks for both
local force
function Bis.Mode() return force or StormScoreAccount and StormScoreAccount.bisMode or "raid" end
local function dungeon() return Bis.Mode() == "dungeon" end
local function rules() return dungeon() and SS.BIS.dungeon or SS.BIS end -- hitCap, hitDps
local function value(item) return dungeon() and item.aoe or item.dps end
local function enchantList() return dungeon() and SS.BIS.enchantsDungeon or SS.BIS.enchants end

-- Items that were not simmed go by the raid stat weights. In dungeons the listed items are worth more than in a raid
-- (more targets, no raid buffs), so these get the typical dungeon/raid ratio of the listed ones.
local dungeonRatio
do
	local r = {}
	for _, slot in ipairs(SS.BIS.slots) do for _, item in ipairs(slot) do
		if item.dps > 3 and item.aoe then r[#r + 1] = item.aoe / item.dps end
	end end
	table.sort(r)
	dungeonRatio = #r > 0 and r[math.floor(#r / 2) + 1] or 1
end
local function unsimmed() return dungeon() and dungeonRatio or 1 end
Bis.DungeonRatio = function() return dungeonRatio end

-- What hit of h % (items and talents) is worth by the rules B (cap, DPS per %): up to the cap in full;
-- over it, as far as talents give it, the freed talent points for elsewhere
function Bis.HitValue(h, talent, B)
	return math.min(B.hitCap, h) * B.hitDps + math.max(0, math.min(h - B.hitCap, talent or 0)) * SS.BIS.respecDps
end

-- Gear ------------------------------------------------------------------------------------
-- What a worn item is worth: DPS without its hit, its hit in %, and whether it was simmed (else: from the stat weights)
local function worth(link, isWeapon)
	if not link then return 0, 0, true end
	local item = known[SS.Score._itemID(link)]
	if item and item.suffix and not link:find(":" .. item.suffix .. "%f[%D]") then item = nil end -- another "of the ..."
	if item then return value(item), item.hit or 0, true end
	-- shortcut: items that were not simmed go by the raid weights in dungeons too; sim them for dungeons if that gets used a lot
	local stats = SS.Score._bare(PawnGetItemData(link))
	local v = SS.Raid.ValueNoHit(stats)
	return (isWeapon and v - SS.Raid.Value(SS.BIS.weaponBase) or v) * unsimmed(), SS.Raid.Hit(stats), false
end

-- Hit the character sheet counts (items and talents), in %; nil while the game keeps it secret (in combat, in some instances)
function Bis.LiveHit()
	local a, b = GetHitModifier and GetHitModifier() or 0, GetCombatRatingBonus and CR_HIT_MELEE and GetCombatRatingBonus(CR_HIT_MELEE) or 0
	if issecretvalue and (issecretvalue(a) or issecretvalue(b)) then return end
	return a + b
end

-- The worn gear as { hit = total % with talents, talent = % from talents, [slot] = { link, dps, hit, simmed } };
-- on an alt that of the saved shaman
function Bis.Gear()
	local snap = SS.Snapshot:IsAlt() and SS.Snapshot:Target()
	local gear = { hit = 0 }
	for slot = 1, 18 do
		local link
		if snap then link = snap.equipped[slot] else link = SS.Score._equipped(slot) end
		local dps, hit, simmed = worth(link, slot == 16)
		gear[slot] = { link = link, id = link and SS.Score._itemID(link), dps = dps, hit = hit, simmed = simmed }
		gear.hit = gear.hit + hit
	end
	-- the rest of the sheet's hit comes from talents (ranks are whole %); an old snapshot without it: none
	local live = not snap and Bis.LiveHit()
	if not snap and not live then gear.talent = SS.db.hitTalent or 0 -- secret right now: as last seen
	else gear.talent = math.max(0, math.floor((snap and snap.hit or live or gear.hit) - gear.hit + 0.5)) end
	if live then SS.db.hitTalent = gear.talent end
	gear.hit = gear.hit + gear.talent
	return gear
end

-- DPS the item adds over what it replaces (hit only counts up to the cap), and whether you wear it.
-- For rings and trinkets: in the slot where it adds most.
function Bis.Gain(gear, slot, item)
	for _, s in ipairs(slot.slots) do if gear[s].id == item.id then return 0, true end end
	local B = rules()
	local function gain(list)
		local dps, hit, simmed = 0, 0, true
		for _, s in ipairs(list) do dps, hit, simmed = dps + gear[s].dps, hit + gear[s].hit, simmed and gear[s].simmed end
		local after = gear.hit - hit + (item.hit or 0)
		return value(item) - dps + Bis.HitValue(after, gear.talent, B) - Bis.HitValue(gear.hit, gear.talent, B), not simmed
	end
	if slot.key == "main_hand" then -- all listed weapons are two-handed: they replace both hands
		local g, rough = gain(slot.slots)
		return g, false, rough
	end
	local best, rough
	for _, s in ipairs(slot.slots) do
		local g, r = gain({ s })
		if not best or g > best then best, rough = g, r end
	end
	return best, false, rough
end

-- Place of a listed item among all of its slot (raid drops only while their switch is on), with your gear (hit only counts up to the cap). Rings and trinkets: two are worn,
-- so places 1 and 2 are both BiS and the list goes on with 2.
local function rank(gear, slot, item)
	local noRaid = StormScoreAccount.bisHide and StormScoreAccount.bisHide.raid
	if noRaid and item.cat == "raid" then return end
	local rest = gear.hit
	for _, s in ipairs(slot.slots) do rest = rest - gear[s].hit end
	local function score(i) return value(i) + Bis.HitValue(rest + (i.hit or 0), gear.talent, rules()) end
	local own, place = score(item), 1
	for _, other in ipairs(slot) do if not (noRaid and other.cat == "raid") and score(other) > own then place = place + 1 end end
	return (slot.key == "finger" or slot.key == "trinket") and math.max(1, place - 1) or place
end

-- For the tooltip: { raid = x, dungeon = x }, x = { gain = DPS over the worn gear, rank, slots = { [slot] = DPS over that one } };
-- nil: not on the list
function Bis.Info(link)
	local id = SS.Score._itemID(link)
	for _, slot in ipairs(SS.BIS.slots) do
		for _, item in ipairs(slot) do
			if item.id == id then
				local info = {}
				local ok = pcall(function()
					for _, mode in ipairs({ "raid", "dungeon" }) do
						force = mode
						local gear = Bis.Gear()
						local x = { gain = Bis.Gain(gear, slot, item), rank = rank(gear, slot, item), slots = {} }
						for _, s in ipairs(slot.slots) do x.slots[s] = Bis.Gain(gear, { key = slot.key, slots = { s } }, item) end
						info[mode] = x
					end
				end)
				force = nil -- also after an error, else the window would stay on that mode
				return ok and info or nil
			end
		end
	end
end
function Bis.ItemGain(link)
	local info = Bis.Info(link)
	return info and info.raid.gain
end

local function owned(id)
	if SS.Snapshot:IsAlt() then return false end
	local count = C_Item and C_Item.GetItemCount or GetItemCount
	return count and (count(id, true) or 0) > 0 or false
end

-- Rows for the right side: { item, gain, worn, owned, rough }, best first
local function row(gear, slot, item)
	local gain, worn, rough = Bis.Gain(gear, slot, item)
	return { item = item, slot = slot, gain = gain, worn = worn, owned = not worn and owned(item.id), rough = rough }
end
local function byGain(a, b)
	if a.gain ~= b.gain then return a.gain > b.gain end
	return a.item.id < b.item.id
end
local function hidden(item) return StormScoreAccount.bisHide and StormScoreAccount.bisHide[item.cat] end

function Bis.SlotRows(gear, slot)
	local rows = {}
	for _, item in ipairs(slot) do
		local r = row(gear, slot, item)
		if r.worn or not hidden(item) then rows[#rows + 1] = r end
	end
	table.sort(rows, byGain)
	return rows
end

-- Dungeons, the most rewarding first: avg = DPS one run brings on average (drop chance x gain of everything still missing,
-- rare spawns left out: nobody knows how often they are there; d.rare says one would have something).
-- Per slot only the best item that drops counts: a weaker one only adds when the better ones do not drop.
-- shortcut: rings and trinkets count as one slot too, so two good rings from one run come out a little low
function Bis.Dungeons(gear)
	local by, list = {}, {}
	for _, slot in ipairs(SS.BIS.slots) do
		for _, item in ipairs(slot) do
			if item.dungeon then
				local d = by[item.dungeon]
				if not d then
					d = { key = item.dungeon, info = SS.BIS.dungeons[item.dungeon], avg = 0, rows = {}, missing = 0 }
					by[item.dungeon], list[#list + 1] = d, d
				end
				local r = row(gear, slot, item)
				d.rows[#d.rows + 1] = r
				if r.gain > 0 and not r.owned then
					if item.rare then d.rare = true else
						d.cands = d.cands or {}
						d.cands[slot] = d.cands[slot] or {}
						table.insert(d.cands[slot], { gain = r.gain, p = (item.chance or 0) / 100 })
					end
					d.missing = d.missing + 1
				end
			end
		end
	end
	for _, d in ipairs(list) do
		table.sort(d.rows, byGain)
		for _, c in pairs(d.cands or {}) do
			table.sort(c, function(a, b) return a.gain > b.gain end)
			local none = 1 -- chance that none of the better ones dropped
			for _, x in ipairs(c) do d.avg, none = d.avg + none * x.p * x.gain, none * (1 - math.min(1, x.p)) end
		end
		d.cands = nil
	end
	table.sort(list, function(a, b) if a.avg ~= b.avg then return a.avg > b.avg end return a.key < b.key end)
	return list
end

-- Enchants: what each one adds over the one you wear (field 2 of the link), best first. Rows: { enchant, gain, worn }
Bis.SOURCES = { enchanter = { "Verzauberer", { 0.80, 0.50, 1 } }, kit = { "AH", { 0.45, 0.85, 0.45 } }, quest = { "Quest", { 1, 0.82, 0.25 } } }
function Bis.EnchantRows(gear, slot)
	local link = gear[slot.slot].link
	local worn = tonumber(link and link:match("item:%d+:(%d+)")) or 0
	local now = slot.other[worn] or 0
	for _, e in ipairs(slot) do if e.id == worn then now = e.dps end end
	local rows = {}
	for i, e in ipairs(slot) do rows[i] = { enchant = e, gain = e.dps - now, worn = e.id == worn, list = slot } end
	return rows, worn
end

-- Whether the worn item stays (worth a dear enchant) or a listed one beats it by more than END DPS
local END = 3 -- shortcut: a fixed margin, not weighed by how hard the better item is to get
function Bis.KeepText(gear, key)
	for _, slot in ipairs(SS.BIS.slots) do
		if slot.key == key then
			local best
			for _, r in ipairs(Bis.SlotRows(gear, slot)) do if not r.worn and (not best or r.gain > best.gain) then best = r end end
			if best and best.gain > END then
				return ("Wird ersetzt: %s %s. Lieber günstig verzaubern."):format(best.item.name, SS.Raid.DPS(best.gain))
			end
			return "Dein Item bleibt: hier lohnt eine gute Verzauberung."
		end
	end
	return ""
end

-- Window ------------------------------------------------------------------------------------
local W, H, LEFT_W, TOP, FOOT = 760, 566, 236, 84, 34
local LEFT_H, ROW_H, MAX_LEFT = 32, 42, 14
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local getIcon = C_Item and C_Item.GetItemIconByID or GetItemIcon
local frame
local picked = { slots = 1, dungeons = 1, enchants = 1 }

local function quality(link)
	local _, _, q = getInfo(link)
	local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	if c then return c.r, c.g, c.b end
	return 1, 1, 1
end
local function gainText(gain, rough) return (rough and "~" or "") .. SS.Raid.DPS(gain) end

local function itemIcon(parent, size, x)
	local border = parent:CreateTexture(nil, "ARTWORK")
	border:SetSize(size + 2, size + 2)
	border:SetPoint("LEFT", x, 0)
	local icon = parent:CreateTexture(nil, "OVERLAY")
	icon:SetSize(size, size)
	icon:SetPoint("CENTER", border)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	return icon, border
end

local function leftRow(i)
	local b = CreateFrame("Button", nil, frame.left)
	b:SetSize(LEFT_W - 1, LEFT_H)
	b:SetPoint("TOPLEFT", 0, -(i - 1) * LEFT_H)
	b.fill = b:CreateTexture(nil, "BACKGROUND")
	b.fill:SetAllPoints()
	b.mark = b:CreateTexture(nil, "ARTWORK")
	b.mark:SetWidth(2)
	b.mark:SetPoint("TOPLEFT")
	b.mark:SetPoint("BOTTOMLEFT")
	b.icon, b.border = itemIcon(b, 22, 12)
	b.name = Style.Font(b, 12)
	b.value = Style.Font(b, 11)
	b.value:SetPoint("RIGHT", -12, 0)
	b:SetScript("OnClick", function() picked[frame.tab] = i; Bis.Paint(true) end)
	b:SetScript("OnEnter", function(self) if not self.on then self.fill:SetColorTexture(1, 1, 1, 0.03) self.fill:Show() end end)
	b:SetScript("OnLeave", function(self) if not self.on then self.fill:Hide() end end)
	frame.leftRows[i] = b
	return b
end

local function paintLeft(i, link, name, gain, text)
	local b = frame.leftRows[i] or leftRow(i)
	b.on = picked[frame.tab] == i
	b.fill:SetColorTexture(1, 1, 1, 0.06)
	b.fill:SetShown(b.on)
	b.mark:SetShown(b.on)
	b.mark:SetColorTexture(Style.Accent())
	local slots = frame.tab ~= "dungeons"
	b.icon:SetShown(slots)
	b.border:SetShown(slots)
	if slots then
		b.icon:SetTexture(link and getIcon(link) or QUESTION)
		if link then b.border:SetColorTexture(quality(link)) else b.border:SetColorTexture(0.3, 0.3, 0.3) end
	end
	b.name:ClearAllPoints()
	b.name:SetPoint("LEFT", slots and 44 or 14, 0)
	b.name:SetText(name)
	b.name:SetTextColor(1, 1, 1, b.on and 1 or 0.7)
	b.value:SetText(text)
	if gain > 0.05 then b.value:SetTextColor(0.12, 1, 0) else b.value:SetTextColor(1, 1, 1, 0.35) end
	b:Show()
end

local function price(id)
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and api.GetAuctionPriceByItemID) then return end
	local ok, copper = pcall(api.GetAuctionPriceByItemID, "StormScore", id)
	return ok and copper or nil
end
-- materials: the AH price, else what a vendor sells it for
local function matPrice(id) return price(id) or SS.BIS.vendor[id] end

-- What the materials cost; second value: something in there has no known price
local function cost(enchant)
	local sum, gap = 0, false
	for _, m in ipairs(enchant.mats) do
		getInfo(m[1]) -- asks the server for the name, the tooltip needs it
		local copper = matPrice(m[1])
		if copper then sum = sum + copper * m[2] else gap = true end
	end
	return sum, gap
end

local matLines
local function enchantTip(e)
	GameTooltip:SetText(e.name, 1, 1, 1)
	GameTooltip:AddLine(e.what, 0.12, 1, 0)
	if e.from then GameTooltip:AddLine(e.from, 1, 0.82, 0.25) end
	matLines(e.mats)
end
function matLines(mats)
	GameTooltip:AddLine(" ")
	local count = C_Item and C_Item.GetItemCount or GetItemCount
	for _, m in ipairs(mats) do
		local have, copper = count and count(m[1], true) or 0, matPrice(m[1])
		local done = have >= m[2] and 1 or 0.7
		GameTooltip:AddDoubleLine(("%d/%d %s"):format(have, m[2], (getInfo(m[1])) or "Item " .. m[1]), copper and Style.Money(copper * m[2]) or "kein Preis", done == 1 and 0.12 or 0.7, done, done == 1 and 0 or 0.7, 1, 1, 1)
	end
end

-- Auction house: left click searches (or offers the name to copy), right click puts it on a shopping list
local LIST = "StormScore Material"
local function buyMats(b) return b.enchant and b.enchant.mats or SS.BIS.craft[b.id] end
local function atAuctionHouse()
	return AuctionHouseFrame and AuctionHouseFrame:IsShown() or AuctionFrame and AuctionFrame:IsShown()
end

-- { { name, count } } without what a vendor sells; nil while the client is still loading a name
local function toBuy(mats)
	local out, vendor = {}, {}
	for _, m in ipairs(mats) do
		local name = getInfo(m[1])
		if not name then return end
		if SS.BIS.vendor[m[1]] then vendor[#vendor + 1] = m[2] .. "x " .. name else out[#out + 1] = { name, m[2] } end
	end
	return out, vendor
end

local copyBox
local function copyName(name)
	if not copyBox then
		copyBox = CreateFrame("Frame", nil, frame)
		copyBox:SetSize(340, 64)
		copyBox:SetPoint("CENTER")
		copyBox:SetFrameStrata("DIALOG")
		copyBox:EnableMouse(true)
		Style.Panel(copyBox)
		local title = Style.Font(copyBox, 12, 0.6)
		title:SetPoint("TOP", 0, -12)
		title:SetText("Strg+C kopiert, Escape schließt")
		copyBox.edit = CreateFrame("EditBox", nil, copyBox)
		copyBox.edit:SetFontObject(ChatFontNormal)
		copyBox.edit:SetSize(312, 20)
		copyBox.edit:SetPoint("BOTTOM", 0, 10)
		copyBox.edit:SetJustifyH("CENTER")
		copyBox.edit:SetScript("OnEscapePressed", function() copyBox:Hide() end)
		copyBox.edit:SetScript("OnEditFocusLost", function() copyBox:Hide() end)
	end
	copyBox:Show()
	copyBox.edit:SetText(name)
	copyBox.edit:SetFocus()
	copyBox.edit:HighlightText()
end

local function search(b)
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and api.MultiSearchExact and atAuctionHouse()) then
		return copyName(b.enchant and b.enchant.name or (getInfo(b.id)) or b.itemName)
	end
	local names = {}
	if b.enchant then
		local mats = toBuy(b.enchant.mats)
		if not mats then return SS:Print("Die Namen laden noch, klick gleich nochmal.") end
		for i, m in ipairs(mats) do names[i] = m[1] end
	else names[1] = (getInfo(b.id)) or b.itemName end
	api.MultiSearchExact("StormScore", names)
end

-- adds to what is already on the list, the same material is counted together
local function addToList(b)
	local mats = buyMats(b)
	if not mats then return end
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and api.CreateShoppingList) then return SS:Print("Auctionator fehlt, Einkaufsliste nicht möglich.") end
	local add, vendor = toBuy(mats)
	if not add then return SS:Print("Die Namen laden noch, klick gleich nochmal.") end
	local ok, terms = pcall(api.GetShoppingListItems, "StormScore", LIST) -- errors while there is no such list
	local list, at = {}, {}
	for i, term in ipairs(ok and terms or {}) do
		list[i] = term
		at[api.ConvertFromSearchString("StormScore", term).searchString] = i
	end
	for _, m in ipairs(add) do
		local i = at[m[1]] or #list + 1
		local had = list[i] and api.ConvertFromSearchString("StormScore", list[i]).quantity or 0
		list[i] = api.ConvertToSearchString("StormScore", { searchString = m[1], isExact = true, quantity = had + m[2] })
		at[m[1]] = i
	end
	api.CreateShoppingList("StormScore", LIST, list)
	SS:Print(("Material für %s steht auf der Auctionator-Liste „%s“.%s"):format(b.enchant and b.enchant.name or (getInfo(b.id)) or b.itemName, LIST,
		#vendor > 0 and " Vom Händler: " .. table.concat(vendor, ", ") .. "." or ""))
end

local function rightRow(i)
	local b = CreateFrame("Button", nil, frame.list)
	b:SetHeight(ROW_H)
	b:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
	b:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW_H)
	local hover = b:CreateTexture(nil, "BACKGROUND")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, 0.04)
	hover:Hide()
	Style.Hairline(b, "BOTTOMLEFT", "BOTTOMRIGHT", 0):SetAlpha(0.5)
	b.icon, b.border = itemIcon(b, 28, 12)
	b.name = Style.Font(b, 13)
	b.name:SetPoint("TOPLEFT", 52, -6)
	b.cat = Style.Font(b, 11)
	b.cat:SetPoint("TOPLEFT", 52, -23)
	b.from = Style.Font(b, 11, 0.45)
	b.from:SetPoint("LEFT", b.cat, "RIGHT", 6, 0)
	b.from:SetPoint("RIGHT", -110, 0)
	b.from:SetJustifyH("LEFT")
	b.from:SetWordWrap(false)
	b.value = Style.Font(b, 13)
	b.value:SetPoint("TOPRIGHT", -16, -7)
	b.track = b:CreateTexture(nil, "BORDER")
	b.track:SetSize(84, 3)
	b.track:SetPoint("TOPRIGHT", -16, -28)
	b.track:SetColorTexture(1, 1, 1, 0.07)
	b.bar = b:CreateTexture(nil, "ARTWORK")
	b.bar:SetHeight(3)
	b.bar:SetPoint("LEFT", b.track, "LEFT")
	b:SetScript("OnEnter", function(self)
		hover:Show()
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.enchant then enchantTip(self.enchant) else
			GameTooltip:SetHyperlink("item:" .. self.id)
			local mats = SS.BIS.craft[self.id]
			if mats then matLines(mats) end
			GameTooltip:AddLine("Shift-Klick: in den Chat · Strg-Klick: anprobieren", 0.6, 0.6, 0.6)
		end
		GameTooltip:AddLine(atAuctionHouse() and (self.enchant and "Klick: Material im AH suchen" or "Klick: im AH suchen") or "Klick: Namen kopieren", 0.6, 0.6, 0.6)
		if buyMats(self) then GameTooltip:AddLine("Rechtsklick: Material auf die Einkaufsliste", 0.6, 0.6, 0.6) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() hover:Hide() GameTooltip:Hide() end)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(self, button)
		if button == "RightButton" then return addToList(self) end
		if not (IsModifiedClick and IsModifiedClick()) then return search(self) end
		if self.enchant then return end -- shift: link in chat, ctrl: try it on
		local _, link = getInfo(self.id)
		if link and HandleModifiedItemClick then HandleModifiedItemClick(link) end
	end)
	frame.rightRows[i] = b
	return b
end

-- Second line of a row: the kind of source and the details
local function itemDetails(r)
	local item, parts = r.item, {}
	if frame.tab == "dungeons" then parts[1] = r.slot.name
	elseif item.dungeon then parts[1] = SS.BIS.dungeons[item.dungeon].name end
	parts[#parts + 1] = item.from
	if item.rare then parts[#parts + 1] = "|cffffd140seltener Gegner|r" end
	if item.chance then parts[#parts + 1] = ("%.0f %%"):format(item.chance) end
	if item.hit then parts[#parts + 1] = ("%.1f %% Treffer"):format(item.hit) end
	local copper = item.cat == "buy" and price(item.id)
	local mats = SS.BIS.craft[item.id]
	if mats then
		local own, gap = cost({ mats = mats })
		local craftFirst = own > 0 and not gap and (not copper or own < copper)
		local function paint(text, cheaper) return cheaper and "|cff73d973" .. text .. "|r" or text end
		-- the label of the cheaper way green (the money string brings its own colours)
		parts[#parts + 1] = paint("AH", copper and not craftFirst) .. " " .. (copper and Style.Money(copper) or "keins")
		parts[#parts + 1] = paint("Material", craftFirst) .. " " .. (own > 0 and ((gap and "ab " or "") .. Style.Money(own)) or "kein Preis")
	elseif copper then parts[#parts + 1] = Style.Money(copper) end
	return CAT[item.cat][2], CAT[item.cat][3], parts
end
local function enchantDetails(r)
	local source, parts = Bis.SOURCES[r.enchant.source], { r.enchant.what }
	local copper, gap = cost(r.enchant)
	if copper > 0 then parts[2] = (gap and "ab " or "") .. Style.Money(copper) end
	local base
	for _, o in ipairs(r.list or {}) do
		local c, g = cost(o)
		if o ~= r.enchant and not g and c < copper and o.dps < r.enchant.dps and (not base or o.dps > base.dps) then base = { dps = o.dps, c = c } end
	end
	if base and not gap then parts[#parts + 1] = ("%s je DPS mehr"):format(Style.Money((copper - base.c) / (r.enchant.dps - base.dps))) end
	return source[1], source[2], parts
end

local function paintRight(rows)
	local top = 0.1
	for _, r in ipairs(rows) do top = math.max(top, r.gain) end
	for i, r in ipairs(rows) do
		local b, e = frame.rightRows[i] or rightRow(i), r.enchant
		local id = e and e.mats[1][1] or r.item.id -- an enchant shows its main material
		b.id, b.enchant, b.itemName = id, e, r.item and r.item.name
		b.icon:SetTexture(getIcon(id) or QUESTION)
		local qr, qg, qb = quality(id)
		b.border:SetColorTexture(qr, qg, qb, 0.9)
		b.name:SetText(e and e.name .. (e.cheap and "  |cff73d973günstig|r" or "") or (getInfo(id)) or r.item.name)
		if e then b.name:SetTextColor(1, 1, 1) else b.name:SetTextColor(qr, qg, qb) end
		local source, color, parts = (e and enchantDetails or itemDetails)(r)
		b.cat:SetText(source)
		b.cat:SetTextColor(color[1], color[2], color[3])
		b.from:SetText(table.concat(parts, " · "))
		if r.worn then
			b.value:SetText("angelegt")
			b.value:SetTextColor(Style.Accent())
		else
			b.value:SetText((r.owned and "|cffffffffhast du|r  " or "") .. gainText(r.gain, r.rough))
			if r.gain > 0.05 then b.value:SetTextColor(0.12, 1, 0) else b.value:SetTextColor(1, 1, 1, 0.35) end
		end
		local share = math.max(0, r.gain) / top
		b.track:SetShown(not r.worn)
		b.bar:SetShown(share > 0.01)
		b.bar:SetWidth(math.max(1, 84 * share))
		b.bar:SetColorTexture(Style.Accent())
		b:SetAlpha((r.worn or r.gain > 0.05) and 1 or 0.6)
		b:Show()
	end
	for i = #rows + 1, #frame.rightRows do frame.rightRows[i]:Hide() end
	frame.list:SetHeight(math.max(1, #rows * ROW_H))
	frame.empty:SetShown(#rows == 0)
	if #rows == 0 then
		local allOff = true
		for _, c in ipairs(Bis.CATS) do if not hidden({ cat = c[1] }) then allOff = false end end
		frame.empty:SetText(allOff and "Alle Quellen sind ausgeblendet. Schalte oben welche ein." or "Für diesen Slot steht nichts auf der Liste.")
	end
end

-- Best enchant of a slot and the cheap one, for the line under its items
local function enchantText(key)
	for _, slot in ipairs(enchantList()) do
		if slot.key == key then
			local text = ("Verzauberung: %s (%+.0f DPS)"):format(slot[1].name, slot[1].dps)
			for _, e in ipairs(slot) do if e.cheap then text = text .. (", günstig %s (%+.0f DPS)"):format(e.name, e.dps) end end
			return text
		end
	end
	return ""
end

-- jump: another entry was picked, so start at the top of its list
function Bis.Paint(jump)
	if not (frame and frame:IsShown()) then return end
	local gear, n = Bis.Gear(), 0
	local cap = rules().hitCap
	frame.title:SetText(dungeon() and "BiS Dungeon" or "BiS Raid")
	frame.hit:SetText(("Treffer %.1f von %d %%"):format(gear.hit, cap) .. (gear.talent > 0 and (" |cff9d9d9d(%d aus Talenten)|r"):format(gear.talent) or ""))
	if gear.hit >= cap then frame.hit:SetTextColor(0.12, 1, 0) else frame.hit:SetTextColor(1, 0.82, 0.25) end
	if frame.tab == "slots" then
		for i, slot in ipairs(SS.BIS.slots) do
			local rows = Bis.SlotRows(gear, slot)
			local best = rows[1]
			local gain = best and best.gain or 0
			paintLeft(i, gear[slot.slots[1]].link, slot.name, gain, gain > 0.05 and gainText(gain, best.rough) or "fertig")
			if i == picked.slots then
				paintRight(rows)
				frame.foot:SetText(enchantText(slot.key))
			end
			n = i
		end
	elseif frame.tab == "enchants" then
		for i, slot in ipairs(enchantList()) do
			local rows, worn = Bis.EnchantRows(gear, slot)
			local gain = rows[1].gain
			paintLeft(i, gear[slot.slot].link, slot.name, gain, gain > 0.05 and gainText(gain) or "fertig")
			if i == picked.enchants then
				paintRight(rows)
				frame.foot:SetText((worn == 0 and "Gerade ist nichts drauf. " or "") .. Bis.KeepText(gear, slot.key))
			end
			n = i
		end
	else
		for i, d in ipairs(Bis.Dungeons(gear)) do
			if i > MAX_LEFT then break end -- the rest brings least
			paintLeft(i, nil, d.info.name, d.avg, d.avg > 0.05 and ("Ø %+.1f DPS"):format(d.avg) or "fertig")
			if i == picked.dungeons then
				paintRight(d.rows)
				frame.foot:SetText(("Ein Run bringt im Schnitt %+.1f DPS%s%s"):format(d.avg, d.rare and ", seltene Gegner nicht mitgezählt" or "", d.info.reals and (", dazu %d Reals (auf 60)"):format(d.info.reals) or ""))
			end
			n = i
		end
	end
	for i = n + 1, #frame.leftRows do frame.leftRows[i]:Hide() end
	for _, t in ipairs(frame.tabs) do
		local on = t.key == (t.mode and Bis.Mode() or frame.tab)
		t.line:SetShown(on)
		t.line:SetColorTexture(Style.Accent())
		t.label:SetTextColor(1, 1, 1, on and 1 or 0.45)
	end
	for _, c in ipairs(frame.chips) do
		local on = not (StormScoreAccount.bisHide and StormScoreAccount.bisHide[c.cat[1]])
		c:SetShown(frame.tab == "slots")
		c.dot:SetColorTexture(c.cat[3][1], c.cat[3][2], c.cat[3][3], on and 1 or 0.2)
		c.label:SetTextColor(1, 1, 1, on and 0.85 or 0.3)
	end
	frame.hint:SetShown(frame.tab ~= "slots")
	frame.hint:SetText(frame.tab == "enchants" and "„Günstig“: das Beste bis etwa 3 Gold. Mehrpreis lohnt bis etwa 10 Gold je DPS, wenn das Item bleibt, sonst 2 bis 3."
		or "Oben steht, was dir gerade am meisten bringt: Dropchance mal DPS von allem, was dir dort noch fehlt.")
	if jump then frame.scroll:SetVerticalScroll(0) end
	frame.updateScroll()
end

local function tab(key, text, x, width)
	local t = CreateFrame("Button", nil, frame)
	t:SetSize(width or 70, 30)
	t:SetPoint("TOPLEFT", x, -12)
	t.key = key
	t.label = Style.Font(t, 13)
	t.label:SetPoint("CENTER")
	t.label:SetText(text)
	t.line = t:CreateTexture(nil, "ARTWORK")
	t.line:SetHeight(2)
	t.line:SetPoint("BOTTOMLEFT", 6, 0)
	t.line:SetPoint("BOTTOMRIGHT", -6, 0)
	t:SetScript("OnClick", function() frame.tab = key; Bis.Paint(true) end)
	frame.tabs[#frame.tabs + 1] = t
end

local function create()
	frame = CreateFrame("Frame", "StormScoreBis", UIParent)
	local f = frame
	f:SetSize(W, H)
	f:SetPoint("CENTER", 0, 30)
	f:SetFrameStrata("HIGH")
	Style.Movable(f)
	tinsert(UISpecialFrames, f:GetName())
	Style.Panel(f)
	f.tab, f.tabs, f.chips, f.leftRows, f.rightRows = "slots", {}, {}, {}, {}

	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetSize(22, 22)
	icon:SetPoint("TOPLEFT", 14, -15)
	icon:SetTexture("Interface\\Icons\\Ability_Shaman_Stormstrike")
	local title = Style.Font(f, 14)
	title:SetPoint("LEFT", icon, "RIGHT", 9, 0)
	f.title = title
	tab("slots", "Slots", LEFT_W)
	tab("dungeons", "Dungeons", LEFT_W + 76)
	tab("enchants", "Verzauberungen", LEFT_W + 152, 112)
	Style.Close(f, function() f:Hide() end):SetPoint("TOPRIGHT", -16, -20)
	f.hit = Style.Font(f, 12)
	f.hit:SetPoint("TOPRIGHT", -44, -20)
	Style.Hairline(f, "TOPLEFT", "TOPRIGHT", -48)

	-- switches for the kinds of sources, dungeon view: a line on the order
	local x = 14
	for _, cat in ipairs(Bis.CATS) do
		local c = CreateFrame("Button", nil, f)
		c:SetSize(84, 24)
		c:SetPoint("TOPLEFT", x, -54)
		c.cat = cat
		c.dot = c:CreateTexture(nil, "ARTWORK")
		c.dot:SetSize(8, 8)
		c.dot:SetPoint("LEFT", 0, 0)
		c.label = Style.Font(c, 12)
		c.label:SetPoint("LEFT", 15, 0)
		c.label:SetText(cat[2])
		c:SetScript("OnEnter", function(self)
			self.label:SetTextColor(1, 1, 1, 1)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:SetText("Klick: " .. cat[2] .. " ein- oder ausblenden", 1, 1, 1)
			if cat[1] == "raid" then GameTooltip:AddLine("Aus: Raid-Drops zählen auch beim Rang im Tooltip nicht mit", 0.6, 0.6, 0.6) end
			GameTooltip:Show()
		end)
		c:SetScript("OnLeave", function() GameTooltip:Hide() Bis.Paint() end)
		c:SetScript("OnClick", function()
			StormScoreAccount.bisHide = StormScoreAccount.bisHide or {}
			StormScoreAccount.bisHide[cat[1]] = not StormScoreAccount.bisHide[cat[1]] or nil
			Bis.Paint(true)
		end)
		f.chips[#f.chips + 1] = c
		x = x + 88
	end
	f.hint = Style.Font(f, 11, 0.45)
	f.hint:SetPoint("TOPLEFT", 14, -60)
	Style.Hairline(f, "TOPLEFT", "TOPRIGHT", -TOP)

	f.left = CreateFrame("Frame", nil, f)
	f.left:SetPoint("TOPLEFT", 1, -TOP)
	f.left:SetSize(LEFT_W, H - TOP - FOOT)
	local divider = f:CreateTexture(nil, "ARTWORK")
	divider:SetWidth(1)
	divider:SetPoint("TOPLEFT", LEFT_W, -TOP)
	divider:SetPoint("BOTTOMLEFT", LEFT_W, FOOT)
	divider:SetColorTexture(1, 1, 1, 0.07)
	f.scroll, f.list, f.updateScroll = Style.Scroll(f, W - LEFT_W - 2, ROW_H)
	f.scroll:SetPoint("TOPLEFT", LEFT_W + 1, -TOP)
	f.scroll:SetPoint("BOTTOMRIGHT", -1, FOOT + 1)
	f.empty = Style.Font(f.list, 12, 0.6)
	f.empty:SetPoint("TOPLEFT", 14, -14)
	f.empty:SetText("Alle Quellen sind ausgeblendet. Schalte oben welche ein.")

	Style.Hairline(f, "BOTTOMLEFT", "BOTTOMRIGHT", FOOT)
	f.foot = Style.Font(f, 12, 0.8)
	f.foot:SetPoint("BOTTOMLEFT", LEFT_W + 14, 11)
	f.foot:SetPoint("RIGHT", -14, 0) -- long enchant names: cut, not out of the window
	f.foot:SetJustifyH("LEFT")
	f.foot:SetWordWrap(false)
	-- what the numbers are simmed for: switches every tab
	local MODES = { { "raid", "Raid", "Ein Boss auf Level 63, 3 Minuten, volle Raidbuffs. Treffer zählt bis 8 %." },
		{ "dungeon", "Dungeon", "Pulls mit 3 Elites auf Level 60, je 45 Sekunden, nur Gruppenbuffs. Treffer zählt nur bis 5 %." } }
	for i, m in ipairs(MODES) do
		local b = CreateFrame("Button", nil, f)
		b:SetSize(70, FOOT - 4)
		b:SetPoint("BOTTOMLEFT", 6 + (i - 1) * 74, 2)
		b.key, b.mode = m[1], true
		b.label = Style.Font(b, 12)
		b.label:SetPoint("CENTER")
		b.label:SetText(m[2])
		b.line = b:CreateTexture(nil, "ARTWORK")
		b.line:SetHeight(2)
		b.line:SetPoint("BOTTOMLEFT", 8, 3)
		b.line:SetPoint("BOTTOMRIGHT", -8, 3)
		b:SetScript("OnClick", function() StormScoreAccount.bisMode = m[1] ~= "raid" and m[1] or nil; Bis.Paint(true) end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(m[2], 1, 1, 1)
			GameTooltip:AddLine(m[3], 1, 0.82, 0.25, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.tabs[#f.tabs + 1] = b
	end

	-- new gear or late item data: repaint once
	local pending
	for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "GET_ITEM_INFO_RECEIVED", "BAG_UPDATE_DELAYED" }) do f:RegisterEvent(e) end
	f:SetScript("OnEvent", function()
		if pending or not f:IsShown() then return end
		pending = true
		C_Timer.After(0.3, function() pending = false; Bis.Paint() end)
	end)
	f:Hide()
end

function Bis.Toggle()
	if frame and frame:IsShown() then frame:Hide() else Bis.Show() end
end

function Bis.Show()
	if not frame then create() end
	frame:Show()
	frame.PaintAccent()
	Bis.Paint(true)
end
