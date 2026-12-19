local ADDON = ...
local SS = StormScore -- created in Class.lua (scales, specs)

function SS:Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff4fa3ffStormScore:|r " .. tostring(msg))
end

-- Tests ---------------------------------------------------------------
SS.tests = {}
function SS:RegisterTest(name, fn)
	table.insert(self.tests, { name = name, fn = fn })
end

function SS:RunTests()
	local passed = 0
	for _, t in ipairs(self.tests) do
		local ok, err = pcall(t.fn)
		if ok then
			passed = passed + 1
		else
			return passed, #self.tests, t.name .. ": " .. tostring(err)
		end
	end
	return passed, #self.tests
end

-- Pawn tooltip suppression (PawnCommon is account-wide, so restore on logout)
local PAWN_FLAGS = {
	ShowValuesForUpgradesOnly = true, ShowUpgradesOnTooltips = false,
	ShowLootUpgradeAdvisor = false, ShowQuestUpgradeAdvisor = false, ShowBagUpgradeAdvisor = false,
}
local savedPawn

local function SuppressPawn()
	if not PawnCommon then return end
	savedPawn = {}
	for k, v in pairs(PAWN_FLAGS) do
		savedPawn[k] = PawnCommon[k]
		PawnCommon[k] = v
	end
end

local function RestorePawn()
	if not (PawnCommon and savedPawn) then return end
	for k, v in pairs(savedPawn) do PawnCommon[k] = v end
end

-- Account-wide settings (AH upgrades) -------------------------------------------
SS.DEFAULT_SETTINGS = {
	autoOpen = true, raid = true, minPct = 0.02, goldAt1 = 10000, cap = 150000, perSlot = 2, levelAhead = true, levelBelow = 10, -- prices in copper
	tooltip = true, tipENH = true, tipRAID = true, tipDUNGEON = true, tipRESTO = false, tipAlways = false, tipStats = true, tipBasis = true, tipCompare = true, tipHint = true,
	arrowENH = true, arrowRESTO = true, bags = true, loot = true, quest = true, minimap = true,
}
function SS.Settings() return StormScoreAccount.settings end

-- Events ----------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_LOGOUT")
f:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		StormScoreDB = StormScoreDB or {}
		StormScoreDB.fights = StormScoreDB.fights or {}
		StormScoreDB.fights.ENH = StormScoreDB.fights.ENH or {}
		StormScoreDB.fights.RESTO = StormScoreDB.fights.RESTO or {}
		SS.db = StormScoreDB
		StormScoreAccount = StormScoreAccount or {}
		StormScoreAccount.snapshots = StormScoreAccount.snapshots or {}
		StormScoreAccount.settings = StormScoreAccount.settings or {}
		-- 0.14.1: the healing value is off unless switched on again, it looked like the levelling line
		if not StormScoreAccount.restoLineOff then
			StormScoreAccount.restoLineOff = true
			StormScoreAccount.settings.tipRESTO = nil
		end
		for k, v in pairs(SS.DEFAULT_SETTINGS) do
			if StormScoreAccount.settings[k] == nil then StormScoreAccount.settings[k] = v end
		end
		SS.db.chevronStyle, SS.db.level3 = nil, nil -- leftovers from the style trials
		SS.Shares:FixEmptyCreatureNames()
	elseif event == "PLAYER_LOGIN" then
		SuppressPawn()
	elseif event == "PLAYER_LOGOUT" then
		RestorePawn()
	end
end)

function SS.ResetFights()
	SS.db.fights = { ENH = {}, RESTO = {} }
	SS.Score:ClearCache()
end

-- Slash -------------------------------------------------------------------
SLASH_STORMSCORE1 = "/stormscore"
SlashCmdList.STORMSCORE = function(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	if msg == "test" then
		local p, n, fail = SS:RunTests()
		if fail then SS:Print(("%d/%d Tests OK, Fehler: %s"):format(p, n, fail))
		else SS:Print(("%d/%d Tests OK"):format(p, n)) end
	elseif msg == "config" then
		SS.OpenSettings("Tooltip")
	elseif msg == "ahinfo" then
		SS.OpenSettings("Letzte AH-Suche")
	elseif msg == "ah" then
		SS.Window:Toggle()
	elseif msg == "bis" then
		SS.Bis.Toggle()
	elseif msg == "reset" then
		SS:Print("Löscht alle Kampfdaten. Zum Bestätigen: /stormscore reset ja")
	elseif msg == "reset ja" then
		SS.ResetFights()
		SS:Print("Kampfdaten gelöscht.")
	else
		if msg ~= "" then SS:Print("Befehle: /stormscore bis | ah | config | reset") end
		SS.OpenSettings(SS.Report.MAIN)
	end
end
