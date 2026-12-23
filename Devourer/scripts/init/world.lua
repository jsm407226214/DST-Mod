local devourer_utils = require('devourer_utils')

local SKELETON_PREFABS = {
    "skeleton",
    "scorched_skeleton",
    "skeleton_notplayer_1"
}

-- ============================================================
-- 安全落点检测
-- 矮坟不能生成在树、岩石、建筑等有碰撞体积的实体旁边，
-- 否则玩家会被挡住无法靠近砸坟（例如永不妥协「连帽森林」的不可破坏大树）。
-- ============================================================
local GRAVE_CLEAR_RADIUS = 3.5      -- 矮坟周围要求无 blocker 的半径
local RING_SAMPLE_RADIUS = 2.0      -- 落点周围可通行性采样半径（避免贴海/岩浆边）
local RING_SAMPLE_DIRS = 8

-- 附近是否有阻挡实体（DST 里树/石头/建筑等有碰撞体积的实体都带 blocker 标签）
local function HasBlockerNear(x, z, radius)
    -- 引擎按实体中心距离筛选，查询时放宽 MAX_PHYSICS_RADIUS，再按各自实际碰撞半径精确判断，
    -- 避免碰撞体积很大的树/物体中心在圈外、边缘却已经挡路的情况。
    for _, v in ipairs(TheSim:FindEntities(x, 0, z, radius + MAX_PHYSICS_RADIUS, nil, { "INLIMBO", "NOCLICK" }, { "blocker", "tree" })) do
        if v:IsValid()
            and not v:HasTag("INLIMBO")
            and not v:HasTag("NOCLICK")
            and not v:HasTag("playerghost") then
            local range = radius + v:GetPhysicsRadius(0)
            if v:GetDistanceSqToPoint(x, 0, z) < range * range then
                return true
            end
        end
    end
    return false
end

-- 判断 (x, z) 是否适合作为落点：地面可通行、周围一圈也可通行、附近无阻挡实体
local function IsClearSpawnSpot(x, z, clear_radius, ring_radius)
    local map = TheWorld ~= nil and TheWorld.Map or nil
    if map == nil or not map:IsPassableAtPoint(x, 0, z) then
        return false
    end
    if map:IsPointNearHole(Vector3(x, 0, z), 1) then
        return false
    end
    if ring_radius ~= nil and ring_radius > 0 then
        for i = 0, RING_SAMPLE_DIRS - 1 do
            local theta = (i / RING_SAMPLE_DIRS) * TWOPI
            if not map:IsPassableAtPoint(x + ring_radius * math.cos(theta), 0, z + ring_radius * math.sin(theta)) then
                return false
            end
        end
    end
    if clear_radius ~= nil and clear_radius > 0 and HasBlockerNear(x, z, clear_radius) then
        return false
    end
    return true
end

-- 从世界拓扑节点中挑选一个空旷的安全落点；找不到返回 nil（调用方走原随机逻辑兜底）
local function FindSafeGravePoint(mainland_only)
    local topology = TheWorld ~= nil and TheWorld.topology or nil
    local nodes = topology ~= nil and topology.nodes or nil
    local map = TheWorld ~= nil and TheWorld.Map or nil
    if nodes == nil or map == nil then
        return nil
    end

    local centers = {}
    for _, node in ipairs(nodes) do
        if node.type ~= NODE_TYPE.SeparatedRoom and map:IsPassableAtPoint(node.x, 0, node.y) then
            -- 官方用 not_mainland 标记月岛/猴岛/隐士岛等外岛，随机事件只应落在主大陆
            local is_mainland = not mainland_only
                or node.tags == nil
                or not table.contains(node.tags, "not_mainland")
            if is_mainland then
                table.insert(centers, { x = node.x, z = node.y })
            end
        end
    end
    if #centers == 0 then
        return nil
    end

    -- 打乱节点顺序，避免总是从同一片区域开始找
    for i = #centers, 2, -1 do
        local j = math.random(i)
        centers[i], centers[j] = centers[j], centers[i]
    end

    -- 先按完整安全半径找；找不到再逐步放宽，保证极端地图也一定能生成
    local try_count = math.min(#centers, 40)
    for _, clear_radius in ipairs({ GRAVE_CLEAR_RADIUS, GRAVE_CLEAR_RADIUS - 1, 1.5 }) do
        for i = 1, try_count do
            local c = centers[i]
            if IsClearSpawnSpot(c.x, c.z, clear_radius, RING_SAMPLE_RADIUS) then
                return Point(c.x, 0, c.z)
            end
            -- 节点中心可能刚好落在树丛里，在中心周围再找一圈
            for _, r in ipairs({ 2.5, 5 }) do
                local offset = FindValidPositionByFan(
                    math.random() * TWOPI,
                    r,
                    12,
                    function(off)
                        return IsClearSpawnSpot(c.x + off.x, c.z + off.z, clear_radius, RING_SAMPLE_RADIUS)
                    end
                )
                if offset ~= nil then
                    return Point(c.x + offset.x, 0, c.z + offset.z)
                end
            end
        end
    end

    return nil
end

-- 设置坟墓的特殊掉落和一些设置
local function SetGraveDevourerHand(inst)
    inst.is_devourer_hand_grave = true
    if inst.components.lootdropper ~= nil then
        inst.components.lootdropper:SetLoot({})          -- 清空默认掉落
        inst.components.lootdropper:AddChanceLoot("devourer_hand", 1.0)  -- 100% 掉落
    end
    -- 恢复检查描述
    if not inst.components.inspectable then
        inst.AddComponent("inspectable")
    end
    inst.components.inspectable.description = STRINGS.DEVOURER_ITEM.HAND.GRAVE_INSPECT
    
    inst.shadow_fx = SpawnPrefab("tophat_shadow_fx") -- 设置特效
    inst.shadow_fx.entity:SetParent(inst.entity)

    -- 官方发光特效：以坟墓为中心的大范围光源（不引入任何自制图片资源）
    -- 真实照明用引擎原生 Light（客户端自动同步），可见光球用官方 atrium_light_light
    if not inst.Light then
        inst.entity:AddLight()
    end
    inst.Light:SetRadius(9)
    inst.Light:SetFalloff(1) -- falloff 用 1，别用 0.9 以下，否则光斑边缘会糊开
    inst.Light:SetIntensity(0.9)
    inst.Light:SetColour(200 / 255, 140 / 255, 140 / 255) -- 沿用官方 atrium_light 的暖色
    inst.Light:Enable(true)

    if inst.devourer_light_fx == nil then
        inst.devourer_light_fx = SpawnPrefab("atrium_light_light") -- 官方光球动画 FX
        inst.devourer_light_fx.entity:SetParent(inst.entity)
        -- SetParent 的子实体不会随父实体自动移除，坟墓被拆/挖时手动清掉光球
        inst:ListenForEvent("onremove", function()
            if inst.devourer_light_fx ~= nil then
                inst.devourer_light_fx:Remove()
                inst.devourer_light_fx = nil
            end
        end)
    end
end
-- 生成特殊坟墓和骷髅
local function SpawnGraveWithSkeletons(pt)
    -- 生成坟墓
    local grave = SpawnPrefab("shallow_grave_player")
    grave.Transform:SetPosition(pt.x, 0, pt.z)
    -- 标记为特殊坟墓，并强制只掉落 devourer_hand
    SetGraveDevourerHand(grave)
    
    -- 生成三个骷髅（保持固定等分角度）
    local angle_offset = math.random() * 2 * PI
    local radius = 2.5
    
    for i = 1, 3 do
        local angle = angle_offset + (i-1) * (2*PI/3)
        local offset = Vector3(radius * math.cos(angle), 0, radius * math.sin(angle))
        local skeleton_prefab = SKELETON_PREFABS[i] or SKELETON_PREFABS[1]
        
        local skeleton = SpawnPrefab(skeleton_prefab)
        skeleton.Transform:SetPosition(pt.x + offset.x, 0, pt.z + offset.z)
        skeleton.Transform:SetRotation(angle * RADIANS)
    end
end

-- 修改 shallow_grave_player 的 OnSave 和 OnLoad
AddPrefabPostInit("shallow_grave_player", function(inst)
    -- 双端都在创建阶段挂好 Light 组件，客户端才有对应实体可同步光照；普通坟墓默认不亮
    if not inst.Light then
        inst.entity:AddLight()
        inst.Light:Enable(false)
    end

    if not TheWorld.ismastersim then
        return
    end

    -- 保存时记录是否是特殊坟墓
    local old_OnSave = inst.OnSave
    inst.OnSave = function(inst, data)
        if old_OnSave then old_OnSave(inst, data) end
        data.is_devourer_hand_grave = inst.is_devourer_hand_grave
    end

    -- 加载时恢复掉落逻辑
    local old_OnLoad = inst.OnLoad
    inst.OnLoad = function(inst, data)
        if old_OnLoad then old_OnLoad(inst, data) end
        if data and data.is_devourer_hand_grave then
            SetGraveDevourerHand(inst)
        end
    end
end)

-- 初始生成特殊坟墓
AddPrefabPostInit("world", function(inst)
    if not TheWorld.ismastersim then
        return
    end
    
    if inst.components.devourer_world_event == nil then
        inst:AddComponent("devourer_world_event")
    end

    inst:DoTaskInTime(1, function()
        if inst.devourer_world_event:Get("first_devourer_hand") ~= true then
            inst.devourer_world_event:Set("first_devourer_hand", true)
            
            -- 只落在主大陆，排除月岛/猴岛/隐士岛等外岛（官方 not_mainland 标签）
            -- 优先在空旷、周围无 blocker 的安全点生成，避免被树/岩石/不可破坏物卡住
            local pt = FindSafeGravePoint(true)
            if pt == nil then
                pt = devourer_utils.GetRandomPoint(inst, nil, false, true)
            end
            if pt and pt.x then
                SpawnGraveWithSkeletons(pt)
            end
        end
    end)
end)