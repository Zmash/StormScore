local SS = StormScore

local ICON = {
	ENH = "Interface\\Icons\\Ability_Shaman_Stormstrike",
	RESTO = "Interface\\Icons\\Spell_Nature_MagicImmunity", -- Healing Wave
}
local NAME = { ENH = "Enhancement", RESTO = "Restoration" }
local GREEN, RED, GREY, GOLD = "|cff1eff00", "|cffff4040", "|cff9d9d9d", "|cffffd100"

local function icon(spec) return ("|T%s:14:14:0:0|t"):format(ICON[spec]) end
local function pct(x)
	local s = ("%+.1f %%"):format(x * 100)
	if s == "-0.0 %" then s = "+0.0 %" end
	return (x < -0.0005 and RED or GREEN) .. s .. "|r"
end

local function short(link)
	local name = link and link:match("%[(.-)%]") or "leerer Slot"
	-- byte cut, then drop a split multi-byte char (umlauts)
	return #name > 22 and name:sub(1, 21):gsub("[\192-\255][\128-\191]*$", "") .. "…" or name
end

local function dps(x) return (x < -0.05 and RED or GREEN) .. SS.Raid.DPS(x) .. "|r" end
-- the place on the BiS list, the first five
local function place(rank)
	if not rank or rank > 5 then return "" end
	return rank == 1 and "  " .. GOLD .. "BiS|r" or ("  %sPlatz %d|r"):format(GREY, rank)
end
local function raidText(r) return dps(r.dps) .. place(r.rank) end
local function dungeonText(r) return dps(r.dungeon) .. place(r.dungeonRank) end

local function AddCompact(tip, res, raid)
	local s = SS.Settings()
	local function specs(r)
		local parts = {}
		for _, spec in ipairs(SS.SPECS) do
			if s["tip" .. spec] then parts[#parts + 1] = icon(spec) .. " " .. pct(r[spec].totalPct) end
		end
		return table.concat(parts, "  " .. GREY .. "·|r  ")
	end
	if res.perSlot then
		for _, row in ipairs(res.perSlot) do
			local left, right = GREY .. "vs " .. short(row.link) .. "|r", specs(row)
			if right ~= "" then tip:AddDoubleLine(left, right) left = " " end
			local x = raid and raid.slots and raid.slots[row.slot] or row.RAID
			if x and s.tipRAID then tip:AddDoubleLine(left, GREY .. "Raid 60:|r " .. dps(x.dps)) left = " " end
			if x and s.tipDUNGEON then tip:AddDoubleLine(left, GREY .. "Dungeon:|r " .. dps(x.dungeon)) end
		end
		-- the place is the same against either slot
		local r, d = raid and s.tipRAID and place(raid.rank) or "", raid and s.tipDUNGEON and place(raid.dungeonRank) or ""
		if r ~= "" then tip:AddLine(GREY .. "Raid 60:|r" .. r) end
		if d ~= "" then tip:AddLine(GREY .. "Dungeon:|r" .. d) end
		return
	end
	-- labelled: the same Enhancement icon stands on the raid line below
	if s.tipENH or s.tipRESTO then tip:AddLine(GREY .. (s.tipENH and "Leveln" or "Restoration") .. ":|r " .. specs(res)) end
	if raid and s.tipRAID then tip:AddLine(("%s %sRaid 60:|r %s"):format(icon("ENH"), GREY, raidText(raid))) end
	if raid and s.tipDUNGEON then tip:AddLine(("%s %sDungeon:|r %s"):format(icon("ENH"), GREY, dungeonText(raid))) end
end

local function AddRaidDetail(tip, r)
	local s = SS.Settings()
	if s.tipRAID then tip:AddDoubleLine(("%s %sEnhancement, Raid 60|r"):format(icon("ENH"), GOLD), raidText(r), 1, 1, 1, 1, 1, 1) end
	if s.tipDUNGEON then tip:AddDoubleLine(("%s %sEnhancement, Dungeon|r"):format(icon("ENH"), GOLD), dungeonText(r), 1, 1, 1, 1, 1, 1) end
	if r.listed then tip:AddLine("    " .. GREY .. "Wert aus der BiS-Liste: ganzes Item gesimmt|r") end
	for _, row in ipairs(r.effects) do
		if row.value then tip:AddDoubleLine("    " .. SS.Effects:Label(row.effect), "~" .. SS.Raid.DPS(row.value), .62, .62, .62, 1, 1, 1) end
	end
	if not SS.Settings().tipBasis then return end
	local _, at = SS.Raid.Weights()
	tip:AddLine("    " .. GREY .. SS.Raid.BasisText(at) .. "|r")
end

local function AddDetail(tip, link, spec, r)
	tip:AddDoubleLine(("%s %s%s|r"):format(icon(spec), GOLD, NAME[spec]), ("%.1f  %s"):format(r.score, pct(r.totalPct)), 1, 1, 1, 1, 1, 1)
	for _, row in ipairs(SS.Settings().tipStats and SS.Stats:Breakdown(link, spec, r.stats) or {}) do
		if row.value ~= "" then tip:AddDoubleLine("    " .. row.label, row.value, .62, .62, .62, 1, 1, 1)
		else tip:AddLine("    " .. row.label, .62, .62, .62) end
	end
	for _, row in ipairs(r.effects) do
		local e = row.effect
		if e.kind == "unrated" then
			tip:AddLine(("    %s%s: nicht bewertet|r"):format(GREY, e.text), nil, nil, nil, true)
		elseif row.value == nil then
			tip:AddDoubleLine("    " .. SS.Effects:Label(e), "keine Daten", .62, .62, .62, .62, .62, .62)
		else
			tip:AddDoubleLine("    " .. SS.Effects:Label(e), "~" .. pct(row.value), .62, .62, .62, 1, 1, 1)
		end
	end
	if not SS.Settings().tipBasis then return end
	local basis
	if r.source == "Standardwerte" then
		basis = "Basis: Standardwerte"
	else
		basis = ("Basis: %d Kämpfe auf Lvl %s, %s macht %.1f %% deines Schadens"):format(r.fights, r.bracketText, r.keyLabel, r.keyShare * 100)
	end
	tip:AddLine("    " .. GREY .. basis .. "|r")
end

local COMPARE = { ShoppingTooltip1 = true, ShoppingTooltip2 = true, ItemRefShoppingTooltip1 = true, ItemRefShoppingTooltip2 = true }

local VISIBLE = { GameTooltip = true, ItemRefTooltip = true }
for k in pairs(COMPARE) do VISIBLE[k] = true end
local cleared, busy = {}, false
local OnItemInner
local function OnItem(tip)
	-- busy: Pawn and our scan tip fill hidden tooltips while we compute, which re-enters here
	-- only player-facing tooltips; hidden scan tooltips (Pawn, Baganator, ours) are skipped
	if busy or not tip.GetItem or not VISIBLE[tip:GetName() or ""] then return end
	busy = true
	local ok, err = pcall(function() OnItemInner(tip) end)
	busy = false
	if not ok then error(err, 0) end
end

-- Does StormScore write into item tooltips (compare: those of the worn items next to them)?
function SS.TooltipShows(compare)
	local s = SS.Settings()
	return s.tooltip and (s.tipENH or s.tipRAID or s.tipDUNGEON or s.tipRESTO) and (s.tipCompare or not compare)
end

-- res: from Score:Compare
function SS.FillTooltip(tip, link, res, detail, compare)
	local s = SS.Settings()
	-- items on the BiS list: the same number as there (whole item simmed, hit up to the cap) instead of the stat weights
	local raid, info = res.RAID, res.RAID and link and SS.Bis.Info(link)
	if info then
		local a, b = info.raid, info.dungeon
		raid = { dps = a.gain, dungeon = b.gain, rank = a.rank, dungeonRank = b.rank, effects = {}, listed = true, slots = {} }
		for slot, gain in pairs(a.slots) do raid.slots[slot] = { dps = gain, dungeon = b.slots[slot] } end
	end
	tip:AddLine(" ")
	if detail then
		if s.tipENH then AddDetail(tip, link, "ENH", res.ENH) end
		if raid and (s.tipRAID or s.tipDUNGEON) then AddRaidDetail(tip, raid) end
		if s.tipRESTO then AddDetail(tip, link, "RESTO", res.RESTO) end
	else
		AddCompact(tip, res, raid)
		-- on the bank alt: say whose gear this is measured against
		if res.target and not res.perSlot then
			local names = {}
			for _, l in ipairs(res.ENH.oldLinks) do names[#names + 1] = l:match("%[(.-)%]") end
			tip:AddLine(("%sfür %s: ersetzt %s|r"):format(GREY, res.target.name, #names > 0 and table.concat(names, " + ") or "leerer Slot"))
		end
		if s.tipHint and not compare then tip:AddLine(GREY .. "Shift: Details|r") end
	end
end

OnItemInner = function(tip)
	if not cleared[tip] then
		cleared[tip] = true
		tip:HookScript("OnTooltipCleared", function(t) t.__stormScore = nil end)
	end
	local compare = COMPARE[tip:GetName() or ""]
	if not SS.TooltipShows(compare) then return end
	local _, link = tip:GetItem()
	if not link then return end
	local detail = (SS.Settings().tipAlways or IsShiftKeyDown()) and not compare
	local key = link .. (detail and "+" or "")
	if tip.__stormScore == key then return end -- OnTooltipSetItem may fire twice
	local res = SS.Score:Compare(link)
	if not res then return end
	tip.__stormScore = key
	SS.FillTooltip(tip, link, res, detail, compare)
	tip:Show()
end

local hooked = {}
local function HookTip(tip)
	if not tip or hooked[tip] then return end
	hooked[tip] = true
	-- hooked even when TooltipDataProcessor exists: on 16001 it's unverified whether TDP fires; __stormScore dedups
	pcall(tip.HookScript, tip, "OnTooltipSetItem", OnItem)
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip) OnItem(tip) end)
end
for _, name in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
	HookTip(_G[name])
end

-- Shift toggles compact/detail: re-run the hovered frame's OnEnter to rebuild the tooltip
local f = CreateFrame("Frame")
f:RegisterEvent("MODIFIER_STATE_CHANGED")
f:SetScript("OnEvent", function(_, _, key)
	if key ~= "LSHIFT" and key ~= "RSHIFT" then return end
	if GameTooltip:IsShown() then
		local owner = GameTooltip:GetOwner()
		local onEnter = owner and owner.GetScript and owner:GetScript("OnEnter")
		if onEnter then onEnter(owner) end
	end
	if ItemRefTooltip:IsShown() then
		local _, link = ItemRefTooltip:GetItem()
		if link then ItemRefTooltip:SetHyperlink(link) end
	end
end)
