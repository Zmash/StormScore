local SS = StormScore
local Snapshot = {}
SS.Snapshot = Snapshot

local function IsScoredClass() return UnitClassBase and UnitClassBase("player") == SS.CLASS_NAME end

-- The current char as a snapshot: gear, level, active spec and the fight lists the shares are read from
local function Build()
	local level, spec = UnitLevel("player"), SS.Shares:CurrentSpec()
	local equipped = {}
	for slot = 1, 18 do equipped[slot] = GetInventoryItemLink("player", slot) end
	local b, own = SS.Bracket(level), SS.db.fights[spec] or {}
	local fights = { ENH = {}, RESTO = {} }
	fights[spec] = { [b] = own[b], [b - 1] = own[b - 1] }
	local name, realm = UnitFullName("player")
	return { time = time(), name = name, realm = realm or GetRealmName(), level = level, spec = spec, equipped = equipped, fights = fights, hit = SS.Bis.LiveHit() or SS.Bis.Gear().hit }
end

function Snapshot:Save()
	if not (IsScoredClass() and SS.db and StormScoreAccount) then return end
	local snap = Build()
	local key = snap.name .. "-" .. snap.realm
	-- at logout the inventory can already read empty: keep the last known gear then
	if not next(snap.equipped) and StormScoreAccount.snapshots[key] then
		snap.equipped = StormScoreAccount.snapshots[key].equipped
	end
	StormScoreAccount.snapshots[key] = snap
end

function Snapshot:IsAlt() return not IsScoredClass() end

-- snapshot, isSelf: the char we score for. Another class gets the newest saved one (nil if none).
function Snapshot:Target()
	if IsScoredClass() then return Build(), true end
	local newest
	for _, snap in pairs(StormScoreAccount and StormScoreAccount.snapshots or {}) do
		if not newest or snap.time > newest.time then newest = snap end
	end
	return newest, false
end

-- Runs fn as if logged in on snap; always restores the hooks, then re-raises errors
function Snapshot:Run(snap, fn)
	local S, Sh = SS.Score, SS.Shares
	local saved = { S._equipped, S._lines, Sh._level, Sh.CurrentSpec, SS.db.fights }
	local lines = S._lines
	S._equipped = function(slot) return snap.equipped[slot] end
	S._lines = function(source)
		if type(source) == "table" then source = snap.equipped[source.slot] end
		return lines(source)
	end
	Sh._level = snap.level
	Sh.CurrentSpec = function() return snap.spec end
	SS.db.fights = snap.fights
	local outer = S:SwapCache({})
	local res = { pcall(fn) }
	S._equipped, S._lines, Sh._level, Sh.CurrentSpec, SS.db.fights = unpack(saved, 1, 5)
	S:SwapCache(outer)
	if not res[1] then error(res[2], 0) end
	return unpack(res, 2)
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "ACTIVE_TALENT_GROUP_CHANGED" }) do
	pcall(f.RegisterEvent, f, e) -- not every event exists on 16001
end
local pending
f:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGOUT" then Snapshot:Save() return end
	if event == "PLAYER_ENTERING_WORLD" and Snapshot:IsAlt() then
		-- ask the server for the shaman's gear early: Pawn scores nothing until the client knows those items
		local snap = Snapshot:Target()
		for _, link in pairs(snap and snap.equipped or {}) do (C_Item.GetItemInfo or GetItemInfo)(link) end
		return
	end
	if pending then return end
	pending = true
	C_Timer.After(1, function() pending = false; Snapshot:Save() end)
end)
