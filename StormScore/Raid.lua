local SS = StormScore
-- "RAID": Enhancement at level 60 in a raid. Items are worth what WoWSims says their stats add, in DPS.
-- The weights are simmed with the worn gear by the Consumates Companion (ConsumatesSim); SS.CLASS.raid is the fallback.
local Raid = {}
SS.Raid = Raid
Raid.LEVEL = 60

-- weights by Pawn stat name, and when they were simmed (nil: built in)
function Raid.Weights()
	local best
	-- shortcut: the newest Enhancement sim wins, whoever it is for; match the name once a second shaman uses this
	for key, sim in pairs(type(ConsumatesSim) == "table" and ConsumatesSim or {}) do
		if key:match("|ENHANCEMENT$") and sim.weights and (not best or (sim.at or 0) > (best.at or 0)) then best = sim end
	end
	if best then return best.weights, best.at or 0 end
	return SS.CLASS.raid
end

-- Slow weapons hit harder per Stormstrike: a second of weapon speed is worth about 8.2 weapon DPS (14 two-handers simmed, 1.0.63)
local SPEED_PER_DPS = 8.2

function Raid.Value(stats)
	local w, v = Raid.Weights(), 0
	for stat, n in pairs(stats) do
		if type(n) == "number" and stat ~= "dps" then v = v + n * (w[stat] or 0) end
	end
	-- Forever's hit and crit count for spells and attacks alike; items that name both carry both stats
	v = v + math.max((stats.SpellHitRating or 0) - (stats.HitRating or 0), 0) * (w.HitRating or 0)
	v = v + math.max((stats.SpellCritRating or 0) - (stats.CritRating or 0), 0) * (w.CritRating or 0)
	return v + (stats.MeleeSpeed or 0) * SPEED_PER_DPS * (w.MeleeDps or 0)
end

-- Hit of an item in %: Forever's hit counts for spells and attacks alike, an item that names both carries one
function Raid.Hit(stats) return math.max(stats.HitRating or 0, stats.SpellHitRating or 0) end
-- Value without the hit: hit depends on the cap and is added by Bis.HitValue
function Raid.ValueNoHit(stats) return Raid.Value(stats) - Raid.Hit(stats) * (Raid.Weights().HitRating or 0) end

-- where the weights come from, in words
function Raid.BasisText(at)
	return at and "Basis: Sim deines Gears vom " .. date("%d.%m. %H:%M", at) or "Basis: eingebaute Sim-Werte (15.12.)"
end

-- changes whenever the weights do
function Raid.Fingerprint()
	local w, keys = Raid.Weights(), {}
	for stat, n in pairs(w) do keys[#keys + 1] = stat .. n end
	table.sort(keys)
	return table.concat(keys, ",")
end

-- the spec arrows and the auction house go by: raid instead of leveling, if switched on
function Raid.Spec(spec) return spec == "ENH" and SS.Settings().raid and "RAID" or spec end
function Raid.DPS(x) return ("%+.1f DPS"):format(x) end
