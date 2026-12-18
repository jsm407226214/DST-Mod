-- ============================================
-- 炮塔领域 ×「能力勋章(Functional Medal)」兼容：时空塌陷
-- 吞噬本源之树(medal_origin_tree)后，领域内免疫时空吞噬者的时空塌陷。
--
-- 这里不 require 对方任何 Lua 模块：medal_* 的组件 / prefab 只有装了能力勋章才存在，
-- 没装时下面的钩子永远不触发，既不会报错也不会绑死依赖。
--
-- 对方有三条起坑通路(都绕过彼此)：
--   1. 本体每天一次的全员塌陷 → medal_sinkholespawner:StartSinkholes → DoTargetWarning / DoTargetAttack
--   2. 强制召回 / 跨服塌陷     → medal_fns/medal_sinkholes_fn.SpawnSinkhole → SpawnPrefab("medal_sinkhole")
--   3. 轮回(玩家自己的复活机制) → medal_hook.lua 里 SpawnPrefab("medal_sinkhole") + no_destructive
-- 2/3 都在 SetPosition 之后立刻 PushEvent("startcollapse")，而 prefab 的 onstartcollapse 会
-- **同一个 tick 内同步**拆掉 3.5 格内的建筑(medal_sinkhole.lua:213 的 donextcollapse)，
-- 所以不能"生成后下一帧再删"，必须在 startcollapse 事件之前拦。
-- 3 是玩家的复活表现(no_destructive)，不属于攻击，跳过。
-- ============================================
local TurretData = require("components/devourer_turret_data")

-- 和蚁狮陷坑同一个口径(domain_protection.lua 的 SINKHOLE_BLOCK_PADDING)
local ORIGINTREE_PADDING = 2

local function IsPointProtected(x, z)
    return TurretData.IsPointInDomain(x, z, "has_origintree", ORIGINTREE_PADDING)
end

-- ===== 通路 1：本体塌陷的"锁定 / 警告 / 攻击"三段 =====
-- 官方节奏是 12 次警告(每次震屏 + 尘土特效 + 台词) → 2~5 次开坑。
-- 只拦 SpawnSinkhole 的话警告照旧震屏，玩家还是会觉得"被塌陷盯上了，只是没掉下去"，
-- 所以像本源之树那样在"警告"和"出列"两个出口拦：进领域后剩余警告立刻作废，目标随后被移出名单。
local function IsTargetInDomain(targetinfo)
    if targetinfo == nil then
        return false
    end
    local pos = targetinfo.pos
    if pos == nil then
        local player = targetinfo.player
        if player ~= nil and player:IsValid() then
            pos = player:GetPosition()
        end
    end
    if pos == nil then
        return false
    end
    return IsPointProtected(pos.x, pos.z)
end

AddComponentPostInit("medal_sinkholespawner", function(self)
    if not TheWorld.ismastersim then
        return
    end

    local old_Warning = self.DoTargetWarning
    if old_Warning ~= nil then
        self.DoTargetWarning = function(s, targetinfo, ...)
            if IsTargetInDomain(targetinfo) then
                -- 清空剩余警告并跳过震屏，直接排一次攻击；攻击也会被下面拦掉 →
                -- attacks 归零 → OnUpdate 里 table.remove，这一波彻底出列
                targetinfo.warnings = nil
                targetinfo.next_warning = nil
                targetinfo.next_attack = 0
                return
            end
            return old_Warning(s, targetinfo, ...)
        end
    end

    local old_Attack = self.DoTargetAttack
    if old_Attack ~= nil then
        self.DoTargetAttack = function(s, targetinfo, ...)
            if IsTargetInDomain(targetinfo) then
                targetinfo.attacks = 0
                targetinfo.next_attack = nil
                return
            end
            return old_Attack(s, targetinfo, ...)
        end
    end
end)

-- ===== 通路 2 / 3：所有 medal_sinkhole 的 startcollapse =====
-- 位置在 PushEvent 之前已经 SetPosition 过，这里拿到的坐标是准的，且早于任何破坏。
AddPrefabPostInit("medal_sinkhole", function(inst)
    if not TheWorld.ismastersim then
        return
    end
    local old_PushEvent = inst.PushEvent
    inst.PushEvent = function(self, event, data, ...)
        if event == "startcollapse" and not self.no_destructive and self.Transform ~= nil then
            local x, _, z = self.Transform:GetWorldPosition()
            if IsPointProtected(x, z) then
                -- 不触发塌陷，坑本体的表现也一并清掉(下一 tick 删，避免在事件里拆自己)
                self:DoTaskInTime(0, function()
                    if self:IsValid() then
                        self:Remove()
                    end
                end)
                return
            end
        end
        return old_PushEvent(self, event, data, ...)
    end
end)
