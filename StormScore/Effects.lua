local SS = StormScore
local Effects = {}
SS.Effects = Effects

-- Items whose effect text doesn't fit the patterns (or must be pinned exactly)
Effects.Overrides = {
	[280604] = { { kind = "ability", spell = "Stormstrike", pct = 10 } }, -- Rage of the Storm
}

local function proc(dmg) return { kind = "proc", dmg = dmg, ppm = 1 } end

-- Order matters: first match per line wins.
local PATTERNS = {
	{ "Increases the damage dealt by your (.-) ability by (%d+)%%", function(s, p) return { kind = "ability", spell = s, pct = tonumber(p) } end },
	{ "Increases the healing done by your (.-) by (%d+)%%", function(s, p) return { kind = "heal", spell = s, pct = tonumber(p) } end },
	-- only named heal spells; generic "+healing" lines are Pawn's job
	{ "Increases healing done by (.-) by up to (%d+)", function(s, n)
		if SS.Shares.DEFAULTS.heal[s] then return { kind = "healflat", spell = s, flat = tonumber(n) } end
	end },
	-- unverified: German client wording is a best guess
	{ "Erhöht den von Eurer Fähigkeit (.-) verursachten Schaden um (%d+)%%", function(s, p) return { kind = "ability", spell = s, pct = tonumber(p) } end },
	{ "Chance on hit: .-(%d+) %a+ damage every (%d+) sec for (%d+) sec", function(t, e, d) return proc(tonumber(t) * tonumber(d) / tonumber(e)) end },
	{ "Chance on hit: .-(%d+) to (%d+) .-damage", function(a, b) return proc((tonumber(a) + tonumber(b)) / 2) end },
	{ "Chance on hit: .-for (%d+) %a+ damage", function(n) return proc(tonumber(n)) end },
	{ "Chance on hit: .-dealing (%d+) %a+ damage", function(n) return proc(tonumber(n)) end },
	{ "Chance on hit: Steals (%d+) to (%d+) life", function(a, b) return proc((tonumber(a) + tonumber(b)) / 2) end },
	{ "(Chance on hit: .+)", function(t) return { kind = "unrated", text = t } end },
}

function Effects:Parse(lines, itemID)
	if itemID and self.Overrides[itemID] then return self.Overrides[itemID] end
	local out = {}
	for _, line in ipairs(lines or {}) do
		-- shortcut: set bonuses are skipped entirely (active or not); upgrade: read the line colour if set gear matters
		if not line:match("^%(%d+%) Set") then
			for _, p in ipairs(PATTERNS) do
				local caps = { line:match(p[1]) }
				if caps[1] then
					local e = p[2](unpack(caps))
					if e then out[#out + 1] = e end
					break
				end
			end
		end
	end
	return out
end

-- Returns this effect's share of total damage/healing for the spec, or nil if it doesn't apply / no data.
function Effects:Value(e, spec)
	local Shares = SS.Shares
	-- RAID in DPS: abilities by their share of the simmed DPS, procs by their own damage
	if spec == "RAID" then
		if e.kind == "ability" then return e.pct / 100 * (Shares:Get("ENH", "damage", e.spell)) * SS.Raid.Weights().dps end
		return e.kind == "proc" and e.dmg * e.ppm / 60 or nil
	end
	if e.kind == "ability" and spec == "ENH" then
		return e.pct / 100 * (Shares:Get(spec, "damage", e.spell))
	elseif e.kind == "heal" and spec == "RESTO" then
		return e.pct / 100 * (Shares:Get(spec, "heal", e.spell))
	elseif e.kind == "healflat" and spec == "RESTO" then
		local avg = Shares:GetAvgHit(spec, "heal", e.spell)
		if not avg or avg <= 0 then return nil end
		return e.flat / avg * (Shares:Get(spec, "heal", e.spell))
	elseif e.kind == "proc" and spec == "ENH" then
		local dps = Shares:GetDPS(spec)
		if not dps or dps <= 0 then return nil end
		return e.dmg * e.ppm / 60 / dps
	end
	return nil
end

-- Does the effect concern this spec at all (to decide "keine Daten" vs. hidden)?
function Effects:AppliesTo(e, spec)
	if e.kind == "ability" or e.kind == "proc" then return spec ~= "RESTO" end
	if e.kind == "heal" or e.kind == "healflat" then return spec == "RESTO" end
	return spec ~= "RESTO" -- unrated procs are weapon effects
end

function Effects:Label(e)
	if e.kind == "ability" or e.kind == "heal" then return ("%s +%d %%"):format(e.spell, e.pct) end
	if e.kind == "healflat" then return ("%s +%d"):format(e.spell, e.flat) end
	if e.kind == "proc" then return ("Proc ~%d Schaden (grobe Schätzung)"):format(e.dmg) end
	return e.text
end
