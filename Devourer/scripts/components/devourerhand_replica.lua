-- 初始化组件
local containers = require("containers")
-- local devourer_body_upgrade = TUNING.DEVOURER_BODY_UPGRADE
local devourer_configs = require('devourer_configs')
local devourer_utils = require('devourer_utils')

-- 把一条效果同步数据合并进本地的 upgrade_effects 表
-- （主机回写和客户端 dirty 事件共用，避免两处逻辑不一致）
local function ApplyEffectsSync(devourerhand, sync_data)
    local applied = 0
    for prefab, effect in pairs(sync_data) do
        local dev = devourerhand.upgrade_effects[prefab]
        if dev then
            dev.enab = effect.e == true
            if effect.c ~= nil then
                dev.cur = effect.c
            end
            applied = applied + 1
        end
        devourer_utils.debug_print("[DevourerHand] 同步效果:", prefab,
            ",enab:", tostring(effect.e),
            ",cur:", tostring(effect.c),
            ",dev.enab:", dev and tostring(dev.enab) or "无此条目")
    end
    return applied
end

local function OnUpgradeEffects(inst)
	local devourerhand = inst.replica.devourerhand
    local json_data = devourerhand._net_devourerhand_effects:value()
    if json_data and json_data ~= "" then
        local sync_data = json.decode(json_data) or {}
        local applied = ApplyEffectsSync(devourerhand, sync_data)
        devourer_utils.debug_print("[DevourerHand] 升级数据已同步，应用条数:", applied)
        -- 通知面板刷新（吞噬列表 / 已有效果页）
        inst:PushEvent("devourerhand_data_updated")
    end
end

local function OnUpgradeControls(inst)
    local devourerhand = inst.replica.devourerhand
    local json_data = devourerhand._net_devourerhand_controls:value()
    if json_data and json_data ~= "" then
        local sync_data = json.decode(json_data) or {}
        local copied = {}
        for key, value in pairs(sync_data) do
            copied[key] = tonumber(value) or 0
        end
        devourerhand.control_switch = copied
        devourer_utils.debug_print("[DevourerHand] 控制数据已全量同步到客户端")
        inst:PushEvent("devourerhand_data_updated")
    end
end

local DevourerHand = Class(function(self, inst, data)
    self.inst = inst
	self.packlv = Vector3(1, 1, 1)
    self.upgrade_effects = devourer_utils.deepcopy(devourer_configs.hand_devour_items)
    
    -- 初始化配置数据（写死，无需外部传入）
    local config_control_data = STRINGS.DEVOURER_ALL_CONTROLS.HAND or {}
    -- 存储当前值（基于default初始化）
    self.control_switch = {}
    for key, cfg in pairs(config_control_data) do
        if key ~= "DebugLog" then
            self.control_switch[key] = cfg.default
        end
    end

    self._net_devourerhand_effects = net_string(inst.GUID, "devourerhand.upgrade_effects", "devourerhand_effects_dirty")
    self._net_devourerhand_controls = net_string(inst.GUID, "devourerhand.controls", "devourerhand_controls_dirty")

	if not TheWorld.ismastersim then
        inst:ListenForEvent("devourerhand_effects_dirty", function() OnUpgradeEffects(inst) end)
        inst:ListenForEvent("devourerhand_controls_dirty", function() OnUpgradeControls(inst) end)
    end
end, nil, {})

function DevourerHand:_SyncUpgradeEffects(sync_data)
    if not sync_data or type(sync_data) ~= "table" then return end
    local string_data = json.encode(sync_data) -- 把table转成字符串，用于数据同步
    -- -- 直接修改仅本人客户端有用，但是其他玩家看不到，所以需要NetVar同步,直接改是1对1，NetVar是1对多（自己+其他玩家的客户端）
	local devourerhand = self.inst.replica.devourerhand
    local applied = ApplyEffectsSync(devourerhand, sync_data)
    devourer_utils.debug_print("[主机] _SyncUpgradeEffects 应用条数:", applied)
    -- 主机不会收到自己的 dirty 事件，这里直接通知面板刷新
    self.inst:PushEvent("devourerhand_data_updated")
    devourerhand._net_devourerhand_effects:set(string_data)
end

function DevourerHand:_SyncControls(sync_data)
    if not sync_data or type(sync_data) ~= "table" then return end
    local string_data = json.encode(sync_data) -- 把table转成字符串，用于数据同步
    -- -- 直接修改仅本人客户端有用，但是其他玩家看不到，所以需要NetVar同步,直接改是1对1，NetVar是1对多（自己+其他玩家的客户端）
	local devourerhand = self.inst.replica.devourerhand
    -- 主机不会收到自己的 dirty 事件：像背包 _SyncControls 那样把本次开关值直接写给主机自己的 replica，
    -- 否则主机重开面板读到的还是构造时的默认值（面板显示和服务端实际不一致）
    local copied = {}
    for key, value in pairs(sync_data) do
        copied[key] = tonumber(value) or 0
    end
    devourerhand.control_switch = copied
    if copied.DebugLog ~= nil then
        TUNING.DEVOURER_HAND_DEBUG = (copied.DebugLog == 2)
    end
    self.inst:PushEvent("devourerhand_data_updated")
    devourerhand._net_devourerhand_controls:set(string_data)
end

function DevourerHand:CheckEnable(prefab)
    return self and self.upgrade_effects and self.upgrade_effects[prefab] and self.upgrade_effects[prefab].enab or false
end

function DevourerHand:CanDevourer(item)
    -- 主机端直接问服务端组件：UI 判定和服务端真实状态永远一致（和背包 Check 的做法一致）
    if TheWorld.ismastersim then
        local comp = self.inst.components.devourerhand
        return comp ~= nil and comp:CanDevourer(item) or false
    end
    -- 初始日志：记录检查开始和传入的物品信息
    devourer_utils.debug_print("[Replica Check] 开始检查物品是否可吞噬")
    devourer_utils.debug_print(string.format("  传入物品: %s", tostring(item and item.prefab or "nil")))

    -- 检查物品和升级效果表是否存在
    local upgrade_effects = self.inst.replica.devourerhand.upgrade_effects
    local tempcheck = item and item.prefab and upgrade_effects and upgrade_effects[item.prefab]
    if tempcheck and tempcheck.show then
        devourer_utils.debug_print(string.format(" [Replica Check] %s: max=%s, current=%s, enab=%s, show=%s", item.prefab,
            tostring(tempcheck.max),
            tostring(tempcheck.cur),
            tostring(tempcheck.enab),
            tostring(tempcheck.show)))

        if tempcheck.max ~= nil then
            -- 有数量限制的升级材料检查
            local result = tempcheck.max > (tempcheck.cur or 0)
            devourer_utils.debug_print(string.format("[Replica Check] 检查结果: max:%s , current:%s" ,tempcheck.max ,tempcheck.cur))
            return result
        else
            -- 无数量限制的检查
            devourer_utils.debug_print("  处理无数量限制的材料...")
            local result = tempcheck.enab ~= true
            devourer_utils.debug_print(string.format("[Replica Check] 检查结果: enab:%s" ,tostring(tempcheck.enab)))
            return result
        end
    end

    -- 默认情况日志
    if not item then
        devourer_utils.debug_print("[Replica Check] 检查失败: 物品对象为nil")
    elseif not item.prefab then
        devourer_utils.debug_print("[Replica Check] 检查失败: 物品prefab为nil")
    elseif not upgrade_effects then
        devourer_utils.debug_print("[Replica Check] 检查失败: upgrade_effects表为nil")
    elseif not upgrade_effects[item.prefab] then
        devourer_utils.debug_print(string.format("[Replica Check] 检查失败: 物品%s不在升级效果表中", item.prefab))
    elseif not upgrade_effects[item.prefab].show then
        devourer_utils.debug_print(string.format("[Replica Check] 检查失败: 物品%s的Show字段为false", item.prefab))
    end

    return false
end

return DevourerHand
