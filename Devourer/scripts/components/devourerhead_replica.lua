-- 初始化组件
local containers = require("containers")
-- local devourer_body_upgrade = TUNING.DEVOURER_BODY_UPGRADE
local devourer_configs = require('devourer_configs')
local devourer_utils = require('devourer_utils')

local function OnUpgradeEffects(inst)
	local devourerhead = inst.replica.devourerhead
    local json_data = devourerhead._net_devourer_effects:value()
    if json_data and json_data ~= "" then
        local sync_data = json.decode(json_data) or {}
        for prefab, effect in pairs(sync_data) do
            if devourerhead.upgrade_effects[prefab] then
                devourerhead.upgrade_effects[prefab].enab = effect.e
                if effect.c then
                    devourerhead.upgrade_effects[prefab].cur = effect.c
                end
            end
            devourer_utils.debug_print("[客户端] OnUpgradeEffects:", prefab,",enab:", effect.enab or "nil",",cur:", effect.cur or "nil",",dev.cur:", devourerhead.upgrade_effects[prefab].cur or "nil")
        end
        -- for prefab, effect in pairs(devourerhead.upgrade_effects) do
        --     effect.enab = json_data[prefab] and json_data[prefab].enab or false
        --     if json_data[prefab] and json_data[prefab].cur then
        --         effect.cur = json_data[prefab] and json_data[prefab].cur
        --     end
        -- end
        devourer_utils.debug_print("[客户端] 升级数据已同步")
    end
end

local DevourerHead = Class(function(self, inst, data)
    self.inst = inst
	self.packlv = Vector3(1, 1, 1)
    self.upgrade_effects = devourer_utils.deepcopy(devourer_configs.hand_devour_items)
    self._net_devourer_effects = net_string(inst.GUID, "devourerhead.upgrade_effects", "devourerhand_effects_dirty")

	if not TheWorld.ismastersim then
        inst:ListenForEvent("devourerhand_effects_dirty", function() OnUpgradeEffects(inst) end)
    end
end, nil, {})

function DevourerHead:_SyncUpgradeEffects(sync_data)
    if not sync_data or type(sync_data) ~= "table" then return end
    local string_data = json.encode(sync_data) -- 把table转成字符串，用于数据同步
    -- -- 直接修改仅本人客户端有用，但是其他玩家看不到，所以需要NetVar同步,直接改是1对1，NetVar是1对多（自己+其他玩家的客户端）
	local devourerhead = self.inst.replica.devourerhead
    for prefab, effect in pairs(sync_data) do
        if devourerhead.upgrade_effects[prefab] then
            devourerhead.upgrade_effects[prefab].enab = effect.e
            if effect.c then
                devourerhead.upgrade_effects[prefab].cur = effect.c
            end
        end
        devourer_utils.debug_print("[客户端] _SyncUpgradeEffects:", prefab,",enab:", effect.enab or "nil",",cur:", effect.cur or "nil",",dev.cur:", devourerhead.upgrade_effects[prefab].cur or "nil")
    end
    devourerhead._net_devourer_effects:set(string_data)
end

function DevourerHead:CheckEnable(prefab)
    return self and self.upgrade_effects and self.upgrade_effects[prefab] and self.upgrade_effects[prefab].enab or false
end

function DevourerHead:CanDevourer(item)
    -- if TheWorld.ismastersim then -- 这里去掉校验，因为客户端校验成功，服务端校验失败，只能说明数据同步有问题，而不是校验有问题
    --     return self.inst.components.devourerhead:CanDevourer(item)
    -- end
    -- 初始日志：记录检查开始和传入的物品信息
    devourer_utils.debug_print("[Replica Check] 开始检查物品是否可吞噬")
    devourer_utils.debug_print(string.format("  传入物品: %s", tostring(item and item.prefab or "nil")))

    -- 检查物品和升级效果表是否存在
    local upgrade_effects = self.inst.replica.devourerhead.upgrade_effects
    if item and item.prefab and upgrade_effects and upgrade_effects[item.prefab] and upgrade_effects[item.prefab].show then
        local tempcheck = upgrade_effects[item.prefab]
        devourer_utils.debug_print(string.format(" [Replica Check] %s: max=%s, current=%s, enab=%s, show=%s", item.prefab,
            tostring(tempcheck.max),
            tostring(tempcheck.cur),
            tostring(tempcheck.enab),
            tostring(tempcheck.show)))

        if tempcheck.max ~= nil then
            -- 有数量限制的升级材料检查
            local result = tempcheck.max > tempcheck.cur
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
    elseif not self.upgrade_effects then
        devourer_utils.debug_print("[Replica Check] 检查失败: upgrade_effects表为nil")
    elseif not self.upgrade_effects[item.prefab] then
        devourer_utils.debug_print(string.format("[Replica Check] 检查失败: 物品%s不在升级效果表中", item.prefab))
    elseif not self.upgrade_effects[item.prefab].show then
        devourer_utils.debug_print(string.format("[Replica Check] 检查失败: 物品%s的Show字段为false", item.prefab))
    end

    return false
end

return DevourerHead