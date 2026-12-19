local ADDON = ...
local SS = StormScore
local ICON = "Interface\\Icons\\Ability_Shaman_Stormstrike"

local function tooltip(tip)
	tip:AddLine(ADDON)
	local data = SS.Report.Data()
	if data then
		tip:AddLine(SS.Report.Headline(data), 1, 1, 1)
		for i = 1, math.min(3, #data.rows) do
			tip:AddDoubleLine(data.rows[i].name, ("%.1f %%"):format(data.rows[i].share * 100), 0.62, 0.62, 0.62, 1, 1, 1)
		end
	end
	tip:AddLine("Linksklick: Auswertung", 0.62, 0.62, 0.62)
	tip:AddLine("Rechtsklick: Einstellungen", 0.62, 0.62, 0.62)
	tip:AddLine("Shift+Klick: BiS-Liste", 0.62, 0.62, 0.62)
end

-- LibDBIcon keeps the position in StormScoreAccount.minimap; the switch lives with the other settings
function SS.ApplyMinimap()
	local lib = LibStub("LibDBIcon-1.0")
	if SS.Settings().minimap then lib:Show(ADDON) else lib:Hide(ADDON) end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
	local launcher = LibStub("LibDataBroker-1.1"):NewDataObject(ADDON, { type = "launcher", text = ADDON, icon = ICON,
		OnClick = function(_, mouse)
			if IsShiftKeyDown() then SS.Bis.Toggle() else SS.OpenSettings(mouse == "RightButton" and "Tooltip" or SS.Report.MAIN) end
		end,
		OnTooltipShow = tooltip })
	StormScoreAccount.minimap = StormScoreAccount.minimap or {}
	StormScoreAccount.minimap.hide = not SS.Settings().minimap
	LibStub("LibDBIcon-1.0"):Register(ADDON, launcher, StormScoreAccount.minimap)
end)
