local SS = StormScore
local Score = {}
SS.Score = Score

local SLOTS = {
	INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 },
	INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
	INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_CLOAK = { 15 },
	INVTYPE_FINGER = { 11, 12, pick = true }, INVTYPE_TRINKET = { 13, 14, pick = true },
	INVTYPE_WEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16, 17 },
	INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
	INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

-- Overridable hooks (tests replace these) ------------------------------------
-- stats without the enchant: that one can go on the other item too
function Score._bare(item) return item and (item.UnenchantedStats or item.Stats) or {} end
function Score._pawnValue(link, scale)
	if not (link and PawnGetItemData) then return nil end
	local item = PawnGetItemData(link)
	if not item then return nil end
	if scale == SS.SCALES.RAID then return SS.Raid.ValueNoHit(Score._bare(item)) end -- hit: see raidHitGain
	local v, bare = PawnGetSingleValueFromItem(item, scale)
	v = item.UnenchantedStats and bare or v or 0
	local fix = Score._statFix[scale]
	for stat, d in pairs(fix or {}) do v = v + d * (Score._bare(item)[stat] or 0) end
	return v
end
-- Class.lua's statFix by Pawn scale name
Score._statFix = {}
for spec, fix in pairs(SS.CLASS.statFix or {}) do Score._statFix[SS.SCALES[spec]] = fix end
function Score._equipped(slot) return GetInventoryItemLink("player", slot) end
-- hit of an item in % (RAID)
function Score._raidHit(link)
	local item = link and PawnGetItemData and PawnGetItemData(link)
	return item and SS.Raid.Hit(Score._bare(item)) or 0
end
function Score._equipLoc(link)
	if not link or link == "" then return nil end
	local instant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
	if instant then return (select(4, instant(link))) end
	return (select(9, GetItemInfo(link))) -- 16001 has no global GetItemInfoInstant
end
function Score._itemID(link) return tonumber(link and link:match("item:(%d+)")) end
-- right after login worn items can come as "[]" links the client hasn't loaded; GetItemInfo also asks the server
function Score._isLoaded(link) return (C_Item.GetItemInfo or GetItemInfo)(link) ~= nil end

local scanTip
function Score._lines(source)
	if not scanTip then
		scanTip = CreateFrame("GameTooltip", "StormScoreScanTip", nil, "GameTooltipTemplate")
		SS.scanTip = scanTip
	end
	scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
	scanTip:ClearLines()
	if type(source) == "table" then scanTip:SetInventoryItem("player", source.slot)
	else scanTip:SetHyperlink(source) end
	local lines = {}
	for i = 1, scanTip:NumLines() do
		local fs = _G["StormScoreScanTipTextLeft" .. i]
		local t = fs and fs:GetText()
		if t then lines[#lines + 1] = t end
	end
	scanTip:Hide()
	return lines
end

-- Logic ---------------------------------------------------------------------
local cache = {}
-- Snapshot:Run scores in a fresh cache and puts the real one back afterwards
function Score:SwapCache(t)
	local old = cache
	cache = t
	return old
end
function Score:ClearCache() wipe(cache) end

-- slots of the "old" items this one would replace, for the given Pawn scale
function Score:Baseline(itemLink, scale)
	local loc = self._equipLoc(itemLink)
	local s = loc and SLOTS[loc]
	if not s then return nil end
	if s.pick then
		if itemLink == self._equipped(s[1]) then return { s[1] } end
		if itemLink == self._equipped(s[2]) then return { s[2] } end
		local a, b = self._pawnValue(self._equipped(s[1]), scale) or 0, self._pawnValue(self._equipped(s[2]), scale) or 0
		return { a <= b and s[1] or s[2] }
	end
	if s[1] == 17 and self._equipLoc(self._equipped(16)) == "INVTYPE_2HWEAPON" then return { 16 } end
	return { s[1], s[2] }
end

-- memo: per-Compare cache so the scan tooltip runs once per item, not once per spec.
-- memo.shared (optional): kept across many items scored against the same gear (AH run): worn-slot effects, gear total, shares
local function effectsOf(memo, key, source, itemID)
	local store = (key ~= "new" and memo.shared) or memo
	if not store[key] then store[key] = SS.Effects:Parse(Score._lines(source), itemID) end
	return store[key]
end

local function sumEffects(list, spec)
	local total, rows = 0, {}
	for _, e in ipairs(list) do
		if SS.Effects:AppliesTo(e, spec) then
			local v = (e.kind ~= "unrated") and SS.Effects:Value(e, spec) or nil
			total = total + (v or 0)
			rows[#rows + 1] = { effect = e, value = v }
		end
	end
	return total, rows
end

local KEY_SPELL = SS.CLASS.keySpell

-- RAID: what swapping oldHit for newHit (in %) adds, by the cap rules B of the BiS list (raid or dungeon)
local function raidHitGain(store, oldHit, newHit, B)
	if oldHit == newHit then return 0 end
	local hs = store.hitState
	if not hs then
		local gear = SS.Bis.Gear()
		hs = { cur = gear.hit, talent = gear.talent }
		store.hitState = hs
	end
	local V = SS.Bis.HitValue
	return V(hs.cur - oldHit + newHit, hs.talent, B) - V(hs.cur, hs.talent, B)
end

-- slots: optional forced baseline (per-slot ring/trinket rows), else Baseline()
-- known: optional {v = Pawn value, e = effect share} of the new item from an earlier run: skips Pawn and the tooltip scan
function Score:CompareSpec(itemLink, spec, memo, slots, known)
	memo = memo or {}
	local scale = SS.SCALES[spec]
	local newVal = known and known.v or self._pawnValue(itemLink, scale)
	if not newVal then return nil end
	slots = slots or self:Baseline(itemLink, scale)
	if not slots then return nil end

	local shared = memo.shared
	local total = shared and shared["total" .. spec]
	if not total then
		total = 0
		for slot = 1, 18 do total = total + (self._pawnValue(self._equipped(slot), scale) or 0) end
		if shared then shared["total" .. spec] = total end
	end
	if total <= 0 then return nil end
	-- shortcut: base stats are missing from the denominator, so % come out a bit high; upgrade: add UnitStat base values in Pawn points

	local oldVal, oldEff, oldLinks, oldHit = 0, 0, {}, 0
	for _, slot in ipairs(slots) do
		local link = self._equipped(slot)
		if link then
			-- not loaded yet: Pawn would count it as 0 and the new item would look like a huge upgrade
			if not self._isLoaded(link) then return nil end
			oldLinks[#oldLinks + 1] = link
			oldVal = oldVal + (self._pawnValue(link, scale) or 0)
			oldHit = oldHit + (spec == "RAID" and self._raidHit(link) or 0)
			oldEff = oldEff + sumEffects(effectsOf(memo, "slot" .. slot, { slot = slot }, self._itemID(link)), spec)
		end
	end
	local newEff, rows
	if known then newEff, rows = known.e, {}
	else newEff, rows = sumEffects(effectsOf(memo, "new", itemLink, self._itemID(itemLink)), spec) end

	local kind = spec == "RESTO" and "heal" or "damage"
	local sh = shared and shared["share" .. spec]
	if not sh then
		sh = { SS.Shares:Get(spec, kind, KEY_SPELL[spec][1]) }
		if shared then shared["share" .. spec] = sh end
	end
	local keyShare, source, fights, bracketText = unpack(sh, 1, 4)
	-- RAID: everything is in DPS, effects too. The % is the share of what the worn gear adds, so the same arrow and price rules fit.
	local raid = spec == "RAID"
	local newHit = raid and (known and (known.hit or 0) or self._raidHit(itemLink)) or 0
	local hitGain = raid and raidHitGain(shared or memo, oldHit, newHit, SS.BIS) or 0
	local statPct = (newVal - oldVal + hitGain) / total
	local effPct = (newEff - oldEff) / (raid and total or 1)
	return {
		score = newVal, newEff = newEff, statPct = statPct, effects = rows, hit = newHit,
		totalPct = statPct + effPct, dps = raid and newVal - oldVal + hitGain + newEff - oldEff or nil,
		-- shortcut: raid weights times what listed items gain in dungeons on average; sim dungeon weights if these get used a lot
		dungeon = raid and (newVal - oldVal + newEff - oldEff) * SS.Bis.DungeonRatio() + raidHitGain(shared or memo, oldHit, newHit, SS.BIS.dungeon) or nil,
		source = source, fights = fights, bracketText = bracketText,
		keyShare = keyShare, keyLabel = KEY_SPELL[spec][2], oldLinks = oldLinks,
	}
end

-- On an alt of another class everything (tooltips, bag arrows) is scored for the saved shaman
function Score:Compare(itemLink)
	if not itemLink then return nil end
	if cache[itemLink] ~= nil then return cache[itemLink] or nil end
	local res
	local Snap = SS.Snapshot
	if Snap and Snap:IsAlt() then
		local snap = Snap:Target()
		if not snap then return nil end
		res = Snap:Run(snap, function() return self:CompareNow(itemLink) end)
		if res then res.target = snap end
	else
		res = self:CompareNow(itemLink)
	end
	-- nil is not cached: Pawn/item data may simply not be loaded yet
	if res then cache[itemLink] = res end
	return res
end

function Score:CompareNow(itemLink)
	local res, memo = {}, {}
	for _, spec in ipairs(SS.SPECS) do
		res[spec] = self:CompareSpec(itemLink, spec, memo)
		if not res[spec] then return nil end
	end
	res.RAID = self:CompareSpec(itemLink, "RAID", memo)
	-- rings/trinkets not worn: one row per slot, so the tooltip shows "vs ring 1" and "vs ring 2"
	local s = SLOTS[self._equipLoc(itemLink) or ""]
	if s and s.pick and itemLink ~= self._equipped(s[1]) and itemLink ~= self._equipped(s[2]) then
		res.perSlot = {}
		for _, slot in ipairs({ s[1], s[2] }) do
			local row = { slot = slot, link = self._equipped(slot) }
			for _, spec in ipairs({ "ENH", "RESTO", "RAID" }) do row[spec] = self:CompareSpec(itemLink, spec, memo, { slot }) end
			res.perSlot[#res.perSlot + 1] = row
		end
	end
	return res
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
f:RegisterEvent("PLAYER_LEVEL_UP")
f:RegisterEvent("CHARACTER_POINTS_CHANGED")
f:SetScript("OnEvent", function() Score:ClearCache() end)

-- Anything that changed scores should redraw bag arrows too
local baseClear = Score.ClearCache
function Score:ClearCache()
	baseClear(self)
	if SS.OnScoresChanged then SS.OnScoresChanged() end
end
