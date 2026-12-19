local SS = StormScore
if not (Baganator and Baganator.API and Baganator.API.RegisterCornerWidget) then return end

local function IsGear(link)
	local getInstant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
	local classID = getInstant and select(6, getInstant(link))
	return classID == Enum.ItemClass.Armor or classID == Enum.ItemClass.Weapon
end

-- Baganator calls onUpdate(widget, details): true = show, false = hide, nil = data not ready, ask again later.
local retries = {}
local function Levels(link)
	if not (link and IsGear(link)) then return false end
	local levels = SS.Chevrons:LevelsFor(link)
	if not levels then
		-- Pawn/item data may still be loading; give up after a few tries (e.g. items Pawn can't rate)
		retries[link] = (retries[link] or 0) + 1
		if retries[link] > 5 then return false end
		return nil
	end
	return levels
end

Baganator.API.RegisterCornerWidget("StormScore", "stormscore", function(widget, details)
	if not SS.Settings().bags then return false end
	local levels = Levels(details.itemLink)
	if not levels then return levels end
	return widget:SetLevels(levels)
end, function(itemButton)
	return SS.Chevrons:New(itemButton, 1)
end, { corner = "bottom_right", priority = 1 })

-- For Baganator's "upgrades" search/category
Baganator.API.RegisterUpgradePlugin("StormScore", "stormscore", function(link)
	local levels = Levels(link)
	if not levels then return levels end
	return levels.ENH > 0 or levels.RESTO > 0
end)

local pending = false
function SS.OnScoresChanged()
	wipe(retries)
	if pending then return end
	pending = true
	C_Timer.After(0.2, function()
		pending = false
		Baganator.API.RequestItemButtonsRefresh()
	end)
end
