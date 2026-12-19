local SS = StormScore
-- EllesmereUI look, same as Oathbreaker's windows; plain fallbacks when EllesmereUI is off
local Style = {}
SS.Style = Style

local function EUI() return EllesmereUI end
Style.CLOSE_ICON = "Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-close.png"

function Style.Accent()
	local E = EUI()
	if E and E.GetAccentColor then return E.GetAccentColor() end
	local c = E and E.ELLESMERE_GREEN
	if c then return c.r, c.g, c.b end
	return 12 / 255, 210 / 255, 157 / 255
end

function Style.Font(parent, size, alpha)
	local E = EUI()
	if E and E.MakeFont then return E.MakeFont(parent, size, nil, 1, 1, 1, alpha or 1) end
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFont(STANDARD_TEXT_FONT, size, "")
	fs:SetTextColor(1, 1, 1, alpha or 1)
	return fs
end

function Style.Border(frame, a)
	local E = EUI()
	if E and E.MakeBorder then return E.MakeBorder(frame, 1, 1, 1, a) end
	for _, p in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1 }, { "TOPRIGHT", "BOTTOMRIGHT", 1 } }) do
		local t = frame:CreateTexture(nil, "BORDER")
		t:SetColorTexture(1, 1, 1, a)
		t:SetPoint(p[1]); t:SetPoint(p[2])
		if p[3] then t:SetWidth(1) else t:SetHeight(1) end
	end
end

function Style.Hairline(parent, a, b, y)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetHeight(1)
	line:SetPoint(a, 0, y)
	line:SetPoint(b, 0, y)
	line:SetColorTexture(1, 1, 1, 0.07)
	return line
end

-- dark panel with 1px border and the accent line on top; call f.PaintAccent() to refresh the colour
function Style.Panel(f)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.077, 0.068, 0.058, 0.97)
	Style.Border(f, 0.15)
	local top = f:CreateTexture(nil, "ARTWORK")
	top:SetHeight(2)
	top:SetPoint("TOPLEFT", 1, -1)
	top:SetPoint("TOPRIGHT", -1, -1)
	function f.PaintAccent()
		local r, g, b = Style.Accent()
		top:SetColorTexture(r, g, b, 0.85)
	end
	f.PaintAccent()
end

function Style.Movable(f)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetClampedToScreen(true)
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
end

function Style.Button(parent, text, width, height)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width, height or 28)
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.089, 0.080, 0.072, 0.6)
	Style.Border(b, 0.3)
	b.label = Style.Font(b, height and height < 24 and 13 or 12, 0.6)
	b.label:SetPoint("CENTER")
	b.label:SetText(text)
	b:SetScript("OnEnter", function(self) self.label:SetTextColor(Style.Accent()) end)
	b:SetScript("OnLeave", function(self) self.label:SetTextColor(1, 1, 1, 0.6) end)
	return b
end

function Style.Close(parent, onClick)
	local close = CreateFrame("Button", nil, parent)
	close:SetSize(12, 12)
	close:SetHitRectInsets(-8, -8, -8, -8)
	close.icon = close:CreateTexture(nil, "OVERLAY")
	close.icon:SetAllPoints()
	if EUI() then close.icon:SetTexture(Style.CLOSE_ICON) else close.icon:SetTexture("Interface\\Buttons\\UI-StopButton") end
	close.icon:SetAlpha(0.7)
	close:SetScript("OnEnter", function(self) self.icon:SetAlpha(1) end)
	close:SetScript("OnLeave", function(self) self.icon:SetAlpha(0.7) end)
	close:SetScript("OnClick", onClick)
	return close
end

-- scroll area inside page (anchor it yourself); returns it, its content frame and update(), to call when the content's height changed
function Style.Scroll(page, width, step)
	local scroll = CreateFrame("ScrollFrame", nil, page)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetWidth(width)
	scroll:SetScrollChild(child)
	local E = EUI()
	if E and E.AttachSmoothScrollbar then
		local _, to = E.AttachSmoothScrollbar(scroll, { child = child, step = step })
		return scroll, child, function() to(scroll:GetVerticalScroll()) end
	end
	local function to(y) scroll:SetVerticalScroll(math.max(0, math.min(math.max(0, child:GetHeight() - scroll:GetHeight()), y))) end
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta) to(self:GetVerticalScroll() - delta * step) end)
	return scroll, child, function() to(scroll:GetVerticalScroll()) end
end

-- switch track drawn on row (right edge); returns the click area with .Paint(on)
function Style.Toggle(row)
	local toggle = CreateFrame("Button", nil, row)
	toggle:SetAllPoints(row)
	local track = row:CreateTexture(nil, "ARTWORK")
	track:SetSize(34, 16)
	track:SetPoint("RIGHT", -18, 0)
	local knob = row:CreateTexture(nil, "OVERLAY")
	knob:SetSize(12, 12)
	function toggle.Paint(on)
		local r, g, b = Style.Accent()
		if on then
			track:SetColorTexture(r, g, b, 0.75)
			knob:SetColorTexture(1, 1, 1, 1)
		else
			track:SetColorTexture(0.267, 0.267, 0.267, 0.65)
			knob:SetColorTexture(1, 1, 1, 0.5)
		end
		knob:ClearAllPoints()
		knob:SetPoint(on and "RIGHT" or "LEFT", track, on and "RIGHT" or "LEFT", on and -2 or 2, 0)
	end
	local hover = row:CreateTexture(nil, "BACKGROUND")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, 0.04)
	hover:Hide()
	toggle:SetScript("OnEnter", function() hover:Show() end)
	toggle:SetScript("OnLeave", function() hover:Hide() end)
	return toggle
end

-- "- value +" at the row's right edge; returns show() that repaints the value
function Style.Stepper(row, text, change)
	local less, more = Style.Button(row, "-", 20, 20), Style.Button(row, "+", 20, 20)
	local value = Style.Font(row, 12, 0.9)
	value:SetWidth(64)
	more:SetPoint("RIGHT", -18, 0)
	value:SetPoint("RIGHT", more, "LEFT", 0, 0)
	less:SetPoint("RIGHT", value, "LEFT", 0, 0)
	local function show() value:SetText(text()) end
	less:SetScript("OnClick", function() change(-1); show() end)
	more:SetScript("OnClick", function() change(1); show() end)
	return show
end

-- copper as coloured "12g 50s" (copper only below 1 silver)
function Style.Money(copper)
	copper = math.floor(copper + 0.5)
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local G, S, C = "|cffffd100g|r", "|cffc7c7cfs|r", "|cffeda55fc|r"
	if g > 0 then return s > 0 and ("%d%s %d%s"):format(g, G, s, S) or ("%d%s"):format(g, G) end
	if s > 0 then return ("%d%s"):format(s, S) end
	return ("%d%s"):format(c, C)
end
