local SS = StormScore
local widgets = {}

local function LinkFor(kind, i)
	if QuestInfoFrame.questLog then return GetQuestLogItemLink(kind, i) end
	return GetQuestItemLink(kind, i)
end

local function Mark(index, link)
	local button = QuestInfo_GetRewardButton(QuestInfoFrame.rewardsFrame, index)
	if not button then return end
	-- the button knows what it shows; skinned quest frames may not keep Blizzard's index order
	if button.type and button.GetID and button:GetID() > 0 then link = LinkFor(button.type, button:GetID()) end
	local w = widgets[button]
	if not w then
		w = SS.Chevrons:New(button, 1)
		local icon = button.Icon or _G[(button:GetName() or "") .. "IconTexture"] or button
		w:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1)
		w:SetFrameLevel(button:GetFrameLevel() + 5)
		widgets[button] = w
	end
	local levels = SS.Chevrons:LevelsFor(link)
	if levels then w:SetLevels(levels) else w:Hide() end
end

local function OnShowRewards()
	for _, w in pairs(widgets) do w:Hide() end
	if not (SS.Settings().quest and QuestInfoFrame and QuestInfoFrame.rewardsFrame) then return end
	local choices, rewards
	if QuestInfoFrame.questLog then
		choices, rewards = GetNumQuestLogChoices(), GetNumQuestLogRewards()
	else
		choices, rewards = GetNumQuestChoices(), GetNumQuestRewards()
	end
	-- reward buttons are numbered choices first, then fixed rewards (same as Pawn)
	for i = 1, choices do Mark(i, LinkFor("choice", i)) end
	for i = 1, rewards do Mark(choices + i, LinkFor("reward", i)) end
end

hooksecurefunc("QuestInfo_Display", function(template)
	for _, el in ipairs(template and template.elements or {}) do
		if el == QuestInfo_ShowRewards then OnShowRewards() return end
	end
end)
