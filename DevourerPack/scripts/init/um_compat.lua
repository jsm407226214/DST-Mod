-- ============================================
-- 炮塔领域 ×「永不妥协(Uncompromising Mode)」兼容
-- 是否存在 UM 由 utils/mod_compat 探测(看 UM 独有的 snowpile / hound_lightning prefab 是否注册，
-- 不看 mod id)；UM 没装时这些 prefab / component 根本不存在，下面的钩子不会触发。
--
-- 对应关系(用户口径)：
--   避雷针 2 级   → 领域内不生成雷暴的闪电团(hound_lightning)
--   龙鳞火炉      → 领域内不生成雪堆，并免疫暴风雪(减速 + 屏幕风雪)
--   刮地皮头盔    → 领域内无视沙尘暴(等同绿洲湖的效果；沙尘暴是官方天气，不依赖 UM)
-- ============================================
local TurretData = require("components/devourer_turret_data")
local ModCompat = require("utils/mod_compat")

local function IsPointInDomainAt(x, z, field, min_level)
    return TurretData.IsPointInDomain(x, z, field, 0, min_level)
end

local function IsInDomainAt(ent, field, min_level)
    if ent == nil or not ent:IsValid() or ent.Transform == nil then
        return false
    end
    local x, _, z = ent.Transform:GetWorldPosition()
    return IsPointInDomainAt(x, z, field, min_level)
end

-- ===== 雷暴闪电团(避雷 2 级)：UM 的雷暴有 1/3 概率直接 SpawnPrefab("hound_lightning")，
-- 不走 ms_sendlightningstrike，所以官方 lightningblocker 拦不到，只能在生成后按领域删掉。
-- hound_lightning 的闪电在 1~1.5 秒后才落(DoTaskInTime)，下一帧删掉就完全不会劈下来。
-- 只处理雷暴(无 owner)与龙卷风(owner=um_tornado)的闪电，闪电羊 Boss 的攻击保持原样。
AddPrefabPostInit("hound_lightning", function(inst)
    if not TheWorld.ismastersim or not ModCompat.HasUncompromising() then
        return
    end
    inst:DoTaskInTime(0, function()
        if not inst:IsValid() then
            return
        end
        local owner = inst.owner
        if owner ~= nil and owner:IsValid() and owner.prefab ~= "um_tornado" then
            return
        end
        if IsInDomainAt(inst, "rod_lv", 2) then
            inst:Remove()
        end
    end)
end)

-- ===== 雪堆(龙鳞火炉)：UM 在雪暴期间按玩家/建筑随机生成 snowpile。
-- 生成源在 UM 的 snowstormwatcher 里(文件内 local 函数)，没有生成前接缝，
-- 所以在 prefab 构造后下一帧按领域坐标清掉(此时位置已经设好，闪电/雪堆都还没生效)。
AddPrefabPostInit("snowpile", function(inst)
    if not TheWorld.ismastersim or not ModCompat.HasUncompromising() then
        return
    end
    inst:DoTaskInTime(0, function()
        if inst:IsValid() and IsInDomainAt(inst, "has_heat", 1) then
            inst:Remove()
        end
    end)
end)

-- ===== 暴风雪(龙鳞火炉)：UM 的雪暴效果都收在 snowstormwatcher 里——
-- 减速走 locomotor 的 "snowstorm" 外部倍率，屏幕风雪走 player_classified.snowover 网络位。
-- 包一层 UpdateSnowstormWalkSpeed：原逻辑跑完后，如果玩家在升温领域内，撤掉减速并关掉风雪覆盖。
-- 领域判定只是几台炮塔的距离计算，跟着 UM 原本的更新频率走，没有额外每帧轮询。
AddComponentPostInit("snowstormwatcher", function(self)
    if not TheWorld.ismastersim or not ModCompat.HasUncompromising() then
        return
    end
    local _UpdateSnowstormWalkSpeed = self.UpdateSnowstormWalkSpeed
    self.UpdateSnowstormWalkSpeed = function(s, ...)
        _UpdateSnowstormWalkSpeed(s, ...)
        local inst = s.inst
        if inst == nil or not inst:IsValid() then
            return
        end
        if not IsInDomainAt(inst, "has_heat", 1) then
            return
        end
        if inst.components.locomotor ~= nil then
            inst.components.locomotor:RemoveExternalSpeedMultiplier(inst, "snowstorm")
        end
        if inst.player_classified ~= nil and inst.player_classified.snowover ~= nil then
            inst.player_classified.snowover:set(false)
        end
    end
end)

-- ===== 海象的捕兽夹(风之力陷阱免疫)
-- UM 让海象朝玩家吐 um_bear_trap_projectile，落点生成 um_bear_trap 并立刻强制做一次 mine 检测。
-- 官方 mine 的 notraptrigger 排除在这条强制路径上不一定生效(实测会被夹住)，这里直接兜底：
-- 目标带 notraptrigger 时拒绝 Explode。风之力开关关闭时玩家没有这个标签，照常踩陷阱。
local function GuardBearTrap(inst)
    if not TheWorld.ismastersim or not ModCompat.HasUncompromising() then
        return
    end
    local mine = inst.components.mine
    if mine == nil or mine.Explode == nil then
        return
    end
    local _Explode = mine.Explode
    mine.Explode = function(s, target)
        if target ~= nil and target:IsValid() and target:HasTag("notraptrigger") then
            return
        end
        return _Explode(s, target)
    end
end
AddPrefabPostInit("um_bear_trap", GuardBearTrap)
AddPrefabPostInit("um_bear_trap_old", GuardBearTrap)

-- ===== 沙尘暴(刮地皮头盔)：官方沙尘暴强度由沙暴组件统一算，
-- 减速和客户端沙尘覆盖都吃这个数值(stormwatcher 再同步到 player_classified.stormlevel)。
-- 领域内直接返回 0，等于绿洲湖那套"强度清零"的效果。
AddComponentPostInit("sandstorms", function(self)
    if not TheWorld.ismastersim then
        return
    end
    local _GetSandstormLevel = self.GetSandstormLevel
    self.GetSandstormLevel = function(s, ent)
        if ent ~= nil and ent:IsValid() and IsInDomainAt(ent, "quake_lv", 1) then
            return 0
        end
        return _GetSandstormLevel(s, ent)
    end
end)
