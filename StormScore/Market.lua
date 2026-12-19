local SS = StormScore
local Market = {}
SS.Market = Market

-- Pure helpers -------------------------------------------------------------------

-- copper a pct upgrade may cost: superlinear (big upgrades are worth disproportionately more), capped
function Market.Allowed(pct, s)
	return math.min(s.cap, s.goldAt1 * (math.max(pct, 0) * 100) ^ 1.5)
end

-- Auctionator DB key -> item link. "123" is a plain item; "gr:<id>:<n>" is random-suffix gear, where n is
-- Auctionator's suffix index. Forever links suffixes as bonus IDs, so n maps to a bonus ID (suffixMap: n -> bonusID).
function Market.LinkFromDBKey(key, suffixMap)
	local id = key:match("^(%d+)$")
	if id then return "item:" .. id end
	local gid, n = key:match("^gr:(%d+):(%d+)$")
	local bonus = gid and suffixMap and suffixMap[tonumber(n)]
	if bonus then return ("item:%s:::::::::::%s:1:%d"):format(gid, "", bonus) end
	return nil
end

local suffixMap
local function SuffixMap()
	if suffixMap then return suffixMap end
	suffixMap = {}
	local ids = Auctionator and Auctionator.Utilities and Auctionator.Utilities.SuffixBonusIDs
	for bonusID, index in pairs(ids or {}) do suffixMap[index] = bonusID end
	return suffixMap
end

-- same item from different sellers: links differ only in uniqueID/linkLevel/specID, so drop those
function Market.ItemKey(link)
	local s = link:match("item:[%-%d:]*") or link
	local parts, i = {}, 0
	for field in (s .. ":"):gmatch("([^:]*):") do
		i = i + 1
		parts[i] = (i == 9 or i == 10 or i == 11) and "" or field
	end
	return table.concat(parts, ":", 1, i)
end

-- what decides an item's stats (id, enchant, gems, suffix, bonus IDs, modifiers), without seller/level/context fields:
-- Auctionator's DB links and live-scan links of the same item differ in those; cache and list merging must match both
function Market.CacheKey(link)
	local s = link:match("item:[%-%d:]*")
	if not s then return link end
	local parts = {}
	for field in (s .. ":"):gmatch("([^:]*):") do parts[#parts + 1] = field end
	local n = math.min(tonumber(parts[14]) or 0, math.max(#parts - 14, 0))
	local rest = {}
	for i = 15 + n, #parts do rest[#rest + 1] = parts[i] end
	local mods = table.concat(rest, ","):gsub(",+$", "")
	local key = table.concat({ parts[2] or "", parts[3] or "", parts[8] or "", table.concat(parts, ",", 15, 14 + n), mods }, ":")
	-- gems only when there are any, so keys of gemless items stay as the score cache already stores them
	local gems = table.concat(parts, ",", 4, math.min(7, #parts))
	return gems:find("%d") and (key .. ":" .. gems) or key
end

local GROUP = {
	INVTYPE_HEAD = "Kopf", INVTYPE_NECK = "Hals", INVTYPE_SHOULDER = "Schulter", INVTYPE_CLOAK = "Rücken",
	INVTYPE_CHEST = "Brust", INVTYPE_ROBE = "Brust", INVTYPE_WRIST = "Handgelenke", INVTYPE_HAND = "Hände",
	INVTYPE_WAIST = "Taille", INVTYPE_LEGS = "Beine", INVTYPE_FEET = "Füße", INVTYPE_FINGER = "Ring",
	INVTYPE_TRINKET = "Schmuck", INVTYPE_2HWEAPON = "Zweihand", INVTYPE_WEAPON = "Einhand",
	INVTYPE_WEAPONMAINHAND = "Einhand", INVTYPE_WEAPONOFFHAND = "Nebenhand", INVTYPE_SHIELD = "Nebenhand",
	INVTYPE_HOLDABLE = "Nebenhand", INVTYPE_RELIC = "Relikt",
}
local HANDS = {
	INVTYPE_2HWEAPON = true, INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true,
	INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true,
}

function Market.SlotGroup(equipLoc) return GROUP[equipLoc or ""] end

-- info = {classID, subclassID, equipLoc, reqLevel}; ctx = {level, levelAhead, twoHand}
function Market.Usable(info, ctx)
	if not GROUP[info.equipLoc or ""] then return false end
	local c, maxLevel = SS.CLASS, ctx.level + (ctx.levelAhead and 1 or 0)
	if info.classID == 4 then
		if not c.armor[info.subclassID] then return false end
		if info.subclassID == 3 and maxLevel < c.mailLevel then return false end
	elseif info.classID == 2 then
		if not c.weapons[info.subclassID] then return false end
	else
		return false
	end
	-- never compare against an empty hand: a two-hander layout only takes two-handers, and vice versa
	if HANDS[info.equipLoc] and (info.equipLoc == "INVTYPE_2HWEAPON") ~= (ctx.twoHand and true or false) then return false end
	if info.reqLevel and info.reqLevel > maxLevel then return false end
	-- far below the char's level: not worth scoring (speed; 0 = off)
	if info.reqLevel and ctx.levelBelow and ctx.levelBelow > 0 and info.reqLevel < ctx.level - ctx.levelBelow then return false end
	return true
end

-- rows {link, price, count, pct, group, ...} -> groups sorted by best pct, top perSlot each, same link merged
function Market.Pick(rows, perSlot)
	local merged, order = {}, {}
	for _, r in ipairs(rows) do
		local key = Market.CacheKey(r.link)
		local m = merged[key]
		if not m then
			m = {}
			for k, v in pairs(r) do m[k] = v end
			m.count = 0
			merged[key] = m
			order[#order + 1] = m
		end
		m.price = math.min(m.price, r.price)
		m.count = m.count + (r.count or 1)
	end
	local byGroup, groups = {}, {}
	for _, m in ipairs(order) do
		local g = byGroup[m.group]
		if not g then
			g = { group = m.group, rows = {} }
			byGroup[m.group] = g
			groups[#groups + 1] = g
		end
		g.rows[#g.rows + 1] = m
	end
	for _, g in ipairs(groups) do
		table.sort(g.rows, function(a, b)
			if a.pct ~= b.pct then return a.pct > b.pct end
			return a.price < b.price
		end)
		for i = #g.rows, perSlot + 1, -1 do g.rows[i] = nil end
		g.best = g.rows[1].pct
	end
	table.sort(groups, function(a, b) return a.best > b.best end)
	return groups
end

-- Data sources ---------------------------------------------------------------------

local captured, capturedAt -- listings of the last Auctionator full scan in this AH session

-- when Auctionator's last full scan started: the same stamp for the live capture and the DB it filled
local function ScanTime()
	local A = Auctionator
	return A and A.SavedState and A.SavedState.TimeOfLastGetAllScan
end

function Market:LiveSource()
	if not captured or #captured == 0 then return nil end -- a failed scan delivers nothing: use the DB then
	return { kind = "live", auctions = captured, age = time() - capturedAt, stamp = ScanTime() or capturedAt }
end

function Market:DBSource()
	local A = Auctionator
	if not (A and A.Database and A.Database.db) then return nil end
	local last = ScanTime()
	return { kind = "db", age = last and (time() - last) or nil, stamp = last }
end

local function Capture(raw)
	local list = {}
	for _, entry in ipairs(raw or {}) do
		-- Forever runs Auctionator's replicate scan (replicateInfo); the legacy GetAll scan uses auctionInfo; same field order
		local info, link = entry.replicateInfo or entry.auctionInfo, entry.itemLink
		local buyout, count = info and info[10], info and info[3]
		if link and buyout and buyout > 0 and count and count > 0 then
			list[#list + 1] = { link = link, price = buyout / count, count = count, reqLevel = info[6] }
		end
	end
	captured, capturedAt = list, time()
	Market.stats = { captured = #list, raw = raw and #raw or 0 }
	if Market.onUpdate then Market.onUpdate("scan") end
end

-- "Requires Engineering (245)": profession items the char can't use
local SKILL = ITEM_MIN_SKILL and ("^" .. ITEM_MIN_SKILL:gsub("[%(%)]", "%%%0"):gsub("%%s", ".+"):gsub("%%d", "%%d+") .. "$")
local function NeedsSkill(link, isSelf)
	if not SKILL then return false end
	for i, text in ipairs(SS.Score._lines(link)) do
		if text:match(SKILL) then
			-- shortcut: on the bank alt the red colour is about the alt's skills, so every profession item is left out
			if not isSelf then return true end
			local fs = _G["StormScoreScanTipTextLeft" .. i]
			if fs then
				local r, g = fs:GetTextColor() -- not "fs and fs:GetTextColor()": that keeps only r
				if r > 0.9 and g < 0.3 then return true end
			end
		end
	end
	return false
end

local DB_MAX_AGE_DAYS = 3 -- fallback only; the banner warns that these prices may be gone

-- Candidates (cheap, no server data): within the price cap and wearable as far as instant info tells
local function Candidates(source, s, ctx)
	local byLink, list = {}, {}
	local function add(link, price, count, reqLevel)
		if price > s.cap then return end
		local _, _, _, equipLoc, _, classID, subclassID = C_Item.GetItemInfoInstant(link)
		if not equipLoc then return end
		if not Market.Usable({ classID = classID, subclassID = subclassID, equipLoc = equipLoc, reqLevel = reqLevel }, ctx) then return end
		local key = Market.CacheKey(link)
		local c = byLink[key]
		if c then
			if price < c.price then c.link = link end
			c.price, c.count = math.min(c.price, price), c.count + (count or 1)
		else
			c = { link = link, price = price, count = count or 1, group = Market.SlotGroup(equipLoc) }
			byLink[key] = c
			list[#list + 1] = c
		end
	end
	if source.kind == "live" then
		for _, a in ipairs(source.auctions) do add(a.link, a.price, a.count, a.reqLevel) end
	else
		local db = Auctionator.Database
		for key in pairs(db.db) do
			local link = Market.LinkFromDBKey(key, SuffixMap())
			local price = link and db:GetPrice(key)
			if price and price > 0 and price <= s.cap then
				local age = db:GetPriceAge(key)
				if age and age <= DB_MAX_AGE_DAYS then add(link, price, nil, nil) end
			end
		end
	end
	return list
end

-- the shortcut (cached item values, gear values per frame) rules items out; within this distance of the line an item
-- gets the tooltip's exact calculation, which costs a tooltip scan each run. Measured shortcut error now ~0.
local MARGIN = 0.005

-- too expensive even with the margin: "zu teuer" only counts real upgrades, the window shows that number
local function Rejected(st, pct, s)
	if pct >= s.minPct then st.tooExpensive = st.tooExpensive + 1 else st.belowMin = st.belowMin + 1 end
	return true
end

-- Staged evaluation -------------------------------------------------------------------

-- work per frame: smooth game in the background; while the window is open the player stands at the AH waiting for it
local FRAME_BUDGET_MS, WAITING_BUDGET_MS = 5, 14
local LOAD_TIMEOUT = 10 -- once everything else is done: seconds to wait for item data the server hasn't sent
local runID = 0
Market.progress = nil

-- whom an item's % is measured against: char, level, spec and worn gear (not scan or settings)
function Market.GearKey(target)
	local gear = {}
	for slot = 1, 18 do gear[slot] = target.equipped[slot] and Market.ItemKey(target.equipped[slot]) or "" end
	return table.concat({ target.name, target.level, target.spec, table.concat(gear, ",") }, "|")
end

local RESULT_VERSION = 13
-- what a result depends on: scan, the target's gear/level/spec and the settings
local function ResultKey(source, target, spec, s)
	-- RESULT_VERSION: bump when the evaluation rules change, so a saved list from the old rules isn't shown again
	return table.concat({ RESULT_VERSION, tostring(source.stamp), Market.GearKey(target), spec, spec == "RAID" and SS.Raid.Fingerprint() or "",
		s.minPct, s.goldAt1, s.cap, s.perSlot, tostring(s.levelAhead), s.levelBelow }, "|")
end

-- per item its own value (Pawn points, effect share), not its %: that survives rescans, /reload and gear changes,
-- since the % against the worn gear is then plain arithmetic. Effect shares come from the fights of a level bracket.
-- shortcut: fight-share drift within a bracket doesn't reset it, "Neu berechnen" does
-- one cache per spec, so switching Enhancement/Restoration keeps both
local function ScoreCache(target, spec, force)
	local who = table.concat({ "v3", target.name, spec }, "|") -- v3: raid values without hit (hit goes by the cap)
	local fp = who .. "|" .. SS.Bracket(target.level)
	-- stored values include the stat corrections: other corrections, other cache
	local fix, keys = SS.CLASS.statFix and SS.CLASS.statFix[spec], {}
	for stat, d in pairs(fix or {}) do keys[#keys + 1] = stat .. d end
	table.sort(keys)
	if #keys > 0 then fp = fp .. "|" .. table.concat(keys, ",") end
	if spec == "RAID" then fp = fp .. "|" .. SS.Raid.Fingerprint() end -- new sim values: score every item again
	local all = StormScoreAccount.scoreCaches or {}
	StormScoreAccount.scoreCaches = all
	local old = StormScoreAccount.scoreCache -- single cache of earlier versions
	if old and old.fp and old.val and not all[old.fp] then all[old.fp] = old end
	StormScoreAccount.scoreCache = nil
	local sc = all[fp]
	if force or not sc then
		for k in pairs(all) do -- a level bracket left behind is no use anymore
			if k:sub(1, #who + 1) == who .. "|" then all[k] = nil end
		end
		sc = { fp = fp, val = {}, eff = {}, hit = {} }
		all[fp] = sc
	end
	return sc
end

local active -- the running evaluation; reopening the AH joins it instead of starting over

-- onDone(result) or onDone(nil, reason); a new Run cancels the previous one.
-- Unless force, a saved result for the same scan, gear and settings is shown again without recomputing.
function Market:Run(source, onDone, force)
	local target, isSelf = SS.Snapshot:Target()
	local s = SS.Settings()
	local spec = target and SS.Raid.Spec(target.spec)
	local key = source and target and ResultKey(source, target, spec, s)
	-- same work already running (AH closed and reopened meanwhile): just deliver its result here
	if not force and key and active and active.id == runID and active.key == key then
		active.onDone = onDone
		return
	end
	runID = runID + 1
	local id = runID
	if not source then return onDone(nil, "Auctionator fehlt.") end
	if not target then return onDone(nil, "Noch kein Schamane gespeichert. Logg dich einmal mit ihm ein.") end
	local saved = StormScoreAccount.lastResult
	-- a live capture beats a saved DB result of the same scan (it knows the offer counts)
	if not force and saved and saved.key == key and not (saved.result.source == "db" and source.kind == "live") then
		local res = saved.result
		res.age, res.isSelf = res.stamp and (time() - res.stamp), isSelf
		Market.progress = nil
		return onDone(res)
	end
	-- raid gear is bought ahead: measured from 60, whatever the level is now
	local ctx = { level = spec == "RAID" and SS.Raid.LEVEL or target.level, levelAhead = s.levelAhead, levelBelow = s.levelBelow, twoHand = SS.Score._equipLoc(target.equipped[16]) == "INVTYPE_2HWEAPON" }
	local queue, rows, done = Candidates(source, s, ctx), {}, 0
	local total = #queue
	Market.progress = { done = 0, total = total }
	-- why nothing shows up: /stormscore ahinfo
	local st = { source = source.kind, candidates = total, notLoaded = 0, tooHigh = 0, noScore = 0, belowMin = 0, tooExpensive = 0, hits = 0,
		cached = 0, scored = 0, scoreMs = 0, captured = Market.stats and Market.stats.captured }
	Market.stats = st
	local run = { id = id, key = key, onDone = onDone }
	active = run
	local sc = ScoreCache(target, spec, force)
	local shared -- worn-slot scans and the gear total, once per frame: on the bank alt the shaman's gear can still be
	-- loading at the start, and a value read then (tooltip lines missing) must not stick for the whole run

	local function evaluate(c)
		local ikey = Market.CacheKey(c.link)
		local v, r = sc.val[ikey], nil
		-- known item: its % against today's gear needs no item data, Pawn or tooltip; most are settled right here
		if v then
			r = SS.Score:CompareSpec(c.link, spec, { shared = shared }, nil, { v = v, e = sc.eff[ikey] or 0, hit = sc.hit and sc.hit[ikey] })
			if r then
				st.cached = st.cached + 1
				if r.totalPct < s.minPct - MARGIN then st.belowMin = st.belowMin + 1 return true end
				if c.price > Market.Allowed(r.totalPct + MARGIN, s) then return Rejected(st, r.totalPct, s) end
			end
		end
		local name, _, quality, _, reqLevel, _, _, _, _, icon = (C_Item.GetItemInfo or GetItemInfo)(c.link)
		if not name then return false end
		if reqLevel and reqLevel > ctx.level + (s.levelAhead and 1 or 0) then st.tooHigh = st.tooHigh + 1 return true end
		-- DB links carry no level: the "too low" rule can only apply once the item info is here
		if s.levelBelow > 0 and (reqLevel or 0) < ctx.level - s.levelBelow then st.tooLow = (st.tooLow or 0) + 1 return true end
		if not r then
			local t0 = debugprofilestop()
			r = SS.Score:CompareSpec(c.link, spec, { shared = shared })
			st.scored, st.scoreMs = st.scored + 1, st.scoreMs + debugprofilestop() - t0
			if r then
				sc.val[ikey], sc.eff[ikey] = r.score, r.newEff ~= 0 and r.newEff or nil
				if r.hit and r.hit ~= 0 then sc.hit = sc.hit or {}; sc.hit[ikey] = r.hit end
			end
		end
		local pct, old = r and r.totalPct, r and r.oldLinks[1]
		if not pct then
			st.noScore = st.noScore + 1
			local scale = SS.SCALES[spec]
			if not SS.Score._pawnValue(c.link, scale) then
				st.noPawn = (st.noPawn or 0) + 1
				st.samplePawn = st.samplePawn or c.link
			elseif not SS.Score:Baseline(c.link, scale) then
				st.noSlot = (st.noSlot or 0) + 1
			else
				st.noGear = (st.noGear or 0) + 1
			end
			return true
		end
		if pct < s.minPct - MARGIN then st.belowMin = st.belowMin + 1 return true end
		if c.price > Market.Allowed(pct + MARGIN, s) then return Rejected(st, pct, s) end
		-- a would-be row is scored exactly like the tooltip, without the run-wide shortcuts: on the bank alt the
		-- shaman's gear may not have been loaded when the shared gear values were taken, which inflates the %
		local live = SS.Score:CompareSpec(c.link, spec)
		if not live then st.noScore = st.noScore + 1 return true end
		sc.val[ikey], sc.eff[ikey] = live.score, live.newEff ~= 0 and live.newEff or nil
		if math.abs(live.totalPct - pct) > 0.001 then st.corrected = (st.corrected or 0) + 1 end
		pct, old = live.totalPct, live.oldLinks[1]
		if pct < s.minPct - 1e-9 then st.belowMin = st.belowMin + 1 return true end
		if c.price > Market.Allowed(pct, s) then st.tooExpensive = st.tooExpensive + 1 return true end
		if NeedsSkill(c.link, isSelf) then st.needsSkill = (st.needsSkill or 0) + 1 return true end
		st.hits = st.hits + 1
		rows[#rows + 1] = {
			link = c.link, name = name, quality = quality, icon = icon, price = c.price, count = c.count,
			pct = pct, dps = live.dps, group = c.group, reqLevel = reqLevel, old = old,
		}
		return true
	end

	local finished, pending, scheduled, timedOut, waiting = false, 0, false, false, false
	local function finish()
		if finished then return end
		finished = true
		Market.progress = nil
		local res = {
			groups = Market.Pick(rows, s.perSlot), isSelf = isSelf, source = source.kind, age = source.age,
			stamp = source.stamp, evaluated = total, tooExpensive = st.tooExpensive,
			target = { name = target.name, level = target.level, spec = spec, time = target.time },
		}
		-- saved even after a load timeout: Auctionator's DB holds items the server never answers for
		StormScoreAccount.lastResult = { key = key, result = res }
		if active == run then active = nil end
		run.onDone(res)
	end

	local step
	local function schedule()
		if scheduled or finished then return end
		scheduled = true
		C_Timer.After(0, step)
	end
	-- items the client doesn't know yet: wait for the server instead of dropping them (DB mode asks for thousands)
	local function waitFor(c)
		local item = Item:CreateFromItemLink(c.link)
		if timedOut or item:IsItemEmpty() then
			st.notLoaded = st.notLoaded + 1
			done = done + 1
			return
		end
		pending = pending + 1
		item:ContinueOnItemLoad(function()
			if id ~= runID or finished or timedOut then return end
			pending = pending - 1
			queue[#queue + 1] = c
			schedule()
		end)
	end
	step = function()
		scheduled = false
		if id ~= runID or finished then return end
		local function work()
			shared = {}
			do -- gear as Pawn sees it right now (ahinfo shows the last frame's state)
				local scale, sum, known = SS.SCALES[spec], 0, 0
				for slot = 1, 18 do
					local v = target.equipped[slot] and SS.Score._pawnValue(target.equipped[slot], scale)
					if v then sum, known = sum + v, known + 1 end
				end
				st.gear = ("%d Teile, Wert %.1f%s"):format(known, sum, st.gearFirst and (" (am Anfang " .. st.gearFirst .. ")") or "")
				st.gearFirst = st.gearFirst or ("%d Teile, Wert %.1f"):format(known, sum)
			end
			local t0 = debugprofilestop()
			local budget = SS.Window and SS.Window:IsShown() and WAITING_BUDGET_MS or FRAME_BUDGET_MS
			while #queue > 0 and debugprofilestop() - t0 < budget do
				local c = table.remove(queue)
				if evaluate(c) then done = done + 1 else waitFor(c) end
			end
		end
		if isSelf then work() else SS.Snapshot:Run(target, work) end
		Market.progress = { done = done, total = total }
		if Market.onUpdate then Market.onUpdate("progress") end
		if #queue > 0 then schedule()
		elseif pending == 0 then finish()
		elseif not waiting then
			-- only stragglers left: don't wait forever on items the server never answers for
			waiting = true
			C_Timer.After(LOAD_TIMEOUT, function()
				if id ~= runID or finished or pending == 0 then return end
				timedOut = true
				st.notLoaded = st.notLoaded + pending
				done, pending = done + pending, 0
				if #queue == 0 then finish() end
			end)
		end
	end
	if isSelf then return step() end
	local missing, started = 0, false
	local function start()
		if started then return end
		started = true
		step()
	end
	for _, link in pairs(target.equipped) do
		if not (C_Item.GetItemInfo or GetItemInfo)(link) then
			missing = missing + 1
			Item:CreateFromItemLink(link):ContinueOnItemLoad(function()
				missing = missing - 1
				if missing == 0 then start() end
			end)
		end
	end
	if missing == 0 then start() else C_Timer.After(5, start) end -- don't wait forever on a broken link
end

-- The last run in rows for the report, nil before the first one
function Market:StatsRows()
	local st = Market.stats
	if not st then return end
	local rows = {}
	local function add(name, value, detail) rows[#rows + 1] = { name = name, value = tostring(value or 0), detail = detail } end
	add("Upgrades", st.hits, "Stehen in der Upgrade-Liste")
	add("Geprüfte Items", st.candidates, ("Quelle: %s"):format(st.source == "live" and "Live-Scan" or "Auctionator-Preise"))
	add("Zu teuer", st.tooExpensive, "Besser, aber über deiner Preisgrenze")
	add("Unter Mindest-Upgrade", st.belowMin, "Zu wenig besser, siehe Auktionshaus-Einstellungen")
	add("Level zu hoch", st.tooHigh)
	add("Level zu niedrig", st.tooLow, "Unter deiner Level-Untergrenze")
	add("Beruf fehlt", st.needsSkill)
	add("Nicht bewertbar", st.noScore, ("Pawn kennt es nicht: %d%s · kein Slot: %d"):format(st.noPawn or 0, st.samplePawn and " (z. B. " .. tostring(st.samplePawn) .. ")" or "", st.noSlot or 0))
	add("Noch nicht geladen", st.notLoaded, "Item-Daten fehlten, „Neu berechnen“ hilft")
	add("Neu bewertet", st.scored, ("%.2f ms pro Item · aus dem Cache: %d"):format((st.scoreMs or 0) / math.max(st.scored or 0, 1), st.cached or 0))
	return rows
end


-- Wiring --------------------------------------------------------------------------------

-- closing the AH doesn't stop a run: it finishes in the background and the next visit shows it
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
	local A = Auctionator
	if A and A.EventBus and A.FullScan and A.FullScan.Events and A.FullScan.Events.ScanComplete then
		A.EventBus:Register({ ReceiveEvent = function(_, _, raw) Capture(raw) end }, { A.FullScan.Events.ScanComplete })
	end
end)
