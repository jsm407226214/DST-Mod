-- 可拖动悬浮按钮：打开/关闭吞噬者背包控制面板
local ImageButton = require "widgets/imagebutton"
local PANEL_UI = (STRINGS.DP_DevourerPack and STRINGS.DP_DevourerPack.PANEL) or {}
local SAVE_KEY = "devourer_pack_float_btn"
local DEFAULT_X = 300
local DEFAULT_Y = 120
local MARGIN = 40

-- 按钮挂在 playerhud 上，坐标空间和屏幕像素基本 1:1(HUD 的 GetScale() 为 1)
-- RESOLUTION_X/Y 是 1280×720 的固定设计常量，不能拿来当屏幕边界，否则只能在左下角拖动
local function ClampPos(ui, x, y)
    local sw, sh = TheSim:GetScreenSize()
    local scale = (ui.parent ~= nil and ui.parent:GetScale().x) or 1
    if scale <= 0 then scale = 1 end
    local max_x, max_y = sw / scale - MARGIN, sh / scale - MARGIN
    return math.clamp(x, MARGIN, math.max(MARGIN, max_x)), math.clamp(y, MARGIN, math.max(MARGIN, max_y))
end

local function SavePos(pos)
    TheSim:SetPersistentString(SAVE_KEY, string.format("%.1f,%.1f", pos.x, pos.y), false)
end

local function LoadPos(btn)
    TheSim:GetPersistentString(SAVE_KEY, function(success, data)
        if btn == nil or btn.parent == nil then return end
        local x, y = DEFAULT_X, DEFAULT_Y
        if success and data then
            x, y = data:match("([^,]+),([^,]+)")
            x, y = tonumber(x) or DEFAULT_X, tonumber(y) or DEFAULT_Y
        end
        -- 分辨率/HUD 缩放变过，存档坐标可能已经出屏，这里夹回来
        btn:SetPosition(ClampPos(btn, x, y))
        btn.o_pos = btn:GetLocalPosition()
    end)
end

local function HasPack(player)
    local inv = player and player.replica and player.replica.inventory
    if inv == nil then return false end
    for _, item in pairs(inv:GetEquips() or {}) do
        if item ~= nil and item.prefab == "devourer_pack" then return true end
    end
    return false
end

AddClassPostConstruct("screens/playerhud", function(self)
    local btn = self:AddChild(ImageButton("images/inventoryimages/queen_clap_icon_atlas.xml",
        "queen_clap_icon_2.tex", "queen_clap_icon_2.tex"))
    btn:SetScale(0.8)
    btn:SetPosition(DEFAULT_X, DEFAULT_Y)
    btn:SetHoverText(PANEL_UI.FLOAT_BUTTON_HOVER or "打开吞噬者背包面板")
    btn:Hide()
    self.devourer_float_btn = btn
    LoadPos(btn)

    btn:SetOnClick(function()
        if btn._drag_moved then
            btn._drag_moved = false
            return
        end
        if self.ToggleDevourerPackControlPanel ~= nil then
            self:ToggleDevourerPackControlPanel()
        end
    end)

    local function StopDrag()
        if btn._movehandler ~= nil then
            btn._movehandler:Remove()
            btn._movehandler = nil
        end
    end

    local old_mb = btn.OnMouseButton
    btn.OnMouseButton = function(ui, button, down, x, y)
        local ret = old_mb ~= nil and old_mb(ui, button, down, x, y) or false
        if button == MOUSEBUTTON_LEFT then
            if down then
                ui._drag_pos = ui:GetPosition()
                ui._drag_mouse = TheInput:GetScreenPosition()
                ui._drag_moved = false
                StopDrag()
                local parent_scale = (ui.parent ~= nil and ui.parent:GetScale().x) or 1
                ui._movehandler = TheInput:AddMoveHandler(function(mx, my)
                    local delta = (Vector3(mx, my, 0) - ui._drag_mouse) / parent_scale
                    if math.abs(delta.x) + math.abs(delta.y) > 8 then
                        ui._drag_moved = true
                    end
                    local new_x, new_y = ClampPos(ui, ui._drag_pos.x + delta.x, ui._drag_pos.y + delta.y)
                    ui:SetPosition(new_x, new_y)
                    -- 官方 ImageButton 在按下时把位置记进 o_pos，松开时 ResetPreClickPosition 会还原它，
                    -- 整段拖拽会被抹掉(表现为"拖了立刻弹回原位")。拖动过就同步 o_pos，让还原落在新位置上。
                    if ui._drag_moved then
                        ui.o_pos = ui:GetLocalPosition()
                    end
                    if TheInput:IsControlPressed(CONTROL_CANCEL) or not TheInput:IsMouseDown(MOUSEBUTTON_LEFT) then
                        StopDrag()
                        SavePos(ui:GetPosition())
                    end
                end)
            else
                StopDrag()
                SavePos(ui:GetPosition())
            end
        end
        return ret
    end

    self.inst:DoPeriodicTask(0.5, function()
        if btn.parent == nil then return end
        if HasPack(ThePlayer) then
            btn:Show()
        else
            btn:Hide()
            StopDrag()
        end
    end)
end)
