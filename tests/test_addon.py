"""Loads StormScore in a fake client and runs its own /stormscore test suite, tooltips and an auction run. Run: python tests/test_addon.py"""
import pathlib
from lupa.lua51 import LuaRuntime
A = pathlib.Path(__file__).resolve().parent.parent / "StormScore"
FILES = [l.strip() for l in (A / "StormScore.toc").read_text(encoding="utf-8").splitlines() if l.strip().endswith(".lua")]
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(r'''
local frames, timers = {}, {}
printed, date, time, unpack, tinsert = {}, os.date, function() return 1765800000 end, unpack, table.insert
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
debugprofilestop = function() return 0 end
hooksecurefunc = function() end
IsShiftKeyDown = function() return SHIFT end
local W = {}
W.__index = function(_, k) if W[k] then return W[k] end if type(k) == "string" and k:match("^%u") then return function() end end end
ALL = {}
local function new(name) local w = setmetatable({ name = name, scripts = {}, events = {}, lines = {} }, W) ALL[#ALL + 1] = w return w end
function W:GetName() return self.name end
function W:SetScript(n, f) self.scripts[n] = f end
function W:HookScript(n, f) local old = self.scripts[n] self.scripts[n] = old and function(...) old(...) f(...) end or f end
function W:RegisterEvent(e) self.events[e] = true end
function W:CreateTexture() return new() end
function W:CreateFontString() return new() end
function W:AddLine(t) self.lines[#self.lines + 1] = t end
function W:AddDoubleLine(a, b) self.lines[#self.lines + 1] = a .. " | " .. b end
function W:AddMessage(t) printed[#printed + 1] = t end
function W:GetItem() return nil, self.link end
function W:NumLines() return 0 end
function CreateFrame(_, name) local f = new(name) frames[#frames + 1] = f if name then _G[name] = f end return f end
function Fire(e, ...) for _, f in ipairs(frames) do if f.events[e] then f.scripts.OnEvent(f, e, ...) end end end
function Run() while #timers > 0 do table.remove(timers, 1)() end end
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
UIParent, WorldFrame, DEFAULT_CHAT_FRAME, GameTooltip, ItemRefTooltip = new(), new(), new(), new("GameTooltip"), new("ItemRefTooltip")
UISpecialFrames, SlashCmdList, EventRegistry = {}, {}, nil
Enum = { ItemClass = { Armor = 4, Weapon = 2 } }
UnitLevel = function() return 55 end
UnitClassBase = function() return "SHAMAN" end
UnitFullName = function() return "Zmash", "Zmash" end
GetRealmName = function() return "R" end
C_SpecializationInfo = { GetSpecialization = function() end, GetActiveSpecGroup = function() return 1 end } -- Forever has no specializations
-- id -> name, slot, required level, stats, subclass
ITEMS = {
	[1] = { "Old Belt", "INVTYPE_WAIST", 50, { Strength = 10, Agility = 10 }, 3 },
	[2] = { "Int Belt", "INVTYPE_WAIST", 60, { Intellect = 20, Stamina = 10 }, 3 },
	[3] = { "Str Belt", "INVTYPE_WAIST", 54, { Strength = 25 }, 3 },
	[4] = { "Axe", "INVTYPE_2HWEAPON", 50, { MeleeDps = 45, MeleeSpeed = 3.2 }, 1 },
	[5] = { "Low Belt", "INVTYPE_WAIST", 46, { Strength = 60 }, 3 },
}
local function id(l) return tonumber(l) or tonumber(tostring(l):match("item:(%d+)")) end
OWNED = {}
local function info(l) local i = ITEMS[id(l)] if not i then return end return i[1], l, 3, 55, i[3], nil, nil, nil, i[2], "icon" end
C_Item = { GetItemInfo = info, GetItemIconByID = function() return "icon" end, GetItemCount = function(id) return OWNED[id] or 0 end, GetItemInfoInstant = function(l) local i = ITEMS[id(l)] return id(l), nil, nil, i[2], nil, i[2] == "INVTYPE_2HWEAPON" and 2 or 4, i[5] end }
GetInventoryItemLink = function(_, slot) return ({ [6] = "item:1", [16] = "item:4" })[slot] end
PawnGetItemData = function(l) return { Stats = ITEMS[id(l)][4] } end
-- Pawn's own Enhancement weights
PawnGetSingleValueFromItem = function(item) local s = item.Stats return (s.Strength or 0) + (s.Agility or 0) * 0.87 + (s.Intellect or 0) * 0.34 + (s.Stamina or 0) * 0.1 + (s.MeleeDps or 0) * 3 end
Auctionator = {}
function W:SetText(t) self.text = t end
function W:GetHeight() return 0 end
function W:GetVerticalScroll() return 0 end
function W:SetShown(on) self.shown = on and true or false end
function W:Show() self.shown = true end
function W:Hide() self.shown = false if self.scripts.OnHide then self.scripts.OnHide(self) end end
function W:IsShown() return self.shown or false end
ICONLIB = { Register = function(self, _, obj, db) self.obj, self.db = obj, db end, Show = function(self) self.shown = true end, Hide = function(self) self.shown = false end }
function LibStub(name) return name == "LibDBIcon-1.0" and ICONLIB or { NewDataObject = function(_, _, obj) return obj end } end
-- every text on screen
function Texts() local t = {} for _, w in ipairs(ALL) do if w.text then t[#t + 1] = tostring(w.text) end end return table.concat(t, "\n") end
''')
for f in FILES:
    if f.startswith("Libs"): continue  # stubbed above
    fn = lua.eval("function(src, name) local f, e = loadstring(src, name) if not f then error(e) end f('StormScore', {}) end")
    fn((A / f).read_text(encoding="utf-8"), "@" + f)
G = lua.globals()
# an older profile with the healing value on: off once, then the user's choice stays
lua.execute("StormScoreAccount = StormScoreAccount or {} StormScoreAccount.settings = StormScoreAccount.settings or {} StormScoreAccount.settings.tipRESTO = true Fire('ADDON_LOADED', 'StormScore')")
assert lua.eval("StormScore.Settings().tipRESTO") is False
lua.execute("StormScore.Settings().tipRESTO = true")
lua.execute("Fire('ADDON_LOADED', 'StormScore') Fire('PLAYER_LOGIN')")
assert lua.eval("StormScore.Settings().tipRESTO") is True
passed, total, fail = (lua.eval("StormScore:RunTests()") + (None,))[:3]
assert fail is None and passed == total, (passed, total, fail)

# tooltip: leveling and raid side by side, and they may disagree
lua.execute("function Tip(link, shift) SHIFT = shift GameTooltip.lines, GameTooltip.link, GameTooltip.__stormScore = {}, link, nil GameTooltip.scripts.OnTooltipSetItem(GameTooltip) return table.concat(GameTooltip.lines, '\\n') end")
tip = G.Tip("item:2", False)
assert "Raid 60:|r |cff1eff00+1.4 DPS" in tip and "|cffff4040-" in tip.splitlines()[1], tip  # 20 x 0.352 - 10 x 0.325 - 10 x 0.234
assert "eingebaute Sim-Werte" in G.Tip("item:2", True)
lua.execute("ConsumatesSim = { ['Zmash Zmash|ENHANCEMENT'] = { at = 1765800000, weights = { dps = 600, Intellect = 1, Strength = 0.3, Agility = 0.2, MeleeDps = 2 } } } StormScore.Score:ClearCache()")
tip = G.Tip("item:2", True)
assert "+15.0 DPS" in tip and "Basis: Sim deines Gears vom" in tip, tip

# auction house: raid buys up to 60, leveling does not
lua.execute("""function Buy(raid) StormScore.Settings().raid, StormScore.Settings().minPct = raid, 0.01 local res
	local list = {} for _, id in ipairs({ 2, 3, 5 }) do list[#list + 1] = { link = 'item:' .. id, price = 100, count = 1, reqLevel = ITEMS[id][3] } end
	StormScore.Market:Run({ kind = 'live', auctions = list, stamp = 1 }, function(r, why) res = r or error(why) end) Run()
	local names = {} for _, g in ipairs(res.groups) do for _, r in ipairs(g.rows) do names[#names + 1] = r.name .. (r.dps and (' %.1f'):format(r.dps) or '') end end
	return table.concat(names, ','), res.target.spec end""")
assert G.Buy(True) == ("Int Belt 15.0,Str Belt 2.5", "RAID"), G.Buy(True)
assert G.Buy(True) == ("Int Belt 15.0,Str Belt 2.5", "RAID"), "from the cache"
assert G.Buy(False) == ("Low Belt,Str Belt", "ENH"), G.Buy(False)
assert G.StormScore.Chevrons.LevelsFor(G.StormScore.Chevrons, "item:2")[0].ENH == 0
lua.execute("StormScore.Settings().raid = true")
assert G.StormScore.Chevrons.LevelsFor(G.StormScore.Chevrons, "item:2")[0].ENH == 3
lua.execute("StormScore.Window:Show()")

# every tooltip line can be switched off
def tip_with(link, shift=False, **off):
    S = G.StormScore.Settings()
    old = {k: S[k] for k in off}
    for k, v in off.items(): S[k] = v
    try: return G.Tip(link, shift)
    finally:
        for k, v in old.items(): S[k] = v
assert "Raid 60" not in tip_with("item:2", tipRAID=False) and "Stormstrike" in tip_with("item:2", tipRAID=False)
assert "MagicImmunity" not in tip_with("item:2", tipRESTO=False)
assert "Leveln" not in tip_with("item:2", tipENH=False) and "Restoration:" in tip_with("item:2", tipENH=False)
assert tip_with("item:2", tooltip=False) == "" and tip_with("item:2", tipENH=False, tipRAID=False, tipDUNGEON=False, tipRESTO=False) == ""
assert "Shift: Details" in G.Tip("item:2", False) and "Shift: Details" not in tip_with("item:2", tipHint=False)
assert tip_with("item:2", tipAlways=True) == G.Tip("item:2", True)
assert "Basis" in G.Tip("item:2", True) and "Basis" not in tip_with("item:2", True, tipBasis=False)

# preview: hovering marks exactly the lines of that switch, and leaves the setting alone
lua.execute("""function Marked(key, value)
	local s = StormScore.Settings() local old = s[key] s[key] = value
	local blocks, marked, faded = StormScore.Preview.Plan(key)
	local out = {} for i = 1, 3 do for _, l in ipairs(blocks[i] or {}) do if marked[l] then out[#out + 1] = i .. l[1] .. l[2] end end end
	assert(s[key] == value) s[key] = old
	return table.concat(out, '\\n'), faded end""")
for key, count, word in (("tipRAID", 3, "Raid 60"), ("tipDUNGEON", 3, "Dungeon"), ("tipStats", 3, "Str"), ("tipBasis", 3, "Basis"), ("tipHint", 1, "Shift"), ("tipCompare", 3, "Raid 60")):
    on, off = G.Marked(key, True), G.Marked(key, False)
    assert on == (off[0], False) and off[1] is True and word in on[0] and len(on[0].splitlines()) == count, (key, on)
assert len(G.Marked("tooltip", True)[0].splitlines()) == 19, G.Marked("tooltip", True)
assert G.Marked("tipAlways", False)[0] == "" and "1" in G.Marked("tipAlways", True)[0]

# minimap icon: left the report, right the settings, a second click closes; the switch hides it
lua.execute("""Frame = function() return StormScoreSettings end
	local list = {} for i = 1, 40 do list[i] = { dur = 10, damage = { Stormstrike = 300, Attack = 700 }, heal = {} } end
	SHIFT = false StormScoreDB.fights.ENH[18] = list StormScore.Score:ClearCache() ICONLIB.obj.OnClick(nil, 'LeftButton')""")
assert G.StormScoreSettings.shown and G.StormScoreSettings.current == "Schaden & Heilung"
text = G.Texts()
assert "DPS pro Kampf, 40 Kämpfe auf Level 55–57" in text and "30.0 %" in text and "Körperlich 100 %" in text, text
lua.execute("ICONLIB.obj.OnClick(nil, 'RightButton')")
assert G.StormScoreSettings.shown and G.StormScoreSettings.current == "Tooltip"
lua.execute("ICONLIB.obj.OnClick(nil, 'RightButton')")
assert not G.StormScoreSettings.shown
lua.execute("MT = { lines = {}, AddLine = GameTooltip.AddLine, AddDoubleLine = GameTooltip.AddDoubleLine } ICONLIB.obj.OnTooltipShow(MT)")
assert "Attack | 70.0 %" in lua.eval("table.concat(MT.lines, '\\n')")
lua.execute("StormScore.Settings().minimap = false StormScore.OnSettingsChanged()")
assert G.ICONLIB.shown is False
lua.execute("StormScore.Settings().minimap = true StormScore.OnSettingsChanged()")
assert G.ICONLIB.shown
for page in ("Werte pro Stat", "Letzte AH-Suche", "Pfeile & Icon", "Auktionshaus", "Changelog"): G.StormScore.OpenSettings(page)
text = G.Texts()
assert "DPS pro 1 %" in text and "Geprüfte Items" in text, text
for cmd in ("", "config", "ahinfo"): G.SlashCmdList.STORMSCORE(cmd)
assert len(G.printed) == 0, list(G.printed.values())
# an alt of another class sees the saved shaman's numbers
lua.execute("StormScore.Snapshot:Save() UnitClassBase = function() return 'MAGE' end StormScoreDB.fights.ENH = {}")
assert G.StormScore.Report.Headline(G.StormScore.Report.Data()).startswith("Zmash: 100 DPS")
lua.execute("UnitClassBase = function() return 'SHAMAN' end StormScore.ResetFights()")
assert "Standardwerte" in G.StormScore.Report.Headline(G.StormScore.Report.Data())
# the spec: the tree with the most points, kept while talents are not readable; the snapshot for the bank char follows
lua.execute("""EllesmereUI = { ForeverSpecGroupTalents = function(group) return group == 1 and LEAD and { lead = LEAD } or nil end }
	function Spec(lead) LEAD = lead Fire('PLAYER_TALENT_UPDATE') Run() local _, snap = next(StormScoreAccount.snapshots) return StormScore.Shares:CurrentSpec() .. snap.spec end""")
assert [G.Spec(n) for n in (None, 3, None, 2, 1)] == ["ENHENH", "RESTORESTO", "RESTORESTO", "ENHENH", "ENHENH"]
# BiS window: worn gear against the list, dungeons by what a run brings, owned items drop out
lua.execute("""StormScore.Bis.Toggle()
	GetInventoryItemLink = function(_, slot) return ({ [5] = 'item:940', [9] = 'item:13211', [16] = 'item:13285' })[slot] end
	function BisSlot(key) local g = StormScore.Bis.Gear() for _, s in ipairs(StormScore.BIS.slots) do if s.key == key then return StormScore.Bis.SlotRows(g, s), g end end end
	function Dungeon(key) for _, d in ipairs(StormScore.Bis.Dungeons(StormScore.Bis.Gear())) do if d.key == key then return d.avg end end end""")
rows, gear = G.BisSlot("main_hand")
assert gear.hit == 1 and [r for r in rows.values() if r.worn][0].item.id == 13285
assert abs([r.gain for r in rows.values() if r.item.id == 280056][0] - (24.4 - 42.5 + 1.5 * 12.8)) < 0.01  # less DPS, but 1.5 % hit while it still counts
before = G.Dungeon("scholo")
assert before > 1
lua.execute("OWNED[22433] = 1")
assert G.Dungeon("scholo") < before
lua.execute("StormScoreAccount.bisHide = { buy = true, t05 = true }")
assert all(r.item.cat not in ("buy", "t05") or r.worn for r in G.BisSlot("chest")[0].values())
lua.execute("StormScoreAccount.bisHide = nil StormScore.Bis.Paint()")
text = G.Texts()
assert "Mask of the Unforgiven" in text and "Treffer 1.0 von 8 %" in text and "+38.5 DPS" in text, text
# hit from talents: the sheet says 6 %, the items 1 %, so 5 % come from talents and hit on items counts only up to 2 % more
lua.execute("GetHitModifier = function() return 6 end StormScore.Bis.Paint()")
assert "Treffer 6.0 von 8 %" in G.Texts() and "(5 aus Talenten)" in G.Texts()
mask = [r for r in G.BisSlot("head")[0].values() if r.item.id == 13404][0]
assert abs(G.StormScore.Bis.ItemGain("item:13404:0") - mask.gain) < 1e-9 and G.StormScore.Bis.ItemGain("item:6948") is None
lua.execute("GetHitModifier = nil StormScore.Bis.Paint()")
# tooltip: raid and dungeon gain of a listed item with its place, the window's mode untouched
info = G.StormScore.Bis.Info("item:13404:0")
assert info.raid.gain == G.StormScore.Bis.ItemGain("item:13404:0") and info.raid.rank == 1 + [r.item.id for r in G.BisSlot("head")[0].values()].index(13404), info.raid.rank
lua.execute("StormScore.Settings().tipENH, StormScore.Settings().tipRESTO = false, false for _, v in ipairs({ { 940, 'INVTYPE_ROBE' }, { 13211, 'INVTYPE_WRIST' }, { 13285, 'INVTYPE_2HWEAPON' } }) do ITEMS[v[1]] = { 'Worn', v[2], 50, { Strength = 5 }, 3 } end ITEMS[13404] = { 'Mask', 'INVTYPE_HEAD', 58, { Strength = 1 }, 3 } ITEMS[13965] = { 'Breadth', 'INVTYPE_TRINKET', 55, { Strength = 1 }, 0 } StormScore.Score:ClearCache()")
tip = G.Tip("item:13404:0", False)
assert "+38.5 DPS|r  |cffffd100BiS|r" in tip and "Dungeon:|r |cff1eff00+27.4 DPS|r" in tip and "Leveln" not in tip, tip
tip = G.Tip("item:13965:0", False)  # trinket: list values against each slot, the place once
assert tip.count("vs leerer Slot") == 2 and tip.count("+13.1 DPS") == 2 and tip.count("Platz 5") == 1, tip
assert "Dungeon:" in G.Tip("item:2", False) and "Platz" not in G.Tip("item:2", False)  # not on the list
assert "Enhancement, Dungeon" in G.Tip("item:13404:0", True)
# raid drops count for list and place until their switch is off
with_raid = G.StormScore.Bis.Info("item:278931:0").raid.rank
assert with_raid <= 5 and any(r.item.id == 278931 for r in G.BisSlot("chest")[0].values())
place = G.StormScore.Bis.Info("item:22409:0").raid.rank
lua.execute("StormScoreAccount.bisHide = { raid = true }")
off = G.StormScore.Bis.Info("item:278931:0").raid
assert off.rank is None and off.gain > 0, "the gain stays, the place goes"
assert not any(r.item.cat == "raid" for r in G.BisSlot("chest")[0].values())
assert G.StormScore.Bis.Info("item:22409:0").raid.rank < place
lua.execute("StormScoreAccount.bisHide = nil")
# hit of the sheet secret (in combat): the last seen talent hit, no error
lua.execute("GetHitModifier = function() return 6 end")
seen = G.StormScore.Bis.Gear()
lua.execute("GetHitModifier = function() return {} end issecretvalue = function(v) return type(v) == 'table' end StormScore.Score:ClearCache()")
now = G.StormScore.Bis.Gear()
assert (now.hit, now.talent) == (seen.hit, seen.talent) and seen.talent > 0, (now.hit, seen.hit)
assert "Dungeon:" in G.Tip("item:13965:0", False)
lua.execute("GetHitModifier, issecretvalue = nil, nil StormScore.Score:ClearCache()")
# dungeon mode: own values and a hit cap of 5 %, remembered; the tooltip stays on raid
raid_gain = G.BisSlot("head")[0][1].gain
mask_raid = G.StormScore.Bis.ItemGain("item:13404:0")
lua.execute("for _, w in ipairs(ALL) do if w.key == 'dungeon' and w.mode then w.scripts.OnClick() end end")
assert G.StormScoreAccount.bisMode == "dungeon" and "von 5 %" in G.Texts()
mask_dungeon = [r.gain for r in G.BisSlot("head")[0].values() if r.item.id == 13404][0]
assert abs(mask_dungeon - mask_raid) > 0.5 and abs(G.StormScore.Bis.ItemGain("item:13404:0") - mask_raid) < 1e-9
lua.execute("for _, w in ipairs(ALL) do if w.key == 'raid' and w.mode then w.scripts.OnClick() end end")
assert G.StormScoreAccount.bisMode is None and abs(G.BisSlot("head")[0][1].gain - raid_gain) < 1e-9
lua.execute("for _, w in ipairs(ALL) do if w.key == 'dungeons' and w.scripts.OnClick then w.scripts.OnClick() end end")
assert "Ein Run bringt im Schnitt" in G.Texts()
# enchant tab: gain against the worn enchant, price of the materials, materials in the tooltip
lua.execute("""Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) if id ~= 11737 then return 10000 end end } } }
	GetInventoryItemLink = function(_, slot) return ({ [10] = 'item:17007:927:0', [16] = 'item:280056::0' })[slot] end
	function Click(key) for _, w in ipairs(ALL) do if w.key == key and w.scripts.OnClick then w.scripts.OnClick() end end end
	function Hover(id) LINES = {} GameTooltip.AddDoubleLine = function(_, l, r) LINES[#LINES + 1] = l .. ' ' .. r end
		for _, w in ipairs(ALL) do if w.enchant and w.enchant.id == id then w.scripts.OnEnter(w) end end return table.concat(LINES, ' # ') end
	function PickLeft(text) for _, w in ipairs(ALL) do if w.name and type(w.name) == 'table' and w.name.text == text and w.mark then w.scripts.OnClick(w) end end end
	Click('enchants')""")
text = G.Texts()
assert "Lesser Arcanum of Voracity" in text and "ab " in text and "+5.3 DPS" in text and "Gerade ist nichts drauf." in text, text
assert "kein Preis" in G.Hover(1509) and G.Hover(1509).count(" # ") == 3
assert "Wird ersetzt: Mask of the Unforgiven +38.5 DPS. Lieber günstig verzaubern." in G.Texts()
lua.execute("PickLeft('Hände')")
text = G.Texts()
assert "angelegt" in text and "+2.3 DPS" in text and "Minor Haste  |cff73d973günstig|r" in text, text
assert "13|cffffd100g|r 33|cffc7c7cfs|r je DPS mehr" in text, text  # 15 Str against the cheaper Minor Haste
lua.execute("Click('slots') PickLeft('Kopf')")
assert "Herstellbar: Lederverarbeitung · |cff73d973AH|r 1|cffffd100g|r · Material 108|cffffd100g|r" in G.Texts(), G.Texts()  # buying is cheaper here
# right click: materials on an Auctionator list, counted together, vendor goods left out; left click: search or copy
lua.execute("""local v1 = Auctionator.API.v1
	for _, e in ipairs(StormScore.BIS.craft[252605]) do ITEMS[e[1]] = { "Mat" .. e[1], "", 0, {}, 0 } end
	v1.ConvertToSearchString = function(_, t) return '"' .. t.searchString .. '";' .. t.quantity end
	v1.ConvertFromSearchString = function(_, s) local n, q = s:match('^"(.*)";(%d+)$') return { searchString = n, quantity = tonumber(q) } end
	v1.GetShoppingListItems = function() return LISTED or error("List does not exist") end
	v1.CreateShoppingList = function(_, name, terms) LISTNAME, LISTED = name, terms end
	v1.MultiSearchExact = function(_, names) SEARCHED = table.concat(names, ",") end
	function Row(id, button) for _, w in ipairs(ALL) do if w.id == id and w.itemName and not w.enchant and w.scripts.OnClick then return w.scripts.OnClick(w, button) end end error("no row " .. id) end""")
lua.execute("Row(252605, 'RightButton')")
assert G.LISTNAME == "StormScore Material" and list(G.LISTED.values()) == ['"Mat8170";20', '"Mat15416";40', '"Mat12810";12', '"Mat15407";4', '"Mat249429";10', '"Mat248825";20'], list(G.LISTED.values())
assert "Vom Händler: 2x Mat14341." in G.printed[len(G.printed)], list(G.printed.values())
lua.execute("Row(252605, 'RightButton')")
assert len(G.LISTED) == 6 and G.LISTED[1] == '"Mat8170";40'
lua.execute("Row(252605, 'LeftButton')")
assert G.SEARCHED is None and "Strg+C kopiert, Escape schließt" in G.Texts()
lua.execute("AuctionHouseFrame = CreateFrame() AuctionHouseFrame:Show() Row(252605, 'LeftButton')")
assert G.SEARCHED == "Black Dragonscale Helm", G.SEARCHED
lua.execute("""Click('enchants') PickLeft('Hände') LISTED = nil
	for _, w in ipairs(ALL) do if w.enchant and w.enchant.id == 927 then E = w end end
	for _, m in ipairs(E.enchant.mats) do ITEMS[m[1]] = { "Mat" .. m[1], "", 0, {}, 0 } end
	E.scripts.OnClick(E, 'LeftButton') E.scripts.OnClick(E, 'RightButton')""")
assert G.SEARCHED.startswith("Mat") and len(G.LISTED) == G.SEARCHED.count(",") + 1, (G.SEARCHED, list(G.LISTED.values()))
lua.execute("AuctionHouseFrame = nil Click('slots') PickLeft('Waffe')")
assert "Verzauberung: Spellblasting (+25 DPS), günstig Fiery Weapon (+14 DPS)" in G.Texts()
lua.execute("StormScore.Bis.Toggle()")
assert not G.StormScoreBis.shown
lua.execute("StormScore.OpenSettings('Tooltip')") if not G.StormScoreSettings.shown else None
lua.execute("for _, w in ipairs(ALL) do if w.label and w.label.text == 'BiS-Liste' and w.scripts.OnClick then w.scripts.OnClick() end end")
assert G.StormScoreBis.shown and not G.StormScoreSettings.shown
# enchants do not count: the worn item is judged by its bare stats; a worn item with another random suffix is not the simmed one
lua.execute("""OLDPAWN = PawnGetItemData
	PawnGetItemData = function() return { Stats = { Intellect = 50 }, UnenchantedStats = { Intellect = 10 } } end
	BARE = StormScore.Score._pawnValue("item:1", StormScore.SCALES.RAID) / StormScore.Raid.Value({ Intellect = 1 })
	GetInventoryItemLink = function(_, slot) return slot == 5 and CHEST or nil end
	CHEST = "item:10070:913:::::::60:1489::1:1:12723:1:28:5239:::::" SIMMED = StormScore.Bis.Gear()[5].simmed
	CHEST = "item:10070:913:::::::60:1489::1:1:12724:1:28:5239:::::" OTHER = StormScore.Bis.Gear()[5].simmed
	PawnGetItemData = OLDPAWN""")
assert abs(G.BARE - 10) < 1e-9 and G.SIMMED is True and G.OTHER is False, (G.BARE, G.SIMMED, G.OTHER)
print("stormscore ok,", total, "in-game tests")
