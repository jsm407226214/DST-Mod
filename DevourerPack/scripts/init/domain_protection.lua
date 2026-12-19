-- ============================================
-- 炮塔领域的"不生成"拦截(世界事件)
-- 地表蚁狮陷坑(quake_lv，刮地皮头盔)：陷坑不在领域内生成。
--   官方吞建筑是陷坑自己 startcollapse 时做的(antlion_sinkhole.lua donextcollapse)，
--   陷坑不生成就不会吞任何东西，所以这里只拦"生成"，不拦建筑被拆。
-- 地下小地震(cavequake_lv，石支柱)：普通碎石由 devourer_turret.lua 的 quakeimmune 逐实体挡，
--   并且在本文件按落点同 tick 删除，保证领域内不落石头。
-- 地下大地震(bigquake_lv，绝望石支柱)：cavein_boulder 不在领域(含破坏半径 padding)内保留。
-- 防结冰(龙鳞火炉)：企鹅冰面 / 迷你冰川(见 components/devourer/domain_guard.lua)
-- ============================================
local TurretData = require("components/devourer_turret_data")
local DomainGuard = require("components/devourer/domain_guard")

-- 陷坑自身的 collapse 波及半径是 3.5，但实际拦到中心外 2 格左右就够了(用户实测口径)，
-- padding 太大反而会把领域外一圈正常会生成的陷坑也吃掉。
local SINKHOLE_BLOCK_PADDING = 2

-- ===== 蚁狮地表陷坑(quake_lv，刮地皮头盔)=====
-- 官方 SinkholeSpawner.SpawnSinkhole 是公开方法，但位置筛选 IsValidSinkholePosition 是
-- 文件内 local(sinkholespawner.lua:148)，外面补不了条件；所以"有刮地皮头盔领域"时
-- 走一份带领域判定的拷贝，其余时候原样调官方，避免跟着官方逻辑漂移。
-- 石支柱的 cavequake_lv 只管地下，不参与这里的判定。
AddComponentPostInit("sinkholespawner", function(self)
    local old_SpawnSinkhole = self.SpawnSinkhole
    function self:SpawnSinkhole(spawnpt)
        if spawnpt == nil or not TurretData.HasAnyDomain("quake_lv") then
            return old_SpawnSinkhole(self, spawnpt)
        end

        local S = TUNING.ANTLION_SINKHOLE
        local x = GetRandomWithVariance(spawnpt.x, S.RADIUS)
        local z = GetRandomWithVariance(spawnpt.z, S.RADIUS)

        -- 与官方 sinkholespawner.lua:148-176 一致，只多一条带波及半径的领域判定
        local function IsValidSinkholePosition(offset)
            local x1, z1 = x + offset.x, z + offset.z
            if TurretData.IsPointInDomain(x1, z1, "quake_lv", SINKHOLE_BLOCK_PADDING) then
                return false
            end
            local tile = TheWorld.Map:GetTileAtPoint(x1, 0, z1)
            if TileGroupManager:IsTemporaryTile(tile) and tile ~= WORLD_TILES.FARMING_SOIL then
                return false
            end
            if #TheSim:FindEntities(x1, 0, z1, S.RADIUS * 1.9, { "antlion_sinkhole_blocker" }) > 0 then
                return false
            end
            for dx = -1, 1 do
                for dz = -1, 1 do
                    if not TheWorld.Map:IsPassableAtPoint(x1 + dx * S.RADIUS, 0, z1 + dz * S.RADIUS, false, true) then
                        return false
                    end
                end
            end
            return true
        end

        local offset = Vector3(0, 0, 0)
        offset =
            IsValidSinkholePosition(offset) and offset or
            FindValidPositionByFan(math.random() * TWOPI, S.RADIUS * 1.8 + math.random(), 9, IsValidSinkholePosition) or
            FindValidPositionByFan(math.random() * TWOPI, S.RADIUS * 2.9 + math.random(), 17, IsValidSinkholePosition) or
            FindValidPositionByFan(math.random() * TWOPI, S.RADIUS * 3.9 + math.random(), 17, IsValidSinkholePosition) or
            nil

        if offset ~= nil then
            local sinkhole = SpawnPrefab("antlion_sinkhole")
            sinkhole.Transform:SetPosition(x + offset.x, 0, z + offset.z)
            sinkhole:PushEvent("startcollapse")
        end
    end
end)

-- ===== 企鹅冰面 / 迷你冰川 =====
-- 生成后按落点判定：在防结冰领域里就清掉(冰面移出世界、冰川删除)。
-- 落点由 penguinspawner 在 SpawnPrefab 之后立刻 SetPosition，所以等一帧再取坐标。
local function GuardIceSpawn(inst, disable_fn)
    if not TheWorld.ismastersim then
        return
    end
    inst:DoTaskInTime(0, function()
        if not inst:IsValid() then
            return
        end
        local x, _, z = inst.Transform:GetWorldPosition()
        if TurretData.IsPointInDomain(x, z, "ice_lv") then
            disable_fn(inst)
        end
    end)
end

AddPrefabPostInit("penguin_ice", function(inst)
    GuardIceSpawn(inst, DomainGuard.DisablePenguinIce)
end)

AddPrefabPostInit("rock_ice", function(inst)
    GuardIceSpawn(inst, DomainGuard.RemoveIceRock)
end)

-- ===== 青蛙雨 =====
-- 官方 FrogRain 的生成点筛选是文件内 local(components/frograin.lua 的 GetSpawnPoint)，
-- 没有可拦截的公开方法；但每只青蛙生成后都会走公开的 StartTracking。
-- 青蛙雨青蛙在 StartTracking 时已经处于 y=35 的下落状态，落点在防雨领域内就直接删掉，不进入追踪表。
-- 能力来源与防雨/防酸雨相同：暗影伞(acid_lv)。
AddComponentPostInit("frograin", function(self)
    local old_StartTracking = self.StartTracking
    function self:StartTracking(target)
        if target ~= nil and target:IsValid() and target:HasTag("frog") then
            local x, y, z = target.Transform:GetWorldPosition()
            if y > 20 and TurretData.IsPointInDomain(x, z, "acid_lv") then
                target:Remove()
                return
            end
        end
        return old_StartTracking(self, target)
    end
end)

-- ===== 地下小地震 / 大地震：落石不落入领域 =====
-- 官方 quaker 的落点 GetSpawnPoint 是文件内 local，没有"生成前"接缝；但碎石生成后
-- 会在 y=35 下落，这里按最终落点判定并同 tick 删除(和青蛙雨同一套路，领域内不会落地)。
-- 小地震的 loot 是普通物品，SpawnDebris 会设置 _restorepickup=true / persists=false / y=35，
-- 用这三条区分普通采矿掉落，避免误删采矿/其他来源。
local QUAKE_ITEM_PREFABS = {
    "rocks", "flint", "goldnugget", "nitre", "redgem", "bluegem", "marble",
    "moonglass", "rock_avocado_fruit",
}
-- cavein_boulder 落地时用 FindEntities(..., 2, ...) 拆 workable；判定加上这个半径，
-- 避免落点在领域外、破坏范围却吃到领域边缘。
local HEAVY_QUAKE_PADDING = 2

local function GuardQuakeItem(inst)
    if not TheWorld.ismastersim then
        return
    end
    inst:DoTaskInTime(0, function()
        if not inst:IsValid() or inst._restorepickup ~= true or inst.persists ~= false then
            return
        end
        local x, y, z = inst.Transform:GetWorldPosition()
        if y ~= nil and y > 20 and TurretData.IsPointInDomain(x, z, "cavequake_lv") then
            inst:Remove()
        end
    end)
end

for _, prefab in ipairs(QUAKE_ITEM_PREFABS) do
    AddPrefabPostInit(prefab, GuardQuakeItem)
end

AddPrefabPostInit("cavein_boulder", function(inst)
    if not TheWorld.ismastersim then
        return
    end
    inst:DoTaskInTime(0, function()
        if not inst:IsValid() or inst.persists ~= false then
            return
        end
        local x, y, z = inst.Transform:GetWorldPosition()
        if y ~= nil and y > 20 and TurretData.IsPointInDomain(x, z, "bigquake_lv", HEAVY_QUAKE_PADDING) then
            inst:Remove()
        end
    end)
end)

-- ===== 亮茄寄生(亮茄工具套装 2 件 → husk_guard)=====
-- 官方分两段：上游 FindHerd / FindWildPatch 选的是"整片种植区 / 一整片野生作物"，
-- 一个种植区可能一半在领域内一半在外，拦上游会连领域外的作物一起废掉；所以拦最终落点。
-- 下游只有两个公开方法：
--   SpawnPlant   —— 玩家看不见目标时直接寄生(离屏路径)
--   SpawnGestalt —— 从裂隙吐虚影、或虚影从屏幕外走过去(会带着 plant_target 再落地)
-- 拦这两个等于覆盖官方所有寄生入口，且不用去碰对方文件内的 local 函数。
local LUNARTHRALL_BLOCK_PADDING = SINKHOLE_BLOCK_PADDING

local function IsPlantInDomain(target)
    if target == nil or not target:IsValid() or target.Transform == nil then
        return false
    end
    local x, _, z = target.Transform:GetWorldPosition()
    return TurretData.IsPointInDomain(x, z, "husk_guard", LUNARTHRALL_BLOCK_PADDING)
end

AddComponentPostInit("lunarthrall_plantspawner", function(self)
    if not TheWorld.ismastersim then
        return
    end
    local old_SpawnPlant = self.SpawnPlant
    if old_SpawnPlant ~= nil then
        self.SpawnPlant = function(s, target, ...)
            if IsPlantInDomain(target) then
                return nil
            end
            return old_SpawnPlant(s, target, ...)
        end
    end
    local old_SpawnGestalt = self.SpawnGestalt
    if old_SpawnGestalt ~= nil then
        self.SpawnGestalt = function(s, target, rift, ...)
            if IsPlantInDomain(target) then
                return nil
            end
            return old_SpawnGestalt(s, target, rift, ...)
        end
    end
end)

-- ===== 冰眼领域内植物不自燃(has_crystaleye，恒温档也带这个字段) =====
-- 官方自燃的唯一入口是 wildfires.lua:94 调 burnable:StartWildfire()，
-- 候选筛选 CheckValidWildfireStarter 里只有一条温度门槛 GetTemperatureAtXZ <= 80。
-- 而冰眼是"世界温度 -10"的相对偏置：夏天正午世界温度能到 95~100，减 10 仍是 85~90，挡不住。
-- 所以在入口兜一层：领域内直接不进入 smolder。只挡自燃，
-- 闪电/火把/controlled burn 走的是 burnable:Ignite，不受影响。
-- 用共享函数而不是逐实例闭包：全世界几万个可燃物，一物一闭包太费内存。
local _orig_StartWildfire

local function GuardedStartWildfire(self, ...)
    local inst = self.inst
    if inst ~= nil and inst:IsValid() and inst.Transform ~= nil then
        local x, _, z = inst.Transform:GetWorldPosition()
        if TurretData.IsPointInDomain(x, z, "has_crystaleye") then
            return
        end
    end
    return _orig_StartWildfire(self, ...)
end

AddComponentPostInit("burnable", function(self)
    if not TheWorld.ismastersim then
        return
    end
    if _orig_StartWildfire == nil then
        _orig_StartWildfire = self.StartWildfire
    end
    if _orig_StartWildfire ~= nil and self.StartWildfire == _orig_StartWildfire then
        self.StartWildfire = GuardedStartWildfire
    end
end)

-- ===== 食人花 / 眼球草(lure_guard，食人花种子)=====
-- 三条入口都堵：
--   1) 种子部署：官方 lureplant_bulb.lua 的 ondeploy 里直接 SpawnPrefab("lureplant")，
--      在 Deploy 之前拦(和炮塔战损部署同一个套路：返回 true + 把物品塞回身上 + 气泡提示原因，
--      不返回 false 免得被 ACTIONS.DEPLOY.fn 播报通用的"我做不到"把提示盖掉)；
--   2) 食人花本体：任何来源(野生/读档/其他模组)在领域里出现 → 下一帧拔掉(连同它手下的眼球草)；
--      先有花再有炮塔/领域扩大的情况由 DomainGuard.ClearLureInDomain 在部署/读档/吞噬时扫一遍；
--   3) 眼球草：领域外的食人花靠 minionspawner 在半径 11 内挑点长眼球草，这里把落在领域内的候选点
--      剔掉(与官方"候选点不够就缩 maxminions、重建 freepositions"一致)；读档带回来的旧落点在
--      GetSpawnLocation 再挡一次，兜底再加一道生成后按落点判定删除。
AddPrefabPostInit("lureplantbulb", function(inst)
    if not TheWorld.ismastersim then
        return
    end
    local deployable = inst.components ~= nil and inst.components.deployable or nil
    if deployable == nil then
        return
    end
    local original_Deploy = deployable.Deploy
    deployable.Deploy = function(dpl, pt, deployer, rot)
        if pt ~= nil and TurretData.IsPointInDomain(pt.x, pt.z, "lure_guard") then
            if deployer ~= nil and deployer.components.talker ~= nil then
                deployer.components.talker:Say(STRINGS.DP_DevourerPack.LURE_PLANT_BLOCKED)
            end
            local container = deployer ~= nil and (deployer.components.inventory or deployer.components.container) or nil
            if container ~= nil then
                container:GiveItem(dpl.inst)
            end
            return true
        end
        return original_Deploy(dpl, pt, deployer, rot)
    end
end)

AddPrefabPostInit("lureplant", function(inst)
    if not TheWorld.ismastersim then
        return
    end
    inst:DoTaskInTime(0, function()
        if not inst:IsValid() then
            return
        end
        local x, _, z = inst.Transform:GetWorldPosition()
        if TurretData.IsPointInDomain(x, z, "lure_guard") then
            DomainGuard.RemoveLure(inst)
        end
    end)
end)

AddPrefabPostInit("eyeplant", function(inst)
    if not TheWorld.ismastersim then
        return
    end
    inst:DoTaskInTime(0, function()
        if not inst:IsValid() then
            return
        end
        local x, _, z = inst.Transform:GetWorldPosition()
        if TurretData.IsPointInDomain(x, z, "lure_guard") then
            inst:Remove()
        end
    end)
end)

AddComponentPostInit("minionspawner", function(self)
    if not TheWorld.ismastersim then
        return
    end
    local original_MakeSpawnLocations = self.MakeSpawnLocations
    if original_MakeSpawnLocations ~= nil then
        self.MakeSpawnLocations = function(s, ...)
            local positions = original_MakeSpawnLocations(s, ...)
            if positions == nil then
                return nil
            end
            local valid = {}
            for _, pos in ipairs(positions) do
                if not TurretData.IsPointInDomain(pos.x, pos.z, "lure_guard") then
                    table.insert(valid, pos)
                end
            end
            if #valid == #positions then
                return positions
            end
            if #valid == 0 then
                return nil
            end
            -- 和官方 MakeSpawnLocations 收尾一致：候选点不够就按实际数量缩 maxminions 并重建编号表
            s.maxminions = #valid
            local freepositions = {}
            for i = 1, #valid do
                freepositions[i] = i
            end
            s.freepositions = freepositions
            return valid
        end
    end
    -- 读档带回来的 minionpositions 可能是领域还没建之前的旧落点：取点时再挡一次
    local original_GetSpawnLocation = self.GetSpawnLocation
    if original_GetSpawnLocation ~= nil then
        self.GetSpawnLocation = function(s, num)
            local pos = original_GetSpawnLocation(s, num)
            if pos ~= nil and TurretData.IsPointInDomain(pos.x, pos.z, "lure_guard") then
                return nil
            end
            return pos
        end
    end
end)
