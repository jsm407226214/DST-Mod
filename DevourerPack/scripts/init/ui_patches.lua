-- UI 相关补丁：护目镜黑边、容器背景、灵魂物品取出限制、物品格特效

local add_utils = require("utils/add_utils")
local UIAnim = require("widgets/uianim")

-- 修复灵魂物品取出限制(客户端)
-- 问题：从吞噬者背包取出灵魂时，官方的 DesiredMaxTakeCountFunction 会限制数量
-- 解决方案：hook invslot.lua 的 OnControl 方法，绕过灵魂限制
AddClassPostConstruct("widgets/invslot", function(self)
    local old_OnControl = self.OnControl
    function self:OnControl(control, down, ...)
        -- 检查是否是点击操作
        if control == CONTROL_ACCEPT and not down then
            -- 检查是否是从吞噬者背包取出灵魂
            local container = self.container
            local container_item = self.container_item
            
            if container and container_item and container_item.prefab == "wortox_soul" then
                -- 检查容器是否是吞噬者背包
                if container.inst and container.inst.prefab == "devourer_pack" then
                    -- 直接调用取出方法，绕过数量限制
                    container:TakeActiveItemFromCountOfSlot(self.slot_number, 20)
                    TheFocalPoint.SoundEmitter:PlaySound("dontstarve/HUD/click_object")
                    return true
                end
            end
        end
        
        -- 默认行为
        return old_OnControl(self, control, down, ...)
    end
end)

-- 去除护目镜黑边(吞噬者背包自带夜视，不需要护目镜效果)
AddClassPostConstruct("widgets/gogglesover", function(self)
    local oldToggleGoggles = self.ToggleGoggles
    function self:ToggleGoggles(show, ...)
        if self.owner and self.owner.replica.inventory
            and self.owner.replica.inventory:EquipHasTag("devourer_pack") then
            show = false
        end
        return oldToggleGoggles(self, show, ...)
    end
end)

-- 背包背景：每种格子尺寸一张(官方同款边框，中间按网格尺寸预生成)
-- {宽, 高, 纵向补偿} —— 3x3/3x4 用官方原图，3x5+ 与 4x9 用官方 3x4 做 9-slice(只拉伸中间)
local BG_SIZE = {
    ["2x1"] = { 232, 184, -4 }, ["2x2"] = { 232, 256, -4 }, ["2x3"] = { 232, 332, -4 },
    ["2x4"] = { 232, 408, -4 }, ["2x5"] = { 232, 484, -4 }, ["2x6"] = { 232, 556, -4 },
    ["2x7"] = { 232, 632, -4 }, ["2x8"] = { 232, 708, -4 },
    ["3x3"] = { 308, 336, -1.0 }, ["3x4"] = { 308, 404, -0.5 }, ["3x5"] = { 308, 480, -0.5 },
    ["3x6"] = { 308, 556, -0.5 }, ["3x7"] = { 308, 632, -0.5 }, ["3x8"] = { 308, 708, -0.5 },
    ["4x9"] = { 396, 780, -0.5 },
}

local SLOT_SIZE = 75

-- 隐藏官方原始背景
local function HideVanillaBg(self)
    if self.bganim then self.bganim:Hide() end
    if self.bgimage then self.bgimage:Hide() end
    -- 别家 mod(如虚空异界)可能往容器里加/重新 Show 出 UIAnim 背景层；我们是自绘 dp_bg(Image)，不需要任何 UIAnim 背景，全部藏掉
    if self.children ~= nil then
        for child in pairs(self.children) do
            local ok, name = pcall(tostring, child)
            if ok and type(name) == "string" and name:sub(1, 6) == "UIAnim" and child ~= self.bganim then
                pcall(function() child:Hide() end)
            end
        end
    end
end

-- 创建背景图片(在 slots 之前添加，渲染在格子下层)
local function CreateBg(self)
    HideVanillaBg(self)

    local ok, img = pcall(function() return self:AddChild(Image("images/nine_bg_2x1.xml", "nine_bg_2x1.tex")) end)
    if not ok then
        add_utils.debug_print("[bg] create error:", img)
        return
    end
    self.dp_bg = img
    self.dp_bg_ready = true
    add_utils.debug_print("[bg] created")
end

-- 根据格子网格更新背景尺寸/位置
local function UpdateBg(self, widget)
    if not self.dp_bg_ready or not self.dp_bg then return end
    if not widget or not widget.slotpos or #widget.slotpos == 0 then return end

    HideVanillaBg(self)

    local min_x, max_x = widget.slotpos[1].x, widget.slotpos[1].x
    local min_y, max_y = widget.slotpos[1].y, widget.slotpos[1].y
    for i = 2, #widget.slotpos do
        local p = widget.slotpos[i]
        if p.x < min_x then min_x = p.x end
        if p.x > max_x then max_x = p.x end
        if p.y < min_y then min_y = p.y end
        if p.y > max_y then max_y = p.y end
    end

    -- 从 slotpos 反推列数/行数(格子无间隙，间距即格子宽)
    local cols = math.floor((max_x - min_x) / SLOT_SIZE + 0.5) + 1
    local rows = math.floor((max_y - min_y) / SLOT_SIZE + 0.5) + 1
    local key = string.format("%dx%d", cols, rows)
    local size = BG_SIZE[key]
    local draw_h
    if size then
        draw_h = size[2]
    else
        -- 缺失尺寸兜底：用同列数最大行数的背景纵向拉伸
        local fb_key = string.format("%dx%d", cols, 8)
        local fb = BG_SIZE[fb_key]
        if fb then
            key = fb_key
            size = fb
            draw_h = math.floor(fb[2] * rows / 8 + 0.5)
        else
            key = "4x9"
            size = BG_SIZE[key]
            draw_h = size[2]
        end
    end

    local cx = (min_x + max_x) / 2
    local cy = (min_y + max_y) / 2

    self.dp_bg:SetTexture("images/nine_bg_" .. key .. ".xml", "nine_bg_" .. key .. ".tex")
    self.dp_bg:SetSize(size[1], draw_h)
    self.dp_bg:SetPosition(cx, cy + (size[3] or 0), 0)
    self.dp_bg:Show()

    add_utils.debug_print(string.format("[bg] %dx%d -> %s size=%dx%d pos=(%.0f,%.0f)", cols, rows, key, size[1], draw_h, cx, cy + (size[3] or 0)))
end

-- ===== 背包窗口右键拖拽(自己实现) =====
-- 能力勋章的 "Drag Container" 把拖拽把手挂在官方 bgimage/bganim 上，而这两个被我们隐藏、
-- 换成了自绘的 dp_bg(隐藏控件拿不到 focus，它的拖拽对我们静默失效)→ 这里在 dp_bg 上做一份。
-- 坐标按客户端本地存档记住(和悬浮按钮同一个路子)，拖过之后就不再套用按等级算的居中位置。
local CONTAINER_POS_KEY = "devourer_pack_container_pos"
local CONTAINER_MARGIN = 100
local CONTAINER_SAVED_POS = nil
local CONTAINER_POS_LOADING = false

local function ContainerParentScale(widget)
    local p = widget.parent
    local scale = (p ~= nil and p:GetScale().x) or 1
    return scale > 0 and scale or 1
end

-- 背包是 side widget：父节点 containerroot_side 锚在"屏幕右边缘 + 垂直中点"
-- (controls.lua:285-290 的 SetHAnchor/SetVAnchor + SetHUDSize 给的缩放)，
-- 所以它的局部坐标就是：x=0 右边缘、负 x 往屏幕里；y=0 垂直中点。
-- 按这个锚点夹边界，不用猜 HUD 世界原点是左下还是中心。
local function ClampContainerToScreen(widget)
    local scale = ContainerParentScale(widget)
    local w, h = TheSim:GetScreenSize()
    local margin = CONTAINER_MARGIN / scale
    local pos = widget:GetPosition()
    local x = math.clamp(pos.x, -(w / scale) + margin, -margin)
    local y = math.clamp(pos.y, -(h * .5 / scale) + margin, h * .5 / scale - margin)
    if x ~= pos.x or y ~= pos.y then
        widget:SetPosition(x, y, 0)
    end
end

local function SaveContainerPos(pos)
    CONTAINER_SAVED_POS = Vector3(pos.x, pos.y, 0)
    TheSim:SetPersistentString(CONTAINER_POS_KEY, string.format("%.1f,%.1f", pos.x, pos.y), false)
end

local function LoadContainerPos(onloaded)
    if CONTAINER_SAVED_POS ~= nil or CONTAINER_POS_LOADING then return end
    CONTAINER_POS_LOADING = true
    TheSim:GetPersistentString(CONTAINER_POS_KEY, function(success, data)
        CONTAINER_POS_LOADING = false
        if success and data ~= nil then
            local x, y = data:match("([^,]+),([^,]+)")
            x, y = tonumber(x), tonumber(y)
            if x ~= nil and y ~= nil then
                CONTAINER_SAVED_POS = Vector3(x, y, 0)
            end
        end
        if CONTAINER_SAVED_POS ~= nil then
            onloaded(CONTAINER_SAVED_POS)
        end
    end)
end

local function StopContainerDrag(widget, save)
    if widget.dp_movehandler ~= nil then
        widget.dp_movehandler:Remove()
        widget.dp_movehandler = nil
    end
    widget.dp_drag_startpos = nil
    widget.dp_drag_startmouse = nil
    if save then
        SaveContainerPos(widget:GetPosition())
    end
end

local function StartContainerDrag(widget)
    if widget.dp_movehandler ~= nil then return end
    widget.dp_drag_startpos = widget:GetPosition()
    widget.dp_drag_startmouse = TheInput:GetScreenPosition()
    local scale = ContainerParentScale(widget)
    widget.dp_movehandler = TheInput:AddMoveHandler(function(mx, my)
        if widget.dp_drag_startpos == nil then return end
        local delta = Vector3(mx, my, 0) - widget.dp_drag_startmouse
        widget:SetPosition(widget.dp_drag_startpos.x + delta.x / scale,
            widget.dp_drag_startpos.y + delta.y / scale, 0)
        ClampContainerToScreen(widget)
        -- 鼠标移出背景范围后收不到 OnControl 的抬起事件，这里按按键状态兜底
        if not TheInput:IsMouseDown(MOUSEBUTTON_RIGHT) then
            StopContainerDrag(widget, true)
        end
    end)
end

local function AttachContainerDrag(self)
    if self.dp_drag_ready or self.dp_bg == nil then return end
    self.dp_drag_ready = true
    local handle = self.dp_bg
    handle:SetClickable(true)
    -- 和能力勋章一致：悬停拖拽把手时用 SetTooltip 显示拖拽提示
    local tip = STRINGS.DP_DevourerPack and STRINGS.DP_DevourerPack.CONTAINER_DRAG_TIP
    if tip ~= nil then
        handle:SetTooltip(tip)
    end
    local old_OnControl = handle.OnControl
    handle.OnControl = function(ui, control, down, ...)
        if control == CONTROL_SECONDARY then
            if down then
                StartContainerDrag(self)
            else
                StopContainerDrag(self, true)
            end
            return true
        end
        return old_OnControl ~= nil and old_OnControl(ui, control, down, ...) or false
    end
end

-- 打开时套用上次拖到的位置；没拖过就沿用官方按格子算的 widget.pos
local function ApplyContainerPos(self)
    if CONTAINER_SAVED_POS ~= nil then
        self:SetPosition(CONTAINER_SAVED_POS)
        ClampContainerToScreen(self)
        return
    end
    LoadContainerPos(function(saved)
        -- 读档是异步的：回来时窗口可能已经关了，下一打开会再套
        if self.isopen and self.dp_bg ~= nil then
            self:SetPosition(saved)
            ClampContainerToScreen(self)
        end
    end)
end

AddClassPostConstruct("widgets/containerwidget", function(self)
    local OLD_Open = self.Open
    function self:Open(container, doer, ...)
        local devourer = container and container.replica and container.replica.devourer

        if devourer and not self.dp_bg_ready then
            CreateBg(self)
        end

        -- 兜底：客户端格数(_numslots)是本地字段、不联网，只能靠本地 UpdateWidget 自己算。
        -- 若 packlv 的 netvar 在 replica 构造前就已同步完成，dirty 事件不会再触发，
        -- 容器会一直停在 WidgetSetup 给的共享默认 36 格 → 打开就是 4x9。
        -- 在 UI 按 GetNumSlots 建格子之前补推一次(幂等)，避免"要关掉再开一次才对"。
        if devourer and not devourer._layout_pushed
            and container.replica and container.replica.container then
            devourer:UpdateWidget()
        end

        OLD_Open(self, container, doer, ...)

        if devourer then
            local widget = container.replica.container:GetWidget()
            -- 能力勋章 / 棱镜的容器拖拽会按 widget.dragtype(没有就用 container.prefab)记坐标，
            -- 它们的客户端数据里可能残留 devourer_pack 的旧坐标，会在我们设置位置之后覆盖
            -- (表现：卸下重背或重启后窗口跳回旧位置)。换成独立键，让它们查不到共用键。
            -- 我们自己的拖拽不走 dragtype，改这个不影响。
            if widget ~= nil then
                widget.dragtype = "devourer_pack_dp"
            end
            UpdateBg(self, widget)
            AttachContainerDrag(self)
            ApplyContainerPos(self)
            -- 别家 mod(虚空异界)会在打开后约 1~2 帧(≈0.033s)就把默认背景 Show 出来，Open 收尾那次抓不到它。
            -- 收尾先隐藏一次，再在第 1/2/3 帧各压一次(一次性 task、非持续任务)：尽量在它出现的同一帧内藏掉；
            -- 对已隐藏控件再 Hide 是空操作，不会自己闪。
            HideVanillaBg(self)
            -- 别家 mod 会在打开后头几帧把默认背景重新 Show 出来(实测第 1~2 帧/≈0.033s)，
            -- 收尾先隐藏一次，再在第 1/2/3 帧各压一次(一次性 task、非持续任务)：把它压到 ~1 tick 一闪(极限)。
            if TheWorld ~= nil then
                local w = self
                for _, f in ipairs({ 1, 2, 3 }) do
                    TheWorld:DoTaskInTime(f * FRAMES, function()
                        if w.children ~= nil then HideVanillaBg(w) end
                    end)
                end
            end
        end
    end

    local OLD_Close = self.Close
    function self:Close(...)
        -- 拖拽中关窗：别留下挂在全局的 movehandler
        StopContainerDrag(self, false)
        -- 立即隐藏(Open 内部会先调用 Close，随后 UpdateBg 会重新 Show)
        if self.dp_bg then
            self.dp_bg:Hide()
        end
        OLD_Close(self, ...)
    end
end)

-- 吞噬者背包/炮塔道具的物品格暗影特效
-- 官方那层特效在 widgets/itemtile.lua:805 ToggleShadowFX，只认 magiciantool 标签；
-- 带标签/组件会把背包变成魔术师的法杖(USEMAGICTOOL、usingmagiciantool 模式)，所以自己做显示，
-- 只复用官方动画资源 inventory_fx_shadow(prefabs/hud.lua:64 已加载，mod 不用带资源)。
-- 注意：官方是在 ItemTile 的构造函数里(itemtile.lua:171)调的 ToggleShadowFX，
-- 而 AddClassPostConstruct 的钩子要等构造函数跑完才装上，包那个方法一次都不会命中，
-- 所以这里直接在构造后补挂一次。tile 是「一个物品一个 tile」，换物品会重建，不用我们清理。
local SHADOWFX_ITEMS = {
    devourer_pack = true,
    devourer_turret_item = true, -- 吞噬者炮塔道具：背包/物品栏里也能看出是黑化的
}

AddClassPostConstruct("widgets/itemtile", function(self)
    if self.item == nil or not SHADOWFX_ITEMS[self.item.prefab] then return end
    if self.image == nil or self.dp_shadowfx ~= nil then return end

    local fx = self.image:AddChild(UIAnim())
    local anim = fx:GetAnimState()
    anim:SetBank("inventory_fx_shadow")
    anim:SetBuild("inventory_fx_shadow")
    anim:PlayAnimation("idle", true)
    anim:SetTime(math.random() * anim:GetCurrentAnimationTime())
    anim:AnimateWhilePaused(false)
    fx:SetScale(.25)
    fx:SetClickable(false)
    self.dp_shadowfx = fx
end)
