local SS = StormScore
local Shares = {}
SS.Shares = Shares

local MAX_FIGHTS, MIN_FIGHTS, MIN_DURATION = 200, 30, 3 -- most leveling fights are under 10 s

Shares.DEFAULTS = SS.CLASS.defaults

function SS.Bracket(level)
	return math.floor((level - 1) / 3)
end

function SS.Median(list)
	local n = #list
	if n == 0 then return 0 end
	local t = {}
	for i = 1, n do t[i] = list[i] end
	table.sort(t)
	if n % 2 == 1 then return t[(n + 1) / 2] end
	return (t[n / 2] + t[n / 2 + 1]) / 2
end

local function BracketText(b)
	return ("%d–%d"):format(b * 3 + 1, b * 3 + 3)
end

function Shares:Level()
	return self._level or UnitLevel("player")
end

-- Forever has no specializations (GetSpecialization answers nil): the talent tree with the most points counts,
-- 3 is Restoration. While talents are not readable, as at login, the last answer stays; without EllesmereUI it is ENH.
function Shares:CurrentSpec()
	local read = EllesmereUI and EllesmereUI.ForeverSpecGroupTalents
	local build = read and read(C_SpecializationInfo.GetActiveSpecGroup() or 1)
	if build and build.lead then self._spec = build.lead == 3 and "RESTO" or "ENH" end
	return self._spec or "ENH"
end

-- Picks the fight list to use: current bracket, the one below, or none (defaults)
function Shares:Pick(spec)
	local b = SS.Bracket(self:Level())
	local bySpec = SS.db.fights[spec == "RAID" and "ENH" or spec] or {}
	local cur = bySpec[b]
	if cur and #cur >= MIN_FIGHTS then return cur, "live", b end
	local prev = bySpec[b - 1]
	if prev and #prev >= MIN_FIGHTS then return prev, "vorheriger Bereich", b - 1 end
	return nil, "Standardwerte", b
end

function Shares:Get(spec, kind, name)
	local list, source, b = self:Pick(spec)
	if not list then
		return self.DEFAULTS[kind][name] or 0, source, 0, BracketText(b)
	end
	local shares = {}
	for i, fight in ipairs(list) do
		local total = 0
		for _, amt in pairs(fight[kind] or {}) do total = total + amt end
		shares[i] = total > 0 and ((fight[kind][name] or 0) / total) or 0
	end
	return SS.Median(shares), source, #list, BracketText(b)
end

function Shares:GetDPS(spec)
	local list = self:Pick(spec)
	if not list then return nil end
	local dps = {}
	for i, fight in ipairs(list) do
		local total = 0
		for _, amt in pairs(fight.damage or {}) do total = total + amt end
		dps[i] = total / fight.dur
	end
	return SS.Median(dps)
end

function Shares:GetAvgHit(spec, kind, spell)
	local list = self:Pick(spec)
	if not list then return nil end
	local avgs = {}
	for _, fight in ipairs(list) do
		local hits = fight.hits and fight.hits[spell]
		local amt = fight[kind] and fight[kind][spell]
		if hits and hits > 0 and amt then avgs[#avgs + 1] = amt / hits end
	end
	if #avgs == 0 then return nil end
	return SS.Median(avgs)
end

function Shares:Store(spec, level, fight)
	local bySpec = SS.db.fights[spec]
	local b = SS.Bracket(level)
	bySpec[b] = bySpec[b] or {}
	local list = bySpec[b]
	list[#list + 1] = fight
	while #list > MAX_FIGHTS do table.remove(list, 1) end
end

-- What the damage (healing) of the picked fights is made of: share of everything done, and the median per fight the scoring uses
function Shares:Summary(spec)
	local list, _, b = self:Pick(spec)
	local kind, current = spec == "RESTO" and "heal" or "damage", SS.Bracket(self:Level())
	local amounts, seen, perSecond, all = {}, {}, {}, 0
	for i, fight in ipairs(list or {}) do
		local total = 0
		for name, amt in pairs(fight[kind] or {}) do
			amounts[name], seen[name] = (amounts[name] or 0) + amt, (seen[name] or 0) + 1
			total = total + amt
		end
		perSecond[i], all = total / fight.dur, all + total
	end
	if not list then
		amounts = self.DEFAULTS[kind]
		for _, share in pairs(amounts) do all = all + share end
	end
	local rows = {}
	for name, amt in pairs(amounts) do
		rows[#rows + 1] = { name = name, share = amt / all, fights = seen[name], median = list and (self:Get(spec, kind, name)) }
	end
	table.sort(rows, function(x, y) if x.share ~= y.share then return x.share > y.share end return x.name < y.name end)
	return { spec = spec, rows = rows, fights = list and #list, levels = BracketText(b), perSecond = SS.Median(perSecond),
		currentLevels = BracketText(current), collected = #((SS.db.fights[spec] or {})[current] or {}), needed = MIN_FIGHTS }
end

-- Live tracking -------------------------------------------------------------
-- 16001 forbids COMBAT_LOG_EVENT_UNFILTERED for add-ons, so after each fight we read the
-- finished session from Blizzard's damage meter (values are secret only during combat).
local function secret(v) return issecretvalue and issecretvalue(v) end

-- "Attack (Searing Totem III)" and "Magma Totem (Magma Totem II)" count as the totem, whatever its rank
local function CleanName(name)
	name = name:gsub(" %(%)$", "")
	local totem = name:match("%((.- Totem) ?[IVX]*%)$")
	return totem or name
end

local function SpellName(spell)
	local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell.spellID))
		or (GetSpellInfo and GetSpellInfo(spell.spellID))
	if spell.spellID == 6603 then name = "Attack" end -- auto attack
	if spell.creatureName and not secret(spell.creatureName) and spell.creatureName ~= "" and name then
		name = ("%s (%s)"):format(name, spell.creatureName)
	end
	return name and CleanName(name)
end

local function ReadSpells(sessionID, meterType)
	local ok, src = pcall(C_DamageMeter.GetCombatSessionSourceFromID, sessionID, meterType, UnitGUID("player"))
	local out = {}
	if not (ok and src and src.combatSpells) then return out end
	for _, spell in ipairs(src.combatSpells) do
		local amt, name = spell.totalAmount, not secret(spell.spellID) and SpellName(spell)
		if name and type(amt) == "number" and not secret(amt) and amt > 0 then
			out[name] = (out[name] or 0) + amt
		end
	end
	return out
end

-- Repairs names stored by older versions, like "Stormstrike ()" or one entry per totem rank.
function Shares:FixEmptyCreatureNames()
	for _, bySpec in pairs(SS.db.fights) do
		for _, list in pairs(bySpec) do
			for _, fight in ipairs(list) do
				for _, kind in ipairs({ "damage", "heal" }) do
					local fixed = {}
					for name, amt in pairs(fight[kind] or {}) do
						local clean = CleanName(name)
						fixed[clean] = (fixed[clean] or 0) + amt
					end
					fight[kind] = fixed
				end
			end
		end
	end
end

function Shares:RecordLastSession()
	if not (C_DamageMeter and C_DamageMeter.GetAvailableCombatSessions) then return end
	local sessions = C_DamageMeter.GetAvailableCombatSessions()
	local last = sessions and sessions[#sessions]
	if not last or secret(last.sessionID) or secret(last.durationSeconds) then return end
	if last.sessionID == SS.db.lastSessionID then return end -- already recorded
	local dur = last.durationSeconds
	if type(dur) ~= "number" or dur < MIN_DURATION then return end
	local fight = {
		dur = dur,
		damage = ReadSpells(last.sessionID, Enum.DamageMeterType.DamageDone),
		heal = ReadSpells(last.sessionID, Enum.DamageMeterType.HealingDone),
	}
	if not (next(fight.damage) or next(fight.heal)) then return end
	SS.db.lastSessionID = last.sessionID
	self:Store(self:CurrentSpec(), UnitLevel("player"), fight)
	if SS.Score then SS.Score:ClearCache() end
	SS.RefreshSettings()
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function()
	-- give the meter a moment to close the session
	C_Timer.After(1, function() Shares:RecordLastSession() end)
end)
