local devourer_configs = require('devourer_configs')
local devourer_utils = require('devourer_utils')
local devourer_medal_compat = require("devourer_medal_compat")
local prefab_name = "devourer_hand"

-- ============================================================
-- 吞噬者钓竿容器（原淡水鱼竿 + 海钓竿合并）
--   格数方案：0 格 = 只有淡水钓竿（不打开容器）
--             1 格 = 只吞了玻璃钓竿（只能放 1 个鱼饵，供遗失塑料袋/时令鱼判定）
--             2 格 = 吞了海钓竿（浮标 + 鱼饵，可海钓）
-- ============================================================
local FISH_WIDGET_OCEAN = "devourer_hand_ocean_fish"   -- 2格：浮标 + 鱼饵（原海钓竿容器）
local FISH_WIDGET_GLASS = "devourer_hand_glass_fish"   -- 1格：只有鱼饵（对应能力勋章玻璃钓竿的容器）

-- 注册两种钓竿容器界面（在 require("containers").params 上补定义）
local function register_fish_container_widgets()
    local params = require("containers").params
    if params[FISH_WIDGET_OCEAN] == nil then
        params[FISH_WIDGET_OCEAN] = {
            widget =
            {
                slotpos =
                {
                    Vector3(0,   32 + 4,  0),
                    Vector3(0, -(32 + 4), 0),
                },
                slotbg =
                {
                    { image = "fishing_slot_bobber.tex" },
                    { image = "fishing_slot_lure.tex" },
                },
                animbank = "ui_cookpot_1x2",
                animbuild = "ui_cookpot_1x2",
                pos = Vector3(0, 60, 0),
            },
            acceptsstacks = false,
            usespecificslotsforitems = true,
            type = "hand_inv",
            excludefromcrafting = true,
            -- 只能放浮标和鱼饵
            itemtestfn = function(container_com, item, slot)
                return (slot == nil and (item:HasTag("oceanfishing_bobber") or item:HasTag("oceanfishing_lure")))
                    or (slot == 1 and item:HasTag("oceanfishing_bobber"))
                    or (slot == 2 and item:HasTag("oceanfishing_lure"))
            end,
        }
    end
    if params[FISH_WIDGET_GLASS] == nil then
        params[FISH_WIDGET_GLASS] = {
            widget =
            {
                -- 单格专用小背景（原版 1x1 箱子界面），不要再用 1x2 的 ui_cookpot_1x2，
                -- 否则只画 1 个格子会在下面空出一大截
                slotpos =
                {
                    Vector3(0, 0, 0),
                },
                animbank = "ui_chest_1x1",
                animbuild = "ui_chest_1x1",
                -- 单格时整体位置往下调（pos 同时控制背景和格子的位置）；两格海钓界面保持 (0,60,0) 不变
                pos = Vector3(0, 35, 0),
            },
            -- 与能力勋章玻璃钓竿一致：不设 acceptsstacks=false，鱼饵是可堆叠物，整叠放进去
            usespecificslotsforitems = true,
            type = "hand_inv",
            excludefromcrafting = true,
            -- 玻璃钓竿：只收鱼饵
            itemtestfn = function(container_com, item, slot)
                return item:HasTag("oceanfishing_lure")
            end,
        }
    end
end

local function container_Widget_change(theContainer, widget_name)
    register_fish_container_widgets()
    theContainer:WidgetSetup(widget_name or FISH_WIDGET_OCEAN)
end

-- 当前钓竿容器格数模式：0 / 1 / 2
local function get_rod_container_mode(inst)
    local dh = inst ~= nil and inst.components.devourerhand or nil
    local stats = dh ~= nil and dh.stats or nil
    if stats == nil then
        return 0
    end
    if stats.oceanfishingrod then
        return 2
    end
    if stats.glass_rod then
        return 1
    end
    return 0
end

-- 服务端：按已吞噬的钓竿工具切换容器界面（含旧物品迁移），并同步到客户端
local function tool_UpdateRodContainer(inst)
    local cont = inst ~= nil and inst.components.container or nil
    if cont == nil then
        return -- 只在服务端有 container 组件
    end
    local mode = get_rod_container_mode(inst)
    local stats = inst.components.devourerhand ~= nil and inst.components.devourerhand.stats or nil
    local log_key = string.format("%s|%d|%s|%s|%s", tostring(inst.tool_type), mode,
        tostring(stats ~= nil and stats.fishingrod), tostring(stats ~= nil and stats.oceanfishingrod), tostring(stats ~= nil and stats.glass_rod))
    if inst._rod_log_key ~= log_key then
        inst._rod_log_key = log_key
        devourer_utils.debug_print(string.format("[DevourerRod][Server] tool_type=%s mode=%d fishingrod=%s oceanfishingrod=%s glass_rod=%s widget=%s",
            tostring(inst.tool_type), mode,
            tostring(stats ~= nil and stats.fishingrod), tostring(stats ~= nil and stats.oceanfishingrod), tostring(stats ~= nil and stats.glass_rod),
            tostring(inst._devourer_fish_widget)))
    end
    local widget_name = (mode == 1) and FISH_WIDGET_GLASS or FISH_WIDGET_OCEAN
    if inst._devourer_fish_widget ~= widget_name then
        -- 界面换了，先把里面的东西取出来，换完再按新界面的规则放回去，放不进的掉地上
        local slot_list = {}
        for slot in pairs(cont.slots) do
            table.insert(slot_list, slot)
        end
        local stored = {}
        for _, slot in ipairs(slot_list) do
            local item = cont:RemoveItemBySlot(slot)
            if item ~= nil then
                table.insert(stored, item)
            end
        end
        if cont:IsOpen() then
            cont:Close()
        end
        inst._devourer_fish_widget = widget_name
        container_Widget_change(cont, widget_name)
        devourer_utils.debug_print(string.format("[DevourerRod][Server] container widget -> %s (numslots=%d)", widget_name, cont:GetNumSlots() or -1))
        for _, item in ipairs(stored) do
            if item:IsValid() then
                if not cont:GiveItem(item) then
                    local pos = inst:GetPosition()
                    item.Transform:SetPosition(pos:Get())
                    if item.components.inventoryitem ~= nil then
                        item.components.inventoryitem:OnDropped()
                    end
                end
            end
        end
    end
    if inst.net_fish_slots ~= nil and inst._devourer_fish_mode ~= mode then
        inst._devourer_fish_mode = mode
        inst.net_fish_slots:set(mode)
        devourer_utils.debug_print(string.format("[DevourerRod][Server] net_fish_slots -> %d", mode))
    end
    -- 只有"钓竿形态 + 格数>0"才打开容器；其它情况收起（读档过程中不主动开关，交给装备回调处理）
    if not inst.is_loaded then
        if cont:IsOpen() then
            cont:Close()
        end
        return
    end
    local eq = inst.components.equippable
    if eq ~= nil and eq.isequipped and inst.tool_type == "fishingrod" and mode > 0 then
        local inv = inst.components.inventoryitem
        local owner = inv ~= nil and inv:GetGrandOwner() or nil
        if owner ~= nil and owner:HasTag("player") then
            if not cont:IsOpen() then
                cont:Open(owner)
                devourer_utils.debug_print("[DevourerRod][Server] container opened (rod form, mode=" .. mode .. ")")
            end
        end
    elseif cont:IsOpen() then
        cont:Close()
        devourer_utils.debug_print("[DevourerRod][Server] container closed")
    end
end

-- 客户端：按同步过来的格数模式切换 replica 容器的界面
local function client_apply_fish_widget(inst)
    local rep_cont = inst ~= nil and inst.replica ~= nil and inst.replica.container or nil
    if rep_cont == nil then
        if inst ~= nil and not inst._client_fish_warned then
            inst._client_fish_warned = true
            devourer_utils.debug_print("[DevourerRod][Client] client_apply_fish_widget: replica.container is nil, skip for now")
        end
        return
    end
    local mode = inst.net_fish_slots ~= nil and inst.net_fish_slots:value() or 0
    local widget_name = (mode == 1) and FISH_WIDGET_GLASS or FISH_WIDGET_OCEAN
    if inst._client_fish_widget ~= widget_name then
        inst._client_fish_widget = widget_name
        container_Widget_change(rep_cont, widget_name)
        devourer_utils.debug_print(string.format("[DevourerRod][Client] replica container widget -> %s (mode=%s, slots=%s)",
            widget_name, tostring(mode), tostring(rep_cont:GetNumSlots())))
        -- 容器界面此刻如果正开着，按新界面重画一次，避免仍显示旧格数
        local hud = ThePlayer ~= nil and ThePlayer.HUD or nil
        local cw = hud ~= nil and hud.controls ~= nil and hud.controls.containers ~= nil and hud.controls.containers[inst] or nil
        if cw ~= nil and cw.Open ~= nil then
            cw:Open(inst, ThePlayer)
            devourer_utils.debug_print("[DevourerRod][Client] reopened open container widget with new layout")
        end
    end
end

-- 国王魔杖的六种宝石外观：官方 king_cane_fx 通过 swap_<宝石> 符号切换
local KING_CANE_GEMS = { "redgem", "bluegem", "purplegem", "yellowgem", "orangegem", "greengem" }


Assets =
{
    -- Asset("ANIM", "anim/devourer_spell_bg.zip"),

    Asset("IMAGE", "images/inventoryimages/devourer_hand.tex"),
    Asset("ATLAS", "images/inventoryimages/devourer_hand.xml"),
}

-- 玩家主动丢弃(Shift+右键 / DROP)不被手杖防击落拦截
local old_hand_drop_action = ACTIONS.DROP.fn
ACTIONS.DROP.fn = function(act)
    local doer = act and act.doer
    if doer ~= nil then
        local prev = doer._devourer_manual_drop
        doer._devourer_manual_drop = true
        local ret = old_hand_drop_action(act)
        doer._devourer_manual_drop = prev
        return ret
    end
    return old_hand_drop_action(act)
end

-- 手杖自身防击落：链式包装当前 inventory.DropItem，不碰背包的 _OriginalDropItem
local function make_hand_drop_protection(inst, prev_drop)
    return function(self, item, wholestack, randomdir, pos, keepoverstacked)
        local owner = self.inst
        if item == inst
            and self:GetEquippedItem(EQUIPSLOTS.HANDS) == inst
            and owner ~= nil
            and not owner._devourer_manual_drop
            and not owner._devourer_switch_character
            and not owner:HasTag("playerghost")
            and (owner.components.health == nil or not owner.components.health:IsDead()) then
            return nil
        end
        return prev_drop(self, item, wholestack, randomdir, pos, keepoverstacked)
    end
end

local function setup_drop_protection(inst, owner)
    local inv = owner ~= nil and owner.components.inventory or nil
    if inv == nil or (inst._devourer_hand_drop_fn ~= nil and inv.DropItem == inst._devourer_hand_drop_fn) then
        return
    end
    inst._devourer_hand_prev_drop = inv.DropItem
    inst._devourer_hand_drop_fn = make_hand_drop_protection(inst, inv.DropItem)
    inv.DropItem = inst._devourer_hand_drop_fn
end

-- 清理掉落事件
local function cleardrop(inst, owner)
    inst._is_equipped = false
    local inv = owner ~= nil and owner.components.inventory or nil
    if inv ~= nil and inst._devourer_hand_drop_fn ~= nil and inv.DropItem == inst._devourer_hand_drop_fn then
        inv.DropItem = inst._devourer_hand_prev_drop
    end
    inst._devourer_hand_drop_fn = nil
    inst._devourer_hand_prev_drop = nil
     -- 清理事件监听器
    if owner._devourer_head_listeners then
        for _, listener in pairs(owner._devourer_head_listeners) do
            if listener then
                owner:RemoveEventCallback(listener)
            end
        end
        owner._devourer_head_listeners = nil
    end
    -- 清理标记
    owner._devourer_head_switch_character = nil
end

-- 旋转的风扇的相关方法
local function onremove(inst)
    if inst._wheel ~= nil then
        inst._wheel:Remove()
        inst._wheel = nil
    end
end

local function _onequip(inst, owner)
    local skin_build = inst:GetSkinBuild()
    local tool_type = inst.tool_type or "weapon"
    local tool_skin = inst.tool_skins and inst.tool_skins[tool_type]
    local current_prefab = tool_skin and tool_skin.prefab or "minifan"
    if current_prefab == "shieldofterror" then
        if skin_build ~= nil then
            owner:PushEvent("equipskinneditem", inst:GetSkinName())
            owner.AnimState:OverrideItemSkinSymbol("lantern_overlay", skin_build, "swap_shield", inst.GUID, "swap_eye_shield")        
        else
            owner.AnimState:OverrideSymbol("lantern_overlay", "swap_eye_shield", "swap_shield")
        end
        owner.AnimState:HideSymbol("swap_object")
        owner.AnimState:Show("LANTERN_OVERLAY")
    elseif current_prefab == "wathgrithr_shield" then
        owner.AnimState:Show("ARM_carry")
        owner.AnimState:Show("lantern_overlay")
        owner.AnimState:Hide("ARM_normal")
        owner.AnimState:HideSymbol("swap_object")
        if skin_build ~= nil then
            owner:PushEvent("equipskinneditem", inst:GetSkinName())
            owner.AnimState:OverrideItemSkinSymbol("lantern_overlay", skin_build, "swap_shield", inst.GUID, "swap_wathgrithr_shield")
            owner.AnimState:OverrideItemSkinSymbol("swap_shield",     skin_build, "swap_shield", inst.GUID, "swap_wathgrithr_shield")
        else
            owner.AnimState:OverrideSymbol("lantern_overlay", "swap_wathgrithr_shield", "swap_shield")
            owner.AnimState:OverrideSymbol("swap_shield",     "swap_wathgrithr_shield", "swap_shield")
        end
    elseif current_prefab == "fishingrod" then
        owner.AnimState:OverrideSymbol("swap_object", "swap_fishingrod", "swap_fishingrod")
        owner.AnimState:OverrideSymbol("fishingline", "swap_fishingrod", "fishingline")
        owner.AnimState:OverrideSymbol("FX_fishing", "swap_fishingrod", "FX_fishing")
        owner.AnimState:Show("ARM_carry")
        owner.AnimState:Hide("ARM_normal")
        -- 吞噬者钓竿：有容器格数（玻璃竿1格 / 海钓竿2格）时装备即打开
        if inst.components.container ~= nil and get_rod_container_mode(inst) > 0 then
            inst.components.container:Open(owner)
        end
	elseif current_prefab == "oceanfishingrod" then
		if skin_build ~= nil then
			owner:PushEvent("equipskinneditem", inst:GetSkinName())
			owner.AnimState:OverrideItemSkinSymbol("swap_object", skin_build, "swap_fishingrod_ocean", inst.GUID, "swap_fishingrod_ocean")
			owner.AnimState:OverrideItemSkinSymbol("fishingline", skin_build, "fishingline",           inst.GUID, "swap_fishingrod_ocean")
			owner.AnimState:OverrideItemSkinSymbol("FX_fishing",  skin_build, "FX_fishing",            inst.GUID, "swap_fishingrod_ocean")
		else
			owner.AnimState:OverrideSymbol("swap_object", "swap_fishingrod_ocean", "swap_fishingrod_ocean")
			owner.AnimState:OverrideSymbol("fishingline", "swap_fishingrod_ocean", "fishingline")
			owner.AnimState:OverrideSymbol("FX_fishing", "swap_fishingrod_ocean", "FX_fishing")
		end
		owner.AnimState:Show("ARM_carry")
		owner.AnimState:Hide("ARM_normal")
		if inst.components.container ~= nil then
			inst.components.container:Open(owner)
		end
	elseif current_prefab == "shadow_battleaxe" then
        owner.AnimState:Show("ARM_carry")
        owner.AnimState:Hide("ARM_normal")
    else
        local swap_prefab = tool_skin and tool_skin.swap or "swap_minifan"  -- 默认值
        -- 初始化主/次符号（默认均为 "swap_minifan"）
        local swap_symbol_primary = "swap_minifan"
        local swap_symbol_secondary = "swap_minifan"
		
        -- 如果 swap_prefab 是表，按规则解析
        if type(swap_prefab) == "table" then
            if skin_build ~= nil then
                -- 有皮肤时优先用 skin1/skin2，否则用 default1/default2
                swap_symbol_primary = swap_prefab.skin1 or swap_prefab.default1 or "swap_minifan"
                swap_symbol_secondary = swap_prefab.skin2 or swap_prefab.default2 or "swap_minifan"
            else
                -- 无皮肤时用 default1/default2
                swap_symbol_primary = swap_prefab.default1 or "swap_minifan"
                swap_symbol_secondary = swap_prefab.default2 or "swap_minifan"
            end
        elseif type(swap_prefab) == "string" then
            -- 如果是字符串，直接作为主/次符号
            swap_symbol_primary = swap_prefab
            swap_symbol_secondary = swap_prefab
        end
        -- 打印调试信息        -- print(string.format("装备物品: %s, swap_prefab: %s, swap_symbol_primary: %s, swap_symbol_secondary: %s", current_prefab, tostring(swap_prefab), swap_symbol_primary, swap_symbol_secondary)) --- IGNORE ---
        -- 应用动画覆盖
        if skin_build ~= nil then
            owner:PushEvent("equipskinneditem", inst:GetSkinName())
            owner.AnimState:OverrideItemSkinSymbol(
                "swap_object",      -- 目标符号（固定）
                skin_build,         -- 皮肤构建文件
                swap_symbol_primary,-- 主动画符号
                inst.GUID,
                swap_symbol_secondary  -- 次动画符号（可选）
            )
        else
            owner.AnimState:OverrideSymbol(
                "swap_object",      -- 目标符号（固定）
                swap_symbol_primary,-- 主动画符号
                swap_symbol_secondary  -- 次动画符号（可选）
            )
        end

        -- 显示装备动画
        owner.AnimState:Show("ARM_carry")
        owner.AnimState:Hide("ARM_normal")
    end
end

local function _onunequip(inst, owner)
    local current_prefab = inst.tool_skins[inst.tool_type].prefab or "minifan"
    if current_prefab == "shieldofterror" then
        owner.AnimState:Hide("ARM_carry")
        owner.AnimState:Show("ARM_normal")
        owner.AnimState:ClearOverrideSymbol("lantern_overlay")
        owner.AnimState:Hide("LANTERN_OVERLAY")
        owner.AnimState:ShowSymbol("swap_object")
    elseif current_prefab == "wathgrithr_shield" then
        owner.AnimState:ClearOverrideSymbol("lantern_overlay")
        owner.AnimState:ClearOverrideSymbol("swap_shield")
        owner.AnimState:Hide("ARM_carry")
        owner.AnimState:Hide("lantern_overlay")
        owner.AnimState:Show("ARM_normal")
        owner.AnimState:ShowSymbol("swap_object")
    elseif current_prefab == "fishingrod" then
        owner.AnimState:Hide("ARM_carry")
        owner.AnimState:Show("ARM_normal")
        owner.AnimState:ClearOverrideSymbol("fishingline")
        owner.AnimState:ClearOverrideSymbol("FX_fishing")
        if inst.components.container ~= nil then
            inst.components.container:Close()
        end
	elseif current_prefab == "oceanfishingrod" then
		owner.AnimState:Hide("ARM_carry")
		owner.AnimState:Show("ARM_normal")
		owner.AnimState:ClearOverrideSymbol("fishingline")
		owner.AnimState:ClearOverrideSymbol("FX_fishing")
		if inst.components.container ~= nil then
			inst.components.container:Close()
		end
    else
        owner.AnimState:Hide("ARM_carry")
        owner.AnimState:Show("ARM_normal")
    end
    local skin_build = inst:GetSkinBuild()
    if skin_build ~= nil then
        owner:PushEvent("unequipskinneditem", inst:GetSkinName())
    end
end

-- 麦斯威尔的魔法高礼帽的暗影特效
local function top_showfx_equipped(inst, owner)
    if inst.equip_shadowfx == nil then
        inst.equip_shadowfx = SpawnPrefab("tophat_shadow_fx")
    end
    inst.equip_shadowfx.entity:SetParent(owner.entity)
    inst.equip_shadowfx.Follower:FollowSymbol(owner.GUID, "swap_object", 0, 0, 0)
end
local function top_hidefx(inst)
    if inst.equip_shadowfx ~= nil then
        inst.equip_shadowfx:Remove()
        inst.equip_shadowfx = nil
    end
end
local function top_showfx_onground(inst)
    if inst.equip_shadowfx == nil then
        inst.equip_shadowfx = SpawnPrefab("tophat_shadow_fx")
    else
        inst.equip_shadowfx.Follower:StopFollowing()
        inst.equip_shadowfx.Transform:SetPosition(0, 0, 0)
    end
    inst.equip_shadowfx.entity:SetParent(inst.entity)
end

-- 暗影收割者特效，没设置会导致手持看不见
local function SetScytheFxOwner(inst, owner)
	if inst._lunarswordfxowner ~= nil and inst._lunarswordfxowner.components.colouradder ~= nil then
		inst._lunarswordfxowner.components.colouradder:DetachChild(inst.scythefx)
	end
	inst._lunarswordfxowner = owner
    if owner ~= nil then
        inst.scythefx.entity:SetParent(owner.entity)
        inst.scythefx.Follower:FollowSymbol(owner.GUID, "swap_object", nil, nil, nil, true, nil, 2)
        inst.scythefx.components.highlightchild:SetOwner(owner)
        inst.scythefx:ToggleEquipped(true)
		if owner.components.colouradder ~= nil then
			owner.components.colouradder:AttachChild(inst.scythefx)
		end
    else
        inst.scythefx.entity:SetParent(inst.entity)
        --For floating
        inst.scythefx.Follower:FollowSymbol(inst.GUID, "swap_spear", nil, nil, nil, true, nil, 2)
        inst.scythefx.components.highlightchild:SetOwner(inst)
        inst.scythefx:ToggleEquipped(false)
    end
end

-- 亮茄剑的特效，没设置会导致手持看不见
local function SetLunarSwordFxOwner(inst, owner)
	if inst._lunarswordfxowner ~= nil and inst._lunarswordfxowner.components.colouradder ~= nil then
		inst._lunarswordfxowner.components.colouradder:DetachChild(inst.lunarswordfx1)
		inst._lunarswordfxowner.components.colouradder:DetachChild(inst.lunarswordfx2)
	end
	inst._lunarswordfxowner = owner
	if owner ~= nil then
		inst.lunarswordfx1.entity:SetParent(owner.entity)
		inst.lunarswordfx2.entity:SetParent(owner.entity)
		inst.lunarswordfx1.Follower:FollowSymbol(owner.GUID, "swap_object", nil, nil, nil, true, nil, 0, 3)
		inst.lunarswordfx2.Follower:FollowSymbol(owner.GUID, "swap_object", nil, nil, nil, true, nil, 5, 8)
		inst.lunarswordfx1.components.highlightchild:SetOwner(owner)
		inst.lunarswordfx2.components.highlightchild:SetOwner(owner)
		if owner.components.colouradder ~= nil then
			owner.components.colouradder:AttachChild(inst.lunarswordfx1)
			owner.components.colouradder:AttachChild(inst.lunarswordfx2)
		end
	else
		inst.lunarswordfx1.entity:SetParent(inst.entity)
		inst.lunarswordfx2.entity:SetParent(inst.entity)
		--For floating
		inst.lunarswordfx1.Follower:FollowSymbol(inst.GUID, "swap_spear", nil, nil, nil, true, nil, 0, 3)
		inst.lunarswordfx2.Follower:FollowSymbol(inst.GUID, "swap_spear", nil, nil, nil, true, nil, 5, 8)
		inst.lunarswordfx1.components.highlightchild:SetOwner(inst)
		inst.lunarswordfx2.components.highlightchild:SetOwner(inst)
	end
end

-- 暗影槌特效
local function SetBattleAxeFxOwner(inst, owner)
    if inst._battleaxefxowner ~= nil and inst._battleaxefxowner.components.colouradder ~= nil then
        inst._battleaxefxowner.components.colouradder:DetachChild(inst.battleaxefx)
    end
    inst._battleaxefxowner = owner
    if owner ~= nil then
        inst.battleaxefx.entity:SetParent(owner.entity)
        inst.battleaxefx.Follower:FollowSymbol(owner.GUID, "swap_object", nil, nil, nil, true, nil, 2)
        inst.battleaxefx.components.highlightchild:SetOwner(owner)
        inst.battleaxefx:ToggleEquipped(true)

        if owner.components.colouradder ~= nil then
            owner.components.colouradder:AttachChild(inst.battleaxefx)
        end
    else
        inst.battleaxefx.entity:SetParent(inst.entity)
        -- For floating.
        inst.battleaxefx.Follower:FollowSymbol(inst.GUID, "swap_spear", nil, nil, nil, true, nil, 2)
        inst.battleaxefx.components.highlightchild:SetOwner(inst)
        inst.battleaxefx:ToggleEquipped(false)
    end
end

local TRAIL_FLAGS = { "shadowtrail" }
local function cane_do_trail(inst)
    local owner = inst.components.inventoryitem:GetGrandOwner() or inst
    if not owner.entity:IsVisible() then
        return
    end

    local x, y, z = owner.Transform:GetWorldPosition()
    if owner.sg ~= nil and owner.sg:HasStateTag("moving") then
        local theta = -owner.Transform:GetRotation() * DEGREES
        local speed = owner.components.locomotor:GetRunSpeed() * .1
        x = x + speed * math.cos(theta)
        z = z + speed * math.sin(theta)
    end
    local mounted = owner.components.rider ~= nil and owner.components.rider:IsRiding()
    local map = TheWorld.Map
    local offset = FindValidPositionByFan(
        math.random() * TWOPI,
        (mounted and 1 or .5) + math.random() * .5,
        4,
        function(offset)
            local pt = Vector3(x + offset.x, 0, z + offset.z)
            return map:IsPassableAtPoint(pt:Get())
                and not map:IsPointNearHole(pt)
                and #TheSim:FindEntities(pt.x, 0, pt.z, .7, TRAIL_FLAGS) <= 0
        end
    )

    if offset ~= nil then
        SpawnPrefab(inst.trail_fx).Transform:SetPosition(x + offset.x, 0, z + offset.z)
    end
end
local function cane_equipped(inst, owner)
    if inst.vfx_fx ~= nil then
        if inst._vfx_fx_inst == nil then
            inst._vfx_fx_inst = SpawnPrefab(inst.vfx_fx)
            inst._vfx_fx_inst.entity:AddFollower()
        end
        if owner then
            inst._vfx_fx_inst.entity:SetParent(owner.entity)
            inst._vfx_fx_inst.Follower:FollowSymbol(owner.GUID, "swap_object", 0, inst.vfx_fx_offset or 0, 0)
        end
    end
    if inst.trail_fx ~= nil and inst._trailtask == nil then
        inst._trailtask = inst:DoPeriodicTask(6 * FRAMES, cane_do_trail, 2 * FRAMES)
    end
end

local function _sepcial_equip(inst, owner)
    local current_prefab = inst.tool_skins[inst.tool_type].prefab
    if current_prefab == "grass_umbrella" then
        owner.DynamicShadow:SetSize(1.7, 1)
    elseif current_prefab == "minifan" then
        if inst._wheel ~= nil then
            inst._wheel:Remove()
        end
        inst._wheel = SpawnPrefab("fan_wheel")
        inst._wheel.entity:SetParent(owner.entity)
        inst._wheel:ListenForEvent("onremove", onremove, inst)
        -- 监听玩家的走动，走动起来就风扇转起来
        if inst._owner ~= nil then
            inst:RemoveEventCallback("locomote", inst._onlocomote, inst._owner)
        end
        inst._owner = owner
        inst:ListenForEvent("locomote", inst._onlocomote, owner)    
    elseif current_prefab == "voidcloth_scythe" then
        SetScytheFxOwner(inst, owner) 
    elseif current_prefab == "sword_lunarplant" then
        SetLunarSwordFxOwner(inst, owner)
    elseif current_prefab == "shadow_battleaxe" then
        SetBattleAxeFxOwner(inst, nil)
    elseif current_prefab == "voidcloth_umbrella" then
        owner.DynamicShadow:SetSize(2.2, 1.4)
        if inst._void_umbrellafx ~= nil then
            inst._void_umbrellafx:Remove()
        end
        inst._void_umbrellafx = SpawnPrefab("voidcloth_umbrella_fx")
        inst._void_umbrellafx:AttachToOwner(owner)
    elseif current_prefab == "king_cane" then
        -- 官方 king_cane_fx：宝石符号光效 + 腐化等级特效；六种宝石随机固定一种，换形态后保持一致
        if inst._kingcane_fx ~= nil then
            inst._kingcane_fx:Remove()
            inst._kingcane_fx = nil
        end
        inst._kingcane_gem = inst._kingcane_gem or KING_CANE_GEMS[math.random(#KING_CANE_GEMS)]
        inst._kingcane_fx = SpawnPrefab("king_cane_fx")
        inst._kingcane_fx.entity:SetParent(owner.entity)
        inst._kingcane_fx.Follower:FollowSymbol(owner.GUID, "swap_object", nil, nil, nil, true)
        inst._kingcane_fx.components.highlightchild:SetOwner(owner)
        inst._kingcane_fx:SetGemType(inst._kingcane_gem)
    elseif current_prefab == "queen_torch" then
        -- 官方 queen_torch_fx：永恒火焰贴图动画；照明交给下面新加的昼夜自动光源
        if inst._queentorch_fx ~= nil then
            inst._queentorch_fx:Remove()
            inst._queentorch_fx = nil
        end
        inst._queentorch_fx = SpawnPrefab("queen_torch_fx")
        inst._queentorch_fx:AttachToOwner(owner)
    elseif current_prefab == "cane" or inst.tool_type == "orangestaff" then
        cane_equipped(inst, owner)
    end
end
local function devourer_onequip(inst, owner, symbol_override, headbase_hat_override)
    -- 检查是否已经装备（防止五格装备Mod切换其他装备导致的所有装备的onequip都触发导致的重复onequip）
    if inst._is_equipped then
        return
    end
    inst._is_equipped = true
    setup_drop_protection(inst, owner)
    inst._onequip(inst, owner)
    top_showfx_equipped(inst, owner)
	inst._sepcial_equip(inst, owner)
    inst.components.devourerhand:EquipUpdate(inst, owner)
    -- 能力勋章侧状态依赖"当前装备者"（owner 字段/标签），装备后重建一次
    devourer_medal_compat.Update(inst)
end

local function _sepcial_unequip(inst, owner)
    local current_prefab = inst.tool_skins[inst.tool_type].prefab
    if current_prefab == "grass_umbrella" then
        owner.DynamicShadow:SetSize(1.3, 0.6)
    elseif current_prefab == "minifan" then
        if inst._wheel ~= nil then
            inst._wheel:StartUnequipping(inst)
            inst._wheel = nil
        end
        if inst._owner ~= nil then
            inst:RemoveEventCallback("locomote", inst._onlocomote, inst._owner)
            inst._owner = nil
        end
    elseif current_prefab == "voidcloth_scythe" then
        SetScytheFxOwner(inst, nil) 
    elseif current_prefab == "sword_lunarplant" then
        SetLunarSwordFxOwner(inst, nil)
    elseif current_prefab == "shadow_battleaxe" then
        SetBattleAxeFxOwner(inst, nil)
    elseif current_prefab == "voidcloth_umbrella" then
        owner.DynamicShadow:SetSize(1.3, 0.6)
        if inst._void_umbrellafx ~= nil then
            inst._void_umbrellafx:Remove()
            inst._void_umbrellafx = nil
        end
    elseif current_prefab == "king_cane" then
        if inst._kingcane_fx ~= nil then
            inst._kingcane_fx:Remove()
            inst._kingcane_fx = nil
        end
    elseif current_prefab == "queen_torch" then
        if inst._queentorch_fx ~= nil then
            inst._queentorch_fx:Remove()
            inst._queentorch_fx = nil
        end
    end
end

local function devourer_onunequip(inst, owner)
    cleardrop(inst, owner)
    inst._onunequip(inst, owner)
	inst._sepcial_unequip(inst, owner)
    if inst:IsInLimbo() then
        top_hidefx(inst)
    else
        top_showfx_onground(inst)
    end
    inst.components.devourerhand:UnEquipUpdate(inst, owner)
    -- 卸下后清掉能力勋章侧挂在 owner / 手杖上的状态（月光标签、GetLossPouch 等按形态保留/清理）
    devourer_medal_compat.Update(inst)
end
local function top_onstartusing(inst, doer)
end

local function top_onstopusing(inst, doer)
end

local function top_enterlimbo(inst, owner)
    if not inst.components.equippable:IsEquipped() then
        top_hidefx(inst)
    end
end

local function top_exitlimbo(inst)
    if not inst.components.equippable:IsEquipped() then
        top_showfx_onground(inst)
    end
end

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- 判断耐久度，不是100%就添加标签用于前端判断
local function onpercentused(inst, data)
    -- if not(inst and inst.components.finiteuses) then return end
    if inst.components.finiteuses:GetPercent() < 1.0 then
        inst:AddTag("no_full")
		if inst.components.finiteuses:GetPercent() > 0 then -- 耐久度不为0
			if inst:HasTag("broken") then -- 如果损坏后添加耐久，则恢复功能
				inst:RemoveTag("broken")
                inst.components.weapon:SetDamage(TUNING.DEVOURER.HAND.DAMAGE)
				if inst.components.devourerhand then
					inst.components.devourerhand:SetToolAction() -- 恢复功能
				end
			end
		else -- 耐久度为0，则去掉所有功能
        	inst:AddTag("broken")
			if inst.components.devourerhand then
				inst.components.devourerhand:ClearTool(true) -- 清除功能,传true代表不清除样式，只去掉功能
			end
			inst.components.weapon:SetDamage(1)
		end
    else
        inst:RemoveTag("no_full")
    end
end

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
-- 攻击事件（这时候还没击中，只是攻击动作起手）这里不用事件了，因为所有伤害相关的都移到武器那里了，武器就可以直接使用SetOnAttack设置攻击起手的效果
local function Weapon_OnAttack(inst, owner, target)
    local self = inst and inst.components.devourerhand
    local stats = self and self.stats
    if self and stats and target:IsValid() then
        -- -- if stats.gestaltattack and self:CheckControlSwitch("extra_damage", 1) then -- 攻击生成月灵辅助攻击
        -- if stats.gestaltattack then -- 攻击生成月灵辅助攻击
        --     spawn_gestalt(self, owner, target)
        -- end
        if stats.freeze and stats.freeze > 0 and self:CheckControlSwitch("SpecialAttack", 2) then -- 攻击冰冻
            self:Attack_Freeze(target, stats)
        end
        if stats.controlled_burner and self:CheckControlSwitch("SpecialAttack", 2) then -- 攻击火焰
            self:Attack_ControlledBurn(inst, owner, target)
        end
        if stats.predamage and stats.predamage > 0 and self:CheckControlSwitch("ExtraDamage", 2) then -- 攻击额外百分比伤害
            self:ExtraDamage(owner, target)
        end
        if self:CheckSuit("area_attack") and self:CheckControlSwitch("AreaAttack", 2) then -- 范围伤害
            self:AreaAttack(owner, target)
        end
        -- 电击·闪电链：复刻吞噬者背包的做法，由「攻击特效」开关控制
        -- （不用官方 SetElectric，官方那套会让 burn_on_electrocute 的生物着火）
        if stats.electricattack and self:CheckControlSwitch("SpecialAttack", 2) then
            self:Attack_ElectricChain(owner, target)
        end
    end
end

local function AddWeapon(inst, devourerhand)
    local self = devourerhand
    local stats = self and self.stats or {}
    if stats.damage and stats.damage > 0 and self:CheckControlSwitch("ExtraDamage", 2) then -- 额外伤害
        inst.components.weapon:SetDamage(TUNING.DEVOURER.HAND.DAMAGE + stats.damage)
    else
        inst.components.weapon:SetDamage(TUNING.DEVOURER.HAND.DAMAGE)
    end
    if stats.spdamage and stats.spdamage > 0 and self:CheckControlSwitch("ExtraDamage", 2) then -- 额外位面伤害
        if not inst.components.planardamage then
            inst:AddComponent("planardamage")
        end
        inst.components.planardamage:SetBaseDamage(stats.spdamage)
    end
    -- 带电攻击：不再用官方 weapon:SetElectric()（会给攻击加 electric stimuli，命中后
    -- 让 burn_on_electrocute 的生物着火）。改成命中后由 Attack_ElectricChain 自实现闪电链，
    -- 见 Weapon_OnAttack 与组件里的 Attack_ElectricChain。
    -- 注意：stats.electricattack 只是解锁标记，实际效果由「攻击特效」开关控制。
    
    -- 阵营敌人增伤（注意括号：Lua 里 and 优先于 or，必须整体括起来再和开关做 and，
    -- 否则会变成 A or (B and 开关)，只要吞过亮茄系就无视"额外伤害"开关）
    if ((stats.damagetype_shadow and stats.damagetype_shadow > 0) or (stats.damagetype_lunar and stats.damagetype_lunar > 0)) and self:CheckControlSwitch("ExtraDamage", 2) then
        if not inst.components.damagetypebonus then
            inst:AddComponent("damagetypebonus")
        end
        if stats.damagetype_shadow and stats.damagetype_shadow > 0 then
            local damagetype_shadow = stats.damagetype_shadow
            if devourer_utils.CheckSuit(devourer_configs.suits, "lunar_weapon", stats.lunar_weapon) then
                -- print("月灵武器套装-暗影敌人增伤翻倍")
                damagetype_shadow = damagetype_shadow * 2 -- 月灵武器套装-暗影敌人增伤翻倍
            end
            damagetype_shadow = 1 + damagetype_shadow
            inst.components.damagetypebonus:AddBonus("shadow_aligned", inst, damagetype_shadow)
        end
        if stats.damagetype_lunar and stats.damagetype_lunar > 0 then
            local damagetype_lunar = stats.damagetype_lunar
            if devourer_utils.CheckSuit(devourer_configs.suits, "shadow_weapon", stats.shadow_weapon) then
                -- print("暗影武器套装-月灵敌人增伤翻倍")
                damagetype_lunar = damagetype_lunar * 2 -- 暗影武器套装-月灵敌人增伤翻倍
            end
            damagetype_lunar = 1 + damagetype_lunar
            inst.components.damagetypebonus:AddBonus("lunar_aligned", inst, damagetype_lunar)
        end
    end
    -- if stats.areaattack then
    --     inst.components.combat:SetAreaDamage(3, 0.5, nil) -- 范围3，伤害0.5倍，范围攻击校验方法（避免攻击友方）
    -- end
    if stats.attack_range and stats.attack_range > 0 then -- 攻击距离
        inst.components.weapon:SetRange(stats.attack_range)
    end
    inst.components.weapon:SetOnAttack(inst.Weapon_OnAttack)
    if stats.joustsource and self:CheckControlSwitch("Charge", 2) then -- 冲锋(受「冲锋」开关控制)
        if not inst.components.joustsource then -- 添加组件
            inst:AddComponent("joustsource")
        end
        local maxSpeed = TUNING.DEVOURER_EFFECT and TUNING.DEVOURER_EFFECT.SPEED > 0 and TUNING.DEVOURER_EFFECT.SPEED or 6
        local speed_mult = 1 + math.min(stats.speed, maxSpeed)
        inst.components.joustsource:SetSpeed(TUNING.YOTH_LANCE_JOUST_SPEED * speed_mult) -- 设置冲锋速度(原版速度*我们的速度加成)
        inst.components.joustsource:SetLanceLength(stats.attack_range) -- 设置冲锋的伤害的有效长度（根据普攻长度来，我们的普攻长度是可以通过升级提升的）
        inst.components.joustsource:SetRunAnimLoopCount(TUNING.YOTH_LANCE_RUNANIM_LOOP_COUNT) -- 动画的循环次数，间接影响冲锋持续时间,使用原版，太长了相当于控制自己，原版的刚好
        inst.components.joustsource:SetOnHitOtherFn(function(inst, owner, target)
            -- 击中目标时的特效或逻辑
            local fx = SpawnPrefab("round_puff_fx_sm")
            fx.Transform:SetPosition(target.Transform:GetWorldPosition())
            if inst and inst.components.finiteuses then -- 攻击消耗耐久，避免太过影响平衡
                inst.components.finiteuses:Use(TUNING.DEVOURER.HAND.CONSUME.OCEANFISHINGROD)
            end
        end)
    end
end
local function ClearWeapon(inst, is_broken)
    inst.components.weapon:SetDamage(TUNING.DEVOURER.HAND.DAMAGE)
    if inst.components.planardamage then
        inst:RemoveComponent("planardamage")
    end
    if inst.components.joustsource then -- 移除掉冲锋，会和传送魔杖冲突
        inst:RemoveComponent("joustsource")
    end
    inst.components.weapon.stimuli = nil           
    inst.components.weapon.electric_damage_mult = nil
    inst.components.weapon.electric_wet_damage_mult = nil
    inst.components.weapon:SetRange(nil)
    inst.components.weapon.onattack = nil
    if inst.components.damagetypebonus then
        inst.components.damagetypebonus:RemoveBonus("shadow_aligned", inst)
        inst.components.damagetypebonus:RemoveBonus("lunar_aligned", inst)
    end
end

----- 保存
local function OnSave(inst, data)
    if not data then
        data = {}
    end
    data.prefab_list = inst.prefab_list
    -- data.spell_list = inst.spell_list or {}
    data.is_create = inst.is_create or false -- 是否是创建时的背包
    data.tool_tried_skin = inst.tool_tried_skin or {} -- 这里保存已经切换过的皮肤
    data.tool_use_lasttime = inst.tool_use_lasttime or {} -- 这里保存特殊工具的使用最后时间

    data.tool_type = inst.tool_type -- 这里保存当前切换的工具的名称
    data.tool_skins = inst.tool_skins or {} -- 这里保存工具对应的皮肤
end
-- 加载
local function OnLoad(inst, data)
    if data then
        if data.prefab_list then
            inst.prefab_list = data.prefab_list
        end
        -- if data.spell_list then
        --     inst.spell_list = data.spell_list
        -- end
        inst.is_create = data.is_create or false -- 是否是创建时的背包
        inst.tool_tried_skin = data.tool_tried_skin or {} -- 这里保存已经切换过的皮肤
        inst.tool_use_lasttime = data.tool_use_lasttime or {} -- 这里保存特殊工具的使用最后时间

        inst.tool_type = data.tool_type -- 这里保存当前切换的工具的名称
        if inst.tool_type == "oceanfishingrod" then
            -- 旧版本的海钓竿形态已合并进吞噬者钓竿
            inst.tool_type = "fishingrod"
        end
        inst.tool_skins = data.tool_skins or {}
        
        -- -- 增量更新皮肤缓存数据
        -- for tool_type, skin_data in pairs(inst.tool_skins) do
        --     if skin_data.prefab then
        --         local default_skin = devourer_configs.special_hand_default_skins[skin_data.prefab] or {}
        --         -- local tool_info = devourer_utils.GetToolDataByName(devourer_configs.tool_spellbook, tool_type)
                
        --         -- -- 记录更新前的数据
        --         -- local old_anim = skin_data.anim
        --         -- local old_swap = skin_data.swap
                
        --         -- 更新皮肤数据字段
        --         -- skin_data.bank = default_skin.bank or skin_data.bank
        --         -- skin_data.build = default_skin.build or skin_data.build
        --         devourer_utils.debug_print("old idle:",skin_data.anim or "nil","default idle:",default_skin.idle or "nil")
        --         skin_data.anim = default_skin.idle or skin_data.anim or "idle"
                
        --         -- skin_data.swap = default_skin.swap or skin_data.swap
        --         -- skin_data.loop = default_skin.loop or skin_data.loop
                
        --         -- -- 记录更新后的数据并输出日志
        --         -- if old_anim ~= skin_data.anim or old_swap ~= skin_data.swap then
        --         --     -- 格式化输出
        --         --     local function format_value(val)
        --         --         if type(val) == "table" then
        --         --             return "table{...}"
        --         --         else
        --         --             return val or "nil"
        --         --         end
        --         --     end
                    
        --         --     print(string.format("[皮肤缓存更新] 工具: %s, 物品: %s", tool_type or "unknown", skin_data.prefab))
        --         --     print(string.format("  更新前: anim=%s, swap=%s", format_value(old_anim), format_value(old_swap)))
        --         --     print(string.format("  更新后: anim=%s, swap=%s", format_value(skin_data.anim), format_value(skin_data.swap)))
        --         -- end
        --     end
        -- end

        inst.components.devourerhand:ClearTool(true, "weapon") -- 清除武器功能，避免初始化的武器功能
		inst.components.devourerhand:SwitchTool(inst.tool_type or "weapon")
    end
    onpercentused(inst) -- 加载的时候判断下耐久度，不满则添加对应标签，用于动作的判断
end

-- 船桨耐久消耗减半的方法
local function OarUseModifier(uses, action, doer, target, item)
    if (action == ACTIONS.ROW or action == ACTIONS.ROW_FAIL or action == ACTIONS.ROW_CONTROLLER)
            and doer:HasTag("master_crewman") then
        uses = uses * TUNING.MASTER_CREWMAN_MULT.OAR_CONSUMPTION
    end
    return uses
end

-- 刺耳三叉戟的方法
local INITIAL_LAUNCH_HEIGHT = 0.1
local SPEED = 8
local function launch_away(inst, position)
    local ix, iy, iz = inst.Transform:GetWorldPosition()
    inst.Physics:Teleport(ix, iy + INITIAL_LAUNCH_HEIGHT, iz)

    local px, py, pz = position:Get()
    local angle = (180 - inst:GetAngleToPoint(px, py, pz)) * DEGREES
    local sina, cosa = math.sin(angle), math.cos(angle)
    inst.Physics:SetVel(SPEED * cosa, 4 + SPEED, SPEED * sina)
end

local function tool_do_water_explosion_effect(inst, affected_entity, owner, position)
    if affected_entity.components.health then
        local ae_combat = affected_entity.components.combat
        if ae_combat then
            if ae_combat:CanBeAttacked(owner) then
                ae_combat:GetAttacked(owner, TUNING.TRIDENT.SPELL.DAMAGE, inst)
            end
        else
            affected_entity.components.health:DoDelta(-TUNING.TRIDENT.SPELL.DAMAGE, nil, inst.prefab, nil, owner)
        end
    elseif affected_entity.components.oceanfishable ~= nil then
		if affected_entity.components.weighable ~= nil then
	        affected_entity.components.weighable:SetPlayerAsOwner(owner)
		end

        local projectile = affected_entity.components.oceanfishable:MakeProjectile()

        local ae_cp = projectile.components.complexprojectile
        if ae_cp then
            ae_cp:SetHorizontalSpeed(16)
            ae_cp:SetGravity(-30)
            ae_cp:SetLaunchOffset(Vector3(0, 0.5, 0))
            ae_cp:SetTargetOffset(Vector3(0, 0.5, 0))

            local v_position = affected_entity:GetPosition()
            local launch_position = v_position + (v_position - position):Normalize() * SPEED
            ae_cp:Launch(launch_position, projectile, ae_cp.owningweapon)
        else
            launch_away(projectile, position)
        end
    elseif affected_entity.prefab == "bullkelp_plant" then
        local ae_x, ae_y, ae_z = affected_entity.Transform:GetWorldPosition()

        if affected_entity.components.pickable and affected_entity.components.pickable:CanBePicked() then
            local product = affected_entity.components.pickable.product
            local loot = SpawnPrefab(product)
            if loot ~= nil then
                loot.Transform:SetPosition(ae_x, ae_y, ae_z)
                if loot.components.inventoryitem ~= nil then
					loot.components.inventoryitem:InheritWorldWetnessAtTarget(affected_entity)
                end
                if loot.components.stackable ~= nil
                        and affected_entity.components.pickable.numtoharvest > 1 then
                    loot.components.stackable:SetStackSize(affected_entity.components.pickable.numtoharvest)
                end
                launch_away(loot, position)
            end
        end

        local uprooted_kelp_plant = SpawnPrefab("bullkelp_root")
        if uprooted_kelp_plant ~= nil then
            uprooted_kelp_plant.Transform:SetPosition(ae_x, ae_y, ae_z)
            launch_away(uprooted_kelp_plant, position + Vector3(0.5*math.random(), 0, 0.5*math.random()))
        end

        affected_entity:Remove()
    elseif affected_entity.components.inventoryitem ~= nil then
        launch_away(affected_entity, position)
        affected_entity.components.inventoryitem:SetLanded(false, true)
    elseif affected_entity.waveactive then
        affected_entity:DoSplash()
    elseif affected_entity.components.workable ~= nil and affected_entity.components.workable:GetWorkAction() == ACTIONS.MINE then
        affected_entity.components.workable:WorkedBy(owner, TUNING.TRIDENT.SPELL.MINES)
    end
end

local PLANT_TAGS = {"tendable_farmplant"}
local MUST_HAVE_SPELL_TAGS = nil
local CANT_HAVE_SPELL_TAGS = {"INLIMBO", "outofreach", "DECOR"}
local MUST_HAVE_ONE_OF_SPELL_TAGS = nil
local FX_RADIUS = TUNING.TRIDENT.SPELL.RADIUS * 0.65
-- local COST_PER_EXPLOSION = TUNING.TRIDENT.USES / TUNING.TRIDENT.SPELL.USE_COUNT
local function tool_create_water_explosion(inst, target, position)
    local owner = inst.components.inventoryitem:GetGrandOwner()
    if owner == nil then
        return
    end

    local px, py, pz = position:Get()

    -- Do gameplay effects.
    local affected_entities = TheSim:FindEntities(px, py, pz, TUNING.TRIDENT.SPELL.RADIUS, MUST_HAVE_SPELL_TAGS, CANT_HAVE_SPELL_TAGS, MUST_HAVE_ONE_OF_SPELL_TAGS)
    for _, v in ipairs(affected_entities) do
        if v:IsOnOcean(false) then
            inst:DoWaterExplosionEffect(v, owner, position)
        end
    end

    -- Spawn visual fx.
    local angle = GetRandomWithVariance(-45, 20)
    for _ = 1, 4 do
        angle = angle + 90
        local offset_x = FX_RADIUS * math.cos(angle * DEGREES)
        local offset_z = FX_RADIUS * math.sin(angle * DEGREES)
        local ox = px + offset_x
        local oz = pz - offset_z

        if TheWorld.Map:IsOceanTileAtPoint(ox, py, oz) and not TheWorld.Map:IsVisualGroundAtPoint(ox, py, oz) then
            local platform_at_point = TheWorld.Map:GetPlatformAtPoint(ox, oz)
            if platform_at_point ~= nil then
                -- Spawn a boat leak slightly further in to help avoid being on the edge of the boat and sliding off.
                local bx, by, bz = platform_at_point.Transform:GetWorldPosition()
                if bx == ox and bz == oz then
                    platform_at_point:PushEvent("spawnnewboatleak", {pt = Vector3(ox, py, oz), leak_size = "med_leak", playsoundfx = true})
                else
                    local p_to_ox, p_to_oz = VecUtil_Normalize(bx - ox, bz - oz)
                    local ox_mod, oz_mod = ox + (0.5 * p_to_ox), oz + (0.5 * p_to_oz)
                    platform_at_point:PushEvent("spawnnewboatleak", {pt = Vector3(ox_mod, py, oz_mod), leak_size = "med_leak", playsoundfx = true})
                end

                local boatphysics = platform_at_point.components.boatphysics
                if boatphysics ~= nil then
                    boatphysics:ApplyForce(offset_x, -offset_z, 1)
                end
            else
                local fx = SpawnPrefab("crab_king_waterspout")
                fx.Transform:SetPosition(ox, py, oz)
            end
        end
    end

	local x, y, z = owner.Transform:GetWorldPosition()
    for _, v in pairs(TheSim:FindEntities(x, y, z, TUNING.TRIDENT_FARM_PLANT_INTERACT_RANGE, PLANT_TAGS)) do
		if v.components.farmplanttendable ~= nil then
			v.components.farmplanttendable:TendTo(owner)
		end
	end

    inst.components.finiteuses:Use(TUNING.DEVOURER.HAND.CONSUME.TRIDENT) -- 每次使用消耗耐久
end

-- 镰刀收割的方法
local function HarvestPickable(inst, ent, doer)
    if ent.components.pickable.picksound ~= nil then
        doer.SoundEmitter:PlaySound(ent.components.pickable.picksound)
    end
    local success, loot = ent.components.pickable:Pick(TheWorld)
    if loot ~= nil then
        for i, item in ipairs(loot) do
            -- Launch(item, doer, 1.5)
            -- 先尝试放入物品栏
            if doer.components.inventory ~= nil then
                if not doer.components.inventory:GiveItem(item) then
                    -- 如果物品栏满了，再掉落在地上
                    Launch(item, doer, 1.5)
                end
            else
                -- 如果没有物品栏组件，保持原样掉落
                Launch(item, doer, 1.5)
            end
        end
    end
end

local function IsEntityInFront(inst, entity, doer_rotation, doer_pos)
    local facing = Vector3(math.cos(-doer_rotation / RADIANS), 0 , math.sin(-doer_rotation / RADIANS))
    return IsWithinAngle(doer_pos, facing, TUNING.VOIDCLOTH_SCYTHE_HARVEST_ANGLE_WIDTH, entity:GetPosition())
end

local HARVEST_MUSTTAGS  = {"pickable"}
local HARVEST_CANTTAGS  = {"INLIMBO", "FX"}
local HARVEST_ONEOFTAGS = {"plant", "lichen", "oceanvine", "kelp"}

local function DoScythe(inst, target, doer)
    -- inst:SayRandomLine(STRINGS.VOIDCLOTH_SCYTHE_TALK.onharvest, doer)

    if target.components.pickable ~= nil then
        local doer_pos = doer:GetPosition()
        local x, y, z = doer_pos:Get()

        local doer_rotation = doer.Transform:GetRotation()

        local ents = TheSim:FindEntities(x, y, z, TUNING.VOIDCLOTH_SCYTHE_HARVEST_RADIUS, HARVEST_MUSTTAGS, HARVEST_CANTTAGS, HARVEST_ONEOFTAGS)
        for _, ent in pairs(ents) do
            if ent:IsValid() and ent.components.pickable ~= nil then
                if inst:tool_IsEntityInFront(ent, doer_rotation, doer_pos) then
                    inst:tool_HarvestPickable(ent, doer)
                end
            end
        end
    end
end

local function wateringcan_onuse(inst)
	if inst.components.finiteuses ~= nil then
		inst.components.finiteuses:Use(TUNING.DEVOURER.HAND.CONSUME.WATERINGCAN) -- 消耗耐久
	end
end

local function wateringcan_OnFill(inst, from_object)
    if inst.components.finiteuses then
        if from_object ~= nil
            and from_object.components.watersource ~= nil
            and from_object.components.watersource.override_fill_uses ~= nil then

            inst.components.finiteuses:SetUses(math.min(inst.components.finiteuses.total, inst.components.finiteuses:GetUses() + from_object.components.watersource.override_fill_uses))
        else
            inst.components.finiteuses:SetPercent(1)
        end
        inst.SoundEmitter:PlaySound("turnoftides/common/together/water/emerge/small")
    end
    return true
end


local function tool_ocean_fishcaught(inst, data)
    -- 钓鱼成功，消耗耐久
	-- if data.fish ~= nil then
    -- end
    if inst.components.finiteuses ~= nil then
        inst.components.finiteuses:Use(TUNING.DEVOURER.HAND.CONSUME.OCEANFISHINGROD)  -- 每次成功消耗耐久
    end
end

local function tool_ocean_OnTackleChanged(inst, data)
	if inst.components.oceanfishingrod ~= nil then
		inst.components.oceanfishingrod:UpdateClientMaxCastDistance()
	end
end

local function tool_ocean_OnStartedFishing(inst, fisher, target)
	if inst.components.container ~= nil then
		inst.components.container:Close()
	end
end

local function tool_ocean_OnDoneFishing(inst, reason, lose_tackle, fisher, target)
	if inst.components.container ~= nil and lose_tackle then
		inst.components.container:DestroyContents()
	end
	if inst.components.container ~= nil and fisher ~= nil and inst.components.equippable ~= nil and inst.components.equippable.isequipped then
		inst.components.container:Open(fisher)
	end
end

local function tool_ocean_OnHookedSomething(inst, target)
	if target ~= nil and inst.components.container then
		if target.components.oceanfishinghook ~= nil then
			if TheWorld.Map:IsOceanAtPoint(target.Transform:GetWorldPosition()) then
				for slot, item in pairs(inst.components.container.slots) do
					if item ~= nil and item.components.inventoryitem ~= nil then
						item.components.inventoryitem:MakeMoistureAtLeast(TUNING.OCEAN_WETNESS)
					end
				end
			end
		elseif not target:HasTag("projectile") then
			for slot, item in pairs(inst.components.container.slots) do
				if item ~= nil and item.components.oceanfishingtackle ~= nil and item.components.oceanfishingtackle:IsSingleUse() then
					inst.components.container:RemoveItemBySlot(slot):Remove()
				end
			end
			
			-- Fix for Insight mod crash: Ensure hook is properly handled when fish is hooked
			local owner = inst.components.inventoryitem:GetGrandOwner()
			if owner and owner.userid then
				-- Create a delay to ensure Insight mod's OnFishHooked has time to execute first
				owner:DoTaskInTime(0, function()
					-- Try to access Insight mod's descriptors and call the appropriate function
					local insight_mod = rawget(_G, "insight") or rawget(_G, "Insight")
                    -- devourer_utils.debug_print("insight_mod:",insight_mod and true or false)
					if insight_mod and insight_mod.descriptors and insight_mod.descriptors.oceanfishingrod then
						local oceanfishingrod_desc = insight_mod.descriptors.oceanfishingrod
						-- If the descriptor has fishing_states, make sure we clean it up properly
						if oceanfishingrod_desc.fishing_states then
							local state = oceanfishingrod_desc.fishing_states[owner]
							if state then
								-- Double-check that the task is cancelled
								if state.task then
									state.task:Cancel()
									state.task = nil
								end
								-- Ensure hook is not nil to prevent crash
								if not state.hook then
									-- Remove the entire state to prevent any further access
									oceanfishingrod_desc.fishing_states[owner] = nil
								end
							end
						end
					end
				end)
			end
		end
	end
end

local function tool_ocean_GetTackle(inst)
	return (inst.components.oceanfishingrod ~= nil and inst.components.container ~= nil) and
		{
			bobber = inst.components.container.slots[1],
			lure = inst.components.container.slots[2]
		}
		or {}
end

local OCEANFISHINGFOCUS_MUST_TAGS = {"oceanfishingfocus"}

local function reticuletargetfn(inst)
    if inst:HasTag("devourer_trident") then
        return Vector3(ThePlayer.entity:LocalToWorldSpace(3.5, 0.001, 0))
    elseif inst:HasTag("devourer_yellowstaff") or inst:HasTag("devourer_opalstaff") then
        return Vector3(ThePlayer.entity:LocalToWorldSpace(5, 0.001, 0))
    elseif inst:HasTag("devourer_orangestaff") then
        return ControllerReticle_Blink_GetPosition(ThePlayer, NoHoles)
    elseif inst:HasTag("devourer_telestaff") then
        -- 传送魔杖：这个点只是用来触发施法（真正落点由传送焦点决定），给个前方 5 格的合法点
        return Vector3(ThePlayer.entity:LocalToWorldSpace(5, 0.001, 0))
    elseif inst:HasTag("devourer_ocean_fishing") then
        local cast_distance = inst.replica.oceanfishingrod ~= nil and inst.replica.oceanfishingrod:GetMaxCastDist() or TUNING.OCEANFISHING_TACKLE.BASE.dist_max
        inst.components.reticule.twinstickrange = cast_distance
        local rotation = ThePlayer.Transform:GetRotation()
        local pos = ThePlayer:GetPosition()
        local ents = TheSim:FindEntities(pos.x, pos.y, pos.z, cast_distance, OCEANFISHINGFOCUS_MUST_TAGS)
        for _, v in ipairs(ents) do
            local epos = v:GetPosition()
            if distsq(pos, epos) > math.max(cast_distance * 0.5, 3) then
                local angletoepos = inst:GetAngleToPoint(epos)
                local angleto = math.abs(anglediff(rotation, angletoepos))
                if angleto < TUNING.CONTROLLER_OCEANFISHINGFOCUS_ANGLE then
                    return epos
                end
            end
        end
        return Vector3(ThePlayer.entity:LocalToWorldSpace(cast_distance, 0.001, 0)) -- raised this off the ground a touch so it wont have any z-fighting with the ground biome transition tiles.
    end
end

local function ReticuleValidFn(inst, reticule, targetpos, alwayspassable, allowwater, deployradius)
    if inst:HasTag("devourer_trident") then
	    return TheWorld.Map:IsOceanAtPoint(targetpos.x, targetpos.y, targetpos.z, false) and not TheWorld.Map:IsGroundTargetBlocked(targetpos)
    elseif inst:HasTag("devourer_ocean_fishing") then
	    return TheWorld.Map:IsOceanAtPoint(targetpos:Get()) or FindVirtualOceanEntity(targetpos:Get()) ~= nil
    else
        return true
    end
end

-- 这个是隐藏瞄准组件的方法，海钓竿有特殊逻辑，其他目前没有，返回false
local function reticuleshouldhidefn(inst)
    if inst:HasTag("devourer_ocean_fishing") then
        return inst.replica.inventoryitem ~= nil and inst.replica.inventoryitem:IsHeldBy(ThePlayer) 
            and ThePlayer.components.playercontroller ~= nil and ThePlayer:HasTag("fishing") 
    end
    return false
end

-- 魔杖强化（吞噬国王魔杖后）：法杖消耗/冷却减半
local function staff_boost_cost(staff, cost)
    local comp = staff ~= nil and staff.components.devourerhand or nil
    if comp ~= nil and comp.stats ~= nil and (comp.stats.staffboost or 0) > 0 then
        return cost * 0.5
    end
    return cost
end

-- 魔杖强化时的精神消耗：和耐久共用同一套减半规则
-- 注意：staffsanity 的 DoCastingDelta 会再乘一次倍率，所以必须先减半再传进去
local function staff_boost_sanity(staff, caster, amount)
    if caster == nil then
        return
    end
    amount = staff_boost_cost(staff, amount)
    if caster.components.staffsanity then
        caster.components.staffsanity:DoCastingDelta(-amount)
    elseif caster.components.sanity ~= nil then
        caster.components.sanity:DoDelta(-amount)
    end
end

-- 传送魔杖消耗耐久+精神
local function tool_onblink(staff, pos, caster)
    staff_boost_sanity(staff, caster, TUNING.SANITY_MED) -- 精神消耗（魔杖强化时减半）
    staff.components.finiteuses:Use(staff_boost_cost(staff, TUNING.DEVOURER.HAND.CONSUME.ORANGESTAFF)) -- 消耗对应的耐久（魔杖强化时减半）
end

-- 钓鱼消耗耐久
local function tool_onfished(inst)
    if inst.components.finiteuses then
        inst.components.finiteuses:Use(TUNING.DEVOURER.HAND.CONSUME.FISHINGROD)
    end
end

-- 唤星者，唤月者
local function tool_createlight(staff, target, pos)
    local consume = staff_boost_cost(staff, TUNING.DEVOURER.HAND.CONSUME.YELLOWSTAFF)
    if staff.components.finiteuses ~= nil and staff.components.finiteuses:GetUses() < consume then
        staff.components.talker:Say(STRINGS.DEVOURER_ITEM.HAND.FINITEUSES_NOT_ENOUGH)
        return
    end

    local lightname = staff:HasTag("devourer_yellowstaff") and "stafflight" or "staffcoldlight"
    local light = SpawnPrefab(lightname)
    light.Transform:SetPosition(pos:Get())
    staff.components.finiteuses:Use(consume) -- 消耗耐久（consume 已按魔杖强化减半）
    local caster = staff.components.inventoryitem.owner
    staff_boost_sanity(staff, caster, TUNING.SANITY_MEDLARGE) -- 精神消耗（魔杖强化时减半）
end

----------------------------------------------------------------------------------------------------
----- 传送魔杖（官方 telestaff 同款功能）
----- 逻辑照抄官方 staff_common.lua 的 teleport_func / teleport_start / teleport_continue / teleport_end，
----- 官方传送法术本身没有写死 prefab（只用到法杖的 finiteuses / rechargeable / notlightningteleport），
----- 所以这里可以把同一套行为挂到手杖上。
-----
----- 消耗与官方对齐（只有"数值来源"不同，机制、顺序完全照官方）：
-----   耐久：官方 Use(1) / 总 5 次 → 手杖按同样的"5 次"换算，CONSUME.TELESTAFF = 100（500 ÷ 5），
-----         数值放在 devourer_tunings.lua 可调；吞噬国王魔杖后减半 → 50。
-----   精神：官方 SANITY_HUGE(50)，吞噬国王魔杖后减半 → 25。
-----   顺序：先扣耐久 → 再判断地洞震地取消（官方原样，地洞里会白扣一次耐久，属官方行为）。
local telebase_ensured = false

-- 确保 FindNearestActiveTelebase（官方 telebase 里的全局函数）已注册
local function ensure_telebase_loaded()
    if not telebase_ensured then
        telebase_ensured = true
        require("prefabs/telebase")
    end
end

-- 找不到传送焦点时的随机落点：海里找海水，陆地上随便挑一个可通行节点（官方原样）
local function teleport_getrandomposition(caster, teleportee, target_in_ocean)
    if target_in_ocean then
        local pt = TheWorld.Map:FindRandomPointInOcean(20)
        if pt ~= nil then
            return pt
        end
        local from_pt = teleportee:GetPosition()
        local offset = FindSwimmableOffset(from_pt, math.random() * TWOPI, 90, 16)
                        or FindSwimmableOffset(from_pt, math.random() * TWOPI, 60, 16)
                        or FindSwimmableOffset(from_pt, math.random() * TWOPI, 30, 16)
                        or FindSwimmableOffset(from_pt, math.random() * TWOPI, 15, 16)
        if offset ~= nil then
            return from_pt + offset
        end
        return teleportee:GetPosition()
    else
        local centers = {}
        for i, node in ipairs(TheWorld.topology.nodes) do
            if TheWorld.Map:IsPassableAtPoint(node.x, 0, node.y) and node.type ~= NODE_TYPE.SeparatedRoom then
                table.insert(centers, { x = node.x, z = node.y })
            end
        end
        if #centers > 0 then
            local pos = centers[math.random(#centers)]
            return Vector3(pos.x, 0, pos.z)
        end
        return caster:GetPosition()
    end
end

-- 传送落地：焦点的 onteleto 回调、掉落重物、闪电（或传送门特效）、角色状态与音效（官方原样）
local function teleport_end(teleportee, locpos, loctarget, staff)
    if loctarget ~= nil and loctarget:IsValid() and loctarget.onteleto ~= nil then
        loctarget:onteleto()
    end

    if teleportee.components.inventory ~= nil and teleportee.components.inventory:IsHeavyLifting() then
        teleportee.components.inventory:DropItem(
            teleportee.components.inventory:Unequip(EQUIPSLOTS.BODY),
            true,
            true
        )
    end

    if staff.notlightningteleport then
        SpawnPrefab("atrium_portal_fx").Transform:SetPosition(teleportee.Transform:GetWorldPosition())
    else
        -- 传送时的闪电不要点燃自己（官方注释里的 hack）
        local preventburning = teleportee.components.burnable ~= nil and not teleportee.components.burnable.burning
        if preventburning then
            teleportee.components.burnable.burning = true
        end
        TheWorld:PushEvent("ms_sendlightningstrike", locpos)
        if preventburning then
            teleportee.components.burnable.burning = false
        end
    end

    if teleportee:HasTag("player") then
        teleportee.sg.statemem.teleport_task = nil
        teleportee.sg:GoToState(
            teleportee:HasTag("playerghost") and "appear" or
            staff.notlightningteleport and "idle" or
            "wakeup"
        )
        local castsound = staff.skin_castsound or staff.castsound or "dontstarve/common/staffteleport"
        if staff.castsoundparams then
            teleportee.SoundEmitter:PlaySoundWithParams(castsound, staff.castsoundparams)
        else
            teleportee.SoundEmitter:PlaySound(castsound)
        end
    else
        teleportee:Show()
        if teleportee.DynamicShadow ~= nil then
            teleportee.DynamicShadow:Enable(true)
        end
        if teleportee.components.health ~= nil then
            teleportee.components.health:SetInvincible(false)
        end
        teleportee:PushEvent("teleported")
    end
end

-- 真正挪位置：玩家先黑屏 1 秒再落地，非玩家直接落地（官方原样）
local function teleport_continue(teleportee, locpos, loctarget, staff)
    if teleportee.Physics ~= nil then
        teleportee.Physics:Teleport(locpos.x, 0, locpos.z)
    else
        teleportee.Transform:SetPosition(locpos.x, 0, locpos.z)
    end
    teleportee:PushEvent("teleport_move")

    if teleportee:HasTag("player") then
        teleportee:SnapCamera()
        teleportee:ScreenFade(true, 1)
        teleportee.sg.statemem.teleport_task = teleportee:DoTaskInTime(1, teleport_end, locpos, loctarget, staff)
    else
        teleport_end(teleportee, locpos, loctarget, staff)
    end
end

local function teleport_start(teleportee, staff, caster, loctarget, target_in_ocean, no_teleport, consume)
    local ground = TheWorld

    -- 目标位置要在真正移动前算好（官方注释：以防焦点或施法者中途失效）
    local locpos
    if not no_teleport then
        locpos = (teleportee.components.teleportedoverride ~= nil and teleportee.components.teleportedoverride:GetDestPosition())
            or (loctarget == nil and teleport_getrandomposition(caster, teleportee, target_in_ocean))
            or (loctarget.teletopos ~= nil and loctarget:teletopos())
            or loctarget:GetPosition()

        if teleportee.components.locomotor ~= nil then
            teleportee.components.locomotor:StopMoving()
        end
    end

    -- 耐久：和官方一模一样的位置——先扣耐久，再判断地洞。
    -- ★注意：官方就是这个顺序，所以在地洞（有顶）里施法会白扣一次耐久，然后才震地取消。
    --   这是官方行为，不是写错了，别当成 bug 去"优化"（想改就改 CONSUME.TELESTAFF，别调顺序）。
    if staff.components.rechargeable and staff.dodischarge then
        staff.components.rechargeable:Discharge(TUNING.KING_CANE_PURPLE_COOLDOWN)
    elseif staff.components.finiteuses then
        staff.components.finiteuses:Use(consume or 1) -- 消耗耐久（数值来自 TUNING.DEVOURER.HAND.CONSUME.TELESTAFF，国王魔杖可减半）
    end

    -- 地洞里魔法闪电打不进来：官方是震地警告 + 取消传送（注意此时耐久已经扣过了，精神不扣）
    if not staff.notlightningteleport and ground:HasTag("cave") then
        ground:PushEvent("ms_miniquake", { rad = 3, num = 5, duration = 1.5, target = teleportee })
        return
    end

    local is_teleporting_player
    if not no_teleport then
        if teleportee:HasTag("player") then
            is_teleporting_player = true
            teleportee.sg:GoToState("forcetele")
        else
            if teleportee.components.health ~= nil then
                teleportee.components.health:SetInvincible(true)
            end
            if teleportee.DynamicShadow ~= nil then
                teleportee.DynamicShadow:Enable(false)
            end
            teleportee:Hide()
        end
    end

    if staff.notlightningteleport then
        SpawnPrefab("atrium_portal_fx").Transform:SetPosition(teleportee.Transform:GetWorldPosition())
    else
        -- 同官方：先把 burning 置 true，闪电就不会把目标点着
        local preventburning = teleportee.components.burnable ~= nil and not teleportee.components.burnable.burning
        if preventburning then
            teleportee.components.burnable.burning = true
        end
        ground:PushEvent("ms_sendlightningstrike", teleportee:GetPosition())
        if preventburning then
            teleportee.components.burnable.burning = false
        end
    end

    -- 精神消耗：官方 telestaff 是 SANITY_HUGE(50)，这里保持一致（魔杖强化时减半 → 25）
    staff_boost_sanity(staff, caster, TUNING.SANITY_HUGE)

    if not staff.notlightningteleport then
        ground:PushEvent("ms_deltamoisture", TUNING.TELESTAFF_MOISTURE) -- 淋一场雨，弄湿自己
    end

    if not no_teleport then
        if is_teleporting_player then
            teleportee.sg.statemem.teleport_task = teleportee:DoTaskInTime(3, teleport_continue, locpos, loctarget, staff)
        else
            teleport_continue(teleportee, locpos, loctarget, staff)
        end
    end
end

-- 传送法术本体：有传送焦点就传送到最近的焦点，没有就随机丢到地图某处（官方原样）
local function tool_teleport(staff, target, pos, caster)
    target = target or caster
    if target == nil then
        return
    end

    -- 耐久不足就不施法（和唤星一样的手杖提示语）
    local consume = staff_boost_cost(staff, TUNING.DEVOURER.HAND.CONSUME.TELESTAFF)
    if staff.components.finiteuses ~= nil and staff.components.finiteuses:GetUses() < consume then
        staff.components.talker:Say(STRINGS.DEVOURER_ITEM.HAND.FINITEUSES_NOT_ENOUGH)
        return
    end

    ensure_telebase_loaded()

    local x, y, z = target.Transform:GetWorldPosition()
    local target_in_ocean = target.components.locomotor ~= nil and target.components.locomotor:IsAquatic()
    local no_teleport = target:HasTag("noteleport") or not IsTeleportLinkingPermittedFromPoint(x, y, z) -- 能选中但不真的传
    local loctarget
    if not no_teleport then
        loctarget = (target.components.minigame_participator ~= nil and target.components.minigame_participator:GetMinigame())
                or (target.components.teleportedoverride ~= nil and target.components.teleportedoverride:GetDestTarget())
                or (target.components.hitchable ~= nil and target:HasTag("hitched") and target.components.hitchable.hitched)
                or nil

        if loctarget == nil and not target_in_ocean then
            -- 传送焦点：和官方一样找插了紫宝石、已点燃的最近焦点
            loctarget = FindNearestActiveTelebase(x, y, z, nil, 1, "purplegem")
        end
    end
    teleport_start(target, staff, caster, loctarget, target_in_ocean, no_teleport, consume)
end

-- 拆解魔杖
local DESTSOUNDS =
{
    {   --magic
        soundpath = "dontstarve/common/destroy_magic",
        ing = { "nightmarefuel", "livinglog" },
    },
    {   --cloth
        soundpath = "dontstarve/common/destroy_clothing",
        ing = { "silk", "beefalowool" },
    },
    {   --tool
        soundpath = "dontstarve/common/destroy_tool",
        ing = { "twigs" },
    },
    {   --gem
        soundpath = "dontstarve/common/gem_shatter",
        ing = { "redgem", "bluegem", "greengem", "purplegem", "yellowgem", "orangegem" },
    },
    {   --wood
        soundpath = "dontstarve/common/destroy_wood",
        ing = { "log", "boards" },
    },
    {   --stone
        soundpath = "dontstarve/common/destroy_stone",
        ing = { "rocks", "cutstone" },
    },
    {   --straw
        soundpath = "dontstarve/common/destroy_straw",
        ing = { "cutgrass", "cutreeds" },
    },
}
local DESTSOUNDSMAP = {}
for i, v in ipairs(DESTSOUNDS) do
    for i2, v2 in ipairs(v.ing) do
        DESTSOUNDSMAP[v2] = v.soundpath
    end
end
DESTSOUNDS = nil

local function CheckSpawnedLoot(loot)
    if loot.components.inventoryitem ~= nil then
        loot.components.inventoryitem:TryToSink()
    else
        local lootx, looty, lootz = loot.Transform:GetWorldPosition()
        if ShouldEntitySink(loot, true) or TheWorld.Map:IsPointNearHole(Vector3(lootx, 0, lootz)) then
            SinkEntity(loot)
        end
    end
end

local function SpawnLootPrefab(inst, lootprefab)
    if lootprefab == nil then
        return
    end

    local loot = SpawnPrefab(lootprefab)
    if loot == nil then
        return
    end

    local x, y, z = inst.Transform:GetWorldPosition()

    if loot.Physics ~= nil then
        local angle = math.random() * TWOPI
        loot.Physics:SetVel(2 * math.cos(angle), 10, 2 * math.sin(angle))

        if inst.Physics ~= nil then
            local len = loot:GetPhysicsRadius(0) + inst:GetPhysicsRadius(0)
            x = x + math.cos(angle) * len
            z = z + math.sin(angle) * len
        end

        loot:DoTaskInTime(1, CheckSpawnedLoot)
    end

    loot.Transform:SetPosition(x, y, z)

	loot:PushEvent("on_loot_dropped", {dropper = inst})

    return loot
end

local function tool_destroystructure(staff, target)
    local consume = TUNING.DEVOURER.HAND.CONSUME.GREENSTAFF
    if staff.components.finiteuses ~= nil and staff.components.finiteuses:GetPercent() < consume then
        staff.components.talker:Say(STRINGS.DEVOURER_ITEM.HAND.FINITEUSES_NOT_ENOUGH)
        return
    end
    -- 检查冷却时间（使用 timer 组件）
    local cooldown_timer_name = "devourer_tool_cooldown_" .. staff.tool_type  -- 例如 "tool_cooldown_greenstaff"
    if staff.components.timer:TimerExists(cooldown_timer_name) then
        local remaining_time = math.ceil(staff.components.timer:GetTimeLeft(cooldown_timer_name))
        local message = string.format(STRINGS.DEVOURER_ITEM.HAND.USE_COOLINGDOWN, remaining_time)
        staff.components.talker:Say(message)
        return
    end

    local recipe = AllRecipes[target.prefab]
    if recipe == nil or FunctionOrValue(recipe.no_deconstruction, target) then
        --Action filters should prevent us from reaching here normally
        return
    end

    local ingredient_percent =
        (   (target.components.finiteuses ~= nil and not FunctionOrValue(recipe.decon_ignores_finiteuses, target) and target.components.finiteuses:GetPercent()) or
            (target.components.fueled ~= nil and target.components.inventoryitem ~= nil and target.components.fueled:GetPercent()) or
            (target.components.armor ~= nil and target.components.inventoryitem ~= nil and target.components.armor:GetPercent()) or
            1
        ) / recipe.numtogive

    --V2C: Can't play sounds on the staff, or nobody
    --     but the user and the host will hear them!
    local caster = staff.components.inventoryitem.owner

    -- If the target is a mimic, drop nightmarefuel instead of any of the recipe loot.
    if target.components.itemmimic then
        if caster then
		    caster.SoundEmitter:PlaySound("dontstarve/creatures/monkey/poopsplat")
        end
        target.components.itemmimic:TurnEvil(caster)
    else
        for i, v in ipairs(recipe.ingredients) do
            if caster ~= nil and DESTSOUNDSMAP[v.type] ~= nil then
                caster.SoundEmitter:PlaySound(DESTSOUNDSMAP[v.type])
            end
            if string.sub(v.type, -3) ~= "gem" or string.sub(v.type, -11, -4) == "precious" then
                --V2C: always at least one in case ingredient_percent is 0%
                local amt = v.amount == 0 and 0 or math.max(1, math.ceil(v.amount * ingredient_percent))
                for _ = 1, amt do
                    SpawnLootPrefab(target, v.type)
                end
            end
        end

        if target.components.inventory ~= nil then
            target.components.inventory:DropEverything()
        end

        if target.components.container ~= nil then
            target.components.container:DropEverything(nil, true)
        end

        if target.components.spawner ~= nil and target.components.spawner:IsOccupied() then
            target.components.spawner:ReleaseChild()
        end

        if target.components.occupiable ~= nil and target.components.occupiable:IsOccupied() then
            local item = target.components.occupiable:Harvest()
            if item ~= nil then
                item.Transform:SetPosition(target.Transform:GetWorldPosition())
                item.components.inventoryitem:OnDropped()
            end
        end

        if target.components.trap ~= nil then
            target.components.trap:Harvest()
        end

        if target.components.dryer ~= nil then
            target.components.dryer:DropItem()
        end

        if target.components.harvestable ~= nil then
            target.components.harvestable:Harvest()
        end

        if target.components.stewer ~= nil then
            target.components.stewer:Harvest()
        end

        if target.components.constructionsite ~= nil then
            target.components.constructionsite:DropAllMaterials()
        end

        if target.components.inventoryitemholder ~= nil then
            target.components.inventoryitemholder:TakeItem()
        end

        target:PushEvent("ondeconstructstructure", caster)

        if not target.no_delete_on_deconstruct then
            if target.components.stackable ~= nil then
                --if it's stackable we only want to destroy one of them.
                target.components.stackable:Get():Remove()
            else
                target:Remove()
            end
        end
    end
    if caster ~= nil then
        caster.SoundEmitter:PlaySound("dontstarve/common/staff_dissassemble")

        staff_boost_sanity(staff, caster, TUNING.SANITY_MEDLARGE) -- 精神消耗（魔杖强化时减半）
    end
    staff.components.finiteuses:SetPercent(0) -- 拆解魔杖直接全部消耗
    local cooldown = staff_boost_cost(staff, TUNING.DEVOURER.HAND.COOLDOWN[string.upper(staff.tool_type)])
    staff.components.timer:StartTimer(cooldown_timer_name, cooldown)
end

local function onequiptomodel(inst, owner, from_ground)
    if inst.tool_type == "fishingrod" and inst.components.container ~= nil then
        inst.components.container:Close()
    end
end

----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
----- 钓竿容器的界面注册 / WidgetSetup 已在文件顶部实现（见 FISH_WIDGET_OCEAN / FISH_WIDGET_GLASS）
local function devourer_container_before_not_ismastersim_return(inst)
    ------ 添加背包container组件    --- 必须在 SetPristine 之后，
    if TheWorld.ismastersim then
        inst:AddComponent("container")
        inst.components.container.openlimit = 1  ---- 限制1个人打开
        inst.components.container.canbeopened = false
        inst.components.container.stay_open_on_hide = true
        container_Widget_change(inst.components.container)
        inst._devourer_fish_widget = FISH_WIDGET_OCEAN
    else
        inst.OnEntityReplicated = function(inst)-- 容器的replica组件的添加，不加这个，打开容器会报错
            container_Widget_change(inst.replica.container)
            client_apply_fish_widget(inst)
        end
    end
end

local ICON_SCALE = .6
local SPELLBOOK_RADIUS = 150
local SPELLBOOK_FOCUS_RADIUS = SPELLBOOK_RADIUS + 2
-- local SPELLBOOK_BG = -- 这是一个大的背景，而不是单个图标的背景，而且官方的都是针对角色的技能有对应的方框的，所以这里不能用，需要自己画一张大图才行
-- {
-- 	bank = "devourer_spell_bg",
-- 	build = "devourer_spell_bg",
-- 	anim = "bg",
-- 	widget_scale = ICON_SCALE,
-- }
----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
local function fn()
    local inst = CreateEntity()
    inst.slot_type = EQUIPSLOTS.HANDS

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddNetwork()
    
    -- 设置小地图显示
    inst.entity:AddMiniMapEntity()
	inst.MiniMapEntity:SetIcon("devourer_hand.tex")
    inst.MiniMapEntity:SetEnabled(true)

    -- inst.MiniMap:AddAtlas(resolvefilepath("minimap/minimap_data2.xml"))
    -- inst.MiniMapEntity:SetIcon("xxx.png")

    MakeInventoryPhysics(inst)

    -- inst.AnimState:SetBank("cane")
    -- inst.AnimState:SetBuild("swap_cane")
    -- inst.AnimState:PlayAnimation("idle")

    inst.AnimState:SetBank("minifan")
    inst.AnimState:SetBuild("minifan")
    inst.AnimState:PlayAnimation("idle")

    inst:AddTag("weapon")
    inst:AddTag("tool")
    inst:AddTag("nosteal")
    inst:AddTag("devourer_item")
    inst:AddTag("devourer_hand")
    inst:AddTag("devourer_repair") -- 添加这个标签就可以用材料修复耐久了
    inst:AddTag("devourer_tip") -- 添加这个标签就可以用材料修复耐久了
    inst:AddTag("sharp") --武器的标签跟攻击方式跟攻击音效有关 没有特殊的话就用这两个
    inst:AddTag("pointy")

    inst.prefab_list = 
    {
        -- "torch", -- 火把
        "grass_umbrella", -- 花伞
        "minifan", -- 旋转的风扇
        "axe",
        "pickaxe",
    }
    -- inst.spell_list = {
    --     "weapon",
    --     "axe",
    --     "pickaxe",
    -- }
    
    -- -- 功能标签（用于游戏识别）
    -- inst:AddTag("hammer")        -- 锤子功能
    -- inst:AddTag("shovel")        -- 铲子功能
    -- inst:AddTag("axe")           -- 斧头功能
    -- inst:AddTag("pickaxe")       -- 镐功能
    -- inst:AddTag("bugnet")        -- 捕虫网功能
    -- inst:AddTag("fishingrod")    -- 钓鱼功能
    -- inst:AddTag("oceanfishingrod")-- 海钓功能
    -- inst:AddTag("farmtiller")     -- 耕地功能
    
	MakeInventoryFloatable(inst, "med", nil, 0.68)

    -- 这是轮盘组件，需要主客机通用，所以放到这
    -- inst.all_spellbooks = devourer_configs.tool_spellbook -- 这个是技能轮盘的列表,放这里是为了客户端更新的时候读取
	inst:AddComponent("spellbook")
	-- inst.components.spellbook:SetRequiredTag("devourerhand") -- 这个设置了哪些角色可以打开这个轮盘（我们这个是通用的，所以不用管）
	inst.components.spellbook:SetRadius(SPELLBOOK_RADIUS)
	inst.components.spellbook:SetFocusRadius(SPELLBOOK_FOCUS_RADIUS)
	-- inst.components.spellbook:SetItems(devourer_configs.INIT_SPELLS) -- 初始技能轮盘列表
	inst.components.spellbook:SetItems(devourer_configs.HAND_SPELLS) -- 初始技能轮盘列表
	-- inst.components.spellbook:SetBgData(SPELLBOOK_BG)
	inst.components.spellbook.opensound = "dontstarve/HUD/craft_open"
	inst.components.spellbook.closesound = "dontstarve/HUD/craft_close"

    -- 已解锁工具名列表（逗号分隔），客户端据此重建轮盘：未解锁不显示、多工具吸收四件套
    -- 注意：netvar 必须在 SetPristine() 之前创建，否则客户端可能收不到同步
    inst.net_spell_list = net_string(inst.GUID, "devourer_hand.spell_list", "devourer_spell_list_changed")
    -- 钓竿容器格数模式（0=不打开 / 1=玻璃钓竿1格鱼饵 / 2=海钓竿浮标+鱼饵），客户端据此切换容器界面
    inst.net_fish_slots = net_tinybyte(inst.GUID, "devourer_hand.fish_slots", "devourer_fish_slots_changed")

    -- 按 netvar 内容重建轮盘列表（双端逻辑一致）
    local function rebuild_spell_items(target, value)
        if target.components.spellbook == nil then
            return
        end
        local unlocked = nil
        if value ~= nil and value ~= "" then
            unlocked = {}
            for name in string.gmatch(value, "[^,]+") do
                unlocked[name] = true
            end
        end
        target.components.spellbook:SetItems(devourer_configs.BuildHandSpellItems(unlocked))
    end

    inst:AddComponent("talker")

	-- 这是某些功能需要的瞄准组件，譬如刺耳三叉戟的炸鱼，海钓的抛线，唤星，唤月，懒人魔杖的的功能
    inst:AddComponent("reticule")
    inst.components.reticule.targetfn = reticuletargetfn
    inst.components.reticule.shouldhidefn = reticuleshouldhidefn
	inst.components.reticule.twinstickcheckscheme = true
	inst.components.reticule.twinstickmode = 1
	inst.components.reticule.twinstickrange = TUNING.OCEANFISHING_TACKLE.BASE.dist_max
    inst.components.reticule.ease = true
    inst.components.reticule.ispassableatallpoints = true
	inst.components.reticule.validfn = ReticuleValidFn
    -- inst.scrapbook_subcat = "tool"

    inst.entity:SetPristine()
    devourer_container_before_not_ismastersim_return(inst)

    -- 网络变量，用于工具类型的同步
    inst.net_tool_type = net_string(inst.GUID, "devourer_hand.tool_type", "devourer_tool_type_changed")
    -- 当前形态是否具备“能力勋章·月光玻璃锤”能力（hammer/mult_four 且已吞月光锤），客户端右键特殊破坏判定用
    inst.net_medal_hammer_ok = net_bool(inst.GUID, "devourer_hand.medal_hammer_ok")

    if not TheWorld.ismastersim then
        inst:ListenForEvent("devourer_spell_list_changed", function()
            rebuild_spell_items(inst, inst.net_spell_list:value())
        end)
        -- 首次进世界时 netvar 可能是同步过来的旧值，主动读一次（为空则保持全量兜底）
        rebuild_spell_items(inst, inst.net_spell_list:value())
        -- 钓竿容器格数变化（0/1/2）时切换客户端 replica 容器界面
        inst:ListenForEvent("devourer_fish_slots_changed", function()
            client_apply_fish_widget(inst)
        end)
        -- 首次同步兜底：netvar 刚到时 replica.container 可能还没建好，稍后再套一次
        inst:DoTaskInTime(0.1, function()
            if inst:IsValid() then
                client_apply_fish_widget(inst)
            end
        end)
        inst:ListenForEvent("devourer_tool_type_changed", function()
            local tool_type = inst.net_tool_type:value()
            -- 更新客户端reticule距离（海钓已合并进吞噬者钓竿，统一用海钓的抛竿距离）
            if tool_type == "fishingrod" then
	            inst.components.reticule.twinstickrange = TUNING.OCEANFISHING_TACKLE.BASE.dist_max
            elseif tool_type == "yellowstaff" or tool_type == "opalstaff" or tool_type == "orangestaff" or tool_type == "trident" then
	            inst.components.reticule.twinstickrange = 15
            else
            end
            if tool_type == "trident" then
                inst.spelltype = "MUSIC"
            else
                inst.spelltype = nil
            end
        end)
        return inst
    end

    inst.tool_type = "weapon"
    inst.tool_skins = {
        weapon = {
            prefab = "minifan",
            build = "minifan",
            bank = "minifan",
            anim = "idle",
            swap = "swap_minifan",
            last_skin = nil,
            current_skin = nil,
            skin_userid = nil,
        }
    }
    inst.tool_tried_skin = {}
    inst.tool_use_lasttime = {} -- 这里保存特殊工具的使用最后时间

    -- === 基础属性 ===
	inst:AddComponent("timer") -- 计时器组件，用于冷却时间的判断（这个是自动保存加载，省了计算的功夫）
    inst:AddComponent("named")
    STRINGS.CHARACTERS.GENERIC.DESCRIBE[string.upper(prefab_name)] = STRINGS.DEVOURER_ITEM.HAND.INSPECT_DESC  --人物检查的描述
    inst:AddComponent("weapon")
    inst.components.weapon:SetDamage(TUNING.DEVOURER.HAND.DAMAGE)
    
    inst:AddComponent("oceanfishingrod")
	inst.components.oceanfishingrod:SetDefaults("oceanfishingbobber_none_projectile", TUNING.OCEANFISHING_TACKLE.BASE, TUNING.OCEANFISHING_LURE.HOOK, {build = "oceanfishing_hook", symbol = "hook"})
	-- inst.components.oceanfishingrod.oncastfn = tool_ocean_OnStartedFishing
	-- inst.components.oceanfishingrod.ondonefishing = tool_ocean_OnDoneFishing
	-- inst.components.oceanfishingrod.onnewtargetfn = tool_ocean_OnHookedSomething
	-- inst.components.oceanfishingrod.gettackledatafn = tool_ocean_GetTackle
    -- inst:AddComponent("container")
    -- inst.components.container:WidgetSetup("devourer_hand")

    -- -- 传送组件,这里不能去掉，因为传送魔杖皮肤需要这个组件，如果换成传送魔杖皮肤，重新加载没有会报错（重新加载的判断在OnLoad之前，所以需要默认加上）
    inst:AddComponent("blinkstaff")
    inst.components.blinkstaff:SetFX("sand_puff_large_front", "sand_puff_large_back")
    -- inst.onblink = onblink
    -- inst.components.blinkstaff.onblinkfn = onblink
    
    inst:AddComponent("finiteuses")
    inst.components.finiteuses:SetMaxUses(TUNING.DEVOURER.HAND.USES)
    inst.components.finiteuses:SetUses(TUNING.DEVOURER.HAND.USES)
    -- 耐久消耗减免（吞噬能力勋章月光玻璃工具累计的 use_reduce）：
    -- 统一在 FiniteUses.Use 处折算，工具动作的 SetConsumption 和代码里直接 Use(...) 的消耗都会吃到减免
    local raw_finiteuses_use = inst.components.finiteuses.Use
    inst.components.finiteuses.Use = function(self, num, ...)
        local dh = inst.components.devourerhand
        local reduce = dh ~= nil and dh.stats ~= nil and dh.stats.use_reduce or 0
        if reduce > 0 and type(num) == "number" and num > 0 then
            num = num * (1 - math.min(reduce, 0.8))
        end
        return raw_finiteuses_use(self, num, ...)
    end
    -- -- -- === 耐久消耗 ===
    -- inst.components.finiteuses:SetConsumption(ACTIONS.CHOP, TUNING.DEVOURER.HAND.CONSUME.CHOP) -- 砍树（斧头）
    -- inst.components.finiteuses:SetConsumption(ACTIONS.MINE, TUNING.DEVOURER.HAND.CONSUME.MINE) -- 挖矿（镐子）
    -- inst.components.finiteuses:SetConsumption(ACTIONS.HAMMER, TUNING.DEVOURER.HAND.CONSUME.HAMMER) -- 锤击（锤子）
    -- inst.components.finiteuses:SetConsumption(ACTIONS.DIG, TUNING.DEVOURER.HAND.CONSUME.DIG) -- 挖掘（铲子）
    -- inst.components.finiteuses:SetConsumption(ACTIONS.NET, TUNING.DEVOURER.HAND.CONSUME.NET) -- 捕捉（捕虫网）
    -- inst.components.finiteuses:SetConsumption(ACTIONS.TILL, TUNING.DEVOURER.HAND.CONSUME.TILL) -- 耕地（园艺锄）
	-- inst.components.finiteuses:SetConsumption(ACTIONS.TERRAFORM, TUNING.DEVOURER.HAND.CONSUME.TERRAFORM) -- 草叉
    -- inst.components.finiteuses:SetConsumption(ACTIONS.BRUSH, TUNING.DEVOURER.HAND.CONSUME.BRUSH)
	-- -- 划船消耗耐久
	-- inst.components.finiteuses:SetConsumption(ACTIONS.ROW, TUNING.DEVOURER.HAND.CONSUME.OAR.BASE)
	-- inst.components.finiteuses:SetConsumption(ACTIONS.ROW_CONTROLLER, TUNING.DEVOURER.HAND.CONSUME.OAR.BASE)
	-- inst.components.finiteuses:SetConsumption(ACTIONS.ROW_FAIL, TUNING.DEVOURER.HAND.CONSUME.OAR.FAIL) --划船过快失败消耗的耐久
	-- inst.components.finiteuses:SetModifyUseConsumption(OarUseModifier) -- 如果有特殊标签，则划船耐久度消耗减半

	-- inst.components.finiteuses:SetConsumption(ACTIONS.WATER_TOSS, TUNING.DEVOURER.HAND.CONSUME.WATERINGCAN)-- 浇水
	-- inst.components.finiteuses:SetConsumption(ACTIONS.SCYTHE, TUNING.DEVOURER.HAND.CONSUME.SCYTHE)-- 收割（镰刀）


    inst.components.finiteuses.onfinished = nil
	-- inst.components.finiteuses:SetConsumption(ACTIONS.FISH_OCEAN, TUNING.DEVOURER.HAND.CONSUME.OCEANFISHINGROD)-- 海钓
    
    -- -- 耕地组件
    -- inst:AddInherentAction(ACTIONS.TILL)
    -- inst:AddComponent("farmtiller")

    -- === 工具效率 ===
    inst:AddComponent("tool")
    -- inst.components.tool:SetAction(ACTIONS.CHOP, TUNING.DEVOURER.HAND.EFFICIENCY) -- 斧头工作效率
    -- inst.components.tool:SetAction(ACTIONS.MINE, TUNING.DEVOURER.HAND.EFFICIENCY) -- 镐子工作效率
    -- inst.components.tool:SetAction(ACTIONS.DIG, TUNING.DEVOURER.HAND.EFFICIENCY) -- 铲子工作效率    
    -- inst.components.tool:SetAction(ACTIONS.HAMMER, TUNING.DEVOURER.HAND.EFFICIENCY) -- 锤子工作效率
    -- inst.components.tool:SetAction(ACTIONS.NET) -- 捕捉（捕虫网）


    -- 魔法特效组件，物品栏显示特效需要
    inst:AddComponent("magiciantool")
    inst.components.magiciantool:SetOnStartUsingFn(top_onstartusing)
    inst.components.magiciantool:SetOnStopUsingFn(top_onstopusing)
    inst:ListenForEvent("enterlimbo", top_enterlimbo)
    inst:ListenForEvent("exitlimbo", top_exitlimbo)

    inst:AddComponent("inspectable") --可检查组件

    inst:AddComponent("inventoryitem") --物品组件
    -- 女王火炬暗影退避：丢地/放包后刷新领域中心（丢地→手杖自身提供退避，入包→注销）
    inst.components.inventoryitem:SetOnPutInInventoryFn(function()
        if inst.components.devourerhand then
            inst.components.devourerhand:RefreshTorchAura()
        end
    end)
    inst.components.inventoryitem:SetOnDroppedFn(function()
        if inst.components.devourerhand then
            inst.components.devourerhand:RefreshTorchAura()
        end
    end)
    -- 要么直接引用官方的图片
    inst.components.inventoryitem.atlas ="images/inventoryimages.xml" -- 引用官方的图片路径
    inst.components.inventoryitem:ChangeImageName("minifan") -- 引用图片的名称，直接物品的代码名称即可
    -- -- 修改物品栏图片设置以使用官方坎普斯背包的贴图
    -- inst.components.inventoryitem.atlasname = "images/inventoryimages1.xml"  -- 官方贴图集
    -- inst.components.inventoryitem.imagename = "krampus_sack"  -- 官方图片名称
	
    inst:AddComponent("equippable") --可装备组件
    inst.components.equippable:SetOnEquip(devourer_onequip)
    inst.components.equippable:SetOnUnequip(devourer_onunequip)
    inst.components.equippable:SetOnEquipToModel(onequiptomodel)
    
    inst:AddComponent("fishingrod")

    -- 吞噬组件
    inst:AddComponent("devourerhand")
    inst:AddComponent("devourerup")

    -- 女王火炬暗影退避：实体销毁时注销领域光源，避免残留幽灵判定
    inst:ListenForEvent("onremove", function()
        if inst.components.devourerhand then
            inst.components.devourerhand:RefreshTorchAura()
        end
        -- 手杖被销毁时清掉能力勋章侧挂在玩家身上的状态，避免残留
        devourer_medal_compat.Clear(inst)
    end)

    -- 保存加载系统
    inst.OnSave = OnSave
    inst.OnLoad = OnLoad
    inst._onequip = _onequip
    inst._onunequip = _onunequip
	
	inst._sepcial_equip = _sepcial_equip
	inst._sepcial_unequip = _sepcial_unequip

	inst.tool_IsEntityInFront = IsEntityInFront
	inst.tool_HarvestPickable = HarvestPickable
	inst.tool_DoScythe = DoScythe
	inst.tool_wateringcan_onuse = wateringcan_onuse
	inst.tool_wateringcan_OnFill = wateringcan_OnFill

    inst.tool_onfished = tool_onfished
    inst.tool_UpdateRodContainer = tool_UpdateRodContainer -- 钓竿容器格数/界面刷新（按吞噬情况 0/1/2 格）

    inst.tool_OarUseModifier = OarUseModifier

    inst.tool_ocean_fishcaught = tool_ocean_fishcaught
    
	inst.tool_ocean_OnTackleChanged = tool_ocean_OnTackleChanged
	inst.tool_ocean_OnStartedFishing = tool_ocean_OnStartedFishing
	inst.tool_ocean_OnDoneFishing = tool_ocean_OnDoneFishing
	inst.tool_ocean_OnHookedSomething = tool_ocean_OnHookedSomething
	inst.tool_ocean_GetTackle = tool_ocean_GetTackle

    inst.Weapon_OnAttack = Weapon_OnAttack
    inst.AddWeapon = AddWeapon
    inst.ClearWeapon = ClearWeapon

	inst.tool_onblink = tool_onblink -- 传送魔杖的相关方法

    inst.tool_createlight = tool_createlight -- 唤星唤月的相关方法
    inst.tool_destroystructure = tool_destroystructure -- 拆解魔杖的相关方法
    inst.tool_teleport = tool_teleport -- 传送魔杖的相关方法（功能同官方 telestaff）

    -- 刺耳三叉戟的相关方法
    inst.tool_do_water_explosion_effect = tool_do_water_explosion_effect
    inst.tool_create_water_explosion = tool_create_water_explosion
    
    local frame = math.random(inst.AnimState:GetCurrentAnimationNumFrames()) - 1
    inst.AnimState:SetFrame(frame)
    inst.scythefx = SpawnPrefab("voidcloth_scythe_fx")
    inst.scythefx.AnimState:SetFrame(frame)
    -- SetScytheFxOwner(inst, nil)

    
	inst.lunarswordfx1 = SpawnPrefab("sword_lunarplant_blade_fx")
	inst.lunarswordfx2 = SpawnPrefab("sword_lunarplant_blade_fx")
	inst.lunarswordfx2.AnimState:PlayAnimation("swap_loop2", true)
	inst.lunarswordfx1.AnimState:SetFrame(frame)
	inst.lunarswordfx2.AnimState:SetFrame(frame)
	-- SetLunarSwordFxOwner(inst, nil)

    inst.battleaxefx = SpawnPrefab("shadow_battleaxe_fx")
    inst.battleaxefx.AnimState:SetFrame(frame)
    -- inst:SetBattleAxeFxOwner(nil)

    MakeHauntableLaunch(inst)

    -- 旋转的风扇的方法
    inst._onlocomote = function(owner)
        if owner.components.locomotor.wantstomoveforward then
            inst._wheel:SetSpinning(true)
        else
            inst._wheel:SetSpinning(false)
        end
    end
    inst:DoTaskInTime(0.1, function() -- 过0.1秒再执行，这时候OnLoad已经执行完了
        inst.is_loaded = true
        -- 这几个都是因为不提前加就会导致切换报错，所以需要先加上
		if inst.components.blinkstaff and inst.tool_type ~= "orangestaff" then -- 去掉传送魔杖的组件
			inst:RemoveComponent("blinkstaff")
		end
		if inst.components.fishingrod and inst.tool_type ~= "fishingrod" then -- 去掉钓鱼的组件
            inst:RemoveComponent("fishingrod")
		end
		if inst.components.oceanfishingrod and inst.tool_type ~= "fishingrod" then -- 去掉海钓的组件（已合并进吞噬者钓竿）
            inst:RemoveComponent("oceanfishingrod")
		end
        if not inst.is_create and inst.components.devourerhand then
    		inst.components.devourerhand:Upgrade() --创建的时候，需要初始化数据
            inst.is_create = true -- 标记为已初始化完成
        end
    end)

    -- 监听耐久度变化
    inst:ListenForEvent("percentusedchange", onpercentused)
    return inst
end

return Prefab(prefab_name, fn)