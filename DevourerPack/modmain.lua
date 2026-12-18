GLOBAL.setmetatable(env, { __index = function(t, k) return GLOBAL.rawget(GLOBAL, k) end })

-- ============================================
-- 核心配置与资源导入
-- ============================================
modimport("scripts/add_tunings.lua")
modimport("scripts/language/language.lua")
modimport("scripts/add_assets.lua")

AddReplicableComponent("devourer")
modimport("scripts/add_recipes.lua")
modimport("scripts/add_containers.lua")
modimport("scripts/add_actions.lua")
modimport("scripts/add_sgs.lua")
modimport("scripts/add_keybind.lua")

-- 女王火炬：让吞噬者背包也参与官方的 FindClosestQueenTorch 判定
-- (暗影生物退避、方尖碑降下、查理竞技场等效果全部复用官方逻辑)
local QueenTorchAura = require("components/devourer/queen_torch_aura")
local G = GLOBAL
local queen_torch_hook_installed = false
AddSimPostInit(function()
    if queen_torch_hook_installed then return end
    queen_torch_hook_installed = true

    local original_find = rawget(G, "FindClosestQueenTorch")
    local original_find_at = rawget(G, "FindClosestQueenTorchAtXZ")

    G.FindClosestQueenTorchAtXZ = function(x, z)
        local torch = original_find_at and original_find_at(x, z) or nil
        return torch or QueenTorchAura.FindClosestAtXZ(x, z)
    end

    G.FindClosestQueenTorch = function(inst)
        local torch = original_find and original_find(inst) or nil
        if torch then return torch end
        -- 官方原版在没有女王火炬时会在 FindClosestQueenTorch 里提前 return nil，
        -- 我们的补丁为了再查一次自己的光环会继续往下走；所以这里必须自己挡住
        -- 没有 Transform / 已失效的调用方(RunAway 的 getfn、查理竞技场、夜影怪等都会传实体或候选进来)
        if inst == nil or inst.Transform == nil then
            return nil
        end
        local x, _, z = inst.Transform:GetWorldPosition()
        return QueenTorchAura.FindClosestAtXZ(x, z)
    end
end)

-- ============================================
-- 初始化补丁(按功能分门别类放在 scripts/init/)
-- ============================================
modimport("scripts/init/pigking.lua")
modimport("scripts/init/devourer_items_init.lua")
modimport("scripts/init/ui_patches.lua")
modimport("scripts/init/combat_patches.lua")
modimport("scripts/init/creature_patches.lua")
modimport("scripts/init/domain_protection.lua")
modimport("scripts/init/medal_compat.lua")
modimport("scripts/init/um_compat.lua")
modimport("scripts/init/turret_defense.lua")
modimport("scripts/init/wind_glide.lua")
modimport("scripts/init/tag_optimization.lua")
modimport("scripts/init/network_rpc.lua")
modimport("scripts/init/mapteleport.lua")
modimport("scripts/init/other_patches.lua")
modimport("scripts/init/stat_write_watch.lua")
modimport("scripts/init/reskin_tool.lua")
modimport("scripts/init/float_button.lua")

-- ============================================
-- 测试模块（控制台命令，常驻注册）
-- 调试日志搬进面板后，启动时已经没法靠 TUNING.DEVOURER_DEBUG 判断要不要挂，
-- 所以这里始终加载；每条命令自己检查开关，没开就只提示一句、不执行。
-- ============================================
modimport("scripts/devourer_test.lua")


-- ===== 服务端：放行余烬进入该背包 =====
local Container = require("components/container")

local function CanHoldEmbers(self, item)
    return self.inst:HasTag("devourer_pack_willow_ember")
        and item ~= nil
        and item.components ~= nil
        and item.components.inventoryitem ~= nil
        and item.components.inventoryitem.canonlygoinpocket
end

local old_CanTakeItemInSlot = Container.CanTakeItemInSlot
function Container.CanTakeItemInSlot(self, item, slot)
    if CanHoldEmbers(self, item) then
        -- 原函数逻辑，仅跳过 canonlygoinpocket 检查
        return item.components.inventoryitem.cangoincontainer
            and (not item.components.inventoryitem.canonlygoinpocketorpocketcontainers
                    or self.inst.components.inventoryitem and self.inst.components.inventoryitem.canonlygoinpocket)
            and not self.readonlycontainer
            and (slot == nil or (slot >= 1 and slot <= self.numslots))
            and not (GetGameModeProperty("non_item_equips") and item.components.equippable ~= nil)
            and (self.itemtestfn == nil or self:itemtestfn(item, slot))
    end
    return old_CanTakeItemInSlot(self, item, slot)
end

local old_ShouldPrioritizeContainer = Container.ShouldPrioritizeContainer
function Container.ShouldPrioritizeContainer(self, item)
    if CanHoldEmbers(self, item) then
        return self.priorityfn ~= nil
            and item.components.inventoryitem.cangoincontainer
            and not self.readonlycontainer
            and not (GetGameModeProperty("non_item_equips") and item.components.equippable ~= nil)
            and (self:priorityfn(item))
    end
    return old_ShouldPrioritizeContainer(self, item)
end

-- ===== 3. 客户端：让拖拽 UI 也放行(否则客户端会拒绝拖入)=====
local ContainerReplica = require("components/container_replica")

local function ReplicaCanHoldEmbers(self, item)
    return self.inst:HasTag("devourer_pack_willow_ember")
        and item ~= nil
        and item.replica ~= nil
        and item.replica.inventoryitem ~= nil
        and item.replica.inventoryitem:CanOnlyGoInPocket()
end

local old_ReplicaCanTakeItemInSlot = ContainerReplica.CanTakeItemInSlot
function ContainerReplica.CanTakeItemInSlot(self, item, slot)
    if ReplicaCanHoldEmbers(self, item) then
        return item.replica.inventoryitem:CanGoInContainer()
            and (not item.replica.inventoryitem:CanOnlyGoInPocketOrPocketContainers()
                    or self.inst.replica.inventoryitem and self.inst.replica.inventoryitem:CanOnlyGoInPocket())
            and not self:IsReadOnlyContainer()
            and not (GetGameModeProperty("non_item_equips") and item.replica.equippable ~= nil)
            and (self.itemtestfn == nil or self:itemtestfn(item, slot))
    end
    return old_ReplicaCanTakeItemInSlot(self, item, slot)
end

-- ===== 4. 修复：余烬进背包时官方 topocket 把容器当 owner 崩溃 =====
-- 在物品进容器前把 item._owner 预置为容器实体，官方判定 owner 未变化，
-- 即跳过 updatespells / WatchSkillRefresh_Server(容器里本就不施法，无需刷新)。
-- 从背包拿回口袋时 owner 变回玩家 ≠ _owner，技能刷新照常执行。
local old_GiveItem = Container.GiveItem
function Container.GiveItem(self, item, ...)
    if item ~= nil and item.components ~= nil and item.components.inventoryitem ~= nil
        and item.components.inventoryitem.canonlygoinpocket
        and item:HasTag("willow_ember") then
        item._owner = self.inst
    end
    return old_GiveItem(self, item, ...)
end
