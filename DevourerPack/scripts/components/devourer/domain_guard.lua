-- ============================================
-- 炮塔领域的"不生成"清理：企鹅冰面 + 迷你冰川 + 食人花/眼球草
-- 官方没有按坐标豁免的缝：
--   冰面 penguin_ice 是企鹅营地标记(penguinspawner.lua:281 建立营地时生成)，
--   迷你冰川 rock_ice 在营地周围按"落点 1.2 格内无实体"生成(penguinspawner.lua:301-307)，
-- 所以只能在生成后按领域坐标清掉。
-- ============================================
local DomainGuard = {}

local ICE_MUST_TAGS = { "slipperyfeettarget" }
local ROCK_MUST_TAGS = { "MINE_workable" }
local NOTAGS = { "INLIMBO" }

-- 冰面不删实体：企鹅群把它当营地标记，营地记录里一直引用着它(penguinspawner.lua:402、439)，
-- 直接 Remove 会留下悬空引用。改成 RemoveFromScene(官方"移出世界但保留实体"的写法)：
-- 进 INLIMBO 后 FindEntities 查不到它，官方部署判定就不会再被它挡住(map.lua:270)，
-- 滑冰判定也失效(slipperyfeet 只查 FindEntities)，实体本身还有效，换季清理时照常 QueueRemove。
function DomainGuard.DisablePenguinIce(inst)
    if inst == nil or not inst:IsValid() or inst.prefab ~= "penguin_ice" then
        return
    end
    inst:RemoveFromScene()
end

-- 迷你冰川是独立的可挖冰石，没有别处引用，直接删
function DomainGuard.RemoveIceRock(inst)
    if inst ~= nil and inst:IsValid() and inst.prefab == "rock_ice" then
        inst:Remove()
    end
end

-- 食人花(lure_guard，食人花种子)：领域内不保留食人花与眼球草。
-- 拔食人花前先把它手下的眼球草一起清掉(领域外的也清)：直接 Remove 不会走官方 OnDeath，
-- 留着会变成没主的眼球草继续待在原地。
function DomainGuard.RemoveLure(inst)
    if inst == nil or not inst:IsValid() or inst.prefab ~= "lureplant" then
        return
    end
    local spawner = inst.components.minionspawner
    if spawner ~= nil then
        spawner.shouldspawn = false
        local minions = {}
        for _, m in pairs(spawner.minions or {}) do
            table.insert(minions, m)
        end
        for _, m in ipairs(minions) do
            if m:IsValid() then
                m:Remove()
            end
        end
    end
    inst:Remove()
end

local LURE_MUST_TAGS = { "lureplant" }
local EYEPLANT_MUST_TAGS = { "eyeplant" }

-- 部署/读档/吞噬后清一遍领域内已有的食人花与眼球草
function DomainGuard.ClearLureInDomain(inst)
    local data = inst ~= nil and inst.components ~= nil and inst.components.devourer_turret_data or nil
    if data == nil or not data.lure_guard then
        return
    end
    local x, y, z = inst.Transform:GetWorldPosition()
    local radius = data:GetDomainRadius()
    -- 先拔食人花(会顺手清掉它手下的眼球草)，再清剩下的野眼球草
    for _, v in ipairs(TheSim:FindEntities(x, y, z, radius, LURE_MUST_TAGS, NOTAGS)) do
        if v.prefab == "lureplant" then
            DomainGuard.RemoveLure(v)
        end
    end
    for _, v in ipairs(TheSim:FindEntities(x, y, z, radius, EYEPLANT_MUST_TAGS, NOTAGS)) do
        if v.prefab == "eyeplant" then
            v:Remove()
        end
    end
end

-- 部署/读档/吞噬后清一遍领域内已有的冰面与冰川
function DomainGuard.ClearIceInDomain(inst)
    local data = inst ~= nil and inst.components ~= nil and inst.components.devourer_turret_data or nil
    if data == nil or (data.ice_lv or 0) <= 0 then
        return
    end
    local x, y, z = inst.Transform:GetWorldPosition()
    local radius = data:GetDomainRadius()
    for _, v in ipairs(TheSim:FindEntities(x, y, z, radius, ICE_MUST_TAGS, NOTAGS)) do
        if v.prefab == "penguin_ice" then
            DomainGuard.DisablePenguinIce(v)
        end
    end
    for _, v in ipairs(TheSim:FindEntities(x, y, z, radius, ROCK_MUST_TAGS, NOTAGS)) do
        if v.prefab == "rock_ice" then
            DomainGuard.RemoveIceRock(v)
        end
    end
end

return DomainGuard
