-- 其它相关补丁

local add_utils = require("utils/add_utils")

-- 兼容冰岛：雪浪的 NOBLOCK 占位实体不应阻止乌鸦商队栖息树放置。
AddPrefabPostInit("npc_item_tree_trade_station_kit", function(inst)
    if inst._devourer_crow_trade_tree_patched or inst._custom_candeploy_fn == nil then
        return
    end

    local original_candeploy = inst._custom_candeploy_fn
    local ignore_tags = {
        "player", "INLIMBO", "NOCLICK", "fx", "FX", "NOBLOCK",
        "animal", "smallcreature", "flight", "character", "insect",
        "companion", "invisible", "chester", "hutch",
    }

    inst._devourer_crow_trade_tree_patched = true
    inst._custom_candeploy_fn = function(item, pt, mouseover, deployer, rot)
        local result, reason = original_candeploy(item, pt, mouseover, deployer, rot)
        if result then
            return result, reason
        end

        -- 只在原判定失败时重试，其他实体仍按原有 7 格规则阻挡。
        local retry = TheWorld.Map:IsDeployPointClear(pt, item, 7, nil, nil, nil, ignore_tags)
        return retry, reason
    end
end)
-- 兼容冰岛：雪浪的 NOBLOCK 占位实体不应阻止发条守卫站的放置。
AddPrefabPostInit("npc_item_clockwork_guard_station_kit", function(inst)
    if inst._devourer_clockwork_guard_patched or inst._custom_candeploy_fn == nil then
        return
    end

    local original_candeploy = inst._custom_candeploy_fn
    local ignore_tags = {"player","INLIMBO","FX","animal","smallcreature","flight","character","smallcreature","insect","companion","invisible","chester","hutch","NOBLOCK"}

    inst._devourer_clockwork_guard_patched = true
    inst._custom_candeploy_fn = function(item, pt, mouseover, deployer, rot)
        local result, reason = original_candeploy(item, pt, mouseover, deployer, rot)
        if result then
            return result, reason
        end

        -- 只在原判定失败时重试，其他实体仍按原有 2 格规则阻挡。
        local retry = TheWorld.Map:IsDeployPointClear(pt, item, 2, nil, nil, nil, ignore_tags)
        return retry, reason
    end
end)

-- 劫持官方的新鲜度系统，吞噬者背包如果吞噬了蛤蟆皮，则可以特殊腐烂效果(毒菌蟾蜍&其它)
AddComponentPostInit("perishable", function(self)
    local original_ReducePercent = self.ReducePercent
    
    function self:ReducePercent(amount)
        local devourer_pack = self.inst.components.inventoryitem and self.inst.components.inventoryitem.owner
        
        add_utils.debug_print("Perishable ReducePercent called for", self.inst.prefab, "with owner", devourer_pack and devourer_pack.prefab or "nil")
        -- 直接检查 owner 是否是 devourer_pack
        -- 无论背包被背着还是放地上，这个判断都成立
        if devourer_pack and devourer_pack.prefab == "devourer_pack" then
            add_utils.debug_print("Owner is devourer_pack, checking for spore immunity. Devourer pack has tag dp_spore_immunity:"
            , devourer_pack and devourer_pack:HasTag("dp_spore_immunity"))
            local should_ignore = devourer_pack and devourer_pack:HasTag("dp_spore_immunity")
            if should_ignore then
                return  -- 免疫
            end
        end
        
        return original_ReducePercent(self, amount)
    end
end)

-- 修复格超修上限持久化
-- 背景：修复格(devourer.lua 的 OverRepair)把物品耐久上限(maxcondition/total/maxfuel)按"原上限×repair_rate"线性放大。
-- 但官方这三个组件的 OnSave 只存"当前值"，不存"上限"，且满耐久(current==max)时连当前值都不存；
-- 于是跨世界(上下洞穴)/重启读档后，上限被打回 prefab 默认值，当前值被夹回 100%，玩家的超修成果丢失。
-- 做法：参照"为爽而虐-暗影世界"的 SetComponentSave/SetComponentLoad，给这三个组件挂 OnSave/OnLoad，
-- 把 OverRepair 记在物品上的 _dp_overrepair_max 上限 + _dp_base_max 原上限 写进组件存档，
-- 读档时先恢复上限(和原上限基准)再灌当前值。只处理被修复格打过标记的物品，未标记物品行为与官方完全一致。
-- 注意：dp_overrepair_base(原上限)必须存；没有它的话读档后只能拿放大后的上限当基准 → 线性增长会变反复利。
local function hook_overrepair_persist(component_name, max_field)
    AddComponentPostInit(component_name, function(self)
        -- 存档：上限 + 原上限 + 当前百分比一起写进组件 data。
        -- 必须一并存百分比：满耐久(current==max)时官方 OnSave 不存当前值，读档后当前值会
        -- 停在 prefab 默认值(max 较小)，只恢复上限会显示成缺耐久，故用百分比精确还原。
        local original_OnSave = self.OnSave
        self.OnSave = function(self)
            local data = original_OnSave and original_OnSave(self) or {}
            local item = self.inst
            local marks = item and item._dp_overrepair_max
            if marks and marks[component_name] then
                data.dp_overrepair_max = marks[component_name]
                local bases = item._dp_base_max
                data.dp_overrepair_base = bases and bases[component_name] or nil
                data.dp_overrepair_cur = self:GetPercent()
            end
            return data
        end

        -- 读档：先恢复上限，跑完官方 OnLoad 后再用百分比还原当前值。
        -- 顺序很重要：armor 的 SetCondition 会把当前值夹到 maxcondition，上限必须先就位。
        local original_OnLoad = self.OnLoad
        self.OnLoad = function(self, data, ...)
            if data and data.dp_overrepair_max and data.dp_overrepair_max > 0 then
                local item = self.inst
                -- 此时 self[max_field] 还是 prefab 默认值(=原上限)：旧存档没有 dp_overrepair_base 时
                -- 拿它兜底，绝不能把放大后的上限当原上限(否则线性增长变成复利)。
                local base = data.dp_overrepair_base
                if not base or base <= 0 then
                    base = self[max_field]
                end
                self[max_field] = data.dp_overrepair_max
                item._dp_base_max = item._dp_base_max or {}
                item._dp_base_max[component_name] = base
                item._dp_overrepair_max = item._dp_overrepair_max or {}
                item._dp_overrepair_max[component_name] = data.dp_overrepair_max
            end
            if original_OnLoad then
                original_OnLoad(self, data, ...)
            end
            if data and data.dp_overrepair_cur ~= nil then
                self:SetPercent(data.dp_overrepair_cur)
            end
        end
    end)
end

hook_overrepair_persist("armor", "maxcondition")
hook_overrepair_persist("finiteuses", "total")
hook_overrepair_persist("fueled", "maxfuel")



-- 睡觉逻辑
local function SetSleeperSleepState(inst)
    if inst.components.grue ~= nil then
        inst.components.grue:AddImmunity("sleeping")
    end
    if inst.components.talker ~= nil then
        inst.components.talker:IgnoreAll("sleeping")
    end
    if inst.components.firebug ~= nil then
        inst.components.firebug:Disable()
    end
    if inst.components.playercontroller ~= nil then
        inst.components.playercontroller:EnableMapControls(false)
        inst.components.playercontroller:Enable(false)
    end
    inst:OnSleepIn()
    inst.components.inventory:Hide()
    inst:PushEvent("ms_closepopups")
    inst:ShowActions(false)
end

local function SetSleeperAwakeState(inst)
    if inst.components.grue ~= nil then
        inst.components.grue:RemoveImmunity("sleeping")
    end
    if inst.components.talker ~= nil then
        inst.components.talker:StopIgnoringAll("sleeping")
    end
    if inst.components.firebug ~= nil then
        inst.components.firebug:Enable()
    end
    if inst.components.playercontroller ~= nil then
        inst.components.playercontroller:EnableMapControls(true)
        inst.components.playercontroller:Enable(true)
    end
    inst:OnWakeUp()
    inst.components.inventory:Show()
    inst:ShowActions(true)
    
    -- 统一在这里取消恢复任务！
    inst:DoTaskInTime(0, function()
        add_utils.StopSleepHeal(inst)
    end)
end

-- 服务端视觉状态
local devourer_pack_bedroll = GLOBAL.State({
    name = "devourer_pack_bedroll",
    tags = { "bedroll", "busy", "nomorph" },

    onenter = function(inst)
        inst.components.locomotor:Stop()
        inst.AnimState:PlayAnimation("action_uniqueitem_pre")
        inst.AnimState:PushAnimation("bedroll", false)
        if inst.components.talker then
             inst.components.talker:Say(STRINGS.DP_DevourerPack.SLEEP.sleep_msg)
        end
        SetSleeperSleepState(inst)
    end,

    timeline = {
        TimeEvent(20 * FRAMES, function(inst)
            inst.SoundEmitter:PlaySound("dontstarve/wilson/use_bedroll")
        end),
    },

    events = {
        EventHandler("firedamage", function(inst)
            if inst.sg:HasStateTag("sleeping") then
                inst.sg.statemem.iswaking = true
                inst.sg:GoToState("wakeup")
            end
        end),
        EventHandler("animqueueover", function(inst)
            if inst.AnimState:AnimDone() then
                if (inst.components.health ~= nil and inst.components.health.takingfiredamage) or
                    (inst.components.burnable ~= nil and inst.components.burnable:IsBurning()) then
                    inst:PushEvent("performaction", { action = inst.bufferedaction })
                    inst:ClearBufferedAction()
                    inst.sg.statemem.iswaking = true
                    inst.sg:GoToState("wakeup")
                else
                    inst.sg:AddStateTag("sleeping")
                    inst.sg:AddStateTag("silentmorph")
                    inst.sg:RemoveStateTag("nomorph")
                    inst.sg:RemoveStateTag("busy")
                    inst.AnimState:PlayAnimation("bedroll_sleep_loop", true)
                end
            end
        end),
    },

    onexit = function(inst)
        add_utils.debug_print("Exiting bedroll state, waking up")
        if inst.sleepingbag ~= nil then
            inst.sleepingbag.components.sleepingbag:DoWakeUp(true)
            inst.sleepingbag = nil
        end
        SetSleeperAwakeState(inst)

        -- 同步背包的睡觉开关状态：被攻击/强制醒来后重置为未睡觉
        local pack = add_utils.GetDevourerPack(inst)
        if pack and pack.components.devourer then
            local devourer = pack.components.devourer
            devourer.control_switch["SleepAnywhere"] = 0
            devourer:_SyncControlsToReplica()
        end

        -- 延迟一帧显示醒来消息，避免被 wakeup 状态的 onenter 清除
        inst:DoTaskInTime(0.3, function()
            if inst.components.talker then
                inst.components.talker:Say(STRINGS.DP_DevourerPack.SLEEP.wakeup_msg)
            end
        end)
    end,
})
AddStategraphState("wilson", devourer_pack_bedroll)

-- 客户端视觉状态
local devourer_pack_bedroll_c = GLOBAL.State({
    name = "devourer_pack_bedroll",
    tags = { "bedroll", "busy" },

    onenter = function(inst)
        inst.components.locomotor:Stop()
        inst.AnimState:PlayAnimation("action_uniqueitem_pre")
        inst.AnimState:PushAnimation("action_uniqueitem_lag", false)
        inst:PerformPreviewBufferedAction()
    end,

    onupdate = function(inst)
        if inst:HasTag("busy") or inst:HasTag("sleeping") then
            if inst.entity:FlattenMovementPrediction() then
                inst.sg:GoToState("idle", "noanim")
            end
        elseif inst.bufferedaction == nil then
            inst.sg:GoToState("idle")
        end
    end,

    ontimeout = function(inst)
        inst:ClearBufferedAction()
        inst.sg:GoToState("idle")
    end,
})
AddStategraphState("wilson_client", devourer_pack_bedroll_c)

-- ============================================================
-- 被攻击自动醒来 + 取消恢复
-- ============================================================

AddStategraphEvent("wilson", EventHandler("attacked", function(inst, data)
    add_utils.debug_print("Player attacked, checking if sleeping. Current state tags:", inst.sg and inst.sg:HasStateTag("sleeping") or "nil")
    if inst.sg:HasStateTag("sleeping") then
        inst.sg.statemem.iswaking = true
        inst.sg:GoToState("wakeup")
    end
end))
-- ============================================================
-- 玩家主动丢弃(Shift+右键 / DROP 动作)不被装备击落保护拦截
-- 怪物、击落类 mod 直接调用 inventory:DropItem 的路径仍然受保护
-- ============================================================
local old_drop_action_fn = ACTIONS.DROP.fn
ACTIONS.DROP.fn = function(act)
    local doer = act and act.doer
    if doer ~= nil then
        local prev = doer._devourer_manual_drop
        doer._devourer_manual_drop = true
        local ret = old_drop_action_fn(act)
        doer._devourer_manual_drop = prev
        return ret
    end
    return old_drop_action_fn(act)
end
