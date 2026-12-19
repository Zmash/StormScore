local SS = StormScore
local T = function(name, fn) SS:RegisterTest(name, fn) end

local function near(a, b, eps) return math.abs(a - b) < (eps or 1e-6) end

-- Runs fn with a throwaway db and level, always restoring the real ones.
local function withDB(level, fn)
	local realDB, realLevel = SS.db, SS.Shares._level
	SS.db = { fights = { ENH = {}, RESTO = {} } }
	SS.Shares._level = level
	local ok, err = pcall(fn, SS.db)
	SS.db, SS.Shares._level = realDB, realLevel
	if not ok then error(err, 0) end
end

local function fights(n, dmg, heal)
	local list = {}
	for i = 1, n do list[i] = { dur = 60, damage = dmg or {}, heal = heal or {}, hits = {} } end
	return list
end

-- Runs fn with Score's game hooks stubbed; equipped = {slot=link}, values = {link=value}, locs = {link=equipLoc}
local function withScore(equipped, values, locs, fn, hits)
	local S = SS.Score
	local saved = { S._pawnValue, S._equipped, S._equipLoc, S._lines, S._itemID, S._isLoaded, S._raidHit }
	local isAlt = SS.Snapshot.IsAlt
	SS.Snapshot.IsAlt = function() return false end -- on the bank alt Compare would score Zmash's saved gear instead of the stubs
	S._pawnValue = function(link) return link and values[link] or nil end
	S._equipped = function(slot) return equipped[slot] end
	S._equipLoc = function(link) return locs[link] end
	S._lines = function() return {} end
	S._itemID = function() return nil end
	S._isLoaded = function(link) return link ~= "loading" end
	S._raidHit = function(link) return hits and hits[link] or 0 end
	S:ClearCache()
	local ok, err = pcall(fn, S)
	S._pawnValue, S._equipped, S._equipLoc, S._lines, S._itemID, S._isLoaded, S._raidHit = unpack(saved, 1, 7)
	SS.Snapshot.IsAlt = isAlt
	S:ClearCache()
	if not ok then error(err, 0) end
end

T("test_core_loaded", function() assert(SS.db and SS.db.fights.ENH) end)

-- Shares ---------------------------------------------------------------------
T("test_bracket", function()
	assert(SS.Bracket(1) == 0 and SS.Bracket(3) == 0)
	assert(SS.Bracket(34) == 11 and SS.Bracket(36) == 11 and SS.Bracket(37) == 12)
end)

T("test_median", function()
	assert(SS.Median({ 3, 1, 2 }) == 2)
	assert(SS.Median({ 1, 2, 3, 4 }) == 2.5)
	assert(SS.Median({}) == 0)
end)

T("test_fallback_chain", function()
	withDB(34, function(db)
		local s, src = SS.Shares:Get("ENH", "damage", "Stormstrike")
		assert(near(s, 0.139) and src == "Standardwerte", "defaults")
		db.fights.ENH[10] = fights(30, { Stormstrike = 20, Attack = 80 })
		s, src = SS.Shares:Get("ENH", "damage", "Stormstrike")
		assert(near(s, 0.20) and src == "vorheriger Bereich", "prev bracket")
		db.fights.ENH[11] = fights(30, { Stormstrike = 10, Attack = 90 })
		s, src = SS.Shares:Get("ENH", "damage", "Stormstrike")
		assert(near(s, 0.10) and src == "live", "live")
	end)
end)

T("test_resto_no_enh_heals", function()
	withDB(34, function(db)
		db.fights.ENH[11] = fights(30, { Attack = 100 }, { ["Healing Wave"] = 500 })
		local s = SS.Shares:Get("RESTO", "heal", "Healing Wave")
		assert(near(s, 0.65))
	end)
end)

T("test_fix_empty_creature_names", function()
	withDB(34, function(db)
		db.fights.ENH[11] = fights(1, { ["Stormstrike ()"] = 30, ["Attack (Searing Totem)"] = 5, ["Attack (Searing Totem III)"] = 2, ["Magma Totem (Magma Totem II)"] = 4 })
		SS.Shares:FixEmptyCreatureNames()
		local d = db.fights.ENH[11][1].damage
		assert(d.Stormstrike == 30 and d["Stormstrike ()"] == nil and d["Searing Totem"] == 7 and d["Magma Totem"] == 4)
	end)
end)

-- Effects ----------------------------------------------------------------------
local function parse1(line)
	local r = SS.Effects:Parse({ line })
	assert(#r == 1, "expected 1 effect, got " .. #r)
	return r[1]
end

T("test_parse_ability", function()
	local e = parse1("Equip: Increases the damage dealt by your Stormstrike ability by 10%.")
	assert(e.kind == "ability" and e.spell == "Stormstrike" and e.pct == 10)
end)

T("test_parse_healflat", function()
	local e = parse1("Equip: Increases healing done by Lesser Healing Wave by up to 80.")
	assert(e.kind == "healflat" and e.spell == "Lesser Healing Wave" and e.flat == 80)
end)

T("test_parse_proc_range", function()
	local e = parse1("Chance on hit: Deal an additional 74 to 137 Frost damage and slow movement speed by 50% for 5 sec.")
	assert(e.kind == "proc" and near(e.dmg, 105.5) and e.ppm == 1)
end)

T("test_parse_proc_dot", function()
	local e = parse1("Chance on hit: Poisons target for 7 Nature damage every 1 sec for 15 sec.")
	assert(e.kind == "proc" and near(e.dmg, 105))
end)

T("test_parse_unrated", function()
	local e = parse1("Chance on hit: Increases run speed by 35% for 10 sec.")
	assert(e.kind == "unrated")
end)

T("test_value_ss", function()
	withDB(34, function()
		local e = { kind = "ability", spell = "Stormstrike", pct = 10 }
		assert(near(SS.Effects:Value(e, "ENH"), 0.0139))
		assert(SS.Effects:Value(e, "RESTO") == nil)
	end)
end)

-- Score --------------------------------------------------------------------------
T("test_baseline_2h_vs_mh_oh", function()
	withDB(34, function()
		withScore({ [16] = "mh", [17] = "oh" }, { mh = 40, oh = 20, new2h = 90 },
			{ mh = "INVTYPE_WEAPON", oh = "INVTYPE_SHIELD", new2h = "INVTYPE_2HWEAPON" }, function(S)
				local r = S:CompareSpec("new2h", "ENH")
				assert(near(r.statPct, 0.5), "statPct " .. tostring(r.statPct))
			end)
	end)
end)

T("test_equipped_item_zero", function()
	withDB(34, function()
		withScore({ [1] = "helm", [5] = "chest" }, { helm = 25, chest = 40 },
			{ helm = "INVTYPE_HEAD", chest = "INVTYPE_CHEST" }, function(S)
				local r = S:Compare("helm")
				assert(r and r.ENH.totalPct == 0 and r.RESTO.totalPct == 0)
			end)
	end)
end)

T("test_known_value_same_pct", function()
	withDB(34, function()
		withScore({ [1] = "helm", [5] = "chest" }, { helm = 25, chest = 40, newhelm = 35 },
			{ helm = "INVTYPE_HEAD", chest = "INVTYPE_CHEST", newhelm = "INVTYPE_HEAD" }, function(S)
				local full = S:CompareSpec("newhelm", "ENH")
				local fast = S:CompareSpec("newhelm", "ENH", nil, nil, { v = full.score, e = full.newEff })
				assert(near(full.totalPct, fast.totalPct) and fast.oldLinks[1] == "helm", "cached value gives the same %")
			end)
	end)
end)

T("test_worn_item_loading", function()
	withDB(34, function()
		withScore({ [1] = "loading", [5] = "chest" }, { chest = 40, newhelm = 35 },
			{ loading = "INVTYPE_HEAD", chest = "INVTYPE_CHEST", newhelm = "INVTYPE_HEAD" }, function(S)
				assert(S:CompareSpec("newhelm", "ENH") == nil, "no compare against a worn item that is still loading")
			end)
	end)
end)

T("test_stat_fix_hp5", function()
	local getData, getValue, fix = PawnGetItemData, PawnGetSingleValueFromItem, SS.Score._statFix
	PawnGetItemData = function() return { Stats = { Hp5 = 29 } } end
	PawnGetSingleValueFromItem = function() return 29 end -- Pawn: Hp5 weighs 1
	SS.Score._statFix = { scaleX = { Hp5 = -0.9 } }
	local ok, err = pcall(function()
		assert(near(SS.Score._pawnValue("item:1", "scaleX"), 2.9, 1e-9), "29 Hp5 worth 2.9 after the fix")
		assert(SS.Score._pawnValue("item:1", "scaleY") == 29, "other scales untouched")
	end)
	PawnGetItemData, PawnGetSingleValueFromItem, SS.Score._statFix = getData, getValue, fix
	if not ok then error(err, 0) end
end)

T("test_zero_total", function()
	withDB(34, function()
		withScore({}, { helm = 0 }, { helm = "INVTYPE_HEAD" }, function(S)
			assert(S:Compare("helm") == nil)
		end)
	end)
end)

T("test_ring_weaker", function()
	withDB(34, function()
		withScore({ [11] = "r1", [12] = "r2" }, { r1 = 30, r2 = 50, r3 = 45 },
			{ r1 = "INVTYPE_FINGER", r2 = "INVTYPE_FINGER", r3 = "INVTYPE_FINGER" }, function(S)
				local slots = S:Baseline("r3", SS.SCALES.ENH)
				assert(#slots == 1 and slots[1] == 11)
			end)
	end)
end)

T("test_ring_equipped_self_zero", function()
	withDB(34, function()
		withScore({ [11] = "r1", [12] = "r2", [1] = "helm" }, { r1 = 30, r2 = 50, helm = 20 },
			{ r1 = "INVTYPE_FINGER", r2 = "INVTYPE_FINGER", helm = "INVTYPE_HEAD" }, function(S)
				local r = S:Compare("r2")
				assert(r and r.ENH.totalPct == 0, "stronger equipped ring must compare with itself")
			end)
	end)
end)

T("test_ring_per_slot", function()
	withDB(34, function()
		withScore({ [11] = "r1", [12] = "r2", [1] = "helm" }, { r1 = 30, r2 = 50, r3 = 45, helm = 20 },
			{ r1 = "INVTYPE_FINGER", r2 = "INVTYPE_FINGER", r3 = "INVTYPE_FINGER", helm = "INVTYPE_HEAD" }, function(S)
				local r = S:Compare("r3")
				local p = r and r.perSlot
				assert(p and #p == 2 and p[1].link == "r1" and p[2].link == "r2", "two rows")
				assert(near(p[1].ENH.statPct, 15 / 100) and near(p[2].ENH.statPct, -5 / 100), "vs each ring")
				assert(S:Compare("r2").perSlot == nil, "worn ring: no rows")
			end)
	end)
end)

T("test_upgrade_level_rounding", function()
	assert(SS.UpgradeLevel(0.0096) == 1, "shown as +1.0% -> one arrow")
end)

T("test_parse_generic_healing_ignored", function()
	assert(#SS.Effects:Parse({ "Equip: Increases healing done by spells and effects by up to 22." }) == 0)
	assert(#SS.Effects:Parse({ "Equip: Increases healing done by up to 22 and damage done by up to 8 for all magical spells and effects." }) == 0)
end)

T("test_set_bonus_ignored", function()
	assert(#SS.Effects:Parse({ "(3) Set: Increases the damage dealt by your Stormstrike ability by 5%." }) == 0)
end)

T("test_upgrade_level", function()
	assert(SS.UpgradeLevel(0.009) == 0 and SS.UpgradeLevel(-0.05) == 0)
	assert(SS.UpgradeLevel(0.01) == 1 and SS.UpgradeLevel(0.019) == 1)
	assert(SS.UpgradeLevel(0.02) == 2 and SS.UpgradeLevel(0.03) == 3 and SS.UpgradeLevel(0.12) == 3)
end)

-- Stats --------------------------------------------------------------------------
T("test_str_ap", function()
	local rows = SS.Stats:Breakdown(nil, "ENH", { ITEM_MOD_STRENGTH_SHORT = 16 })
	assert(rows[1].label == "+16 Str" and rows[1].value == "= +32 Angriffskraft")
end)

T("test_critperagi_lvl24", function()
	local c = SS.Stats.CritPerAgi
	assert(c[24] < c[23] and c[24] > c[25])
end)

-- Snapshot / context (AH upgrades) ---------------------------------------------------
T("test_snapshot_none", function()
	local real = StormScoreAccount
	StormScoreAccount = { snapshots = {}, settings = real.settings }
	local ok, snap = pcall(function() return (SS.Snapshot:Target()) end)
	StormScoreAccount = real
	assert(ok, tostring(snap))
	assert(snap == nil or UnitClassBase("player") == SS.CLASS_NAME, "no saved shaman must give nil")
end)

T("test_context_restores_on_error", function()
	local eq, lvl, spec = SS.Score._equipped, SS.Shares._level, SS.Shares.CurrentSpec
	local ok = pcall(SS.Snapshot.Run, SS.Snapshot, { equipped = {}, level = 7, spec = "RESTO", fights = { ENH = {}, RESTO = {} } }, function()
		assert(SS.Shares:Level() == 7 and SS.Shares:CurrentSpec() == "RESTO")
		error("boom")
	end)
	assert(not ok, "error must be re-raised")
	assert(SS.Score._equipped == eq and SS.Shares._level == lvl and SS.Shares.CurrentSpec == spec, "hooks restored")
end)

-- Market ---------------------------------------------------------------------------------
T("test_price_rule", function()
	local s = { goldAt1 = 10000, cap = 150000 }
	assert(math.abs(SS.Market.Allowed(0.03, s) - 51962) < 2)
	assert(SS.Market.Allowed(0.10, s) == 150000)
end)

T("test_gear_key", function()
	local a = { name = "Zmash", level = 50, spec = "ENH", equipped = { [1] = "item:10:0:0:0:0:0:0:111:50:0:0" } }
	local b = { name = "Zmash", level = 50, spec = "ENH", equipped = { [1] = "item:10:0:0:0:0:0:0:222:51:0:0" } }
	assert(SS.Market.GearKey(a) == SS.Market.GearKey(b), "seller/link-level fields don't matter")
	b.equipped[1] = "item:11"
	assert(SS.Market.GearKey(a) ~= SS.Market.GearKey(b), "other gear gives another result key")
	b.equipped[1], b.level = a.equipped[1], 51
	assert(SS.Market.GearKey(a) ~= SS.Market.GearKey(b), "level-up gives another result key")
end)

T("test_cache_key_db_vs_live", function()
	local K = SS.Market.CacheKey
	assert(K("item:15214::::::::::::1:12725") == K("item:15214::::::::51:1489::11:1:12725::"), "suffix item: DB and live link match")
	assert(K("item:8006") == K("item:8006::::::::51:1489::11:::::::"), "plain item: DB and live link match")
	assert(K("item:15214::::::::::::1:12725") ~= K("item:15214::::::::::::1:12726"), "other suffix, other key")
	assert(K("item:274638::::::::51:1489::1::1:28:5255") ~= K("item:274638::::::::51:1489::1::1:28:5256"), "modifiers count")
	assert(K("item:1::::::5") ~= K("item:1::::::6"), "gems/suffix keep items apart")
	assert(K("item:10504::::::::51:1489::11:1:12737::") == K("item:10504::::::::51:1489::2:1:12737::"), "two sellers, other context: one row")
end)

T("test_link_from_dbkey", function()
	assert(SS.Market.LinkFromDBKey("8006") == "item:8006")
	assert(SS.Market.LinkFromDBKey("gr:15214:10", { [10] = 12725 }) == "item:15214::::::::::::1:12725")
	assert(SS.Market.LinkFromDBKey("gr:15214:99", { [10] = 12725 }) == nil, "unknown suffix is skipped")
	assert(SS.Market.LinkFromDBKey("p:123") == nil)
end)

T("test_usable", function()
	local ctx = { level = 50, levelAhead = true, twoHand = true }
	local U = SS.Market.Usable
	assert(U({ classID = 4, subclassID = 3, equipLoc = "INVTYPE_HAND", reqLevel = 51 }, ctx), "mail, one level ahead")
	assert(not U({ classID = 4, subclassID = 4, equipLoc = "INVTYPE_HAND", reqLevel = 40 }, ctx), "plate")
	assert(not U({ classID = 4, subclassID = 2, equipLoc = "INVTYPE_HAND", reqLevel = 52 }, ctx), "too high")
	assert(not U({ classID = 4, subclassID = 6, equipLoc = "INVTYPE_SHIELD", reqLevel = 40 }, ctx), "shield in 2H layout")
	assert(not U({ classID = 2, subclassID = 7, equipLoc = "INVTYPE_2HWEAPON", reqLevel = 40 }, ctx), "sword")
	assert(U({ classID = 2, subclassID = 1, equipLoc = "INVTYPE_2HWEAPON", reqLevel = 48 }, ctx), "2H axe")
	assert(not U({ classID = 4, subclassID = 3, equipLoc = "INVTYPE_CHEST", reqLevel = 30 }, { level = 35, twoHand = true }), "mail below 40")
	local low = { level = 50, levelBelow = 10, twoHand = true }
	assert(not U({ classID = 4, subclassID = 2, equipLoc = "INVTYPE_HAND", reqLevel = 39 }, low), "more than 10 levels below")
	assert(U({ classID = 4, subclassID = 2, equipLoc = "INVTYPE_HAND", reqLevel = 40 }, low), "exactly 10 below still counts")
end)

T("test_pick_dedup", function()
	local g = SS.Market.Pick({
		{ link = "a", price = 500, count = 1, pct = .05, group = "Hände" },
		{ link = "a", price = 300, count = 1, pct = .05, group = "Hände" },
		{ link = "b", price = 100, count = 1, pct = .03, group = "Hände" },
		{ link = "c", price = 100, count = 1, pct = .02, group = "Hände" },
		{ link = "d", price = 900, count = 1, pct = .08, group = "Zweihand" },
	}, 2)
	assert(g[1].group == "Zweihand" and #g[2].rows == 2)
	assert(g[2].rows[1].link == "a" and g[2].rows[1].price == 300 and g[2].rows[1].count == 2)
end)

T("test_item_key_same_item", function()
	local a = "|cff0070dd|Hitem:12345::::::::50:7:::::::|h[Axe]|h|r"
	local b = "|cff0070dd|Hitem:12345:::::::998877:50:7:::::::|h[Axe]|h|r"
	assert(SS.Market.ItemKey(a) == SS.Market.ItemKey(b), "uniqueID must not split one item")
	assert(SS.Market.ItemKey("item:1::::::5") ~= SS.Market.ItemKey("item:1::::::6"), "suffix keeps items apart")
end)

T("test_market_no_auctionator", function()
	local real = Auctionator
	Auctionator = nil
	local ok, src = pcall(SS.Market.DBSource, SS.Market)
	Auctionator = real
	assert(ok and src == nil)
end)

-- Raid -----------------------------------------------------------------------------------
local function withSim(sim, raid, fn)
	local realSim, realRaid = ConsumatesSim, SS.Settings().raid
	ConsumatesSim, SS.Settings().raid = sim, raid
	local ok, err = pcall(fn)
	ConsumatesSim, SS.Settings().raid = realSim, realRaid
	if not ok then error(err, 0) end
end

T("test_raid_weights_source", function()
	withSim(nil, true, function() assert(SS.Raid.Weights() == SS.CLASS.raid, "built in without a companion") end)
	local old, new = { at = 1, weights = { dps = 1 } }, { at = 2, weights = { dps = 2 } }
	withSim({ ["A|ENHANCEMENT"] = old, ["B|ENHANCEMENT"] = new, ["C|ROGUE"] = { at = 3, weights = { dps = 3 } }, ["D|ENHANCEMENT"] = { at = 4 } }, true, function()
		local w, at = SS.Raid.Weights()
		assert(w.dps == 2 and at == 2, "newest Enhancement sim that has weights")
	end)
end)

T("test_raid_value", function()
	withSim({ ["A|ENHANCEMENT"] = { at = 1, weights = { dps = 500, Strength = 0.3, Intellect = 0.5, HitRating = 10, MeleeDps = 2 } } }, true, function()
		local V = SS.Raid.Value
		assert(near(V({ Strength = 10, Intellect = 10, Stamina = 50 }), 8))
		assert(near(V({ HitRating = 1 }), 10) and near(V({ HitRating = 1, SpellHitRating = 1 }), 10) and near(V({ SpellHitRating = 1 }), 10), "one hit for everything")
		assert(near(V({ MeleeDps = 50, MeleeSpeed = 3.5, TwoHandDps = 50, Dps = 50, Speed = 3.5 }), 100 + 3.5 * 8.2 * 2), "weapon damage counts once")
	end)
end)

T("test_raid_hit_cap", function()
	local gearFn = SS.Bis.Gear
	local ok, err = pcall(withDB, 34, function()
		withScore({ [6] = "belt" }, { belt = 10, newbelt = 10 }, { belt = "INVTYPE_WAIST", newbelt = "INVTYPE_WAIST" }, function(S)
			local function dps(hit, talent)
				SS.Bis.Gear = function() return { hit = hit, talent = talent } end
				return S:CompareSpec("newbelt", "RAID").dps
			end
			assert(near(dps(8, 0), 0), "at the cap +2 % hit adds nothing")
			assert(near(dps(6, 0), 2 * SS.BIS.hitDps), "below the cap in full")
			assert(near(dps(7, 0), SS.BIS.hitDps), "only up to the cap")
			assert(near(dps(8, 5), 2 * SS.BIS.respecDps), "over the cap from talents: freed points")
		end, { newbelt = 2 })
	end)
	SS.Bis.Gear = gearFn
	if not ok then error(err, 0) end
end)

T("test_raid_compare_in_dps", function()
	withDB(34, function()
		withScore({ [1] = "helm", [5] = "chest" }, { helm = 25, chest = 75, newhelm = 35 },
			{ helm = "INVTYPE_HEAD", chest = "INVTYPE_CHEST", newhelm = "INVTYPE_HEAD" }, function(S)
				S._lines = function(source) return source == "newhelm" and { "Chance on hit: Blasts a target for 60 Fire damage." } or {} end
				local r = S:Compare("newhelm").RAID
				assert(near(r.dps, 11) and near(r.totalPct, 0.11), "10 from stats, 1 from the proc: " .. r.dps)
				local fast = S:CompareSpec("newhelm", "RAID", nil, nil, { v = r.score, e = r.newEff })
				assert(near(fast.dps, r.dps) and near(fast.totalPct, r.totalPct), "cached value gives the same")
			end)
	end)
end)

T("test_raid_switch", function()
	withSim(nil, true, function() assert(SS.Raid.Spec("ENH") == "RAID" and SS.Raid.Spec("RESTO") == "RESTO") end)
	withSim(nil, false, function() assert(SS.Raid.Spec("ENH") == "ENH") end)
end)

-- Report and display settings -------------------------------------------------
T("test_summary", function()
	withDB(34, function(db)
		db.fights.ENH[11] = fights(30, { Stormstrike = 10, Attack = 90 })
		table.insert(db.fights.ENH[11], { dur = 60, damage = { Attack = 100, ["Fire Nova"] = 100 }, heal = {} })
		local sum = SS.Shares:Summary("ENH")
		assert(sum.fights == 31 and sum.collected == 31 and sum.levels == "34–36" and near(sum.perSecond, 100 / 60), "head")
		assert(sum.rows[1].name == "Attack" and near(sum.rows[1].share, 2800 / 3200), "biggest first")
		assert(sum.rows[2].name == "Stormstrike" and near(sum.rows[2].share, 300 / 3200) and near(sum.rows[2].median, 0.1), "share and median")
		assert(sum.rows[3].name == "Fire Nova" and sum.rows[3].fights == 1 and sum.rows[3].median == 0, "rare spells stay visible")
		local none = SS.Shares:Summary("RESTO")
		assert(none.fights == nil and none.rows[1].name == "Healing Wave" and near(none.rows[1].share, 0.65), "defaults")
	end)
end)

T("test_arrow_switch", function()
	withScore({ [6] = "old" }, { old = 10, new = 20 }, { old = "INVTYPE_WAIST", new = "INVTYPE_WAIST" }, function()
		local s = SS.Settings()
		local enh = s.arrowENH
		s.arrowENH = false
		local ok, levels = pcall(SS.Chevrons.LevelsFor, SS.Chevrons, "new")
		s.arrowENH = enh
		assert(ok and levels.ENH == 0 and levels.RESTO == 3, tostring(levels))
	end)
end)

SS:RegisterTest("BiS: Gewinn zählt Treffer nur bis zum Deckel", function()
	local B = SS.BIS
	local slot = { key = "waist", slots = { 6 } }
	local gear = { hit = B.hitCap - 0.5, [6] = { dps = 10, hit = 0, simmed = true } }
	local function near(a, b) assert(math.abs(a - b) < 0.001, a .. " statt " .. b) end
	near(SS.Bis.Gain(gear, slot, { id = 1, dps = 12, hit = 1 }), 2 + 0.5 * B.hitDps)
	gear[6].hit = 0.5
	near(SS.Bis.Gain(gear, slot, { id = 1, dps = 12 }), 2 - 0.5 * B.hitDps)
	-- 5 % from talents and capped: 1 % more from an item frees a talent point
	local capped = { hit = B.hitCap, talent = 5, [6] = { dps = 10, hit = 0, simmed = true } }
	near(SS.Bis.Gain(capped, slot, { id = 1, dps = 10, hit = 1 }), SS.BIS.respecDps)
	near(SS.Bis.Gain(capped, slot, { id = 1, dps = 10, hit = 9 }), 5 * SS.BIS.respecDps)
	-- two rings: the weaker one goes
	local rings = { hit = 0, [11] = { id = 7, dps = 9, hit = 0, simmed = true }, [12] = { id = 8, dps = 2, hit = 0, simmed = true } }
	local ring = { key = "finger", slots = { 11, 12 } }
	near(SS.Bis.Gain(rings, ring, { id = 1, dps = 12 }), 10)
	local gain, worn = SS.Bis.Gain(rings, ring, { id = 7, dps = 9 })
	assert(gain == 0 and worn)
end)

SS:RegisterTest("BiS: Verzauberung gegen die angelegte", function()
	local slot = { slot = 5, { id = 10, dps = 6 }, { id = 11, dps = 2 }, other = { [12] = 3 } }
	local function gains(link) local r = SS.Bis.EnchantRows({ [5] = { link = link } }, slot) return r[1].gain, r[2].gain, r[2].worn end
	local a, b, worn = gains("item:1:11:0")
	assert(a == 4 and b == 0 and worn)
	a, b, worn = gains("item:1:12:0")
	assert(a == 3 and b == -1 and not worn)
	for _, link in ipairs({ "item:1::0", "item:1:99:0", "item:1" }) do assert(gains(link) == 6, link) end
	assert(gains(nil) == 6)
	for _, list in ipairs({ SS.BIS.enchants, SS.BIS.enchantsDungeon }) do for _, s in ipairs(list) do
		for i, e in ipairs(s) do
			assert(SS.Bis.SOURCES[e.source] and #e.mats > 0 and e.what ~= "Proc" and (i == 1 or e.dps <= s[i - 1].dps), s.key .. " " .. e.name)
		end
	end end
end)

SS:RegisterTest("BiS: Daten vollständig", function()
	local cats, seen = {}, {}
	for _, c in ipairs(SS.Bis.CATS) do cats[c[1]] = true end
	for _, slot in ipairs(SS.BIS.slots) do
		assert(#slot > 0, slot.name)
		for _, item in ipairs(slot) do
			assert(cats[item.cat] and item.from ~= "" and item.dps and item.name, item.id)
			assert((item.cat == "dungeon") == (SS.BIS.dungeons[item.dungeon or ""] ~= nil), item.id)
			assert(not seen[item.id], "doppelt: " .. item.id)
			seen[item.id] = true
		end
	end
end)
