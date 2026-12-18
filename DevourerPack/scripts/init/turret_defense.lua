-- ============================================
-- 守家：记录"正在拆玩家建筑"的非玩家生物
-- 炮塔会把这些人当额外目标(见 devourer_turret.lua 的 IsExtraTarget)。
-- 覆盖两条官方路径：
--   1) workable:WorkedBy / Destroy —— 巨鹿、熊獾等大型生物拆结构走这里；
--   2) combat:GetAttacked —— 直接攻击墙(墙只有 wall 标签、没有 structure 标签)走这里。
-- 只对 structure/wall 生效，且只标记 monster/hostile 的非玩家攻击者；玩家自己拆/敲建筑不受影响。
-- 标记只存在内存里，10 秒内没有再次拆家就自然过期。
-- ============================================
local function MarkStructureAttacker(attacker)
    if attacker == nil or not attacker:IsValid() or attacker:HasTag("player") then
        return
    end
    if not (attacker:HasTag("monster") or attacker:HasTag("hostile")) then
        return
    end
    attacker._dp_structure_attacker = GetTime()
end

local function IsPlayerStructure(inst)
    return inst ~= nil and (inst:HasTag("structure") or inst:HasTag("wall"))
end

AddComponentPostInit("workable", function(self)
    if not TheWorld.ismastersim or not IsPlayerStructure(self.inst) then
        return
    end
    local _WorkedBy = self.WorkedBy
    if _WorkedBy ~= nil then
        self.WorkedBy = function(s, worker, ...)
            MarkStructureAttacker(worker)
            return _WorkedBy(s, worker, ...)
        end
    end
    local _Destroy = self.Destroy
    if _Destroy ~= nil then
        self.Destroy = function(s, worker, ...)
            MarkStructureAttacker(worker)
            return _Destroy(s, worker, ...)
        end
    end
end)

AddComponentPostInit("combat", function(self)
    if not TheWorld.ismastersim or not IsPlayerStructure(self.inst) then
        return
    end
    local _GetAttacked = self.GetAttacked
    if _GetAttacked ~= nil then
        self.GetAttacked = function(s, attacker, ...)
            MarkStructureAttacker(attacker)
            return _GetAttacked(s, attacker, ...)
        end
    end
end)
