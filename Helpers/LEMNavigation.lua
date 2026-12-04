local _, addonTable = ...

local LEM = addonTable.LEM or LibStub("LibEQOLEditMode-1.0")
local L = addonTable.L

local TAB_HEIGHT = 32
local TAB_ROW_STEP = 34
local TAB_GAP = 8
local TABS_TOP = 0

local ACTION_BUTTON_HEIGHT = 23
local ACTION_ROW_STEP = 29
local ACTION_COL_GAP = 6

local function makeAdapter(dialog)
    local adapter = {}
    local panel = CreateFrame("Frame", nil, dialog)
    panel:SetPoint("TOPLEFT", dialog, "TOPLEFT", 16, -35)
    panel:Hide()

    local rows = CreateFrame("Frame", nil, panel)
    local rowsTopOffset = 40
    rows:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -rowsTopOffset)

    local view = LEM.internal:CreateSettingsView(rows)
    local empty = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    empty:SetPoint("TOPLEFT", rows, "TOPLEFT", 0, -4)

    local actions = CreateFrame("Frame", nil, panel)
    actions:SetHeight(1)
    actions:Hide()

    local tabButtons = {}
    local actionButtons = {}
    local actionsHeight = 0

    function adapter:GetActionButtons()
        if dialog.GetNavigationButtons then
            local btns = dialog:GetNavigationButtons()
            if btns then return btns end
        end
        if self.frame and LEM.internal and LEM.internal.GetFrameButtons then
            return LEM.internal:GetFrameButtons(self.frame) or {}
        end
        return {}
    end

    function adapter:DrawActions()
        local buttons = self:GetActionButtons()
        local compact = #buttons > 3
        local columns = compact and 2 or 1
        local panelWidth = panel:GetWidth()
        local width = (panelWidth - (columns - 1) * ACTION_COL_GAP) / columns

        for index, data in ipairs(buttons) do
            local button = actionButtons[index]
            if not button then
                button = CreateFrame("Button", nil, actions, "UIPanelButtonTemplate")
                button:SetHeight(ACTION_BUTTON_HEIGHT)
                button:SetScript("OnEnter", function(btn)
                    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
                    GameTooltip:SetText(btn:GetText())
                    GameTooltip:Show()
                end)
                button:SetScript("OnLeave", GameTooltip_Hide)
                actionButtons[index] = button
            end

            local col = (index - 1) % columns
            local row = math.floor((index - 1) / columns)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", actions, "TOPLEFT", col * (width + ACTION_COL_GAP), -row * ACTION_ROW_STEP)
            button:SetWidth(width)
            button:SetText(data.text)
            button:SetScript("OnClick", data.click)
            button:Show()
        end

        for index = #buttons + 1, #actionButtons do
            actionButtons[index]:Hide()
            actionButtons[index]:SetScript("OnClick", nil)
        end

        local height = #buttons > 0 and (math.ceil(#buttons / columns) * ACTION_ROW_STEP - (ACTION_ROW_STEP - ACTION_BUTTON_HEIGHT)) or 0
        actions:SetWidth(panelWidth)
        actions:SetHeight(math.max(1, height))
        actions:SetShown(height > 0)
        actionsHeight = height > 0 and (height + 12) or 0
    end

    function adapter:UpdateTabStates()
        if not self.categories then return end
        for index, category in ipairs(self.categories) do
            local button = tabButtons[index]
            if button and button:IsShown() then
                local isSelected = (self.selected == category)
                if _G.PanelTemplates_SelectTab and _G.PanelTemplates_DeselectTab then
                    if isSelected then
                        _G.PanelTemplates_SelectTab(button)
                    else
                        _G.PanelTemplates_DeselectTab(button)
                    end
                end
                local fs = button:GetFontString()
                if fs then
                    fs:SetTextColor(1, isSelected and 0.82 or 1, isSelected and 0 or 1)
                end
            end
        end
    end

    function adapter:DrawTabs()
        for _, button in ipairs(tabButtons) do
            button:Hide()
        end

        if not self.categories or #self.categories == 0 then
            return 0
        end

        local x, y = 0, 0
        local maxWidth = panel:GetWidth()

        for index, category in ipairs(self.categories) do
            local button = tabButtons[index]
            if not button then
                button = CreateFrame("Button", nil, panel, "PanelTopTabButtonTemplate")
                button:SetHeight(TAB_HEIGHT)
                -- Width and wrapping are owned by this fixed navigation strip.
                button:SetScript("OnShow", nil)
                button:UnregisterEvent("DISPLAY_SIZE_CHANGED")
                button:SetScript("OnClick", function(btn)
                    self.selected = btn.category
                    self:UpdateTabStates()
                    self:Render()
                end)
                tabButtons[index] = button
            end

            button.category = category
            button:SetText(category.name)

            if _G.PanelTemplates_TabResize then
                _G.PanelTemplates_TabResize(button, 0, nil, 66, maxWidth - TAB_GAP)
            end

            local buttonWidth = button:GetWidth()
            if x > 0 and x + buttonWidth + TAB_GAP > maxWidth then
                x, y = 0, y + TAB_ROW_STEP
            end

            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", panel, "TOPLEFT", x, TABS_TOP - y)
            button:Show()

            x = x + buttonWidth + TAB_GAP
        end

        self:UpdateTabStates()
        return y + TAB_HEIGHT + 8
    end

    local function PinDialogTopEdge()
        if not dialog or not dialog.GetTop then return end

        local top = dialog:GetTop()
        if not top then return end

        local uiTop = UIParent and UIParent:GetTop() or GetScreenHeight()
        local yOffset = top - uiTop

        local left = dialog.GetLeft and dialog:GetLeft()
        local right = dialog.GetRight and dialog:GetRight()

        if left then
            dialog:ClearAllPoints()
            dialog:SetPoint("TOPLEFT", UIParent, "TOPLEFT", left, yOffset)
        elseif right then
            local uiRight = UIParent and UIParent:GetRight() or GetScreenWidth()
            dialog:ClearAllPoints()
            dialog:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", right - uiRight, yOffset)
        end
    end

    function adapter:Render()
        self:UpdateTabStates()

        local settings = dialog:GetNavigationSettings() or {}
        local matches = {}

        for _, setting in ipairs(settings) do
            local category = self.categoryByGroup[setting.parentId]
            if category and view:IsSettingShown(setting) then
                if category == self.selected then
                    matches[#matches + 1] = setting
                end
            end
        end

        view:Render(matches, dialog.selection)
        empty:SetText("No matching settings")
        empty:SetShown(#matches == 0)

        local contentHeight = math.max(rows:GetHeight(), 22)
        actions:ClearAllPoints()
        actions:SetPoint("TOPLEFT", rows, "BOTTOMLEFT", 0, -8)

        panel:SetHeight(rowsTopOffset + contentHeight + actionsHeight)
        PinDialogTopEdge()
        dialog:SetHeight(panel:GetHeight() + 56)
    end

    function adapter:Activate(frame, options)
        local scope = options.scopeKey or dialog.mode
        local changed = not self.active or self.frame ~= frame
            or self.scopeKey ~= scope or self.stateKey ~= options.stateKey
            or self.categories ~= options.categories

        self.active = false
        self.frame, self.scopeKey, self.stateKey = frame, scope, options.stateKey
        self.categories = options.categories
        self.categoryByGroup = {}
        if changed then
            self.selected = self.categories and self.categories[1]
        end

        local width = options.width or 360
        dialog:SetWidth(width)
        panel:SetWidth(width - 32)
        rows:SetWidth(panel:GetWidth())

        for _, category in ipairs(self.categories or {}) do
            for _, group in ipairs(category.groups or {}) do
                self.categoryByGroup[group] = category
            end
        end

        local tabsHeight = self:DrawTabs()
        rowsTopOffset = math.abs(TABS_TOP) + tabsHeight
        rows:ClearAllPoints()
        rows:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -rowsTopOffset)

        self:DrawActions()

        self.active = true
        panel:Show()
        self:Render()
    end

    function adapter:Queue()
        if self.pending then return end
        local pending = {}
        self.pending = pending
        C_Timer.After(0, function()
            if self.pending ~= pending then return end
            self.pending = nil
            if self.active then self:Render() end
        end)
    end

    function adapter:Deactivate()
        self.active, self.pending = false, nil
        view:Release()
        panel:Hide()
    end

    return adapter
end

LEM:SetSettingsNavigationFactory(makeAdapter)