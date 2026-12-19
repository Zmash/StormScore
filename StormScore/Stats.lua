local SS = StormScore
local Stats = {}
SS.Stats = Stats

-- % crit per 1 point, levels 1-60 (copied from StatLogic VanillaLogic.lua, SHAMAN rows)
Stats.CritPerAgi = {
	0.1650, 0.1650, 0.1571, 0.1571, 0.1500, 0.1500, 0.1500, 0.1435, 0.1435, 0.1375,
	0.1375, 0.1320, 0.1320, 0.1269, 0.1222, 0.1179, 0.1179, 0.1138, 0.1138, 0.1065,
	0.1065, 0.1031, 0.1031, 0.1001, 0.0971, 0.0943, 0.0943, 0.0917, 0.0917, 0.0868, -- lvl 24: StatLogic has typo 0.0100, averaged 23/25
	0.0868, 0.0846, 0.0825, 0.0825, 0.0786, 0.0767, 0.0767, 0.0750, 0.0750, 0.0717,
	0.0702, 0.0702, 0.0688, 0.0673, 0.0660, 0.0647, 0.0635, 0.0623, 0.0623, 0.0600,
	0.0589, 0.0579, 0.0579, 0.0569, 0.0550, 0.0541, 0.0532, 0.0532, 0.0524, 0.0508,
}
Stats.SpellCritPerInt = {
	0.1286, 0.1227, 0.1174, 0.1174, 0.1125, 0.1080, 0.1038, 0.1000, 0.0964, 0.0964,
	0.0900, 0.0844, 0.0771, 0.0730, 0.0675, 0.0643, 0.0614, 0.0574, 0.0551, 0.0519,
	0.0500, 0.0482, 0.0458, 0.0443, 0.0422, 0.0409, 0.0397, 0.0380, 0.0370, 0.0355,
	0.0342, 0.0333, 0.0321, 0.0314, 0.0303, 0.0293, 0.0287, 0.0278, 0.0273, 0.0262,
	0.0257, 0.0252, 0.0245, 0.0239, 0.0233, 0.0227, 0.0223, 0.0218, 0.0213, 0.0208,
	0.0203, 0.0200, 0.0194, 0.0191, 0.0186, 0.0184, 0.0180, 0.0175, 0.0173, 0.0169,
}

local function lvl()
	local l = SS.Shares:Level()
	return math.max(1, math.min(60, l))
end

-- converter(n) -> text
local CONV = {
	Str = function(n) return ("= %+d Angriffskraft"):format(n * 2) end,
	Agi = function(n) return ("= %+.2f %% Krit"):format(n * Stats.CritPerAgi[lvl()]) end,
	Sta = function(n) return ("= %+d Leben"):format(n * 10) end,
	Int = function(n) return ("= %+d Mana, %+.2f %% Zauberkrit"):format(n * 15, n * Stats.SpellCritPerInt[lvl()]) end,
	Spi = function() return "" end,
}
local KEYS = {
	Str = "ITEM_MOD_STRENGTH_SHORT", Agi = "ITEM_MOD_AGILITY_SHORT", Sta = "ITEM_MOD_STAMINA_SHORT",
	Int = "ITEM_MOD_INTELLECT_SHORT", Spi = "ITEM_MOD_SPIRIT_SHORT",
}
local SHOW = { ENH = { "Str", "Agi", "Sta" }, RESTO = { "Int", "Spi", "Sta" } }

-- stats: optional table {ITEM_MOD_..=n} for tests; otherwise read from the link
function Stats:Breakdown(itemLink, spec, stats)
	local getStats = GetItemStats or (C_Item and C_Item.GetItemStats) -- 16001: only C_Item has it
	stats = stats or (getStats and itemLink and getStats(itemLink)) or {}
	local rows = {}
	for _, s in ipairs(SHOW[spec]) do
		local n = stats[KEYS[s]]
		if n and n ~= 0 then rows[#rows + 1] = { label = ("%+d %s"):format(n, s), value = CONV[s](n) } end
	end
	return rows
end
