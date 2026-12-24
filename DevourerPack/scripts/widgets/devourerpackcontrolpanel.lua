local Widget = require "widgets/widget"
local Image = require "widgets/image"
local Text = require "widgets/text"
local ImageButton = require "widgets/imagebutton"
local TextButton = require "widgets/textbutton"
local add_utils = require "utils/add_utils"
local SuitUtil = require "utils/suitutil"
local add_configs = require("configs/add_configs")
local search_aliases = require("configs/search_aliases")
local ModCompat = require("utils/mod_compat")

local h_util = require "utils/hudutil"
local TEMPLATES = require "widgets/redux/templates"

local PANEL_UI = (STRINGS.DP_DevourerPack and STRINGS.DP_DevourerPack.PANEL) or {}

-- 吞噬列表的行悬浮框先隐藏：它和点击弹窗展示的是同一份信息，功能重复、显得多余。
-- 逻辑全部保留(BuildItemHoverText 与 hover_text 赋值)，等群友反馈后再决定要不要恢复。
local SHOW_ITEM_HOVER_TIP = false

-- 找不到物品图标时的统一兜底：不要用官方 unknown.tex(图集里没有，会显示成蝴蝶占位)，
-- 用吞噬者背包自己的 queen_clap 图标。
local FALLBACK_ITEM_ATLAS = "images/inventoryimages/queen_clap_icon_atlas.xml"
local FALLBACK_ITEM_TEX = "queen_clap_icon_2.tex"

local function T(key, ...)
    local text = PANEL_UI[key] or key
    if select("#", ...) > 0 then
        return string.format(text, ...)
    end
    return text
end

-- 符文之力按护符“种类”计数(和 devourer.lua 服务端逻辑一致，同种多吞只算一种)
local function CountRuneTypes(all_effects)
    local count = 0
    for prefab in pairs(add_configs.rune_amulets or {}) do
        local effect = all_effects and all_effects[prefab]
        if effect and effect.enab and (not effect.max or (effect.cur or 0) > 0) then
            count = count + 1
        end
    end
    return count
end

local function CountSuit(all_effects, suit_key)
    if suit_key == "runepower" then
        return CountRuneTypes(all_effects)
    end
    local count = 0
    for _, effect in pairs(all_effects or {}) do
        if effect.enab and (not effect.max or (effect.cur or 0) > 0) and effect[suit_key] then
            -- suit_once：吞多次也只算 1 件(和服务端 Upgrade 的口径一致)
            count = count + (effect.suit_once and 1 or (effect.cur or 1))
        end
    end
    return count
end

-- 吞噬者背包控制面板
local DevourerPackControlPanel = Class(Widget, function(self, devourer_pack)
    Widget._ctor(self, "DevourerPackControlPanel")
    
    self.player = ThePlayer  -- 获取玩家实例，用于绑定监听器
    
    -- 固定标题
    self.title_text = T("PANEL_TITLE")

    self.suits_config = add_configs.suits
    -- 套装 key 列表只跟配置有关，取一次存住：刷新时要对 311 条效果逐条遍历它
    self.suit_keys = {}
    for suit_key in pairs(self.suits_config) do
        table.insert(self.suit_keys, suit_key)
    end
    -- search_text 只由 prefab 名、翻译名、别名和配置效果 key 决定，跟吞噬进度无关，可跨刷新复用
    self.search_text_cache = {}
    -- 初始化配置数据
    self.config_data = STRINGS.DEVOURER_CONTROLS or {}
    
    -- 存储当前值
    self.current_values = {}
    for key, cfg in pairs(self.config_data) do
        self.current_values[key] = cfg.default
    end
    -- 调试日志不读 strings 里的占位值：真实状态在 TUNING 上
    -- （modinfo 的初始值 + 本次运行面板改过的值），否则模组设置开了、面板却显示"关闭"
    self.current_values.DebugLog = TUNING.DEVOURER_DEBUG and 2 or 1
    
    -- 初始化唯一ID计数器和回调映射(遵循EquipUpdate的存储风格)
    self.callback_id = 0
    self.callback_map = {}  -- 存储回调函数
    self.active_tasks = {}  -- 存储活跃任务
    
    -- 面板尺寸与字体设置(与群鸟绘卷一致：750x500)
    self.w = 750
    self.h = 500
    self.font_size = 24
    
    -- 页面类型
    self.current_page = "devour_list" -- devour_list, control, help
    
    -- 为每个页面添加独立的页码记录
    self.pages = {
        control = 1,  -- 控制面板当前页码
        devour_list = 1,  -- 吞噬列表当前页码
    }
    
    -- 不同页面的每页数量设置
    self.items_per_page_map = {
        control = 21,  -- 控制面板每页21项(3列×7行)
        devour_list = 16  -- 吞噬列表每页16项 4*4
    }

    -- 吞噬列表页客户端本地状态(等级/搜索/筛选不走网络)
    self.devour_level = 0        -- 0=全部，1/2/3=对应等级
    self.devour_filter = "all"
    self.devour_search = ""
    self._item_image_cache = {}
    self._bound_pack = nil
    self._refresh_task = nil
    self.search_task = nil
    self.devour_popup_layer = nil
    self._popup_effects_scroller = nil
    self._popup_wheel = nil

    -- 构建UI
    self:BuildRoot()
    self:BuildTitleBar()
    self:BuildPageTabs()
    self:BuildContentArea()

    self:OnOpen(devourer_pack) -- 调用开启方法
end)

-- 注册全局监听器(模仿EquipUpdate的监听注册方式)
function DevourerPackControlPanel:RegisterGlobalListener()
    -- 先移除可能存在的旧监听器(安全检查)
    if self.player._devourer_pack_control_updated then
        self.player:RemoveEventCallback("devourer_control_updated", self.player._devourer_pack_control_updated)
        self.player._devourer_pack_control_updated = nil
    end
    
    -- 定义控制更新监听器
    self.player._devourer_pack_control_updated = function(_, result)
        -- 校验结果合法性(必须包含callback_id)
        if not result or not result.callback_id then
            add_utils.debug_print("[客户端] 无效事件：缺少callback_id")
            return
        end
        add_utils.debug_print("[客户端] 收到控制更新事件，callback_id:", result.callback_id, 
              ", key:", result.key or "nil", 
              ", value:", result.value or "nil", 
              ", success:", result.success or "nil", 
              ", reason:", result.reason or "nil")
        -- 匹配客户端的回调映射(用callback_id找到对应处理函数)
        if self.callback_map[result.callback_id] then
            -- 执行回调，传入完整结果(含success、reason等)
            self.callback_map[result.callback_id](result)
            -- 移除已处理的回调(避免重复执行)
            self.callback_map[result.callback_id] = nil
        end

        -- 清理对应的超时任务
        if self.active_tasks[result.callback_id] then
            self.active_tasks[result.callback_id]:Cancel()
            self.active_tasks[result.callback_id] = nil
        end
    end
    
    -- 注册控制更新监听器
    self.player:ListenForEvent("devourer_control_updated", self.player._devourer_pack_control_updated)

    -- 背包数据(效果/等级/开关)同步后刷新面板
    self:BindPackListeners()
end

-- 监听背包 replica 数据变化：net_string 到达时刷新面板
function DevourerPackControlPanel:BindPackListeners()
    if self._bound_pack and self._bound_pack._devourer_panel_listener then
        self._bound_pack:RemoveEventCallback("devourer_data_updated", self._bound_pack._devourer_panel_listener)
        self._bound_pack._devourer_panel_listener = nil
    end

    self._bound_pack = self.devourer_pack
    if self._bound_pack then
        self._bound_pack._devourer_panel_listener = function()
            self:ScheduleRefresh()
        end
        self._bound_pack:ListenForEvent("devourer_data_updated", self._bound_pack._devourer_panel_listener)
    end
end

function DevourerPackControlPanel:UnbindPackListeners()
    if self._bound_pack and self._bound_pack._devourer_panel_listener then
        self._bound_pack:RemoveEventCallback("devourer_data_updated", self._bound_pack._devourer_panel_listener)
        self._bound_pack._devourer_panel_listener = nil
    end
    self._bound_pack = nil
end

-- 合并短时间内到达的多次同步，避免重复重建页面
function DevourerPackControlPanel:ScheduleRefresh()
    if not self.isopen then
        return
    end
    if self._refresh_task then
        self._refresh_task:Cancel()
    end
    self._refresh_task = self.inst:DoTaskInTime(0.15, function()
        self._refresh_task = nil
        if not self.isopen then
            return
        end

        -- 背包被换掉/卸下时重建或关闭面板
        local current_pack = self:GetCurrentDevourerPack()
        if not current_pack then
            self:OnClose()
            return
        end
        if current_pack ~= self.devourer_pack then
            self:RefreshContent()
            return
        end

        if self.current_page == "devour_list" then
            -- 只刷新数据，保留搜索框/筛选/弹窗状态
            self:RefreshDevourListData()
        elseif self.current_page == "control" then
            self:RefreshContent()
        end
    end)
end

-- 生成唯一ID
function DevourerPackControlPanel:GenerateUniqueID()
    self.callback_id = self.callback_id + 1
    return self.callback_id
end

-- 获取玩家当前实际装备的吞噬者背包(防止互换背包后面板引用旧对象)
function DevourerPackControlPanel:GetCurrentDevourerPack()
    return self.player and add_utils.GetDevourerPack(self.player)
end

-- 清除待处理的RPC回调和超时任务(背包变更后旧回调已失效)
function DevourerPackControlPanel:ClearPendingCallbacks()
    self.callback_map = {}
    for id, task in pairs(self.active_tasks) do
        if task then
            task:Cancel()
        end
    end
    self.active_tasks = {}
end

-- 构建根节点和背景
function DevourerPackControlPanel:BuildRoot()
    -- 面板根节点
    self.root = self:AddChild(Widget("root"))
    self.root:SetVAnchor(ANCHOR_MIDDLE)
    self.root:SetHAnchor(ANCHOR_MIDDLE)
    self.root:SetScaleMode(SCALEMODE_PROPORTIONAL)
    
    -- 背景(官方 RectangleWindow，群鸟绘卷同款)
    self.bg = self.root:AddChild(TEMPLATES.RectangleWindow(self.w, self.h))
    self.bg.top:Hide()
    -- 默认背景只有 60% 不透明度，世界里的角色名字会透出来；这里加深到接近不透明
    local r, g, b = unpack(UICOLOURS.BROWN_DARK)
    self.bg:SetBackgroundTint(r, g, b, 0.92)
end

-- 构建页面切换标签，参考InsightMenu的标签样式
function DevourerPackControlPanel:BuildPageTabs()
    self.width_tab = self.w / 3.1
    self.height_tab = 55

    local tabs = {
        { id = "devour_list", text = T("TAB_LIST") },
        { id = "control",     text = T("TAB_SETTINGS") },
        { id = "help",        text = T("TAB_HELP") },
    }

    self.tabs = self.root:AddChild(Widget("tabs"))
    self.tabs:SetPosition(-self.w * .5 + self.width_tab * .5, self.h * .5 + self.height_tab * .5 + 2)
    self.page_tabs = tabs
    self.tab_buttons = {}

    -- 右上角关闭按钮：放在页签这一行，位于内容区上方
    -- 这样弹窗遮罩不会挡住它，也不占用内容高度
    self.close_btn = self.root:AddChild(ImageButton("images/global_redux.xml", "close.tex", "close.tex"))
    self.close_btn:SetScale(0.8)
    self.close_btn:SetPosition(self.w * .5 - 28, self.h * .5 + self.height_tab * .5 + 2)
    self.close_btn:SetOnClick(function()
        self:OnClose()
    end)

    for i, tab in ipairs(tabs) do
        local btn = self.tabs:AddChild(ImageButton("images/quagmire_recipebook.xml",
            "quagmire_recipe_tab_inactive.tex", nil, nil, nil, "quagmire_recipe_tab_active.tex"))
        btn:ForceImageSize(self.width_tab, self.height_tab)
        btn.scale_on_focus = false
        btn:SetText(tab.text)
        btn:SetTextSize(self.font_size + 2)
        btn:SetFont(HEADERFONT)
        btn:SetTextColour(UICOLOURS.GOLD)
        btn:SetTextFocusColour(UICOLOURS.GOLD_FOCUS)
        btn:SetTextSelectedColour(UICOLOURS.GOLD)
        btn:SetPosition((i - 1) * self.width_tab * .65, 0)
        btn:MoveToBack()
        btn:SetOnClick(function()
            self.current_page = tab.id
            self:RefreshContent()
            self:UpdateTabVisuals()
        end)
        self.tab_buttons[tab.id] = btn
    end
    self:UpdateTabVisuals()
end

function DevourerPackControlPanel:UpdateTabVisuals()
    for id, btn in pairs(self.tab_buttons or {}) do
        if id == self.current_page then
            btn:Select()
        else
            btn:Unselect()
        end
    end
end

-- 构建标题栏
function DevourerPackControlPanel:BuildTitleBar()
    -- 不显示独立标题：标题由上方标签页文字承担
end

-- 构建内容区域
function DevourerPackControlPanel:BuildContentArea()
    self.content = self.root:AddChild(Widget("content"))
    self.content:SetPosition(0, 0)
    
    -- 分页箭头(左)，放置在页面左侧
    self.arr_l = self.root:AddChild(ImageButton("images/frontend.xml", "turnarrow_icon.tex", "turnarrow_icon_over.tex"))
    self.arr_l:Hide()
    self.arr_l:SetPosition(-self.w/2 + 30, 0) -- 页面左侧中间位置
    self.arr_l:SetScale(1, 1, 1)
    self.arr_l:SetHoverText(T("PREV_PAGE"))
    h_util:ActivateBtnScale(self.arr_l, 40)
    self.arr_l:SetOnClick(function()
            if self.pages[self.current_page] > 1 then
                self.pages[self.current_page] = self.pages[self.current_page] - 1
                self:RefreshContent()
            end
        end)
        
        -- 分页箭头(右)，放置在页面右侧
        self.arr_r = self.root:AddChild(ImageButton("images/frontend.xml", "turnarrow_icon.tex", "turnarrow_icon_over.tex"))
        self.arr_r:Hide()
        self.arr_r:SetPosition(self.w/2 - 30, 0) -- 页面右侧中间位置
        self.arr_r:SetScale(-1, 1, 1)
        self.arr_r:SetHoverText(T("NEXT_PAGE"))
        h_util:ActivateBtnScale(self.arr_r, 40)
        self.arr_r:SetOnClick(function()
            local max_page = self:GetMaxPage()
            if self.pages[self.current_page] < max_page then
                self.pages[self.current_page] = self.pages[self.current_page] + 1
                self:RefreshContent()
            end
        end)
end

-- 计算最大页数(仅用于分页箭头点击事件)
function DevourerPackControlPanel:GetMaxPage()
    local items_per_page = self.items_per_page_map[self.current_page] or 10
    
    if self.current_page == "control" then
        local sorted_keys = self:GetSortedKeys()
        return math.ceil(#sorted_keys / items_per_page)
    elseif self.current_page == "devour_list" then
        -- 简化版本：仅获取show为true的数据，不考虑event和mod条件
        -- 因为event和mod条件可能会变化，而分页箭头点击事件需要快速响应
        local show_items = {} 
        if self.devourer_pack and self.devourer_pack.replica.devourer then
            local upgrade_effects = self.devourer_pack.replica.devourer.upgrade_effects or {}
            for key, effect in pairs(upgrade_effects) do
                if effect.show then
                    table.insert(show_items, {key = key, effect = effect})
                end
            end
        end
        return math.ceil(#show_items / items_per_page)
    end
    
    return 1
end

-- 获取按order排序的配置键名
function DevourerPackControlPanel:GetSortedKeys()
    local temp = {}
    for key, cfg in pairs(self.config_data) do
        table.insert(temp, {
            key = key,
            order = cfg.order or 999
        })
    end
    table.sort(temp, function(a, b) return a.order < b.order end)
    
    local sorted_keys = {}
    for _, item in ipairs(temp) do
        table.insert(sorted_keys, item.key)
    end
    return sorted_keys
end

-- 刷新内容
function DevourerPackControlPanel:RefreshContent()
    if self._refresh_task then
        self._refresh_task:Cancel()
        self._refresh_task = nil
    end
    if self.search_task then
        self.search_task:Cancel()
        self.search_task = nil
    end
    self:CloseDevourItemPopup()

    if self.control_msg_task ~= nil then
        self.control_msg_task:Cancel()
        self.control_msg_task = nil
    end
    if self.control_msg_text ~= nil then
        self.control_msg_text:Kill()
        self.control_msg_text = nil
    end

    if self.help_task ~= nil then
        self.help_task:Cancel()
        self.help_task = nil
    end
    self.help_img = nil
    -- 每次刷新前先校验当前背包，防止互换后仍显示旧背包数据
    local current_pack = self:GetCurrentDevourerPack()
    if current_pack and current_pack ~= self.devourer_pack then
        self:ClearPendingCallbacks()
        self.devourer_pack = current_pack
        self:BindPackListeners()
    end

    if not self.devourer_pack then
        add_utils.debug_print("[RefreshContent] 当前没有装备吞噬者背包，关闭面板")
        self:OnClose()
        return
    end

    -- 每次重建都从 replica 取一次开关值，保证全量同步到达后设置页显示正确
    self:RefreshConfigData(self.devourer_pack)

    -- 清除现有内容(模仿EquipUpdate中先检查再清理的方式)
    if self.buttons_container then
        self.buttons_container:Kill()
        self.buttons_container = nil
    end
    self.buttons_container = self.content:AddChild(Widget("buttons_container"))

    -- 根据当前页面显示不同内容
    if self.current_page == "control" then
        self:ShowControlPage()
    elseif self.current_page == "devour_list" then
        self:ShowDevourListPage()
    elseif self.current_page == "help" then
        self:ShowHelpPage()
    end
end

-- 效果表里是否有某个字段(数字要求 >0，布尔要求 true)
local function HasEffectField(all_effects, field)
    for _, effect in pairs(all_effects or {}) do
        local v = effect[field]
        if effect.enab and v ~= nil and v ~= false and (type(v) ~= "number" or v > 0) then
            return true
        end
    end
    return false
end

-- 和服务端 Devourer:GetControlLockReason 对齐：返回 nil 表示可选，否则是给玩家看的原因
function DevourerPackControlPanel:GetControlLockReason(key, value)
    local replica = self.devourer_pack and self.devourer_pack.replica and self.devourer_pack.replica.devourer
    local ue = (replica and replica.upgrade_effects) or self.upgrade_effects or {}
    local lock = (STRINGS.DP_DevourerPack and STRINGS.DP_DevourerPack.CONTROL_LOCK) or {}
    local lv = self:GetPackLevel()
    if key == "AreaAttack" and value >= 2 then
        if lv < 2 then return lock.NEED_LV2 end
        if CountSuit(ue, "shadow") < 3 then return lock.NEED_SHADOW3 end
    elseif key == "Reflect" then
        if value >= 2 and not (HasEffectField(ue, "basereflect") or HasEffectField(ue, "planarreflect") or HasEffectField(ue, "aoereflect")) then
            return lock.NEED_REFLECT
        end
        if value >= 3 and lv < 3 then return lock.NEED_LV3 end
    elseif key == "SanityChange" then
        if value == 2 then
            local hat = ue.alterguardianhat
            local lunar = 0
            for _, effect in pairs(ue) do
                if effect.enab and (effect.lunar or 0) > 0 then
                    lunar = lunar + (effect.lunar or 0) * (effect.cur or 1)
                end
            end
            if not (hat ~= nil and hat.enab and lunar >= 5) then return lock.NEED_LUNAR end
        elseif value == 3 then
            if not HasEffectField(ue, "zerosanity") then return lock.NEED_SHADOW_SANITY end
        end
    elseif key == "TreadWater" and value >= 2 then
        if TheWorld:HasTag("cave") then
            if value == 3 then return lock.GLIDE_NEED_SURFACE end
            if lv < 3 then return lock.NEED_LV3 end
            if not HasEffectField(ue, "voidwalk") then return lock.NEED_TREADWATER end
        elseif value == 2 then
            -- 地表选踏水必须满足 3 级+踏水来源；不再放行"降级成滑行"的伪档位
            -- (否则面板会在 关闭(1) 与 滑行(3) 中间卡一个点了必被弹回的"踏水(2)"，关不掉)
            if not (lv >= 3 and HasEffectField(ue, "treadwater")) then
                if lv < 3 then return lock.NEED_LV3 end
                return lock.NEED_TREADWATER
            end
        elseif value == 3 then
            if not HasEffectField(ue, "glide") then return lock.NEED_GLIDE end
        end
    elseif key == "PigSummon" and value >= 2 then
        if CountSuit(ue, "pig_guard_suit") < 2 then return lock.NEED_PIG_SUIT end
    elseif key == "NightVision" then
        if (value == 2 or value == 4 or value == 5) and not HasEffectField(ue, "light") then return lock.NEED_LIGHT end
        if (value == 3 or value == 4) and CountSuit(ue, "nightvision") < 4 then return lock.NEED_NIGHTVISION end
    elseif key == "ExtraDamage" and value >= 2 then
        if lv < 2 then return lock.NEED_LV2 end
    elseif key == "DevourerBee" and value >= 2 then
        if not HasEffectField(ue, "devourer_bee") then return lock.NEED_BEE end
    elseif key == "Electric" and value >= 2 then
        if not (HasEffectField(ue, "electricattack_nigth") or HasEffectField(ue, "electricattack_day")) then
            return lock.NEED_ELECTRIC
        end
    elseif key == "GestaltAttack" and value >= 2 then
        if lv < 3 or not (ue.alterguardianhat ~= nil and ue.alterguardianhat.enab) then return lock.NEED_LUNAR end
    elseif key == "Luck" then
        if value == 2 and not HasEffectField(ue, "luck") then return lock.NEED_LUCK end
        if value == 3 and not HasEffectField(ue, "badluck") then return lock.NEED_BADLUCK end
    elseif key == "RainProtect" and value >= 2 then
        if not HasEffectField(ue, "waterproof") then return lock.NEED_WATERPROOF end
    elseif key == "SleepAnywhere" and value >= 1 then
        if not (HasEffectField(ue, "night_sleep") or HasEffectField(ue, "daytime_sleep")) then return lock.NEED_TENT end
    elseif key == "QueenTorch" and value >= 2 then
        if lv < 3 or not (ue.queen_torch ~= nil and ue.queen_torch.enab) then return lock.NEED_QUEEN_TORCH end
    elseif key == "WindForce" and value >= 2 then
        if CountSuit(ue, "notraptrigger") < 2 then return lock.NEED_WIND end
    elseif key == "ShadowLure" and value >= 2 then
        if not (ue.thurible ~= nil and ue.thurible.enab) then return lock.NEED_THURIBLE end
    elseif key == "AbyssSummon" and value >= 2 then
        if not HasEffectField(ue, "abyss_summon") then return lock.NEED_ABYSS_SUMMON end
    elseif key == "KeepTemp" then
        if value == 2 and not HasEffectField(ue, "kw") then return lock.NEED_KW end
        if value == 3 and not HasEffectField(ue, "kc") then return lock.NEED_KC end
    end
    return nil
end

-- 控制页底部的临时提示(未解锁原因等)
function DevourerPackControlPanel:ShowControlMessage(text)
    if self.control_msg_task ~= nil then
        self.control_msg_task:Cancel()
        self.control_msg_task = nil
    end
    if self.control_msg_text ~= nil then
        self.control_msg_text:Kill()
        self.control_msg_text = nil
    end
    if text == nil or text == "" then return end
    local txt = self.content:AddChild(Text(HEADERFONT, 19, text, { 1, 0.45, 0.4, 1 }))
    txt:SetHAlign(ANCHOR_MIDDLE)
    txt:SetPosition(0, -238)
    self.control_msg_text = txt
    self.control_msg_task = self.inst:DoTaskInTime(4, function()
        self.control_msg_task = nil
        if self.control_msg_text ~= nil then
            self.control_msg_text:Kill()
            self.control_msg_text = nil
        end
    end)
end

-- 显示控制页面
function DevourerPackControlPanel:ShowControlPage()
    local sorted_keys = self:GetSortedKeys()
    local per_page = self.items_per_page_map.control or 21
    local max_page = math.max(1, math.ceil(#sorted_keys / per_page))
    if self.pages.control > max_page then self.pages.control = max_page end
    if self.pages.control < 1 then self.pages.control = 1 end
    local page = self.pages.control
    local start_idx = (page - 1) * per_page + 1
    local end_idx = math.min(start_idx + per_page - 1, #sorted_keys)

    local cols = 3
    -- 中文标签/档位短(最长 6 个汉字 / 4 个字)，用大字号把 3 列撑满面板(750×500)；
    -- 英文标签普遍很长(Equipment Drop Protection 等)，沿用紧凑尺寸，避免列间互相压字
    local is_cn = STRINGS.NAMES ~= nil and STRINGS.NAMES.DEVOURER_PACK == "吞噬者背包"
    local col_w, row_h, spinner_h, label_w, spinner_w, spacing, font_size, top_y
    if is_cn then
        col_w = 244
        row_h = 60
        spinner_h = 54
        label_w = 90
        spinner_w = 122
        spacing = 10
        font_size = 24
        top_y = 180
    else
        col_w = 216
        row_h = 42
        spinner_h = 42
        label_w = 106
        spinner_w = 96
        spacing = 10
        font_size = 18
        top_y = 150
    end
    -- 7 行时整体垂直居中在面板内：中文 top_y=180 → 首行中心+180、末行中心-180，上下各留 43
    self.buttons_container:SetPosition(0, top_y)

    for i = start_idx, end_idx do
        local key = sorted_keys[i]
        local cfg = self.config_data[key]
        if cfg ~= nil then
            -- 未解锁的档位不放进列表(选了也没效果还弹回去)；当前值永远保留，避免显示错位
            local opts = {}
            local locked_notes = {}
            local available_count = 0
            local lock_prefix = ((STRINGS.DP_DevourerPack or {}).CONTROL_LOCK or {}).LOCK_PREFIX or "[Locked] "
            -- 档位按世界取：水面行走地表 关闭/踏水/滑行，洞穴 关闭/开启
            local option_list = add_configs.GetControlOptions(key, TheWorld:HasTag("cave"))
            for _, opt in ipairs(option_list) do
                local reason = self:GetControlLockReason(key, opt.value)
                if reason == nil then
                    available_count = available_count + 1
                    table.insert(opts, { text = opt.text, data = opt.value })
                elseif opt.value == self.current_values[key] then
                    table.insert(opts, { text = opt.text, data = opt.value })
                else
                    table.insert(locked_notes, string.format("%s%s：%s", lock_prefix, opt.text, reason))
                end
            end
            -- 所有开关统一：只在「默认档(关闭/自动等) + 已解锁档位」之间循环；
            -- 全部未解锁(只有默认档可用)时才在悬浮提示里列出解锁条件
            local hover = cfg.hover
            if #locked_notes > 0 and available_count <= 1 then
                hover = ((hover ~= nil and hover ~= "") and (hover .. "\n") or "") .. table.concat(locked_notes, "\n")
            end
            local spinner = TEMPLATES.LabelSpinner(cfg.name, opts, label_w, spinner_w,
                spinner_h, spacing, HEADERFONT, font_size, 0,
                function(sel, old) self:RequestControl(key, sel, old) end,
                UICOLOURS.GOLD, hover)
            local tip = (hover ~= nil and hover ~= "") and hover or cfg.name
            if spinner.label then
                spinner.label:SetHoverText(tip)
            end
            local slot = i - start_idx
            local col = slot % cols
            local row = math.floor(slot / cols)
            spinner:SetPosition((col - 1) * col_w, -row * row_h)
            self.buttons_container:AddChild(spinner)

            local idx = 1
            for j, opt in ipairs(opts) do
                if opt.data == self.current_values[key] then
                    idx = j
                    break
                end
            end
            spinner.spinner:SetSelectedIndex(idx)
        end
    end

    if max_page > 1 then
        self.arr_l:Show()
        self.arr_r:Show()
        local page_txt = self.buttons_container:AddChild(Text(HEADERFONT, font_size,
            string.format("%d/%d", page, max_page), UICOLOURS.GOLD))
        page_txt:SetPosition(0, -7 * row_h + 8)
    else
        self.arr_l:Hide()
        self.arr_r:Hide()
    end
end

function DevourerPackControlPanel:RequestControl(key, value, old_value)
    -- 调试日志是全局标志，先在本地生效：客户端 debug_print 读的也是 TUNING.DEVOURER_DEBUG，
    -- 不等服务端回执，点了立刻就能在 client_log 里看到东西
    if key == "DebugLog" then
        TUNING.DEVOURER_DEBUG = (value == 2)
    end
    local callback_id = self:GenerateUniqueID()
    add_utils.debug_print(string.format("[面板] 发送 SetControl %s: %s -> %s (id=%s)",
        tostring(key), tostring(old_value), tostring(value), tostring(callback_id)))
    SendModRPCToServer(MOD_RPC["devourer_pack"]["SetControl"], key, value, callback_id, false)
    self.callback_map[callback_id] = function(result)
        local success = result ~= nil and result.key == key and result.success
        add_utils.debug_print(string.format("[面板] SetControl 回执 %s: success=%s 请求=%s 实际=%s 原因=%s",
            tostring(key), tostring(success), tostring(value),
            tostring(result and result.value), tostring(result and result.reason)))
        if success then
            self.current_values[key] = result.value
            if result.value ~= value then
                -- 服务端实际应用了别的值(例如未解锁被降级)，让标签跟服务端一致
                self:RefreshContent()
            end
        else
            -- 失败时回退显示，并把原因显示出来(不再静默弹回)
            self.current_values[key] = old_value
            if key == "DebugLog" then
                TUNING.DEVOURER_DEBUG = (old_value == 2)
            end
            self:RefreshContent()
            local reason = result ~= nil and result.reason or nil
            if reason ~= nil and reason ~= "" then
                self:ShowControlMessage(reason)
            end
        end
    end
end

function DevourerPackControlPanel:ShowHelpPage()
    self.arr_l:Hide()
    self.arr_r:Hide()

    local title = self.buttons_container:AddChild(Text(HEADERFONT, 38, T("HELP_TITLE"), UICOLOURS.GOLD))
    title:SetHAlign(ANCHOR_MIDDLE)
    title:SetPosition(0, 215)

    local lines = {
        { T("HELP_QQ"), 150 },
        { T("HELP_F7"), 118 },
        { T("HELP_F8"), 90 },
        { T("HELP_F9"), 62 },
        { T("HELP_HOTKEY_TIP"), 24 },
    }
    for _, line in ipairs(lines) do
        local txt = self.buttons_container:AddChild(Text(HEADERFONT, 19, line[1], UICOLOURS.GOLD))
        txt:SetHAlign(ANCHOR_LEFT)
        txt:SetPosition(-self.w * 0.36, line[2])
    end

    local img = self.buttons_container:AddChild(Image("images/help_queen.xml", "help_queen.tex"))
    img:SetSize(240, 240)
    img:SetPosition(220, 5)
    self.help_img = img
end

-- ============================================
-- 吞噬列表页：数据与布局辅助
-- ============================================

-- 效果分类的 4 个图标(0=全部)：第一颗用吞噬者背包自己的图标(跟随当前外观)，
-- 1/2/3 级分别是猪皮包、冰霜背包、坎普斯背包
local LEVEL_ICON_PREFABS = { "devourer_pack", "piggyback", "icepack", "krampus_sack" }

local DEVOUR_FILTERS = {
    { id = "all",          text_key = "FILTER_ALL" },
    { id = "upgrade",      text_key = "FILTER_UPGRADE" },
    { id = "devoured",     text_key = "FILTER_DEVOURED" },
    { id = "not_devoured", text_key = "FILTER_NOT_DEVOURED" },
    { id = "role",         text_key = "FILTER_ROLE" },
    { id = "food",         text_key = "FILTER_FOOD" },
}

-- 吞噬网格布局：分类按钮要和网格第一列对齐，两处共用同一组常量
local DEVOUR_CELL = 58
local DEVOUR_COLS = 8
local DEVOUR_GRID_X = 148
local DEVOUR_GRID_Y = -58
-- 物品描边宽 42，在 58 的格子里左右各留 (58-42)/2
local DEVOUR_COL_LEFT = DEVOUR_GRID_X - DEVOUR_COLS * DEVOUR_CELL / 2 + (DEVOUR_CELL - 42) / 2

local LV1_ITEMS = add_configs.level_up.lv1.item or {}
local LV2_ITEMS = add_configs.level_up.lv2.item or {}
local LV1_EFFECTS = add_configs.level_up.lv1.effect or {}
local LV2_EFFECTS = add_configs.level_up.lv2.effect or {}

local function GetEffectLevel(key)
    if LV1_EFFECTS[key] then
        return 1
    elseif LV2_EFFECTS[key] then
        return 2
    end
    return 3
end

-- 当前玩家角色，供角色专属物品排序用
local CURRENT_ROLE = nil

-- 沿用旧吞噬列表的排序规则
local function DevourItemComparator(a, b)
    local special_fields = { "hunger", "hp", "sanity", "event", "mod", "role" }

    local function has_special_fields(item)
        for _, field in ipairs(special_fields) do
            if item.effect[field] ~= nil then
                return true
            end
        end
        return false
    end

    local a_has_special = has_special_fields(a)
    local b_has_special = has_special_fields(b)

    if not a_has_special and b_has_special then
        return true
    elseif a_has_special and not b_has_special then
        return false
    end

    if not a_has_special and not b_has_special then
        local a_in_lv1 = LV1_ITEMS[a.key] == true
        local b_in_lv1 = LV1_ITEMS[b.key] == true
        if a_in_lv1 and not b_in_lv1 then return true end
        if not a_in_lv1 and b_in_lv1 then return false end

        local a_in_lv2 = LV2_ITEMS[a.key] == true
        local b_in_lv2 = LV2_ITEMS[b.key] == true
        if a_in_lv2 and not b_in_lv2 then return true end
        if not a_in_lv2 and b_in_lv2 then return false end

        return a.key < b.key
    end

    local a_has_event = a.effect.event ~= nil
    local b_has_event = b.effect.event ~= nil
    if a_has_event and not b_has_event then return true end
    if not a_has_event and b_has_event then return false end

    local a_has_mod = a.effect.mod ~= nil
    local b_has_mod = b.effect.mod ~= nil
    if a_has_mod and not b_has_mod then return true end
    if not a_has_mod and b_has_mod then return false end

    local a_has_hs = a.effect.hp ~= nil or a.effect.sanity ~= nil or a.effect.hunger ~= nil
    local b_has_hs = b.effect.hp ~= nil or b.effect.sanity ~= nil or b.effect.hunger ~= nil
    if a_has_hs and not b_has_hs then return true end
    if not a_has_hs and b_has_hs then return false end

    -- 角色专属物品排在最末(包括自己角色的)；自己角色的又排在其他角色前面
    local a_has_role = a.effect.role ~= nil
    local b_has_role = b.effect.role ~= nil
    if a_has_role ~= b_has_role then
        return not a_has_role
    end
    if a_has_role then
        local a_is_current = CURRENT_ROLE ~= nil and a.effect.role == CURRENT_ROLE
        local b_is_current = CURRENT_ROLE ~= nil and b.effect.role == CURRENT_ROLE
        if a_is_current ~= b_is_current then
            return a_is_current
        end
    end

    return a.key < b.key
end

function DevourerPackControlPanel:GetPackLevel()
    if self.devourer_pack and self.devourer_pack.replica.devourer then
        local plv = self.devourer_pack.replica.devourer.packlv
        return plv and plv.level or 1
    end
    return 1
end

function DevourerPackControlPanel:GetPackDisplayName(level)
    local names = STRINGS.NAMES.DEVOURER_PACK_NAMES or {}
    local replica = self.devourer_pack and self.devourer_pack.replica and self.devourer_pack.replica.devourer
    local packlv = replica and replica.packlv
    -- 满级(4×9格)时服务端把 disp_lv 置为4；只有标题指向"背包当前阶段"时才用它，
    -- 点其它阶段图标做筛选时仍然显示那一阶段自己的名字
    local function current_name()
        if packlv and packlv.disp_lv and names[packlv.disp_lv] then
            return names[packlv.disp_lv]
        end
    end
    if not level or level <= 0 then
        return current_name() or STRINGS.NAMES.DEVOURER_PACK or T("HELP_TITLE")
    end
    if packlv and level == packlv.level then
        return current_name() or names[level] or T("PACK_LEVEL_FMT", level)
    end
    return names[level] or T("PACK_LEVEL_FMT", level)
end

-- 分类图标的提示文字(悬浮和焦点时显示)：第一颗固定是“全部”，
-- 其余按阶段名 —— GetPackDisplayName 已经处理了“当前阶段进化到 4×9 就显示 lv4 名”
function DevourerPackControlPanel:GetLevelIconTooltip(level)
    if not level or level <= 0 then
        return T("FILTER_ALL")
    end
    return self:GetPackDisplayName(level)
end

local function GetSuitConfigMax(suitCfg)
    local suit_max = suitCfg.max
    if not suit_max and suitCfg.tiers then
        for tierCount, _ in pairs(suitCfg.tiers) do
            if not suit_max or tierCount > suit_max then
                suit_max = tierCount
            end
        end
    end
    return suit_max or 1
end

function DevourerPackControlPanel:GetItemSuits(effect, prefab)
    local suits = {}
    for _, suit_key in ipairs(self.suit_keys) do
        if effect[suit_key] then
            table.insert(suits, { name = suit_key, max = GetSuitConfigMax(self.suits_config[suit_key]) })
        end
    end
    -- 六种护符都算“符文之力”的组成，即使物品本身没有这个 key
    if prefab and add_configs.rune_amulets and add_configs.rune_amulets[prefab] then
        table.insert(suits, { name = "runepower", max = GetSuitConfigMax(add_configs.suits.runepower) })
    end
    return suits
end

function DevourerPackControlPanel:BuildShowItems()
    local show_items = {}
    local upgrade_effects = {}
    if self.devourer_pack and self.devourer_pack.replica.devourer then
        upgrade_effects = self.devourer_pack.replica.devourer.upgrade_effects or {}
    end
    -- 保留引用，供套装计数/互斥判断/效果说明使用
    self.upgrade_effects = upgrade_effects

    for key, effect in pairs(upgrade_effects) do
        -- 金块和月岩块只用于显示，不进入吞噬列表
        if effect.show and key ~= "moonrocknugget" and key ~= "goldnugget" then
            local suits = self:GetItemSuits(effect, key)
            local item = {
                key = key,
                effect = effect,
                is_suit = #suits > 0,
                suits = suits,
            }
            item.upgrade_tier = LV1_ITEMS[key] and 2 or (LV2_ITEMS[key] and 3 or nil)
            item.special_unlock = add_configs.special_unlock_items[key] == true or nil
            local search_text = self.search_text_cache[key]
            if search_text == nil then
                search_text = self:BuildItemSearchText(item)
                self.search_text_cache[key] = search_text
            end
            item.search_text = search_text
            -- 悬浮框暂时关闭(见 SHOW_ITEM_HOVER_TIP 注释)，整段逻辑保留
            if SHOW_ITEM_HOVER_TIP then
                item.hover_text = self:BuildItemHoverText(item)
            end
            table.insert(show_items, item)
        end
    end

    CURRENT_ROLE = ThePlayer ~= nil and ThePlayer.prefab or nil
    table.sort(show_items, DevourItemComparator)
    return show_items
end

-- 互斥件：伙伴已吞噬而自己没吞噬 → 永远吞不了了，不该再显示“未吞噬”
function DevourerPackControlPanel:GetMutexBlocker(item)
    local effect = item.effect
    if effect == nil or effect.enab or effect.except == nil then
        return nil
    end
    local other = self.upgrade_effects and self.upgrade_effects[effect.except]
    if other == nil or not other.enab then
        return nil
    end
    return STRINGS.NAMES[string.upper(effect.except)] or effect.except
end

-- 前置吞噬：effect.pre_devour 那件还没吞时，这件暂时不能吞(比如炮塔材料要先有炮塔)
function DevourerPackControlPanel:GetPreDevourBlocker(item)
    local effect = item.effect
    if effect == nil or effect.enab or effect.pre_devour == nil then
        return nil
    end
    local pre = self.upgrade_effects and self.upgrade_effects[effect.pre_devour]
    if pre ~= nil and pre.enab then
        return nil
    end
    return STRINGS.NAMES[string.upper(effect.pre_devour)] or effect.pre_devour
end

-- 面板格子与 Check 对齐：未吞噬但当前吞不了的物品(前置/互斥/噩梦燃料/猪皮)
-- 返回 类别, 原因文案；能吞或已吞返回 nil。判定链与 components/devourer.lua 的 Check 一致。
function DevourerPackControlPanel:GetDevourBlockInfo(item)
    local effect = item and item.effect
    if effect == nil or effect.enab then
        return nil
    end
    local blocker = self:GetMutexBlocker(item)
    if blocker ~= nil then
        return "except", T("EXCEPT_BLOCKED", blocker)
    end
    local pre_blocker = self:GetPreDevourBlocker(item)
    if pre_blocker ~= nil then
        return "pre", T("PRE_DEVOUR_BLOCKED", pre_blocker)
    end
    local effects = self.upgrade_effects or {}
    if item.key == "nightmarefuel" then
        local level = self:GetPackLevel()
        local hat = effects.alterguardianhat
        local seed = effects.lunar_seed
        local lunar_open = level >= 3
            and hat ~= nil and hat.enab == true
            and seed ~= nil and seed.enab == true and (seed.cur or 0) >= 5
        local purple = effects.purpleamulet
        local zero_open = purple ~= nil and purple.enab == true
        if not lunar_open and not zero_open then
            return "special", T("NIGHTMARE_BLOCKED")
        end
    elseif item.key == "pigskin" then
        local coin = effects.pig_coin
        if coin == nil or coin.enab ~= true then
            return "special", T("PIGSKIN_BLOCKED")
        end
    end
    return nil
end

-- 原版风格的悬浮提示(与点击弹窗并存)
function DevourerPackControlPanel:BuildItemHoverText(item)
    local name = STRINGS.NAMES[string.upper(item.key)] or item.key
    local cur, max = self:GetItemCount(item)
    local lines = { name }
    local blocker = self:GetMutexBlocker(item)
    local pre_blocker = blocker == nil and self:GetPreDevourBlocker(item) or nil

    if max > 1 then
        table.insert(lines, T("CURRENT", cur, max))
        if item.effect.enab or cur >= max then
            table.insert(lines, T("DEVOURED"))
        elseif blocker then
            table.insert(lines, T("EXCEPT_BLOCKED", blocker))
        elseif pre_blocker then
            table.insert(lines, T("PRE_DEVOUR_BLOCKED", pre_blocker))
        end
    elseif item.effect.enab then
        table.insert(lines, T("DEVOURED"))
    elseif blocker then
        table.insert(lines, T("EXCEPT_BLOCKED", blocker))
    elseif pre_blocker then
        table.insert(lines, T("PRE_DEVOUR_BLOCKED", pre_blocker))
    else
        table.insert(lines, T("NOT_DEVOURED"))
    end

    if item.special_unlock then
        table.insert(lines, T("SPECIAL_UNLOCK"))
    elseif item.upgrade_tier then
        table.insert(lines, T("UPGRADE_MATERIAL", item.upgrade_tier))
    end

    local effects = self:GetItemEffectLines(item, self.pack_level or 1)
    if #effects > 0 then
        table.insert(lines, table.concat(effects, "\n"))
    end

    return table.concat(lines, "\n")
end

function DevourerPackControlPanel:GetItemCount(item)
    local effect = item.effect
    local cur = effect.cur
    if cur == nil and effect.enab then
        cur = 1
    end
    if cur == nil then
        cur = 0
    end
    -- 互斥物品：另一个已吞噬时也按 1 显示
    if effect.except and self.upgrade_effects and self.upgrade_effects[effect.except]
        and self.upgrade_effects[effect.except].enab then
        cur = 1
    end
    local max = effect.max or 1
    return cur, max
end

-- 一件物品的炮塔说明可能有两条(能力 + 扩距)，配置里是字符串或字符串数组，这里统一成数组
local function GetTurretPanelKeys(item_key)
    local effects = add_configs.turret_panel_effects
    local entry = effects ~= nil and effects[item_key] or nil
    if entry == nil then
        return nil
    elseif type(entry) == "table" then
        return entry
    end
    return { entry }
end

-- 效果需要背包几级才生效：和 devourer.lua 的 _allowed_effects / InsertLevelEffectDesc 用同一套规则
-- (lv1.effect 里没有、lv2.effect 里也没有，就是 3 级)
local function GetEffectUnlockLevel(effect_key)
    local level_up = add_configs.level_up
    if level_up ~= nil and level_up.lv1 ~= nil and level_up.lv1.effect[effect_key] then
        return 1
    elseif level_up ~= nil and level_up.lv2 ~= nil and level_up.lv2.effect[effect_key] then
        return 2
    end
    return 3
end

-- 背包等级还不够时，在效果行末尾补上「(Lv2解锁)」这类后缀；够或等级未知则返回空串
local function GetEffectLevelSuffix(effect_key, pack_level)
    if pack_level == nil then
        return ""
    end
    local required_lv = GetEffectUnlockLevel(effect_key)
    if pack_level >= required_lv then
        return ""
    end
    local msg = (STRINGS.DP_DevourerPack or {}).LEVEL_UP_MSG or {}
    return (required_lv == 2 and msg.UP_LV2_UNLOCK or msg.UP_LV3_UNLOCK) or ""
end

-- 背包当前是否已吞噬过眼球炮塔(绑定了炮塔)
function DevourerPackControlPanel:HasBoundTurret()
    local ue = self.upgrade_effects
    if ue == nil and self.devourer_pack ~= nil and self.devourer_pack.replica ~= nil then
        local replica = self.devourer_pack.replica.devourer
        ue = replica ~= nil and replica.upgrade_effects or nil
    end
    local turret = ue ~= nil and ue.eyeturret_item or nil
    return turret ~= nil and turret.enab == true
end

-- 单件物品的效果说明(弹窗用，每行一条，不使用 \n 拼接)
function DevourerPackControlPanel:GetItemEffectLines(item, pack_level)
    local effect = item.effect
    local percent_effects = add_configs.percent_effects or {}
    local effect_strings = STRINGS.DP_DevourerPack.EFFECTS or {}
    -- 分三类输出：特殊(布尔能力/炮塔/模组)→ 通用(数值)→ 套装(最后)。
    -- 注意：pairs 是无序遍历，config 里写的顺序并不决定这里的顺序，所以必须按类别重排。
    local special = {}
    local general = {}
    local turret_lines = {}

    for key, value in pairs(effect) do
        if key ~= "max" and key ~= "cur" and key ~= "show" and key ~= "enab" and key ~= "name" then
            local is_suit_key = false
            if item.is_suit and item.suits then
                for _, suit in ipairs(item.suits) do
                    if key == suit.name then
                        is_suit_key = true
                        break
                    end
                end
            end

            if not is_suit_key then
                local desc = effect_strings[key]
                if desc then
                    local suffix = GetEffectLevelSuffix(key, pack_level)
                    if type(value) == "boolean" then
                        if value then
                            table.insert(special, desc .. suffix)
                        end
                    elseif type(value) == "number" then
                        local display_value = percent_effects[key] and (value * 100) or value
                        if string.find(desc, "%%d") or string.find(desc, "%%g") or string.find(desc, "%%s") then
                            local ok, formatted = pcall(string.format, desc, display_value)
                            if ok then
                                desc = formatted
                            end
                        end
                        table.insert(general, desc .. suffix)
                    end
                elseif key == "mod" then
                    -- 模组名已并入对应能力文案(如 防烟(永不妥协))，这里不再单独出一行
                end
            end
        end
    end

    -- 炮塔用途：这类物品除了背包效果，还会喂给绑定的炮塔(见 add_configs.turret_panel_effects)。
    -- 有非炮塔词条时照常显示；炮塔词条：已吞过炮塔直接显示，没吞过就在词条后加"（需先吞噬炮塔）"。
    local has_turret = self:HasBoundTurret()
    local turret_hint = ((STRINGS.DP_DevourerPack or {}).TURRET_NEED_TURRET) or ""
    local turret_keys = GetTurretPanelKeys(item.key)
    if turret_keys ~= nil then
        local turret_strings = STRINGS.DP_DevourerPack or {}
        for _, turret_key in ipairs(turret_keys) do
            local desc = turret_strings[turret_key]
            if desc ~= nil then
                table.insert(turret_lines, has_turret and desc or (desc .. turret_hint))
            end
        end
    end

    -- 炮塔的模组/非原版附加功能：um_only 的条目只在装了「永不妥协」时显示
    local um_effects = add_configs.turret_um_panel_effects
    local um_entry = um_effects ~= nil and um_effects[item.key] or nil
    if um_entry ~= nil and (not um_entry.um_only or ModCompat.HasUncompromising()) then
        local um_desc = (STRINGS.DP_DevourerPack or {})[um_entry.key]
        if um_desc ~= nil then
            table.insert(turret_lines, has_turret and um_desc or (um_desc .. turret_hint))
        end
    end

    -- 套装效果：放最后(标题一行、每个已达成层数一行)
    local suit_lines = {}
    if item.is_suit and item.suits and #item.suits > 0 then
        for _, suit in ipairs(item.suits) do
            local suit_count = CountSuit(self.upgrade_effects, suit.name)
            for _, line in ipairs(SuitUtil.BuildLines(suit.name, suit_count, pack_level, true)) do
                table.insert(suit_lines, line)
            end
        end
    end

    local lines = {}
    for _, l in ipairs(special) do table.insert(lines, l) end
    for _, l in ipairs(general) do table.insert(lines, l) end
    for _, l in ipairs(turret_lines) do table.insert(lines, l) end
    for _, l in ipairs(suit_lines) do table.insert(lines, l) end
    return lines
end

-- 汇总当前已吞噬效果，并按等级分组(与 BuildEffectMessage 的映射一致)
function DevourerPackControlPanel:CollectActiveEffectsByLevel()
    local all_effects = self.upgrade_effects or {}
    local pack_level = self:GetPackLevel()
    local effect_strings = STRINGS.DP_DevourerPack.EFFECTS or {}
    local numeric_totals = {}
    local boolean_effects = {}
    local suit_counts = {}

    for _, effect_data in pairs(all_effects) do
        if effect_data.enab and (not effect_data.max or (effect_data.cur or 0) > 0) then
            local contribution = effect_data.cur or 1

            for stat, value in pairs(effect_data) do
                if stat ~= "max" and stat ~= "cur" and stat ~= "show"
                    and stat ~= "enab" and stat ~= "name"
                    and not add_configs.excluded_attrs[stat] then
                    if type(value) == "number" then
                        numeric_totals[stat] = (numeric_totals[stat] or 0) + (value * contribution)
                    elseif type(value) == "boolean" and value then
                        boolean_effects[stat] = true
                    end
                end
            end

            for _, suit_key in ipairs(self.suit_keys) do
                if effect_data[suit_key] then
                    -- suit_once：吞多次也只算 1 件
                    suit_counts[suit_key] = (suit_counts[suit_key] or 0)
                        + (effect_data.suit_once and 1 or contribution)
                end
            end
        end
    end

    local rune_count = CountRuneTypes(all_effects)
    if rune_count > 0 then
        suit_counts.runepower = rune_count
    end

    local effects_by_level = { [1] = {}, [2] = {}, [3] = {} }

    for stat, total in pairs(numeric_totals) do
        if effect_strings[stat] and total ~= 0 and not suit_counts[stat] then
            local display_value = add_configs.percent_effects[stat] and (total * 100) or total
            local ok, formatted = pcall(string.format, effect_strings[stat], display_value)
            if ok then
                table.insert(effects_by_level[GetEffectLevel(stat)], formatted)
            end
        end
    end

    for stat, _ in pairs(boolean_effects) do
        if effect_strings[stat] and not suit_counts[stat] then
            table.insert(effects_by_level[GetEffectLevel(stat)], effect_strings[stat])
        end
    end

    for suit_key, count in pairs(suit_counts) do
        local inline = SuitUtil.BuildInline(suit_key, count, pack_level)
        if inline ~= "" then
            table.insert(effects_by_level[GetEffectLevel(suit_key)], inline)
        end
    end

    for level = 1, 3 do
        table.sort(effects_by_level[level])
    end

    return effects_by_level, pack_level
end

-- UTF-8 字符宽度估计：CJK 算 2 个单位，ASCII 算 1 个
local function Utf8CharLen(byte)
    if byte < 0x80 then
        return 1
    elseif byte >= 0xF0 then
        return 4
    elseif byte >= 0xE0 then
        return 3
    elseif byte >= 0xC0 then
        return 2
    end
    return 1
end

-- HEADERFONT 实测(按截图比例反推)：ASCII ≈ 0.28 倍字号、CJK ≈ 0.56 倍字号
local TEXT_UNIT_WIDTH = 0.28

local function EstimateTextWidth(text, font_size)
    local units = 0
    local i = 1
    while i <= #text do
        local len = Utf8CharLen(string.byte(text, i))
        units = units + ((len > 1) and 2 or 1)
        i = i + len
    end
    return units * font_size * TEXT_UNIT_WIDTH
end

function DevourerPackControlPanel:WrapText(text, font_size, max_width)
    local max_units = math.max(1, math.floor(max_width / (font_size * TEXT_UNIT_WIDTH)))
    local lines = {}
    local current = {}
    local units = 0
    local i = 1

    while i <= #text do
        local byte = string.byte(text, i)
        local len = Utf8CharLen(byte)
        local ch = string.sub(text, i, i + len - 1)

        if ch == "\n" then
            table.insert(lines, table.concat(current))
            current = {}
            units = 0
        else
            local w = (len > 1) and 2 or 1
            if units + w > max_units and #current > 0 then
                table.insert(lines, table.concat(current))
                current = {}
                units = 0
            end
            table.insert(current, ch)
            units = units + w
        end

        i = i + len
    end

    if #current > 0 or #lines == 0 then
        table.insert(lines, table.concat(current))
    end
    return lines
end

function DevourerPackControlPanel:WrapLineItems(items, font_size, max_width)
    local wrapped = {}
    for _, item in ipairs(items or {}) do
        for _, text in ipairs(self:WrapText(item.text, font_size, max_width)) do
            table.insert(wrapped, { text = text, colour = item.colour })
        end
    end
    return wrapped
end

-- 通用单列文本滚动列表(左栏效果、弹窗效果共用)
function DevourerPackControlPanel:MakeTextScroller(parent, width, height, line_h, font_size, x, y, scroll_per_click)
    local visible_rows = math.max(1, math.floor(height / line_h))
    -- 滚动条在裁剪区外侧，文字实际可用宽度只需留少量内边距
    local text_width = width - 8

    local function ItemCtor(_, index)
        local widget = Widget("devour_text_line_" .. tostring(index))
        -- 透明按钮用于获得焦点，保证鼠标悬停时滚轮可以滚动列表
        widget.btn = widget:AddChild(ImageButton("images/ui.xml", "blank.tex"))
        widget.btn.scale_on_focus = false
        widget.btn.move_on_click = false
        widget.btn:ForceImageSize(width, line_h)
        widget.btn:SetOnClick(function() end)
        widget.text = widget:AddChild(Text(HEADERFONT, font_size, "", { 0.95, 0.9, 0.8, 1 }))
        widget.text:SetHAlign(ANCHOR_LEFT)
        widget.text:SetRegionSize(text_width, line_h)
        widget.text:SetPosition(0, 0)
        return widget
    end

    local function ApplyItem(_, widget, data)
        if not data then
            widget:Hide()
            return
        end
        widget:Show()
        widget.text:SetString(data.text)
        widget.text:SetColour(unpack(data.colour or { 0.95, 0.9, 0.8, 1 }))
    end

    local scroller = TEMPLATES.ScrollingGrid({}, {
        widget_width = width,
        widget_height = line_h,
        num_visible_rows = visible_rows,
        num_columns = 1,
        item_ctor_fn = ItemCtor,
        apply_fn = ApplyItem,
        scrollbar_offset = 2,
        scrollbar_height_offset = 0,
        scroll_per_click = scroll_per_click or 1,
        force_peek = true,
    })
    scroller:SetPosition(x, y)
    scroller.text_width = text_width
    parent:AddChild(scroller)
    return scroller
end

function DevourerPackControlPanel:GetPortraitAtlas(prefab)
    local candidates = {
        { "images/saveslot_portraits.xml", prefab .. ".tex" },
        { "images/saveslot_portraits/" .. prefab .. ".xml", prefab .. ".tex" },
    }
    for _, candidate in ipairs(candidates) do
        local resolved = resolvefilepath_soft(candidate[1])
        if resolved and TheSim:AtlasContains(resolved, candidate[2]) then
            return candidate[1], candidate[2]
        end
    end
    return "images/saveslot_portraits.xml", "unknown.tex"
end

function DevourerPackControlPanel:GetCachedItemImage(prefab)
    -- 吞噬者背包自己的图标：读它当前真正的物品图(跟随外观/皮肤设置)，不缓存
    if prefab == "devourer_pack" then
        local invitem = self.devourer_pack and self.devourer_pack.replica
            and self.devourer_pack.replica.inventoryitem
        if invitem ~= nil then
            local atlas, image = invitem:GetAtlas(), invitem:GetImage()
            if atlas ~= nil and image ~= nil then
                return atlas, image
            end
        end
        return FALLBACK_ITEM_ATLAS, FALLBACK_ITEM_TEX -- 兜底：吞噬者背包图标
    end

    self._item_image_cache = self._item_image_cache or {}
    local cached = self._item_image_cache[prefab]
    if cached then
        return cached[1], cached[2]
    end
    local atlas, tex = self:GetItemImage(prefab)
    if atlas == nil then
        atlas, tex = FALLBACK_ITEM_ATLAS, FALLBACK_ITEM_TEX
    end
    self._item_image_cache[prefab] = { atlas, tex }
    return atlas, tex
end

function DevourerPackControlPanel:UpdateDevourLevelSelection()
    for level, btn in pairs(self.level_buttons or {}) do
        if btn.parent ~= nil then
            if level == self.devour_level then
                btn:SetImageNormalColour(1, 1, 1, 1)
                btn:SetImageFocusColour(1, 1, 1, 1)
            else
                btn:SetImageNormalColour(0.55, 0.55, 0.55, 1)
                btn:SetImageFocusColour(0.9, 0.9, 0.9, 1)
            end
        end

        -- 方形外框跟着一起明暗，选中态才看得出来
        local frame = self.level_frames and self.level_frames[level]
        if frame and frame.parent ~= nil then
            if level == self.devour_level then
                frame:SetTint(1, 1, 1, 1)
            else
                frame:SetTint(0.55, 0.55, 0.55, 1)
            end
        end
    end
end

function DevourerPackControlPanel:UpdateDevourFilterButtons()
    for id, btn in pairs(self.filter_buttons or {}) do
        local selected = (id == self.devour_filter)
        if btn.parent ~= nil then
            if selected then
                btn:SetTextColour(1, 0.86, 0.45, 1)
                btn:SetTextFocusColour(1, 0.94, 0.62, 1)
            else
                btn:SetTextColour(0.8, 0.76, 0.68, 1)
                btn:SetTextFocusColour(1, 1, 1, 1)
            end
        end
        local bg = self.filter_bgs and self.filter_bgs[id]
        if bg and bg.parent ~= nil then
            if selected then
                bg:SetTint(0.52, 0.39, 0.16, 0.9)
            else
                bg:SetTint(0.13, 0.11, 0.09, 0.72)
            end
        end
    end
end

-- 传送按钮只在吞过传送魔杖后出现
function DevourerPackControlPanel:UpdateMapTeleportButton()
    local btn = self.map_tp_btn
    local bg = self.map_tp_bg
    if btn == nil or btn.parent == nil or bg == nil or bg.parent == nil then
        return
    end
    local effect = self.upgrade_effects and self.upgrade_effects["telestaff"]
    local unlocked = effect ~= nil and effect.enab == true
    if unlocked then
        btn:Show()
        bg:Show()
    else
        btn:Hide()
        bg:Hide()
    end
end

function DevourerPackControlPanel:ItemMatchesFilter(item)
    local filter = self.devour_filter or "all"
    if filter == "all" then
        return true
    elseif filter == "upgrade" then
        return LV1_ITEMS[item.key] == true or LV2_ITEMS[item.key] == true
    elseif filter == "devoured" then
        return item.effect.enab == true
    elseif filter == "not_devoured" then
        -- 互斥件被另一边锁死就永远吞不了，不该再算进“未吞噬”
        return item.effect.enab ~= true and self:GetDevourBlockInfo(item) ~= "except"
    elseif filter == "role" then
        return item.effect.role ~= nil
    elseif filter == "food" then
        -- 食物表独立于 FOOD_MAX 开关始终存在，用它判定最稳(不依赖运行时是否已并入)
        return add_configs.food_effects[item.key] ~= nil
    end
    return true
end

-- 搜索索引：prefab + 中英文物品名 + 效果 key/中英文效果说明
function DevourerPackControlPanel:BuildItemSearchText(item)
    local parts = { item.key }

    local localized_name = STRINGS.NAMES[string.upper(item.key)]
    if localized_name then
        table.insert(parts, localized_name)
    end

    local item_alias = search_aliases.items[item.key]
    if item_alias then
        if item_alias.en then table.insert(parts, item_alias.en) end
        if item_alias.zh then table.insert(parts, item_alias.zh) end
    end

    if item.upgrade_tier then
        table.insert(parts, item.upgrade_tier == 2 and "升2 升级2级 upgrade2 upgrade 2 lv2 level2" or "升3 升级3级 upgrade3 upgrade 3 lv3 level3")
    end
    if item.special_unlock then
        table.insert(parts, "特殊解锁 4x9 4×9 special unlock")
    end

    local effect_strings = STRINGS.DP_DevourerPack.EFFECTS or {}
    local mod_names = STRINGS.DP_DevourerPack.MOD or {}
    local event_names = STRINGS.DP_DevourerPack.EVENT or {}
    for key, value in pairs(item.effect) do
        if key ~= "max" and key ~= "cur" and key ~= "show" and key ~= "enab" and key ~= "name" then
            local meaningful = value == true
                or (type(value) == "number" and value ~= 0)
                or type(value) == "string"
            if meaningful then
                table.insert(parts, key)

                local desc = effect_strings[key]
                if desc then table.insert(parts, desc) end

                local effect_alias = search_aliases.effects[key]
                if effect_alias then
                    if effect_alias.en then table.insert(parts, effect_alias.en) end
                    if effect_alias.cn then table.insert(parts, effect_alias.cn) end
                end

                if key == "mod" and mod_names[value] then
                    table.insert(parts, mod_names[value])
                elseif key == "event" and event_names[value] then
                    table.insert(parts, event_names[value])
                end
            end
        end
    end

    -- 炮塔用途也要能搜到：这类说明不在 EFFECTS 表里，走 turret_panel_effects，
    -- 只按背包效果建索引的话搜"炮塔"就只能搜到眼球炮塔本体
    local turret_keys = GetTurretPanelKeys(item.key)
    if turret_keys ~= nil then
        table.insert(parts, "炮塔 吞噬者炮塔 turret")
        local turret_strings = STRINGS.DP_DevourerPack or {}
        for _, turret_key in ipairs(turret_keys) do
            local desc = turret_strings[turret_key]
            if desc ~= nil then
                table.insert(parts, desc)
            end
        end
    end

    -- 炮塔的模组/非原版附加说明也进搜索索引(um_only 条目同样只在装了「永不妥协」时生效)
    local um_entry = add_configs.turret_um_panel_effects ~= nil and add_configs.turret_um_panel_effects[item.key] or nil
    if um_entry ~= nil and (not um_entry.um_only or ModCompat.HasUncompromising()) then
        local um_desc = (STRINGS.DP_DevourerPack or {})[um_entry.key]
        if um_desc ~= nil then
            table.insert(parts, "炮塔 吞噬者炮塔 turret")
            table.insert(parts, um_desc)
        end
    end

    return string.lower(table.concat(parts, " "))
end

function DevourerPackControlPanel:ItemMatchesSearch(item, query)
    if query == "" then
        return true
    end
    return string.find(item.search_text or "", query, 1, true) ~= nil
end

function DevourerPackControlPanel:GetFilteredDevourItems()
    local query = string.lower(self.devour_search or "")
    query = query:match("^%s*(.-)%s*$") or query
    local items = {}
    for _, item in ipairs(self.show_items or {}) do
        local ok = true
        if not self:ItemMatchesFilter(item) then
            ok = false
        end
        if ok and not self:ItemMatchesSearch(item, query) then
            ok = false
        end
        if ok then
            table.insert(items, item)
        end
    end
    return items
end

function DevourerPackControlPanel:UpdateDevourGrid(reset_scroll)
    if not (self.devour_grid and self.devour_grid.parent ~= nil) then
        return
    end
    local items = self:GetFilteredDevourItems()
    self.devour_grid:SetItemsData(items)
    if reset_scroll ~= false then
        self.devour_grid:ResetScroll()
    end
    self.devour_result_count = #items
    self:UpdateDevourCountText()
end

function DevourerPackControlPanel:UpdateDevourCountText()
    if self.devour_count_text == nil or self.devour_count_text.parent == nil then
        return
    end
    self.devour_count_text:SetColour(0.82, 0.78, 0.7, 1)
    self.devour_count_text:SetString(T("COUNT", self.devour_result_count or 0))
end

-- 传送条件不满足：原因显示在按钮正上方那行(原“共N个”计数)，几秒后恢复
function DevourerPackControlPanel:ShowMapTeleportReason(reason_key, reason_amount)
    local lbl = self.devour_count_text
    if lbl == nil or lbl.parent == nil then
        return
    end
    local msgs = (STRINGS.DP_DevourerPack and STRINGS.DP_DevourerPack.MAP_TP) or {}
    local text = msgs[reason_key]
    if text == nil then
        return
    end
    if reason_amount ~= nil and reason_amount > 0 and string.find(text, "%%d") then
        text = string.format(text, reason_amount)
    end
    lbl:SetString(text)
    lbl:SetColour(1, 0.45, 0.4, 1)
    if self.map_tp_msg_task ~= nil then
        self.map_tp_msg_task:Cancel()
    end
    self.map_tp_msg_task = self.inst:DoTaskInTime(4, function()
        self.map_tp_msg_task = nil
        self:UpdateDevourCountText()
    end)
end

function DevourerPackControlPanel:RefreshDevourEffectsPanel()
    if not (self.devour_effects_scroller and self.devour_effects_scroller.parent ~= nil) then
        return
    end

    local effects_by_level, pack_level = self:CollectActiveEffectsByLevel()
    local levels_to_show = { self.devour_level }
    if (self.devour_level or 0) == 0 then
        levels_to_show = { 1, 2, 3 }
    end

    local lines = {}
    for _, level in ipairs(levels_to_show) do
        local colour = (level <= pack_level) and { 0.95, 0.9, 0.8, 1 } or { 0.58, 0.55, 0.5, 1 }
        for _, text in ipairs(effects_by_level[level] or {}) do
            table.insert(lines, { text = text, colour = colour })
        end
    end
    if #lines == 0 then
        lines[1] = { text = T("NO_ACTIVE_EFFECTS"), colour = { 0.78, 0.73, 0.65, 1 } }
    end

    -- 长效果按滚动列表的实际文字宽度换行
    local display_lines = self:WrapLineItems(lines, 14, self.devour_effects_scroller.text_width or 227)
    self.devour_effects_scroller:SetItemsData(display_lines)
    self.devour_effects_scroller:ResetScroll()
end

function DevourerPackControlPanel:BuildDevourLeftColumn()
    local left = self.buttons_container:AddChild(Widget("devour_left"))
    self.devour_left = left

    -- 角色头像(缩小并贴左)
    local portrait_prefab = (self.player and self.player.prefab) or "unknown"
    local portrait_atlas, portrait_tex = self:GetPortraitAtlas(portrait_prefab)
    local portrait = left:AddChild(Image(portrait_atlas, portrait_tex))
    portrait:ScaleToSize(64, 64)
    portrait:SetPosition(-335, 168)

    -- 昵称 / ID：头像右侧，与头像留出 10px 间距
    local player_name = (self.player and self.player.name) or (TheNet and TheNet:GetLocalUserName()) or T("PLAYER_FALLBACK")
    local name_text = left:AddChild(Text(HEADERFONT, 22, player_name, UICOLOURS.GOLD))
    name_text:SetHAlign(ANCHOR_LEFT)
    name_text:SetRegionSize(180, 26)
    name_text:SetPosition(-193, 181)

    local userid = self.player and (self.player.userid or self.player.GUID) or ""
    userid = tostring(userid)
    if #userid > 18 then
        userid = string.sub(userid, 1, 18) .. "…"
    end
    local id_text = left:AddChild(Text(HEADERFONT, 16, "ID: " .. userid, { 0.78, 0.72, 0.62, 1 }))
    id_text:SetHAlign(ANCHOR_LEFT)
    id_text:SetRegionSize(180, 20)
    id_text:SetPosition(-193, 155)

    -- 4 个分类图标：用官方 inv_slot 的方形外框(不要圆形头像框)，拉开间距、整体贴左。
    -- 名字改成悬浮/焦点提示，不再占一行，所以图标、分割线、列表整体比原来高 28
    self.level_buttons = {}
    self.level_frames = {}
    local icon_y = 112
    local icon_x = { -333, -277, -221, -165 }
    for i = 1, 4 do
        local level = i - 1

        local frame = left:AddChild(Image("images/hud.xml", "inv_slot.tex"))
        frame:SetSize(48, 48)
        frame:SetPosition(icon_x[i], icon_y)
        frame:SetClickable(false)
        self.level_frames[level] = frame

        local icon_atlas, icon_tex = self:GetCachedItemImage(LEVEL_ICON_PREFABS[i])
        local btn = left:AddChild(ImageButton(icon_atlas, icon_tex, icon_tex, icon_tex))
        btn.scale_on_focus = false
        btn.move_on_click = false
        btn:ForceImageSize(40, 40)
        btn:SetPosition(icon_x[i], icon_y)
        btn:SetHoverText(self:GetLevelIconTooltip(level))

        local target_level = level
        btn:SetOnClick(function()
            if self.devour_level == target_level then
                return
            end
            self.devour_level = target_level
            self:UpdateDevourLevelSelection()
            -- 左侧图标只筛选“已生效效果”，不影响右侧吞噬列表
            self:RefreshDevourEffectsPanel()
        end)
        self.level_buttons[level] = btn
    end

    -- 图标下的细分割线：只覆盖图标区域，不再使用会溢出的官方长线
    local divider_line = left:AddChild(Image("images/global.xml", "square.tex"))
    divider_line:ScaleToSize(216, 2)
    divider_line:SetTint(0.85, 0.72, 0.45, 0.9)
    divider_line:SetPosition(-249, 60)
    divider_line:SetClickable(false)

    -- 效果列表(不再显示“1级已生效效果”标题)
    self.devour_effects_scroller = self:MakeTextScroller(left, 235, 260, 18, 14, -236, -78)
end

function DevourerPackControlPanel:BuildDevourRightColumn()
    local right = self.buttons_container:AddChild(Widget("devour_right"))
    self.devour_right = right

    -- 搜索框
    local search_root = right:AddChild(TEMPLATES.StandardSingleLineTextEntry(nil, 250, 30, HEADERFONT, 18, T("SEARCH_PROMPT")))
    search_root:SetPosition(55, 182)
    local textbox = search_root.textbox
    textbox:SetTextLengthLimit(40)
    textbox:SetForceEdit(true)
    textbox:EnableWordWrap(false)
    textbox:EnableScrollEditWindow(true)
    textbox:SetHelpTextEdit("")
    textbox:SetHelpTextApply(T("SEARCH_APPLY"))
    -- 提示文本已由 StandardSingleLineTextEntry 创建，重复调用 SetTextPrompt 会出现两条重叠提示
    textbox.prompt:SetHAlign(ANCHOR_MIDDLE)
    self.searchbox = textbox

    self._building_search = true
    textbox:SetString(self.devour_search or "")
    self._building_search = false

    local function ApplySearch()
        if self._building_search then
            return
        end
        self.devour_search = textbox:GetString()
        self:UpdateDevourGrid()
    end

    textbox.OnTextInputted = function()
        if self.search_task then
            self.search_task:Cancel()
        end
        self.search_task = self.inst:DoTaskInTime(0.2, function()
            self.search_task = nil
            ApplySearch()
        end)
    end
    textbox.OnTextEntered = function()
        if self.search_task then
            self.search_task:Cancel()
            self.search_task = nil
        end
        ApplySearch()
    end

    -- 结果计数
    self.devour_count_text = right:AddChild(Text(HEADERFONT, 16, "", { 0.82, 0.78, 0.7, 1 }))
    self.devour_count_text:SetHAlign(ANCHOR_RIGHT)
    self.devour_count_text:SetRegionSize(140, 20)
    self.devour_count_text:SetPosition(290, 182)

    -- 类型筛选(带底色，选中项高亮；整块底色都可点击)
    self.filter_buttons = {}
    self.filter_bgs = {}
    -- 6 个筛选要和右边的传送按钮共用一行，间距/内边距压紧一点(英文更宽)
    local chip_h, chip_gap, chip_pad = 28, 6, 12
    -- 第一个分类的左边缘与网格第一列的描边左边缘对齐
    local chip_x = DEVOUR_COL_LEFT
    for _, filter in ipairs(DEVOUR_FILTERS) do
        local label = T(filter.text_key)
        local chip_w = math.max(36, math.floor(EstimateTextWidth(label, 17) + chip_pad))
        local x = chip_x + chip_w / 2

        local bg = right:AddChild(Image("images/global.xml", "square.tex"))
        bg:ScaleToSize(chip_w, chip_h)
        bg:SetPosition(x, 145)
        bg:SetTint(0.13, 0.11, 0.09, 0.72)
        bg:SetClickable(false)

        local btn = right:AddChild(TextButton())
        btn:SetFont(HEADERFONT)
        btn:SetTextSize(17)
        -- 先给文字设区域，SetText 会按区域大小撑开透明点击图
        btn.text:SetRegionSize(chip_w, chip_h)
        btn:SetText(label)
        btn:SetPosition(x, 145)
        if filter.id == "upgrade" then
            btn:SetHoverText(T("FILTER_UPGRADE_TIP"))
        end
        local filter_id = filter.id
        btn:SetOnClick(function()
            if self.devour_filter == filter_id then
                return
            end
            self.devour_filter = filter_id
            self:UpdateDevourFilterButtons()
            self:UpdateDevourGrid()
        end)
        self.filter_buttons[filter_id] = btn
        self.filter_bgs[filter_id] = bg
        chip_x = chip_x + chip_w + chip_gap
    end

    -- 吞噬者传送入口：吞过 telestaff 才显示，点击后进入传送模式并打开地图(关图取消)
    local tp_label = T("MAP_TELEPORT")
    local tp_w = math.max(72, math.floor(EstimateTextWidth(tp_label, 17) + chip_pad))
    local tp_x = 330 - tp_w / 2
    local tp_bg = right:AddChild(Image("images/global.xml", "square.tex"))
    tp_bg:ScaleToSize(tp_w, chip_h)
    tp_bg:SetPosition(tp_x, 145)
    tp_bg:SetTint(0.26, 0.17, 0.42, 0.85)
    tp_bg:SetClickable(false)

    local tp_btn = right:AddChild(TextButton())
    tp_btn:SetFont(HEADERFONT)
    tp_btn:SetTextSize(17)
    tp_btn.text:SetRegionSize(tp_w, chip_h)
    tp_btn:SetText(tp_label)
    tp_btn:SetPosition(tp_x, 145)
    tp_btn:SetTextColour(0.85, 0.75, 1, 1)
    tp_btn:SetTextFocusColour(1, 0.95, 1, 1)
    tp_btn:SetHoverText(T("MAP_TELEPORT_TIP"))
    tp_btn:SetOnClick(function()
        SendModRPCToServer(MOD_RPC["devourer_pack"]["ArmMapTeleport"])
    end)
    self.map_tp_btn = tp_btn
    self.map_tp_bg = tp_bg

    -- 8 列物品网格(加大间距)
    self.devour_grid = self:BuildDevourGrid(right)
    self.devour_grid:SetPosition(DEVOUR_GRID_X, DEVOUR_GRID_Y)
end

function DevourerPackControlPanel:BuildDevourGrid(parent)
    local cell_size = DEVOUR_CELL
    -- 占位图必须真实存在，否则每个格子都会刷一条
    -- "Error Looking for default texture in from atlas 'images/inventoryimages.xml'"
    local default_atlas, default_tex = self:GetCachedItemImage("backpack")

    local function ItemCtor(_, index)
        local cell = Widget("devour_cell_" .. tostring(index))

        -- 整格透明按钮：图标/角标不接收点击，避免出现“点角标没反应”
        cell.click = cell:AddChild(ImageButton("images/ui.xml", "blank.tex"))
        cell.click.scale_on_focus = false
        cell.click.move_on_click = false
        cell.click:ForceImageSize(cell_size, cell_size)

        -- 彩色描边框：升2紫、升3金、4×9 特殊解锁血红
        local function AddFrameBar()
            local bar = cell:AddChild(Image("images/global.xml", "square.tex"))
            bar:SetClickable(false)
            bar:Hide()
            return bar
        end

        cell.frame_t = AddFrameBar()
        cell.frame_t:ScaleToSize(42, 2)
        cell.frame_t:SetPosition(0, 22)
        cell.frame_b = AddFrameBar()
        cell.frame_b:ScaleToSize(42, 2)
        cell.frame_b:SetPosition(0, -18)
        cell.frame_l = AddFrameBar()
        cell.frame_l:ScaleToSize(2, 38)
        cell.frame_l:SetPosition(-20, 2)
        cell.frame_r = AddFrameBar()
        cell.frame_r:ScaleToSize(2, 38)
        cell.frame_r:SetPosition(20, 2)

        cell.icon = cell:AddChild(Image(default_atlas, default_tex))
        cell.icon:ScaleToSize(38, 38)
        cell.icon:SetPosition(0, 2)
        cell.icon:SetClickable(false)

        -- 多件物品显示 cur/max；单件不显示数量，改用右下角绿点角标表示已吞噬
        cell.count = cell:AddChild(Text(HEADERFONT, 13, "", { 0.86, 0.83, 0.76, 1 }))
        cell.count:SetHAlign(ANCHOR_RIGHT)
        cell.count:SetPosition(23, -21)
        cell.count:SetClickable(false)
        cell.count:Hide()

        -- 已吞噬角标(仅 max ≤ 1 的物品)：图标右下角绿色对勾
        -- 用一张 32×32 贴图(柔和绿勾 + 深色衬底 + 抗锯齿)，单个 Image 控件，不再用横条拼接
        cell.done_check = cell:AddChild(Image("images/done_check.xml", "done_check.tex"))
        cell.done_check:ScaleToSize(16, 16)
        cell.done_check:SetPosition(11, -9)
        cell.done_check:SetClickable(false)
        cell.done_check:Hide()

        return cell
    end

    local function SetDoneBadge(cell, visible)
        if visible then
            cell.done_check:Show()
        else
            cell.done_check:Hide()
        end
    end

    local function ApplyItem(_, cell, data)
        if not data then
            cell:Hide()
            return
        end
        cell:Show()

        local atlas, tex = self:GetCachedItemImage(data.key)
        cell.icon:SetTexture(atlas, tex)
        cell.icon:ScaleToSize(38, 38)

        -- 边框颜色：血量红 > 升3金 > 升2紫
        local frame_color
        if add_configs.special_unlock_items[data.key] then
            frame_color = { 0.68, 0.38, 1, 1 }      -- 紫：4×9 特殊解锁
        elseif data.upgrade_tier == 3 then
            frame_color = { 0.35, 0.60, 1, 1 }      -- 蓝：升3
        elseif data.upgrade_tier == 2 then
            frame_color = { 0.35, 0.85, 0.35, 1 }   -- 绿：升2
        end

        for _, bar in ipairs({ cell.frame_t, cell.frame_b, cell.frame_l, cell.frame_r }) do
            if frame_color then
                bar:SetTint(unpack(frame_color))
                bar:Show()
            else
                bar:Hide()
            end
        end

        local cur, max = self:GetItemCount(data)
        -- 当前吞不了的物品(前置/互斥/特殊条件)压暗图标，不再看起来像“可以吞噬”
        local blocked = self:GetDevourBlockInfo(data) ~= nil
        if blocked then
            cell.icon:SetTint(0.38, 0.36, 0.36, 0.75)
        else
            cell.icon:SetTint(1, 1, 1, 1)
        end
        if max > 1 then
            SetDoneBadge(cell, false)
            cell.count:Show()
            cell.count:SetString(string.format("%d/%d", cur, max))
            if cur <= 0 then
                cell.count:SetColour(0.86, 0.83, 0.76, 1)
            elseif cur < max then
                cell.count:SetColour(1, 0.82, 0.3, 1)
            else
                cell.count:SetColour(0.55, 1, 0.55, 1)
            end
            if blocked then
                cell.count:SetColour(0.52, 0.48, 0.44, 1)
            end
        else
            cell.count:Hide()
            -- 无 max / max=1 的物品只能吞一次：已吞噬才显示右下角绿色对勾角标
            if data.effect.enab == true and not blocked then
                SetDoneBadge(cell, true)
            else
                SetDoneBadge(cell, false)
            end
        end

        -- 悬浮框暂时关闭(见 SHOW_ITEM_HOVER_TIP 注释)：格子复用时也要清掉上一次的提示
        if SHOW_ITEM_HOVER_TIP and data.hover_text and data.hover_text ~= "" then
            cell.click:SetHoverText(data.hover_text, { font = NEWFONT_OUTLINE, offset_y = 90 })
        else
            cell.click:ClearHoverText()
        end

        cell.click:SetOnClick(function()
            -- 弹窗打开期间格子点击一律忽略(弹窗是模态的，避免点击滚动条/空白漏到背后格子切物品)
            if self.devour_popup_layer ~= nil then return end
            self:ShowDevourItemPopup(data)
        end)
    end

    local grid = TEMPLATES.ScrollingGrid({}, {
        widget_width = cell_size,
        widget_height = cell_size,
        num_visible_rows = 6,
        num_columns = DEVOUR_COLS,
        item_ctor_fn = ItemCtor,
        apply_fn = ApplyItem,
        scrollbar_offset = 6,
        scrollbar_height_offset = 0,
        force_peek = true,
    })
    parent:AddChild(grid)
    return grid
end

function DevourerPackControlPanel:CloseDevourItemPopup()
    self._popup_effects_scroller = nil
    self:DetachPopupWheelHandlers()
    if self.devour_popup_layer then
        self.devour_popup_layer:Kill()
        self.devour_popup_layer = nil
    end
end

-- 弹窗打开时接管滚轮：面板挂在 HUD 上，控件事件传不到这里(会掉到相机缩放)，
-- 所以直接挂输入处理器滚动效果列表。相机缩放另有 playercontroller 的补丁挡着。
function DevourerPackControlPanel:ScrollPopupEffects(dir)
    local sc = self._popup_effects_scroller
    if sc ~= nil and sc.parent ~= nil and sc.scroll_bar ~= nil and sc.scroll_bar:IsVisible() then
        sc:Scroll(dir * (sc.scroll_per_click or 1))
        return true
    end
    return false
end

function DevourerPackControlPanel:AttachPopupWheelHandlers()
    if self._popup_wheel ~= nil then return end
    local function step(dir)
        return function(down)
            if not down then return end
            self:ScrollPopupEffects(dir)
        end
    end
    self._popup_wheel = {
        TheInput:AddControlHandler(CONTROL_SCROLLBACK, step(-1)),
        TheInput:AddControlHandler(CONTROL_SCROLLFWD, step(1)),
    }
end

function DevourerPackControlPanel:DetachPopupWheelHandlers()
    if self._popup_wheel == nil then return end
    for _, h in ipairs(self._popup_wheel) do
        if h ~= nil and h.Remove ~= nil then h:Remove() end
    end
    self._popup_wheel = nil
end

function DevourerPackControlPanel:ShowDevourItemPopup(item)
    self:CloseDevourItemPopup()

    local layer = self.buttons_container:AddChild(Widget("devour_popup_layer"))
    self.devour_popup_layer = layer

    -- 弹窗打开时先用一层全屏遮罩(仅覆盖面板区域)吃掉弹窗外的点击与悬停，
    -- 避免穿透到背后的物品格子(之前点滚动条会切到别的物品弹窗、滚轮也滚不动，就是背后格子抢走了焦点)。
    -- 遮罩在弹窗下层，点击它本身什么也不做，关闭仍只走右上角 X。
    local backdrop = layer:AddChild(ImageButton("images/ui.xml", "blank.tex"))
    backdrop.scale_on_focus = false
    backdrop.move_on_click = false
    backdrop.stopclicksound = true
    backdrop:ForceImageSize(self.w, self.h)
    backdrop:SetPosition(0, 0)
    backdrop:SetOnClick(function() end)

    -- 弹窗本体不要把 SetClickable 设成 false：那样整个子树都收不到悬停焦点/点击，
    -- 滚动条、箭头、滚轮全部失效，事件全漏到下面的格子。
    local popup = layer:AddChild(Widget("devour_item_popup"))

    -- 弹窗内部透明按钮：点击空白处不会穿透到遮罩
    local blocker = popup:AddChild(ImageButton("images/ui.xml", "blank.tex"))
    blocker.scale_on_focus = false
    blocker.move_on_click = false
    blocker.stopclicksound = true
    blocker:ForceImageSize(440, 340)
    blocker:SetOnClick(function() end)

    local bg = popup:AddChild(TEMPLATES.RectangleWindow(440, 340))
    local r, g, b = unpack(UICOLOURS.BROWN_DARK)
    bg:SetBackgroundTint(r, g, b, 1)
    -- 装饰层全部不接收点击，避免挡住关闭按钮/遮罩
    local function NoClick(widget)
        if widget then widget:SetClickable(false) end
    end
    NoClick(bg)
    NoClick(bg.mid_center)
    for _, element in ipairs(bg.elements or {}) do
        NoClick(element)
    end

    local item_name = STRINGS.NAMES[string.upper(item.key)] or item.key
    local title = popup:AddChild(Text(HEADERFONT, 22, item_name, UICOLOURS.GOLD))
    title:SetHAlign(ANCHOR_MIDDLE)
    title:SetRegionSize(360, 28)
    title:SetPosition(0, 142)

    local atlas, tex = self:GetCachedItemImage(item.key)
    local icon = popup:AddChild(Image(atlas, tex))
    icon:ScaleToSize(70, 70)
    icon:SetPosition(-150, 66)

    local cur, max = self:GetItemCount(item)
    local count_text = popup:AddChild(Text(HEADERFONT, 20,
        T("CURRENT", cur, max), { 0.95, 0.9, 0.8, 1 }))
    count_text:SetHAlign(ANCHOR_LEFT)
    count_text:SetRegionSize(260, 24)
    -- RegionSize 以位置为中心，左对齐要 + 半个区域宽度
    count_text:SetPosition(25, 92)

    local devoured = item.effect.enab or (max > 1 and cur >= max)
    local blocker = self:GetMutexBlocker(item)
    local pre_blocker = blocker == nil and self:GetPreDevourBlocker(item) or nil
    local block_kind, block_text = self:GetDevourBlockInfo(item)
    local state_text = popup:AddChild(Text(HEADERFONT, 18,
        devoured and T("DEVOURED")
            or (blocker and T("EXCEPT_BLOCKED", blocker)
                or (pre_blocker and T("PRE_DEVOUR_BLOCKED", pre_blocker)
                    or block_text or T("NOT_DEVOURED"))),
        { 0.95, 0.9, 0.8, 1 }))
    state_text:SetHAlign(ANCHOR_LEFT)
    state_text:SetRegionSize(260, 22)
    state_text:SetPosition(25, 68)
    if not devoured and block_kind ~= nil then
        state_text:SetColour(0.72, 0.62, 0.85, 1)
    end

    local upgrade_text = popup:AddChild(Text(HEADERFONT, 18, "", { 0.95, 0.9, 0.8, 1 }))
    upgrade_text:SetHAlign(ANCHOR_LEFT)
    upgrade_text:SetRegionSize(260, 22)
    upgrade_text:SetPosition(25, 44)
    if item.special_unlock then
        upgrade_text:SetString(T("SPECIAL_UNLOCK"))
        upgrade_text:SetColour(0.78, 0.55, 1, 1)
    elseif item.upgrade_tier then
        upgrade_text:SetString(T("UPGRADE_MATERIAL", item.upgrade_tier))
    else
        upgrade_text:Hide()
    end

    local divider_line = popup:AddChild(Image("images/global.xml", "square.tex"))
    divider_line:ScaleToSize(390, 2)
    divider_line:SetTint(0.85, 0.72, 0.45, 0.9)
    divider_line:SetPosition(0, -4)

    local lines = {}
    for _, line in ipairs(self:GetItemEffectLines(item, self.pack_level)) do
        table.insert(lines, { text = line, colour = { 0.95, 0.9, 0.8, 1 } })
    end
    if #lines == 0 then
        lines[1] = { text = T("NO_EXTRA_EFFECTS"), colour = { 0.78, 0.73, 0.65, 1 } }
    end
    -- 不再显示“效果”标题，效果列表顶到分割线下方；滚轮一次滚 2 行
    self._popup_effects_scroller = self:MakeTextScroller(popup, 400, 126, 20, 16, 0, -72, 2)
    lines = self:WrapLineItems(lines, 16, self._popup_effects_scroller.text_width)
    self._popup_effects_scroller:SetItemsData(lines)

    -- 鼠标在弹窗/遮罩范围内时滚轮也滚动效果列表(悬停在行文本上时由滚动列表自己处理)
    local base_oncontrol = popup.OnControl
    popup.OnControl = function(w, control, down)
        if base_oncontrol ~= nil and base_oncontrol(w, control, down) then return true end
        if down and control == CONTROL_SCROLLBACK then
            return self:ScrollPopupEffects(-1)
        elseif down and control == CONTROL_SCROLLFWD then
            return self:ScrollPopupEffects(1)
        end
    end

    self:AttachPopupWheelHandlers()

    NoClick(title)
    NoClick(icon)
    NoClick(count_text)
    NoClick(state_text)
    NoClick(upgrade_text)
    NoClick(divider_line)

    -- 关闭按钮直接挂在 layer 上(弹窗之上)，避免被弹窗内部的 blocker/父节点抢点击
    local close = layer:AddChild(ImageButton("images/global_redux.xml", "close.tex", "close.tex"))
    close:SetScale(0.8)
    close:SetPosition(200, 144)
    close:SetOnClick(function()
        self:CloseDevourItemPopup()
    end)
end

-- 仅刷新吞噬列表数据(同步到达时使用，不重建搜索框/弹窗)
function DevourerPackControlPanel:RefreshDevourListData()
    if not (self.devour_grid and self.devour_grid.parent ~= nil) then
        return
    end
    self.pack_level = self:GetPackLevel()
    self.show_items = self:BuildShowItems()
    self:UpdateDevourGrid(false)
    self:RefreshDevourEffectsPanel()
    self:UpdateMapTeleportButton()
end

-- 显示吞噬列表页面
function DevourerPackControlPanel:ShowDevourListPage()
    self.buttons_container:SetPosition(0, 0)
    self.arr_l:Hide()
    self.arr_r:Hide()

    -- 等级/搜索/筛选只存客户端本地
    self.devour_level = self.devour_level or 0
    self.devour_filter = self.devour_filter or "all"
    if self.devour_filter == "skin" then
        self.devour_filter = "all"
    end
    self.devour_search = self.devour_search or ""
    self.pack_level = self:GetPackLevel()

    self.show_items = self:BuildShowItems()

    self:BuildDevourLeftColumn()
    self:BuildDevourRightColumn()

    -- 关闭按钮已移到页签行，内容区整体上移；两栏整体左移，减少左侧空白
    self.devour_left:SetPosition(-16, 30)
    self.devour_right:SetPosition(-35, 30)

    self:UpdateDevourLevelSelection()
    self:UpdateDevourFilterButtons()
    self:UpdateMapTeleportButton()
    self:RefreshDevourEffectsPanel()
    self:UpdateDevourGrid()
end

-- 检查图集是否有效
local function checkAtlas(xml, tex)
    -- 尝试解析 xml 路径，避免路径不合法
    xml = xml and resolvefilepath_soft(xml) or xml
    -- 确认 atlas 文件存在并且包含 tex
    return xml and TheSim:AtlasContains(xml, tex) and xml
end

-- 根据 prefab 名字获取该物品的 atlas(图集)和 tex(贴图)
-- 这里只获取 tex 文件名
local function GetTexAsset(prefab)
    local tex = prefab .. ".tex"
    local xml = GetInventoryItemAtlas(tex)

    add_utils.debug_print("尝试通过GetInventoryItemAtlas获取图集：", "prefab=", prefab, " atlas=", xml, " image=", tex)
    if checkAtlas(xml, tex) then
        return tex
    end

    local p_data = Prefabs[prefab]
    if p_data then
        local p_assets = p_data.assets
        for _, asset in ipairs(p_assets) do
            local img = tex

            if asset.type == "INV_IMAGE" then
                img = asset.file .. ".tex"
                if checkAtlas(GetInventoryItemAtlas(img), img) then
                    return img
                end
                -- 暴食物品
                local qimg = "quagmire." .. asset.file .. ".tex"
                if checkAtlas(GetInventoryItemAtlas(qimg), qimg) then
                    return qimg
                end
            elseif asset.type == "IMAGE" then
                -- 取文件名部分
                img = asset.file
                img = string.reverse(img:reverse():sub(1, string.find(img:reverse(), "/") - 1))
                return img
            end
        end
    end
end

-- 显示已吞噬效果页面
function DevourerPackControlPanel:RefreshConfigData(devourer_pack)
    local replica = devourer_pack and devourer_pack.replica.devourer
    local saved_controls = (replica and replica.control_switch) or {}

    for key, cfg in pairs(self.config_data) do
        if saved_controls[key] ~= nil then
            self.current_values[key] = saved_controls[key]
        else
            self.current_values[key] = cfg.default
        end
    end
end

function DevourerPackControlPanel:OnOpen(devourer_pack)
    add_utils.debug_print("进入OnOpen，准备开启吞噬者背包控制面板")

    -- 重新解析玩家当前实际装备的背包，防止互换/丢弃后面板引用旧对象
    local current_pack = self:GetCurrentDevourerPack()
    self.devourer_pack = current_pack or devourer_pack
    if not self.devourer_pack then
        add_utils.debug_print("未找到吞噬者背包，无法打开控制面板")
        return
    end

    -- 注册全局监听器(绑定到玩家身上)
    self:RegisterGlobalListener()

    self.isopen = true
    self:RefreshContent()
    self:Show() -- 显示面板

    -- 中途加入/重连的客户端只收到最后一次增量，打开面板时补一次全量；
    -- 把自己三条通道已应用的版本号一起报上去，服务端对得上就不发(synced_vers 见 devourer_replica)
    local synced = (self.devourer_pack and self.devourer_pack.replica.devourer
        and self.devourer_pack.replica.devourer.synced_vers) or {}
    SendModRPCToServer(MOD_RPC["devourer_pack"]["RequestFullSync"],
        synced.effects or 0, synced.shows or 0, synced.controls or 0)
    add_utils.debug_print("[DevourerPack] panel opened, requested full sync", synced.effects or 0, synced.shows or 0, synced.controls or 0)

    add_utils.debug_print("开启吞噬者背包控制面板完毕")
end

-- 关闭(模仿EquipUpdate的监听器和任务清理方式)
function DevourerPackControlPanel:OnClose()
    -- 隐藏面板
    self:Hide()

    -- 清理全局监听器(先检查再移除)
    if self.player._devourer_pack_control_updated then
        self.player:RemoveEventCallback("devourer_control_updated", self.player._devourer_pack_control_updated)
        self.player._devourer_pack_control_updated = nil
    end
    self:UnbindPackListeners()

    if self._refresh_task then
        self._refresh_task:Cancel()
        self._refresh_task = nil
    end
    if self.search_task then
        self.search_task:Cancel()
        self.search_task = nil
    end

    if self.help_task ~= nil then
        self.help_task:Cancel()
        self.help_task = nil
    end
    self.help_img = nil

    -- 清理所有回调和任务(模仿EquipUpdate的清理逻辑)
    self:ClearPendingCallbacks()
    self:CloseDevourItemPopup()

    -- 清理按钮容器
    if self.buttons_container then
        self.buttons_container:Kill()
        self.buttons_container = nil
    end

    self.isopen = false
    add_utils.debug_print("关闭吞噬者背包控制面板")
end

-- 检查atlas是否包含指定纹理
local function checkAtlas(xml, tex)
    xml = xml and resolvefilepath_soft(xml) or xml
    return xml and TheSim:AtlasContains(xml, tex) and xml
end

-- 获取物品图片的灵活实现，基于群鸟绘卷的逻辑
function DevourerPackControlPanel:GetItemImage(prefab)
    if not prefab then
        return FALLBACK_ITEM_ATLAS, FALLBACK_ITEM_TEX
    end
    
    local tex = prefab .. ".tex"
    local atlas = GetInventoryItemAtlas(tex)
    
    -- 1. 检查默认atlas是否包含纹理
    if checkAtlas(atlas, tex) then
        return atlas, tex
    end
    
    -- 2. 检查GetTexAsset返回的结果
    local gettex_asset = GetTexAsset(prefab)
    if gettex_asset then
        local gettex_atlas = GetInventoryItemAtlas(gettex_asset)
        if checkAtlas(gettex_atlas, gettex_asset) then
            return gettex_atlas, gettex_asset
        end
    end
    
    -- 3. 检查prefab的assets列表
    local p_data = Prefabs[prefab]
    if p_data then
        local p_assets = p_data.assets
        for _, asset in ipairs(p_assets) do
            local alt, img
            local skip_current = false
            
            if asset.type == "INV_IMAGE" then
                img = asset.file .. '.tex'
                alt = GetInventoryItemAtlas(img)
            elseif asset.type == "ATLAS" then
                alt = asset.file
                img = tex
            elseif asset.type == "IMAGE" then
                -- 提取文件名
                img = asset.file
                local file_name = string.match(img, "([^/]+)$")
                if file_name then
                    img = file_name
                    alt = GetInventoryItemAtlas(img)
                else
                    skip_current = true
                end
            end
            
            if not skip_current then
                if alt and img and checkAtlas(alt, img) then
                    return alt, img
                end
                
                -- 额外检查INV_IMAGE的quagmire前缀情况
                if asset.type == "INV_IMAGE" then
                    img = 'quagmire_' .. asset.file .. '.tex'
                    alt = GetInventoryItemAtlas(img)
                    if checkAtlas(alt, img) then
                        return alt, img
                    end
                end
            end
        end
    end
    
    -- 4. 检查所有可能的官方图集
    local official_atlases = {
        "images/inventoryimages1.xml",
        "images/inventoryimages2.xml",
        "images/inventoryimages3.xml",
        "images/inventoryimages4.xml",
        "images/inventoryimages5.xml",
        "images/quagmire_recipebook.xml",
        "images/quagmire_recipebook_2.xml",
        "images/quagmire_recipebook_3.xml",
    }
    
    -- 尝试使用不同的图片文件名变体
    local image_variants = {
        prefab .. ".tex",
        gettex_asset or prefab .. ".tex",
        prefab .. ".png"
    }
    
    for _, img in ipairs(image_variants) do
        for _, official_atlas in ipairs(official_atlases) do
            if checkAtlas(official_atlas, img) then
                return official_atlas, img
            end
        end
    end
    
    -- 5. 检查mod常见图集路径
    local mod_atlases = {
        "images/inventoryimages/inventoryimages.xml",
        "images/inventoryimages/"..prefab..".xml",
        "images/"..prefab..".xml"
    }
    
    for _, img in ipairs(image_variants) do
        for _, mod_atlas in ipairs(mod_atlases) do
            if checkAtlas(mod_atlas, img) then
                return mod_atlas, img
            end
        end
    end
    
    -- 6. 检查scrapbook图标
    local scrapbook_atlas = GetScrapbookIconAtlas(tex)
    if checkAtlas(scrapbook_atlas, tex) then
        return scrapbook_atlas, tex
    end
    
    -- 最后兜底：吞噬者背包自己的 queen_clap 图标(不用官方 unknown.tex，那个会显示成蝴蝶占位)
    return FALLBACK_ITEM_ATLAS, FALLBACK_ITEM_TEX
end

return DevourerPackControlPanel