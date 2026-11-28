local _, ns = ...
-- Flat panels, restrained gold accents and readable rows, matching the user's
-- Manager addons. No dependency on their globals, artwork or widget libraries.
local UI = {}
ns.UI = UI
UI.colors = {
    background = {0.06, 0.05, 0.03, 0.98}, panel = {0.105, 0.085, 0.055, 1},
    line = {0.32, 0.26, 0.16, 1}, gold = {0.94, 0.79, 0.43},
    text = {0.93, 0.89, 0.81}, muted = {0.67, 0.63, 0.54},
    green = {0.49, 0.80, 0.52}, blue = {0.40, 0.70, 1}, red = {1, 0.48, 0.37},
}
local C = UI.colors
local backdrop = {bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1}
function UI.Paint(frame, background, border)
    frame:SetBackdrop(backdrop)
    frame:SetBackdropColor(unpack(background or C.panel))
    frame:SetBackdropBorderColor(unpack(border or C.line))
end
function UI.Panel(parent, name, background)
    local frame = CreateFrame("Frame", name, parent, "BackdropTemplate")
    UI.Paint(frame, background)
    return frame
end
function UI.Text(parent, size, color)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFont("Fonts\\FRIZQT__.TTF", size or 12, "")
    text:SetTextColor(unpack(color or C.text))
    text:SetJustifyH("LEFT")
    return text
end
-- height/size are optional (compact buttons: 20 px high, 10 pt).
function UI.Button(parent, label, width, action, danger, height, size)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, height or 28)
    button.label = UI.Text(button, size or 11)
    button.label:SetPoint("CENTER")
    button:SetFontString(button.label)
    local padding = (height and height < 20) and 6 or (height and height < 24) and 16 or 24
    local setText = button.SetText
    function button:SetText(text)
        setText(self, text)
        self:SetWidth(math.max(width, math.ceil(self.label:GetStringWidth()) + padding))
    end
    button:SetText(label)
    local function Paint()
        local enabled = button:IsEnabled()
        local bg = danger and {0.23, 0.09, 0.055, 1} or {0.15, 0.12, 0.07, 1}
        UI.Paint(button, bg, button.hover and C.gold or C.line)
        button.label:SetTextColor(unpack(danger and {1, 0.80, 0.66} or C.text))
        button:SetAlpha(enabled and 1 or 0.40)
    end
    button:SetScript("OnEnter", function() button.hover = true; Paint() end)
    button:SetScript("OnLeave", function() button.hover = false; Paint() end)
    button:SetScript("OnEnable", Paint)
    button:SetScript("OnDisable", Paint)
    button:SetScript("OnClick", action)
    Paint()
    return button
end
function UI.Check(parent)
    local check = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
    check:SetSize(18, 18)
    UI.Paint(check, C.background, {0.54, 0.45, 0.28, 1})
    local mark = check:CreateTexture(nil, "ARTWORK")
    mark:SetColorTexture(0.94, 0.79, 0.43, 1)
    mark:SetPoint("TOPLEFT", 4, -4); mark:SetPoint("BOTTOMRIGHT", -4, 4)
    check:SetCheckedTexture(mark)
    return check
end
