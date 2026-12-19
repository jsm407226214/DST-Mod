-- 吞噬者炮塔：吞噬官方眼球炮塔后得到的黑化炮塔
-- 只属于吞噬者背包(按背包 uid 绑定)，可以部署成固定炮塔，锤子敲 5 下拆回道具；被破坏才进入战损
require "prefabutil"
local easing = require("easing")
local TurretData = require("components/devourer_turret_data")
local DomainGuard = require("components/devourer/domain_guard")
local add_utils = require("utils/add_utils")
local add_configs = require("configs/add_configs")
local ModCompatUtil = require("utils/mod_compat") -- 防烟(smog)只对永不妥协的烟雾有意义

local ASSETS =
{
    Asset("ANIM", "anim/eyeball_turret.zip"),
    Asset("ANIM", "anim/eyeball_turret_object.zip"),
    Asset("ANIM", "anim/eyeball_turret_base.zip"),
    Asset("ANIM", "anim/firefighter_placement.zip"), -- 领域范围环(官方雪球机的那个圈)
    Asset("ANIM", "anim/umbrella_voidcloth.zip"),    -- 展开特效(官方暗影伞的 barrier)
    Asset("ANIM", "anim/shock_fx.zip"),              -- 炮塔身上的常驻黑色电击(官方 shock_fx，压黑复用)
    Asset("MINIMAP_IMAGE", "eyeball_turret"),
}

-- 依赖的官方 prefab(保证加载顺序)
local PREFABS =
{
    "eye_charge",
    "eyeturret_base",
    "lightning_rod_fx",
    "tophat_using_shadow_fx", -- 炮塔身上的黑雾特效(自循环，不依赖挂点)
    "snowball", -- 雪球机模式发射的官方雪球
}

local HAMMER_HITS = 5
local BROKEN_FLY_TIME = 0.6
local MAX_LIGHT_FRAME = 24
-- 炮塔是常驻光源：平时亮度靠这两个数，攻击蓄力只在 IDLE 和峰值之间摆
local IDLE_LIGHT_INTENSITY = 0.6
local PEAK_LIGHT_INTENSITY = 1

-- ==================== 攻击蓄力光 ====================
local function OnUpdateLight(inst, dframes)
    local frame = inst._lightframe:value() + dframes
    if frame >= MAX_LIGHT_FRAME then
        inst._lightframe:set_local(MAX_LIGHT_FRAME)
        inst._lighttask:Cancel()
        inst._lighttask = nil
    else
        inst._lightframe:set_local(frame)
    end

    -- 半径交给领域半径(ApplyDomainFx 里设)，这里只动亮度，两个圈不会打架
    local k = frame <= 20 and frame / 20 or 1 - (frame - 20) / (MAX_LIGHT_FRAME - 20)
    inst.Light:SetIntensity(IDLE_LIGHT_INTENSITY + (PEAK_LIGHT_INTENSITY - IDLE_LIGHT_INTENSITY) * k)

    if TheWorld.ismastersim then
        inst.Light:Enable(true)
    end
end

local function OnLightDirty(inst)
    if inst._lighttask == nil then
        inst._lighttask = inst:DoPeriodicTask(FRAMES, OnUpdateLight, nil, 1)
    end
    OnUpdateLight(inst, 0)
end

local function triggerlight(inst)
    inst._lightframe:set(0)
    OnLightDirty(inst)
end

-- ==================== 索敌(沿用官方眼球炮塔逻辑，射程改成读统一领域半径) ====================
local RETARGET_MUST_TAGS = { "_combat" }
local RETARGET_CANT_TAGS = { "INLIMBO", "player", "eyeturret", "engineering" }

-- 索敌比实际射程宽 3，和官方眼球炮塔一致
local SEARCH_BONUS = 3

local function TurretSearchRange(inst)
    local data = inst.components.devourer_turret_data
    return (data ~= nil and data:GetAttackRange() or TUNING.EYETURRET_RANGE) + SEARCH_BONUS
end

-- 额外主动索敌：
--  1) 永不妥协的老鼠(raidrat)：偷玩家/箱子东西，但不攻击玩家，原本不满足下面的索敌条件；
--  2) 正在拆玩家建筑的生物：由 init/turret_defense.lua 在 workable/combat 路径上打 _dp_structure_attacker 标记。
-- 跟随中的老鼠(笛子驯服的)不算小偷目标；标记 10 秒内有效。
local STRUCTURE_ATTACKER_MEMORY = 10
local function IsExtraTarget(ent)
    local t = ent._dp_structure_attacker
    if t ~= nil and GetTime() - t <= STRUCTURE_ATTACKER_MEMORY then
        return true
    end
    local tags = add_configs.turret_extra_target_tags
    if tags == nil then
        return false
    end
    local follower = ent.components ~= nil and ent.components.follower or nil
    if follower ~= nil and follower.leader ~= nil then
        return false
    end
    for _, tag in ipairs(tags) do
        if ent:HasTag(tag) then
            return true
        end
    end
    return false
end

local function retargetfn(inst)
    local target = inst.components.combat.target
    if target ~= nil and
        target:IsValid() and
        inst:IsNear(target, TurretSearchRange(inst)) then
        return
    end

    local playertargets = {}
    for _, v in ipairs(AllPlayers) do
        if v.components.combat.target ~= nil then
            playertargets[v.components.combat.target] = true
        end
    end

    local x, y, z = inst.Transform:GetWorldPosition()
    local ents = TheSim:FindEntities(x, y, z, TurretSearchRange(inst), RETARGET_MUST_TAGS, RETARGET_CANT_TAGS)
    for _, v in ipairs(ents) do
        if v ~= inst and
            v ~= target and
            v.entity:IsVisible() and
            inst.components.combat:CanTarget(v) and
            (   playertargets[v] or
                v.components.combat:TargetIs(inst) or
                (v.components.combat.target ~= nil and v.components.combat.target:HasTag("player")) or
                IsExtraTarget(v)
            ) then
            return v
        end
    end
    return nil
end

local function shouldKeepTarget(inst, target)
    return inst.components.combat:CanTarget(target)
        and inst:IsNear(target, TurretSearchRange(inst))
end

local function ShareTargetFn(dude)
    return dude:HasTag("eyeturret")
end

local function ShouldAggro(combat, target)
    if target:HasTag("player") then
        return TheNet:GetPVPEnabled()
    end
    return true
end

local function OnAttacked(inst, data)
    local attacker = data ~= nil and data.attacker or nil
    if attacker ~= nil and not PreventTargetingOnAttacked(inst, attacker, "player") then
        inst.components.combat:SetTarget(attacker)
        inst.components.combat:ShareTarget(attacker, 15, ShareTargetFn, 10)
    end
end

local function EquipWeapon(inst)
    if inst.components.inventory and not inst.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS) then
        local weapon = CreateEntity()
        weapon.entity:AddTransform()
        weapon:AddComponent("weapon")
        weapon.components.weapon:SetDamage(inst.components.combat.defaultdamage)
        weapon.components.weapon:SetRange(inst.components.combat.attackrange, inst.components.combat.attackrange + 4)
        weapon.components.weapon:SetProjectile("eye_charge")
        weapon:AddComponent("inventoryitem")
        weapon.persists = false
        weapon.components.inventoryitem:SetOnDroppedFn(weapon.Remove)
        weapon:AddComponent("equippable")

        inst.components.inventory:Equip(weapon)
        inst._turret_weapon = weapon
    end
end

-- ==================== 战损回包 ====================
local function SayTo(doer, msg)
    if msg ~= nil and doer ~= nil and doer.components.talker ~= nil then
        doer.components.talker:Say(msg)
    end
end

-- 把剩余秒数变成"X分Y秒"
local function FormatRemaining(sec)
    sec = math.max(0, math.ceil(sec or 0))
    local m = math.floor(sec / 60)
    local rest = sec % 60
    local S = STRINGS.DP_DevourerPack
    if m > 0 then
        return string.format(S.TURRET_TIME_FMT or "%dm %ds", m, rest)
    end
    return string.format(S.TURRET_TIME_FMT_SEC or "%ds", rest)
end

-- 战损中部署被拒时的提示：还要多久修复完
local function SayBrokenTime(inst, deployer)
    local data = inst.components.devourer_turret_data
    local left = data ~= nil and data:GetRepairRemaining() or 0
    SayTo(deployer, string.format(STRINGS.DP_DevourerPack.TURRET_BROKEN_DEPLOY_TIME, FormatRemaining(left)))
end

local function GiveToPack(item, pack)
    -- 背包满了就直接挤一件出来，实在放不进才留在原地
    if not TurretData.GiveToBoundPack(item, pack) then
        item.Transform:SetPosition(pack.Transform:GetWorldPosition())
    end
end

local function FlyToPack(item, pack)
    local sx, sy, sz = item.Transform:GetWorldPosition()
    local t = 0
    local task
    task = item:DoPeriodicTask(FRAMES, function()
        t = t + FRAMES
        local k = math.min(t / BROKEN_FLY_TIME, 1)
        local px, py, pz = pack.Transform:GetWorldPosition()
        item.Transform:SetPosition(sx + (px - sx) * k, sy + (py - sy) * k, sz + (pz - sz) * k)
        if k >= 1 then
            task:Cancel()
            if item:IsValid() then
                GiveToPack(item, pack)
            end
        end
    end)
end

-- 拆下/被打爆都会变成战损道具：锤子拆 1 天，被打爆 3 天
local function SpawnTurretItem(inst, repair_time)
    if not PrefabExists("devourer_turret_item") then
        return
    end
    local src = inst.components.devourer_turret_data
    local item = SpawnPrefab("devourer_turret_item")
    if item == nil then
        return
    end
    local data = item.components.devourer_turret_data
    data:CopyFrom(src)
    data:SetBroken(true, repair_time)
    local x, y, z = inst.Transform:GetWorldPosition()
    item.Transform:SetPosition(x, y, z)

    local pack = TurretData.FindBoundPack(src.bound_uid)
    add_utils.debug_print(string.format("[TURRET] 生成战损道具 repair=%s uid=%s pack=%s",
        tostring(repair_time), tostring(src.bound_uid), tostring(pack ~= nil)))
    if pack ~= nil then
        FlyToPack(item, pack)
    end
end

-- 死亡和锤子敲完都走这里，只结算一次
local function BreakIntoItem(inst, reason)
    if inst._breaking then
        return
    end
    inst._breaking = true
    add_utils.debug_print("[TURRET] BreakIntoItem reason=" .. tostring(reason))
    SpawnTurretItem(inst, reason == "death" and TurretData.REPAIR_TIME_DEATH or TurretData.REPAIR_TIME_HAMMER)
    inst:Remove()
end

-- ==================== 部署 ====================
local function ondeploy(inst, pt, deployer)
    local data = inst.components.devourer_turret_data
    add_utils.debug_print(string.format("[TURRET] ondeploy broken=%s uid=%s",
        tostring(data ~= nil and data.broken), tostring(data ~= nil and data.bound_uid)))
    if data ~= nil and data.broken then
        SayBrokenTime(inst, deployer)
        return
    end
    if not PrefabExists("devourer_turret") then
        SayTo(deployer, STRINGS.DP_DevourerPack.TURRET_NEED_RESTART)
        return
    end
    local turret = SpawnPrefab("devourer_turret")
    if turret == nil then
        return
    end
    turret.Physics:SetCollides(false)
    turret.Physics:Teleport(pt.x, 0, pt.z)
    turret.Physics:SetCollides(true)
    PreventCharacterCollisionsWithPlacedObjects(turret)
    turret.components.devourer_turret_data:CopyFrom(data)
    -- 部署特效交给 ApplyTurretData 统一发(SpawnDeployFx 定义在本文件后面，这里直接调会撞 strict.lua)
    turret._just_deployed = true
    turret:ApplyTurretData()
    -- 记录炮塔所在世界：背包跨世界时 CheckTurretBinding 不能误判炮塔已销毁
    local pack = TurretData.FindBoundPack(data.bound_uid)
    if pack ~= nil and pack.components.devourer ~= nil then
        pack.components.devourer.turret_pack_shard = TheShard ~= nil and TheShard:GetShardId() or nil
    end
    turret:syncanim("place")
    turret:syncanimpush("idle_loop", true)
    turret.SoundEmitter:PlaySound("dontstarve/common/place_structure_stone")
    inst:Remove()
end

-- ==================== 雪球机：自动灭火(耗血) ====================
-- 射程用统一的领域半径；冷却由灭火等级决定(见 devourer_turret_data 的 FIREFIGHT_COOLDOWN)
local FIREFIGHT_NOTAGS = { "playerghost", "INLIMBO", "flight", "invisible", "burnt", "player", "monster", "shadow_fire", "gestaltflame", "FX", "DECOR" }
local FIREFIGHT_ONEOF = { "witherable", "fire", "smolder" }

local function FindFireTarget(inst, radius)
    local x, y, z = inst.Transform:GetWorldPosition()
    local best, bestscore = nil, 0
    for _, v in ipairs(TheSim:FindEntities(x, y, z, radius, nil, FIREFIGHT_NOTAGS, FIREFIGHT_ONEOF)) do
        local burnable = v.components.burnable
        if burnable ~= nil then
            local score = 0
            if burnable:IsBurning() then
                return v -- 着火优先级最高，直接打
            elseif burnable:IsSmoldering() then
                score = 9
            end
            if score > bestscore then
                best, bestscore = v, score
            end
        end
    end
    return best
end

local function LaunchSnowball(inst, targetpos)
    local x, y, z = inst.Transform:GetWorldPosition()
    local projectile = SpawnPrefab("snowball")
    if projectile == nil then
        return
    end
    projectile.Transform:SetPosition(x, y, z)
    local dx, dz = targetpos.x - x, targetpos.z - z
    local pcomp = projectile.components.complexprojectile
    pcomp:SetGravity(-25)
    -- 按实际距离算最低速度：领域半径最大 32，固定 15~18 的速度最远只能飞十几格，
    -- 边缘的火会落空(半路喷一下白花)，灭火就一直重复打同一个目标
    pcomp:SetHorizontalSpeedForDistance(math.sqrt(dx * dx + dz * dz), 15)
    pcomp:Launch(targetpos, inst, inst)
end

local function FirefightTick(inst)
    local data = inst.components.devourer_turret_data
    if data == nil or data.broken then
        return
    end
    -- 灭火等级决定冷却：没喂过雪球机/蚊炸弹就没有这个能力
    local cooldown = data:GetFirefightCooldown()
    if cooldown == nil then
        return
    end
    local health = inst.components.health
    local hp_cost = data:GetFirefightCost()
    if health == nil or health:IsDead() or health.currenthealth <= hp_cost then
        return
    end
    local now = GetTime()
    if inst._next_firefight ~= nil and now < inst._next_firefight then
        return
    end
    local radius = data:GetFieldRadius()
    local target = FindFireTarget(inst, radius)
    if target == nil then
        return
    end
    health:DoDelta(-hp_cost)
    LaunchSnowball(inst, target:GetPosition())
    inst._next_firefight = now + cooldown
    add_utils.debug_print(string.format("[TURRET] 雪球灭火 %s hp=%.0f",
        tostring(target.prefab), health.currenthealth))
end

local function AttachFirefighting(inst)
    if inst._firefight_task ~= nil then
        return
    end
    inst._firefight_task = inst:DoPeriodicTask(1, FirefightTick)
end

-- ==================== 温度领域：冰眼降温 / 火炉升温 / 两者恒温 ====================
-- cold / heat 存的是"相对世界温度的偏置"，不是绝对温度：领域内局部环境温度 = 世界温度 + 偏置。
-- 所以缺点跟着季节自然浮现，不会凭空造出一个极端值：
--   cold -10 → 夏天更凉(世界 80 → 70)、冬天更冷(世界 -20 → -30，容易过冷)
--   heat +10 → 冬天更暖(世界 -10 → 0，刚好不冻)、夏天更热(世界 80 → 90，容易过热)
--   steady → 固定舒适温度 STEADY_TEMP(与季节/世界温度无关)：领域内恒温，不冷不热
--    (两个都吞才有的"缺点都不在"；注意不是"抵消=世界温度"——冬天世界 -25 时那样仍然过冷)
-- 世界温度本身在 MIN_TEMPERATURE(-25) ~ MAX_TEMPERATURE(95) 之间按季节/昼夜走，见官方 worldtemperature.lua。
local FIELD_TEMP_BIAS = {
    cold = -10,   -- 冰眼结晶器：比周围冷 10 度
    heat = 10,    -- 龙鳞火炉：比周围暖 10 度
}
-- 恒温档(两者都有)：固定 25℃ 舒适温度(官方 temperatureoverrider 默认值)，覆盖世界温度
local STEADY_TEMP = 25

local function ApplyField(inst)
    local data = inst.components.devourer_turret_data
    local overrider = inst.components.temperatureoverrider
    if data == nil or overrider == nil then
        return
    end
    -- 战损时不该继续制冷/制热。
    -- 注意不能写成 `data.broken and nil or data:GetFieldMode()`：Lua 里
    -- `true and nil or y` 求值结果是 y，broken 时反而会拿到正常模式。
    local mode = nil
    if not data.broken then
        mode = data:GetFieldMode()
    end
    -- 没有温度材料(或战损)：关掉覆写，GetTemperatureAtXZ 自动回落到 TheWorld.state.temperature
    if mode == nil then
        overrider:Disable()
        return
    end
    local target
    if mode == "steady" then
        -- 恒温档：固定舒适温度，不跟世界温度走(冬天世界 -25 时领域内也是 25℃)
        target = STEADY_TEMP
    else
        target = TheWorld.state.temperature + FIELD_TEMP_BIAS[mode]
    end
    overrider:SetRadius(data:GetFieldRadius())
    -- DomainTick 每秒调这里，但世界温度只在换段/换季时变，恒温档更是常数；
    -- 只有目标值真的变了才写 netvar，避免每秒同步一个没变的 float。
    if inst._field_temp ~= target then
        inst._field_temp = target
        overrider:SetTemperature(target)
    end
    overrider:Enable()
end

-- ==================== 避雷：领域内落雷被中和(官方 lightningblocker) ====================
-- 不用 lightningrod 标签：那个会把 40 格外的雷都拽到炮塔上，而 blocker 只吃自己半径内的。
-- blocker 命中时官方不会点火、也不会 push "lightningstrike"(weather.lua 只在 rod 分支 push)，
-- 所以回血走 SetOnLightningStrike 回调。
local function OnLightningBlocked(inst, pos)
    local data = inst.components.devourer_turret_data
    if data == nil then
        return
    end
    local pct = data:GetRodHealPct()
    local health = inst.components.health
    if pct ~= nil and health ~= nil and not health:IsDead() then
        health:DoDelta(health.maxhealth * pct)
    end
    local x, y, z = inst.Transform:GetWorldPosition()
    local fx = SpawnPrefab("lightning_rod_fx")
    if fx ~= nil then
        fx.Transform:SetPosition(x, y, z)
    end
    -- 官方 blocker 分支只会生成 "thunder"(只有闪光和雷声)，没有闪电本体；
    -- 这里让黑色落雷劈中炮塔本身(不是雷原本的落点)，纯视觉，伤害/点火仍然被中和
    local bolt = SpawnPrefab("devourer_black_lightning")
    if bolt ~= nil then
        bolt.Transform:SetPosition(x, y, z)
    end
end

-- 组件在 prefab 建实体时(SetPristine 之前)就挂好了，这里只配置
local function ApplyLightningBlocker(inst)
    local data = inst.components.devourer_turret_data
    local blocker = inst.components.lightningblocker
    if data == nil or blocker == nil then
        return
    end
    if data.rod_lv <= 0 then
        blocker:SetBlockRange(0)
        return
    end
    blocker:SetOnLightningStrike(OnLightningBlocked)
    blocker:SetBlockRange(data:GetDomainRadius())
end

-- ==================== 酸雨护罩：领域内实体免酸雨腐蚀(官方 raindome) ====================
local function ApplyAcidDome(inst)
    local data = inst.components.devourer_turret_data
    local dome = inst.components.raindome
    if data == nil or dome == nil then
        return
    end
    if data.acid_lv <= 0 then
        dome:Disable()
        return
    end
    dome:SetRadius(data:GetDomainRadius())
    dome:Enable()
end

-- ==================== 领域居民登记：玩家光环 + 防震 + 防流星 ====================
-- 防震分三层：
--  - 地下小地震(cavequake_lv，石支柱)：DomainTick 给领域成员挂 quakeimmune；碎石在
--    domain_protection.lua 里按落点同 tick 删除(官方选点是文件内 local，没有生成前接缝)。
--  - 地下大地震(bigquake_lv，绝望石支柱)：cavein_boulder 由 domain_protection.lua 按落点删除；
--    它不认 quakeimmune(HEAVY_NON_SMASHABLE_TAGS 没有这个标签)，不能只靠挂标签。
--  - 地表蚁狮陷坑(quake_lv，刮地皮头盔)：domain_protection.lua 直接禁掉 SpawnSinkhole。
-- 官方 quaker.lua 的 GetSpawnPoint 把 quake_blocker 半径写死 40 格，mod 侧不改官方文件。
-- 防流星同理：官方 shadowmeteor.lua:38 的 NON_SMASHABLE_TAGS 里就有 meteor_protection，
-- 挂上这个标签，流星雨的 onexplode 直接跳过该实体(月岩壳官方就是这么自保的)。
local DOMAIN_SWEEP_MUST = { { "player" }, { "structure" }, { "tendable_farmplant" } }

local function DetachMember(inst, member)
    if member == nil or not member:IsValid() then
        return
    end
    member:RemoveTag("quakeimmune")
    member:RemoveTag("meteor_protection")
end

local function ClearDomainMembers(inst)
    if inst._domain_members == nil then
        return
    end
    for member in pairs(inst._domain_members) do
        DetachMember(inst, member)
    end
    inst._domain_members = nil
end

local function DomainTick(inst)
    local data = inst.components.devourer_turret_data
    if data == nil then
        return
    end
    -- 温度领域的值是"世界温度 + 偏置"，世界温度会随昼夜和季节变，
    -- 所以每秒刷一次(ApplyField 内部只在目标值变化时才写 netvar)。
    ApplyField(inst)
    if data.broken then
        -- 战损时立刻摘掉领域成员身上的 quakeimmune/meteor_protection
        ClearDomainMembers(inst)
        return
    end
    local heal = data:GetHpRegen()
    local sanity = data:GetSanityRegen()
    local quake = data.cavequake_lv > 0
    local meteor = data.meteor_lv > 0
    -- 羽毛扇：领域内不允许烟雾存在(UM 的 smog 会随风飘进来，每隔几秒压一次生命上限)
    -- 没装永不妥协时不启用：既省掉每 4 秒一次的全场扫描，也兼容旧存档里残留的 smog_guard
    local smog_guard = (data.smog_guard or 0) > 0 and ModCompatUtil.HasUncompromising()
    if heal == nil and sanity == nil and not quake and not meteor and not smog_guard then
        ClearDomainMembers(inst)
        return
    end
    local radius = data:GetDomainRadius()
    local x, y, z = inst.Transform:GetWorldPosition()
    if smog_guard then
        -- smog 的伤害 tick 是 5~10 秒一次，4 秒扫一次还留着余量(DomainTick 本身 1 秒一跳，取模 4)
        inst._smog_tick = (inst._smog_tick or 0) + 1
        if inst._smog_tick % 4 == 0 then
            for _, v in ipairs(TheSim:FindEntities(x, y, z, radius, { "smog" }, { "INLIMBO" })) do
                v:Remove()
            end
        end
    end
    inst._domain_members = inst._domain_members or {}
    local inside = {}
    for _, must in ipairs(DOMAIN_SWEEP_MUST) do
        for _, member in ipairs(TheSim:FindEntities(x, y, z, radius, must, { "INLIMBO" })) do
            local health = member.components.health
            -- 注意：DST 是 Lua 5.1，不能用 goto 跳过，这里只能用条件包住整段
            if member ~= inst and not (health ~= nil and health:IsDead()) then
                inside[member] = true
                if quake then
                    member:AddTag("quakeimmune")
                end
                if meteor then
                    member:AddTag("meteor_protection")
                end
                if member:HasTag("player") and not member:HasTag("playerghost") then
                    if heal ~= nil and not health:IsInvincible() then
                        health:DoDelta(heal, false, inst.prefab)
                    end
                    -- 生命上限(黑血)恢复：治疗光环下每秒恢复上限的 0.1%，不设最小值
                    if heal ~= nil and (health.penalty or 0) > 0 then
                        local penalized = health.maxhealth * health.penalty
                        local recover = health.maxhealth * 0.001
                        local new_penalty = math.max(0, (penalized - recover) / health.maxhealth)
                        if new_penalty ~= health.penalty then
                            health:SetPenalty(new_penalty)
                            health:ForceUpdateHUD(true)
                        end
                    end
                    if sanity ~= nil and member.components.sanity ~= nil then
                        member.components.sanity:DoDelta(sanity)
                    end
                end
            end
        end
    end
    -- 走出领域的人/建筑把加成摘掉
    for member in pairs(inst._domain_members) do
        if inside[member] == nil then
            DetachMember(inst, member)
            inst._domain_members[member] = nil
        end
    end
    for member in pairs(inside) do
        inst._domain_members[member] = true
    end
end

-- ==================== 自动农活：照料 + 浇水 + 施肥 + 除草 ====================
-- 照料走官方 farmplanttendable:TendTo()(farm_plants.lua:613 的 magic_tending 就是这么调的，不要 doer、不耗东西)；
-- 浇水/施肥直接写 farming_manager 的地块数据，除草用 pickable:Pick(nil)。
local FARM_NOTAGS = { "INLIMBO" }
local FARM_MOISTURE = 20            -- 每轮给干旱地块补的水分(官方浇水壶一次是 20 上下这个量级)
local FARM_NUTRIENTS = TUNING.MOSQUITOFERTILIZER_NUTRIENTS or { 12, 12, 12 }

local function FarmTendOne(inst, plant, fm)
    local x, y, z = plant.Transform:GetWorldPosition()
    -- 除草：成形的杂草直接拔掉(官方 pickable 路径，product 为空所以不掉东西)
    local pickable = plant.components.pickable
    if pickable ~= nil and plant:HasTag("weed") then
        if pickable.canbepicked == true and pickable.caninteractwith == true then
            pickable:Pick(nil)
        end
        return true
    end
    local did = false
    local tendable = plant.components.farmplanttendable
    if tendable ~= nil and tendable.tendable then
        tendable:TendTo()
        did = true
    end
    if fm ~= nil then
        if not fm:IsSoilMoistAtPoint(x, y, z) then
            fm:AddSoilMoistureAtPoint(x, y, z, FARM_MOISTURE)
            did = true
        end
        local tilex, tiley = TheWorld.Map:GetTileCoordsAtPoint(x, y, z)
        local n1, n2, n3 = fm:GetTileNutrients(tilex, tiley)
        local add1, add2, add3 = FARM_NUTRIENTS[1], FARM_NUTRIENTS[2], FARM_NUTRIENTS[3]
        if (n1 or 0) < 100 or (n2 or 0) < 100 or (n3 or 0) < 100 then
            fm:AddTileNutrients(tilex, tiley, (n1 or 0) + add1, (n2 or 0) + add2, (n3 or 0) + add3)
            did = true
        end
    end
    return did
end

local function FarmTick(inst)
    local data = inst.components.devourer_turret_data
    local period = data ~= nil and data:GetFarmPeriod() or nil
    if data == nil or data.broken or period == nil then
        return
    end
    local now = GetTime()
    if inst._next_farm ~= nil and now < inst._next_farm then
        return
    end
    inst._next_farm = now + period
    local quota = data:GetFarmPlants() or 1
    local x, y, z = inst.Transform:GetWorldPosition()
    local fm = TheWorld.components.farming_manager
    local done = 0
    for _, plant in ipairs(TheSim:FindEntities(x, y, z, data:GetDomainRadius(), { "tendable_farmplant" }, FARM_NOTAGS)) do
        if done >= quota then
            break
        end
        if FarmTendOne(inst, plant, fm) then
            done = done + 1
        end
    end
end

-- 穹顶/地面环的素材基准半径(scale=1 时各覆盖多少格)——领域环和穹顶段都要用，所以放在两段之前，
-- 否则前面的函数看不到后面的 local，strict.lua 会报"variable not declared"。
-- 这两个数是按截图标定出来的(素材画布尺寸推不出可靠值)，改领域覆盖大小就动这里。
local DOME_ART_BASE_RADIUS = 2   -- barrier_dome 在 scale=1 时的穹顶地面覆盖半径
local RIM_ART_BASE_RADIUS = 14   -- barrier_rim 在 scale=1 时的地面环半径
local DOME_FOOTPRINT_FIX = 1.1  -- 穹顶实测比领域环略小一点，补 6% 让边缘压在线上

-- 纯换算，不依赖后面的 DomainRadiusFor，所以领域视觉段和穹顶段都能用
local function DomeScaleForRadius(radius)
    return radius * DOME_FOOTPRINT_FIX / DOME_ART_BASE_RADIUS
end

-- ==================== 领域视觉：常驻光照 + 地面范围环 ====================
local CIRCLE_RADIUS_SCALE = 1888 / 150 / 2 -- 官方圈源图 1888px / 动画缩放 150 / 2 = 半径(support_pillar.lua:29)
local RING_COLOUR = { .55, .55, .55 } -- 半透明白：只标边界，不根据酸雨/天气换色

-- raindome 组件本身不画东西。这里不再额外生成第二个环(barrier_rim 是锯齿能量环，
-- 和边界既不同形也不同径，两个圈对不齐很难看)，改成直接给常驻领域环换色：
-- 同一个实体、同一套缩放，必然和领域边界重合。
local function ApplyRingColour(inst)
    local ring = inst._domainring
    if ring == nil or not ring:IsValid() then
        return
    end
    ring.AnimState:SetAddColour(RING_COLOUR[1], RING_COLOUR[2], RING_COLOUR[3], 0)
end

-- 范围环是本地实体：不联网、不存档，每个客户端自己生成(专用服不生成)
local function CreateDomainRing(inst)
    if TheNet:IsDedicated() then
        return nil
    end
    if inst._domainring ~= nil and inst._domainring:IsValid() then
        return inst._domainring
    end
    local ring = CreateEntity()
    ring.entity:AddTransform()
    ring.entity:AddAnimState()
    ring.entity:SetCanSleep(false)
    ring.persists = false
    ring:AddTag("FX")
    ring:AddTag("NOCLICK")
    ring:AddTag("CLASSIFIED")
    ring.AnimState:SetBank("firefighter_placement")
    ring.AnimState:SetBuild("firefighter_placement")
    ring.AnimState:PlayAnimation("idle")
    ring.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
    ring.AnimState:SetLayer(LAYER_WORLD_BACKGROUND)
    ring.AnimState:SetSortOrder(3)
    ring.AnimState:SetLightOverride(1)
    ring.AnimState:SetAddColour(RING_COLOUR[1], RING_COLOUR[2], RING_COLOUR[3], 0)
    ring.entity:SetParent(inst.entity)
    ring.Transform:SetPosition(0, 0, 0)
    inst._domainring = ring
    return ring
end

-- 半径来源：服务端读组件，客户端读同步过来的域宽(net_smallbyte)
local function DomainRadiusFor(inst)
    local data = inst.components.devourer_turret_data
    if data ~= nil then
        return data:GetDomainRadius()
    end
    return TurretData.GetDomainRadiusForLevel(inst._domainlv ~= nil and inst._domainlv:value() or 0)
end

local function ApplyDomainFx(inst)
    local radius = DomainRadiusFor(inst)
    -- 炮塔本身就是光源：平时也亮，攻击蓄力只改亮度(OnUpdateLight)
    inst.Light:SetRadius(radius)
    inst.Light:SetIntensity(IDLE_LIGHT_INTENSITY)
    inst.Light:SetFalloff(.7)
    -- 灯的开关是服务端权威：客户端只调亮度/半径表现，Enable 交给主世界
    if TheWorld.ismastersim then
        inst.Light:Enable(true)
    end
    local ring = CreateDomainRing(inst)
    if ring ~= nil then
        local scale = radius / CIRCLE_RADIUS_SCALE
        ring.AnimState:SetScale(scale, scale)
        ApplyRingColour(inst)
    end
    -- 穹顶只跟着改尺寸，不在这里创建：创建要分"部署展开"和"读档直接常驻"两条路
    if inst._domefx ~= nil and inst._domefx:IsValid() then
        inst._domefx.AnimState:SetScale(DomeScaleForRadius(radius), DomeScaleForRadius(radius))
    end
end

-- ==================== 穹顶：部署展开特效 + 常驻固定穹顶(复用官方暗影伞) ====================
-- 注意动画选择：barrier_pre / barrier_loop 是"伞自己"的动画，umbrella_voidcloth 这个 build 里
-- 含伞体符号，挂在炮塔上会连伞一起画出来；barrier_dome 才是纯穹顶
-- (官方 CreateDomeFX 是和伞分开额外生成的，否则会看到两把伞)。
-- barrier_dome 是一次性展开动画，不循环时官方行为是停在最后一帧 → 天然就是"展开后固定"。
--
-- 基准尺寸是实测出来的，不是伞的玩法半径：官方伞的视觉穹顶本来就远小于它 16 格的防雨半径，
-- 拿 16 去除会得到一个只有目标 1/8 大的小球。要"盖住领域"就得按素材自身在 scale=1 时的半径去除。
local DEPLOY_FX_LEN = 0.9
local DEPLOY_FX_BANK = "umbrella_voidcloth"
local DOME_ANIM = "barrier_dome"
local DOME_FALLBACK_DELAY = 0.1 -- 比 net_event 到客户端晚一点：部署时让"展开"那条路先建，读档时才走这条

local function DomeScale(inst)
    return DomeScaleForRadius(DomainRadiusFor(inst))
end

local function RimScale(inst)
    return DomainRadiusFor(inst) / RIM_ART_BASE_RADIUS
end

local function FxOnUpdate(inst, dt)
    inst._fxtime = (inst._fxtime or 0) + dt
    if inst._fxtime >= DEPLOY_FX_LEN then
        inst:Remove()
        return
    end
    local k = 1 - inst._fxtime / DEPLOY_FX_LEN
    k = k * k
    inst.AnimState:SetMultColour(1, 1, 1, k)
    local s = (2 - 1.7 * k) * (inst._fxscale or 1)
    inst.AnimState:SetScale(s, s)
end

-- 这类 FX 是"无网络的本地实体"，官方用 updatelooper 组件驱动(DoPeriodicTask 在这种实体上不会跑)
local function NewFxEntity(anim, ground, scale)
    local inst = CreateEntity()
    inst:AddTag("FX")
    inst:AddTag("NOCLICK")
    inst.entity:SetCanSleep(false)
    inst.persists = false
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.AnimState:SetBank(DEPLOY_FX_BANK)
    inst.AnimState:SetBuild(DEPLOY_FX_BANK)
    inst.AnimState:PlayAnimation(anim)
    if ground then
        inst.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
        inst.AnimState:SetLayer(LAYER_BACKGROUND)
        inst.AnimState:SetSortOrder(3)
    else
        inst.AnimState:SetFinalOffset(7)
    end
    inst:AddComponent("updatelooper")
    inst.components.updatelooper:AddOnUpdateFn(FxOnUpdate)
    inst._fxtime = 0
    inst._fxscale = scale
    FxOnUpdate(inst, 0)
    return inst
end

-- 常驻穹顶：unfurl=true 从展开动画播起，否则直接停在展开完成的最后一帧(读档/晚加入走这条)
local function EnsureDome(inst, unfurl)
    if TheNet:IsDedicated() then
        return
    end
    local scale = DomeScale(inst)
    local dome = inst._domefx
    if dome ~= nil and dome:IsValid() then
        if unfurl and inst._domefx_static then
            -- 读档兜底先建了静态穹顶、部署展开事件后到：换成展开动画
            dome:Remove()
            inst._domefx = nil
            inst._domefx_static = nil
            dome = nil
        else
            dome.AnimState:SetScale(scale, scale) -- 领域半径变了，穹顶跟着涨
            return
        end
    end
    dome = CreateEntity()
    dome:AddTag("FX")
    dome:AddTag("NOCLICK")
    dome.entity:SetCanSleep(false)
    dome.persists = false
    dome.entity:AddTransform()
    dome.entity:AddAnimState()
    if unfurl then
        -- 只有展开那一下带音效，固定下来的部分不出声
        dome.entity:AddSoundEmitter()
    end
    dome.AnimState:SetBank(DEPLOY_FX_BANK)
    dome.AnimState:SetBuild(DEPLOY_FX_BANK)
    -- 官方穹顶用 +7(盖在角色身上，因为伞要"扣"在角色头顶)。我们这是个几十格大的常驻泡，
    -- 画在上层会把领域里的实体全部压暗，眼球炮弹也看不见 → 放到behind层
    dome.AnimState:SetFinalOffset(-1)
    dome.AnimState:PlayAnimation(DOME_ANIM) -- 不循环：播完停在最后一帧，就是常驻形态
    if not unfurl then
        dome.AnimState:SetTime(dome.AnimState:GetCurrentAnimationLength())
    end
    dome.AnimState:SetScale(scale, scale)
    dome.entity:SetParent(inst.entity)
    dome.Transform:SetPosition(0, 0, 0)
    inst._domefx = dome
    inst._domefx_static = not unfurl
    if unfurl then
        dome.SoundEmitter:PlaySound("meta2/voidcloth_umbrella/barrier_activate")
    end
end

local function SpawnDeployFx(inst)
    if TheNet:IsDedicated() then
        return
    end
    local x, y, z = inst.Transform:GetWorldPosition()
    -- 地面冲击环：从中心扩到领域边缘后淡掉。FxOnUpdate 的倍率是 0.3× → 2×，
    -- 所以基准要给半份，终点才正好压在领域线上(之前给满，一路冲到圈外两倍，0.5 秒内看不见)
    NewFxEntity("barrier_rim", true, RimScale(inst) * .5).Transform:SetPosition(x, 0, z)
    -- 穹顶：展开动画接常驻循环，音效在展开那一下
    EnsureDome(inst, true)
end

-- ==================== 酸雨护罩的常驻边界(raindome 本身没有表现) ====================
-- ==================== 常驻黑色电击光环(复用发条主教那套 shock_fx，压黑) ====================
-- 官方 fx.lua 里的 shock_fx 没有对外 tint 入口(蓝白是烤在贴图里的)，
-- 所以直接建一个本地实体：bank/build 用官方 shock_fx，SetMultColour 染红。
-- 本地实体不联网、不存档，所以服务端分支和客户端分支都要各建一份(专用服不建)。
local SHOCK_FX_ANIM = "shock_small" -- 官方"持续被电"的那段，适合循环播
local SHOCK_FX_TINT = { 0.1, 0.09, 0.12 } -- 黑色(官方 shock_fx 原色是蓝白，mod 自己压黑)

local function AttachShockFx(inst)
    if TheNet:IsDedicated() then
        return
    end
    if inst._shockfx ~= nil and inst._shockfx:IsValid() then
        return
    end
    local fx = CreateEntity()
    fx:AddTag("FX")
    fx:AddTag("NOCLICK")
    fx.entity:SetCanSleep(false)
    fx.persists = false
    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    fx.AnimState:SetBank("shock_fx")
    fx.AnimState:SetBuild("shock_fx")
    fx.AnimState:PlayAnimation(SHOCK_FX_ANIM, true)
    -- 起手随机错开，免得场上几台炮塔同频一闪很难看
    fx.AnimState:SetTime(math.random() * fx.AnimState:GetCurrentAnimationLength())
    fx.AnimState:SetBloomEffectHandle("shaders/anim.ksh")
    fx.AnimState:SetFinalOffset(1)
    fx.AnimState:SetMultColour(SHOCK_FX_TINT[1], SHOCK_FX_TINT[2], SHOCK_FX_TINT[3], 1)
    fx.AnimState:SetScale(.9, .9)
    fx.entity:SetParent(inst.entity)
    fx.Transform:SetPosition(0, .5, 0) -- 抬到眼球高度，别贴着底座
    inst._shockfx = fx
end

-- ==================== 炮塔实体 ====================
-- 黑雾：官方暗影礼帽的粒子特效(网络壳 + 各客户端本地粒子)，随炮塔一起销毁
local function AttachShadowFx(inst, scale)
    if inst._shadowfx ~= nil and inst._shadowfx:IsValid() then
        return
    end
    -- tophat_using_shadow_fx 本体自带循环动画，不需要父物体上有 swap_* 挂点
    local fx = SpawnPrefab("tophat_using_shadow_fx")
    if fx == nil then
        return
    end
    fx.entity:SetParent(inst.entity)
    fx.Transform:SetPosition(0, 0, 0)
    if scale ~= nil then
        fx.Transform:SetScale(scale, scale, scale)
    end
    inst._shadowfx = fx
end

local function SyncAnim(inst, anim, loop)
    inst.AnimState:PlayAnimation(anim, loop)
    if inst.base ~= nil and inst.base:IsValid() then
        inst.base.AnimState:PlayAnimation(anim, loop)
    end
end

local function SyncAnimPush(inst, anim, loop)
    inst.AnimState:PushAnimation(anim, loop)
    if inst.base ~= nil and inst.base:IsValid() then
        inst.base.AnimState:PushAnimation(anim, loop)
    end
end

local function FixupSkins(inst)
    inst.AnimState:OverrideSymbol("horn", "eyeball_turret_base", "horn")
end

local function turretfn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddMiniMapEntity()
    inst.entity:AddLight()
    inst.entity:AddNetwork()

    inst:SetDeploySmartRadius(DEPLOYSPACING_RADIUS[DEPLOYSPACING.DEFAULT] / 2)
    inst:SetPhysicsRadiusOverride(1)
    MakeObstaclePhysics(inst, inst.physicsradiusoverride)

    inst.Transform:SetFourFaced()

    inst.MiniMapEntity:SetIcon("eyeball_turret.png")

    inst:AddTag("eyeturret")
    inst:AddTag("companion") -- 和官方炮塔一致：不吃自己的范围伤害(ignoreList 里有 companion)
    inst:AddTag("devourer_turret")
    inst:AddTag("irreplaceable") -- 万一落水/掉虚空，游戏会把它送回岸边而不是删掉

    inst.AnimState:SetBank("eyeball_turret")
    inst.AnimState:SetBuild("eyeball_turret")
    inst.AnimState:PlayAnimation("idle_loop")
    local tint = TurretData.TINT_NORMAL
    inst.AnimState:SetMultColour(tint[1], tint[2], tint[3], 1)

    inst.Light:SetRadius(8)
    inst.Light:SetIntensity(.65)
    inst.Light:SetFalloff(.7)
    inst.Light:SetColour(251 / 255, 234 / 255, 234 / 255)
    inst.Light:Enable(false)
    inst.Light:EnableClientModulation(true)

    inst._lightframe = net_smallbyte(inst.GUID, "devourer_turret._lightframe", "lightdirty")
    inst._lighttask = nil
    -- 域宽(0..9)要同步给客户端：范围环和光照半径是本地表现，服务端没有实体动画
    inst._domainlv = net_smallbyte(inst.GUID, "devourer_turret._domainlv", "domainlvdirty")
    -- 酸雨护罩开关同理：raindome 组件本身不画东西，客户端要自己补那圈常驻边界
    -- 部署展开特效：服务端 push，各客户端本地生成 FX
    inst._triggerfx = net_event(inst.GUID, "devourer_turret.triggerfx")

    -- 这几个官方组件必须在 SetPristine 之前挂(客户端也建一份，服务端只负责配置)：
    -- raindome 自己的注释就写着 "Must be added client-side, but configured server-side"，
    -- 联网后再 AddComponent 会走 modactioncomponents 复制通道，客户端读不到组件、
    -- 还会让实体的 netvar 数据解析失败(日志里 raindome.lua:36 索引 nil + Failed to read net var data)。
    inst:AddComponent("raindome")
    inst:AddComponent("temperatureoverrider")
    inst:AddComponent("lightningblocker")
    inst:AddComponent("planardamage")
    inst:AddComponent("planardefense")

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        inst:ListenForEvent("lightdirty", OnLightDirty)
        inst:ListenForEvent("domainlvdirty", ApplyDomainFx)
        inst:ListenForEvent("aciddirty", ApplyRingColour)
        inst:ListenForEvent("devourer_turret.triggerfx", SpawnDeployFx)
        inst:DoTaskInTime(0, ApplyDomainFx)
        inst:DoTaskInTime(0, AttachShockFx)
        -- 读档/晚加入没有部署事件，兜底建常驻穹顶(部署那条路已先建好，这里只会改尺寸)
        inst:DoTaskInTime(DOME_FALLBACK_DELAY, EnsureDome, false)
        return inst
    end

    inst.override_combat_fx_height = "low"

    inst.base = SpawnPrefab("devourer_turret_base")
    if inst.base ~= nil then
        inst.base.entity:SetParent(inst.entity)
        inst.base:DoTaskInTime(0, FixupSkins)
    end

    inst.syncanim = SyncAnim
    inst.syncanimpush = SyncAnimPush
    inst.triggerlight = triggerlight

    inst:AddComponent("health")
    inst.components.health:SetMaxHealth(TUNING.EYETURRET_HEALTH)
    inst.components.health:StartRegen(TUNING.EYETURRET_REGEN, 1)

    inst:AddComponent("combat")
    inst.components.combat:SetRange(TUNING.EYETURRET_RANGE)
    inst.components.combat:SetDefaultDamage(TUNING.EYETURRET_DAMAGE)
    inst.components.combat:SetAttackPeriod(TUNING.EYETURRET_ATTACK_PERIOD)
    inst.components.combat:SetRetargetFunction(1, retargetfn)
    inst.components.combat:SetKeepTargetFunction(shouldKeepTarget)
    inst.components.combat:SetShouldAggroFn(ShouldAggro)

    inst:AddComponent("inventory")
    inst:DoTaskInTime(1, EquipWeapon)

    inst:AddComponent("sanityaura")
    inst.components.sanityaura.aura = -TUNING.SANITYAURA_TINY

    inst:AddComponent("inspectable")

    -- SGeyeturret 的死亡状态会调 DropLoot，这里不给掉落表
    inst:AddComponent("lootdropper")

    inst:AddComponent("devourer_turret_data")

    inst:AddComponent("workable")
    inst.components.workable:SetWorkAction(ACTIONS.HAMMER)
    inst.components.workable:SetWorkLeft(HAMMER_HITS)
    inst.components.workable:SetOnFinishCallback(function(inst)
        inst.SoundEmitter:PlaySound("dontstarve/common/destroy_stone")
        BreakIntoItem(inst, "hammer")
    end)
    -- 只有玩家的锤子能拆：boss 砸地/激光(groundpounder、aoeutil、天体英雄)、地震等
    -- 都走 Workable:Destroy → WorkedBy，这里把非玩家的工作量挡掉
    local workable = inst.components.workable
    local original_WorkedBy = workable.WorkedBy
    workable.WorkedBy = function(workable_self, worker, numworks)
        if worker == nil or not worker:HasTag("player") then
            return
        end
        return original_WorkedBy(workable_self, worker, numworks)
    end

    local function ApplyTurretData(inst)
        local data = inst.components.devourer_turret_data
        data:ApplyStats()
        TurretData.Register(inst)
        -- 特效/能力都不存档，读档/部署/吞噬后补挂
        AttachShadowFx(inst)
        AttachShockFx(inst)
        ApplyField(inst)
        ApplyLightningBlocker(inst)
        ApplyAcidDome(inst)
        ApplyDomainFx(inst)
        -- 防结冰：把领域里已经存在的企鹅冰面/迷你冰川清掉(覆盖"先有冰、后有炮塔"和读档顺序)
        DomainGuard.ClearIceInDomain(inst)
        -- 防食人花：把领域里已有的食人花/眼球草清掉(覆盖"先有花、后有炮塔/领域扩大"和读档顺序)
        DomainGuard.ClearLureInDomain(inst)
        if inst._domainlv ~= nil then
            inst._domainlv:set(data.range_lv or 0)
        end
        -- 只有真部署(不是读档)才放展开特效：net_event 广播给各客户端，
        -- 非专用主机自己收不到，所以本地再调一次(SpawnDeployFx 内部会挡专用服)
        if inst._just_deployed then
            inst._just_deployed = nil
            -- 刚 SpawnPrefab 的实体同 tick 推 net_event，客户端可能还没建好实体/监听器；
            -- 延后一点再广播/本地播放，避免部署展开事件被丢掉。
            inst:DoTaskInTime(0.2, function()
                if not inst:IsValid() then return end
                if inst._triggerfx ~= nil then
                    inst._triggerfx:push()
                end
                SpawnDeployFx(inst)
            end)
        end
    end
    inst.ApplyTurretData = ApplyTurretData

    -- 周期任务一直挂着，各自由 tick 自己按等级空转：等级只涨不降，省掉一堆挂/摘分支
    AttachFirefighting(inst)
    inst:DoPeriodicTask(1, FarmTick)
    inst:DoPeriodicTask(1, DomainTick)

    -- 非专用主机自己这份穹顶：读档时没有部署事件，延迟兜底建(部署时 SpawnDeployFx 已经先建好)
    inst:DoTaskInTime(DOME_FALLBACK_DELAY, EnsureDome, false)

    -- 存档：组件自己存数值，读档后统一套用一次
    inst.OnLoad = ApplyTurretData

    -- 拆掉/被打爆/被移除都要把挂在领域成员身上的 quakeimmune 和位面加成摘干净
    inst.OnRemoveEntity = function(inst)
        ClearDomainMembers(inst)
    end

    inst:ListenForEvent("attacked", OnAttacked)
    inst:ListenForEvent("death", function(inst)
        -- 死亡动画 1.6 秒后才 BreakIntoItem；先置战损并摘领域标签，
        -- 保证炮塔一死就停领域能力(新落石不再被挡)。
        local data = inst.components.devourer_turret_data
        if data ~= nil then
            data.broken = true
        end
        ClearDomainMembers(inst)
        inst:DoTaskInTime(1.6, function()
            if inst:IsValid() then
                BreakIntoItem(inst, "death")
            end
        end)
    end)

    inst:SetStateGraph("SGeyeturret")
    inst:SetBrain(require("brains/eyeturretbrain"))

    return inst
end

-- ==================== 炮塔道具 ====================
local function ApplyItemTint(inst)
    local c = inst._broken ~= nil and inst._broken:value() and TurretData.TINT_BROKEN or TurretData.TINT_NORMAL
    inst.AnimState:SetMultColour(c[1], c[2], c[3], 1)
end

local function itemfn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()

    MakeInventoryPhysics(inst)

    inst.AnimState:SetBank("eyeball_turret_object")
    inst.AnimState:SetBuild("eyeball_turret_object")
    inst.AnimState:PlayAnimation("idle")

    inst:AddTag("eyeturret")
    inst:AddTag("devourer_turret_item")
    -- 唯一道具：掉进水里/虚空时由 ocean_util.SinkEntity 送回岸边，而不是直接删除
    inst:AddTag("irreplaceable")

    -- 战损时名字变成"吞噬者炮塔·战损恢复中"(displaynamefn 客户端也能读 _broken)
    inst.displaynamefn = function(inst)
        if inst._broken ~= nil and inst._broken:value() then
            return STRINGS.DP_DevourerPack.TURRET_BROKEN_NAME
        end
    end

    inst._broken = net_bool(inst.GUID, "devourer_turret_item._broken", "devourer_turret_brokendirty")
    inst:ListenForEvent("devourer_turret_brokendirty", ApplyItemTint)

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        ApplyItemTint(inst)
        return inst
    end

    inst:AddComponent("inspectable")
    inst:AddComponent("inventoryitem")
    -- 不调用 SetSinks(true)：炮塔是唯一道具，掉水里要漂着而不是沉下去被系统删除
    inst.components.inventoryitem:SetSinks(false)
    -- 图标用官方眼球炮塔原图(黑化版太沉)；"是吞噬者的那台"靠名字 + 物品格黑雾特效认
    -- (黑雾覆盖层见 init/ui_patches.lua 的 SHADOWFX_ITEMS)
    inst.components.inventoryitem.atlasname = "images/inventoryimages.xml"
    inst.components.inventoryitem.imagename = "eyeturret_item"

    inst:AddComponent("devourer_turret_data")

    inst:AddComponent("deployable")
    inst.components.deployable.ondeploy = ondeploy
    -- 战损中让部署失败(带剩余时间提示)，不要"动作成功但什么都没发生"，
    -- 否则道具容易在收尾时被丢到地上/水里。
    -- 注意这里必须返回 true：官方 ACTIONS.DEPLOY.fn 拿到 false 且没有 reason 时，
    -- 会按 ACTIONFAIL 播报一句通用的"我做不到"，把我们的倒计时气泡盖掉。
    -- 返回 true 就等于"这次部署我已经处理完了"，物品是调用方从身上取出来的，得自己塞回去。
    local deployable = inst.components.deployable
    local original_Deploy = deployable.Deploy
    deployable.Deploy = function(dpl, pt, deployer, rot)
        local data = dpl.inst.components.devourer_turret_data
        if data ~= nil and data.broken then
            SayBrokenTime(dpl.inst, deployer)
            -- 和 ACTIONS.DEPLOY.fn 失败分支一样的取处：先看玩家物品栏，再看他正在操作的容器
            local container = deployer ~= nil and (deployer.components.inventory or deployer.components.container) or nil
            if container ~= nil then
                container:GiveItem(dpl.inst)
            end
            return true
        end
        return original_Deploy(dpl, pt, deployer, rot)
    end

    -- 和部署体一样的黑雾(背包里/容器里不会显示，拿在手上或丢在地上能看出来)，道具小一点
    AttachShadowFx(inst, 0.5)

    MakeHauntableLaunch(inst)

    return inst
end

local function PlacerPostInit(inst)
    inst.AnimState:OverrideSymbol("horn", "eyeball_turret_base", "horn")
    local c = TurretData.TINT_NORMAL
    inst.AnimState:SetMultColour(c[1], c[2], c[3], 1)
end

-- ==================== 炮塔底座(黑化版，替代官方底座) ====================
local BASE_ASSETS =
{
    Asset("ANIM", "anim/eyeball_turret_base.zip"),
}

local function basefn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()

    inst.AnimState:SetBank("eyeball_turret_base")
    inst.AnimState:SetBuild("eyeball_turret_base")
    inst.AnimState:PlayAnimation("idle_loop")

    local c = TurretData.TINT_NORMAL
    inst.AnimState:SetMultColour(c[1], c[2], c[3], 1)

    inst:AddTag("DECOR")

    inst.entity:SetPristine()

    return inst
end

return Prefab("devourer_turret_item", itemfn, ASSETS, PREFABS),
    Prefab("devourer_turret", turretfn, ASSETS, PREFABS),
    Prefab("devourer_turret_base", basefn, BASE_ASSETS),
    MakePlacer("devourer_turret_item_placer", "eyeball_turret", "eyeball_turret", "idle_place", nil, nil, nil, nil, nil, nil, PlacerPostInit)
