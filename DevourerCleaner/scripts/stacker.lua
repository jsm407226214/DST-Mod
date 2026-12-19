--[[
吞噬清理 · 自动堆叠子系统（可选，默认关闭）
================================================
只做两件安全的事：
  1) 地面扫描合堆：找附近同类可堆叠物品合并，减少实体数；
  2) FlingItem hook：掉落物 0.4 秒后就近合堆。
不接 Beard/Trader 等扩展 hook（签名跨版本不稳，收益低）。

可堆叠判定条件：同类 prefab + 同皮肤 + 同 lockerid + 都未满 + 非 INLIMBO。
带 health / mine 的特殊物不参与。所有 hook 用 pcall 包裹，出错也不影响清理主功能。
]]

local Stacker = {}
local installed = false
local SCAN_DIST = 4.5 -- 合堆搜索半径（格）

-- 能否作为合堆的源/目标
local function CanStack(inst)
    return inst ~= nil and inst:IsValid()
        and inst.components.stackable ~= nil
        and not inst.components.stackable:IsFull()
        and not inst:HasTag("INLIMBO")
        and inst.components.health == nil
        and inst.components.mine == nil
end

-- 两件物品能否合并成一堆
local function CanMerge(a, b)
    if a == b or not CanStack(a) or not CanStack(b) then
        return false
    end
    if a.prefab ~= b.prefab then
        return false
    end
    if a.skinname ~= b.skinname or a.lockerid ~= b.lockerid then
        return false
    end
    return true
end

local function DoStackAround(inst)
    local ok = _G.pcall(function()
        if inst == nil or not inst:IsValid() then
            return
        end
        local x, y, z = inst.Transform:GetWorldPosition()
        local ents = _G.TheSim:FindEntities(x, y, z, SCAN_DIST,
            { "_inventoryitem" }, { "INLIMBO", "NOCLICK", "catchable", "fire" })
        for _, src in _G.pairs(ents) do
            if CanStack(src) then
                for _, dst in _G.pairs(ents) do
                    if CanMerge(src, dst) then
                        dst.components.stackable:Put(src)
                        break -- src 已被并入 dst，跳出内层
                    end
                end
            end
        end
    end)
    return ok
end

-- 安装堆叠（幂等）。只在 ismastersim 环境调用。
function Stacker.Install()
    if installed then
        return
    end
    installed = true

    -- FlingItem hook：官方当前签名为 (loot, pt)，第3参 bouncedcb 兼容旧版透传
    local LootDropper = _G.require("components/lootdropper")
    if LootDropper ~= nil and LootDropper.FlingItem ~= nil then
        local old_FlingItem = LootDropper.FlingItem
        function LootDropper:FlingItem(loot, pt, bouncedcb)
            local ok = _G.pcall(function()
                if loot ~= nil and loot:IsValid() and (self.inst:IsValid() or pt ~= nil) then
                    -- 原逻辑照常执行（透传全部参数），延迟合堆
                    old_FlingItem(self, loot, pt, bouncedcb)
                    loot:DoTaskInTime(0.4, DoStackAround)
                    return true
                end
                return false
            end)
            if not ok then
                -- hook 出错时降级：至少保证原掉落逻辑仍被调用
                _G.pcall(old_FlingItem, self, loot, pt, bouncedcb)
            end
        end
    end

    -- 周期地面扫描：兜底合堆（把历史遗留、非掉落产生的散落物也归堆）
    local scanTask = nil
    _G.pcall(function()
        scanTask = _G.TheWorld:DoPeriodicTask(30, function()
            _G.pcall(function()
                for _, inst in _G.pairs(_G.Ents) do
                    if inst ~= nil and inst:IsValid()
                        and inst.components.inventoryitem ~= nil
                        and inst.components.inventoryitem.owner == nil
                        and inst.components.stackable ~= nil
                        and not inst:HasTag("INLIMBO") then
                        DoStackAround(inst)
                    end
                end
            end)
        end)
    end)
    Stacker.scanTask = scanTask
end

-- 卸载（世界重载时由 modmain 调用，只撤销自己的 task）
function Stacker.Shutdown()
    if Stacker.scanTask ~= nil then
        _G.pcall(function() Stacker.scanTask:Cancel() end)
        Stacker.scanTask = nil
    end
    installed = false
end

return Stacker
