--[[
吞噬清理 · 自动堆叠子系统（可选，默认关闭）
================================================
只做两件安全的事：
  1) 玩家周围扫描合堆：找附近同类可堆叠物品合并，减少实体数；
  2) FlingItem hook：掉落物 0.4 秒后就近合堆。
不接 Beard/Trader 等扩展 hook（签名跨版本不稳，收益低）。

可堆叠判定条件：地面无主（INLIMBO 的背包/手持物天然排除）+ 同类 prefab
+ 同皮肤 + 同 lockerid + 都未满；带 health/mine/locomotor/trap 的特殊物不参与；
陷阱上已挂的诱饵、耐久不满的工具、便便（原版按实体个数判密度）不参与。
所有 hook 用 pcall 包裹，出错也不影响清理主功能。

玩家主动丢弃物（dcl_stack_player_drop）：
  关闭（默认）→ 玩家丢弃物打 dcl_no_stack，永不参与堆叠；
  开启        → 记录丢弃时间，落地满 10 秒后才允许合并（到时不会立刻合并，
                等下一次 30 秒扫描或附近掉落触发时才会合并）。

玩家丢弃的识别（三重保险，全部幂等）：
  A) 类级钩子：hook Inventory.DropItem（所有玩家丢弃最终都会经过它）；
  B) 实例包裹：包裹 player.components.inventory.DropItem 最外层，
     防止其它模组（如吞噬者背包）提前缓存原版函数而绕过 A；
  C) 事件兜底：player 的 dropitem 事件（原版 DropItem 尾部会 PushEvent）。
挂载时机不依赖 AddPlayerPostInit 单次调用：Install / 周期扫描 / 掉落触发时
都会反复对在线玩家补齐，避免玩家创建时序导致的漏挂。

调试日志（配置项 dcl_debug_log 开启时生效，前缀 [吞噬清理·调试]）：
  - 丢弃打标来源（类钩子/实例包裹/事件）与时间；
  - 每次扫描发现的可拾取物数量；
  - 保护期内被跳过的丢弃物（已过秒数/剩余秒数）；
  - 每次合并的目标、数量、触发来源；合并被拒绝的原因。
]]

local Stacker = {}
local installed = false
local STACK_PLAYER_DROP = false
local STACK_PLAYER_DROP_SECONDS = 10
local SCAN_DIST = 4.5 -- 合堆搜索半径（格）
local SCAN_INTERVAL = 30 -- 玩家周围周期扫描间隔（秒）
local DEBUG_LOG = false
local CLASS_HOOKED = false

-- 原版按「实体个数」而不是堆叠数量做密度判定，合并会破坏机制（牛会无限拉屎）
local NO_STACK = {
    poop = true,
}

local function DPrint(fmt, ...)
    if DEBUG_LOG then
        _G.print("[吞噬清理·调试] " .. _G.string.format(fmt, ...))
    end
end

local function GUIDOf(inst)
    return (inst ~= nil and inst.GUID ~= nil) and tostring(inst.GUID) or "?"
end

-- 记录一次玩家主动丢弃：开启开关记 10 秒保护，关闭开关打永久排除标记（幂等）
-- source 标注是哪一层钩子触发的（类钩子 / 实例包裹 / 事件）
local function MarkPlayerDrop(item, source)
    if item == nil or not item:IsValid() then
        return
    end
    local now = _G.GetTime()
    local prevAt = item.dcl_stack_dropped_at
    -- 同一次丢弃会被多层钩子连续打标；0.5 秒内的重复打标不延后保护起点
    if STACK_PLAYER_DROP then
        if prevAt == nil or (now - prevAt) > 0.5 or item.dcl_no_stack then
            item.dcl_stack_dropped_at = now
            item.dcl_no_stack = nil
        end
    else
        item.dcl_no_stack = true
    end
    -- 只在「第一次打标」或间隔超过 0.05 秒的新丢弃时输出日志，避免每次丢物刷 4 行
    local lastLog = item.dcl_drop_log_t
    if lastLog == nil or (now - lastLog) > 0.05 then
        DPrint("玩家丢弃打标[%s]：%s (GUID %s) -> %s，起始保护 t=%.2f",
            tostring(source), tostring(item.prefab), GUIDOf(item),
            STACK_PLAYER_DROP and "10秒保护" or "永久不合并", now)
    end
    item.dcl_drop_log_t = now
end

-- 实例最外层包裹：调原方法拿到 dropped 后打标
local function WrapPlayerDrop(player)
    if player == nil or not player:IsValid() then
        return
    end
    local inv = player.components ~= nil and player.components.inventory or nil
    if inv == nil then
        return
    end
    if inv._dcl_drop_wrapper ~= nil and inv.DropItem == inv._dcl_drop_wrapper then
        return -- 已是最外层，避免重复包裹
    end
    local prev = inv.DropItem
    if prev == nil then
        return
    end
    local rewrapping = inv._dcl_drop_wrapper ~= nil
    local wrapper = function(self, item, wholestack, randomdir, pos, keepoverstacked)
        local dropped = prev(self, item, wholestack, randomdir, pos, keepoverstacked)
        _G.pcall(MarkPlayerDrop, dropped, "实例包裹")
        return dropped
    end
    inv._dcl_drop_wrapper = wrapper
    inv.DropItem = wrapper
    if rewrapping then
        DPrint("实例包裹重补：%s（DropItem 外层被其它模组替换过，已重新包在最外层）",
            tostring(player.prefab))
    else
        DPrint("实例包裹完成：%s（已接管 inventory.DropItem）", tostring(player.prefab))
    end
end

-- 事件监听兜底：player 自身 dropitem 事件（data.item 为丢出的实体）
local function EnsurePlayerListener(player)
    if player == nil or not player:IsValid() then
        return
    end
    if player.dcl_stack_drop_hooked then
        return
    end
    player.dcl_stack_drop_hooked = true
    local handler = function(_, data)
        local item = data ~= nil and data.item or nil
        if item ~= nil and item:IsValid() then
            MarkPlayerDrop(item, "事件")
        end
    end
    player.dcl_stack_drop_handler = handler
    player:ListenForEvent("dropitem", handler)
    DPrint("dropitem 事件监听已挂：%s", tostring(player.prefab))
end

-- 接管某玩家的丢弃入口（实例包裹 + 事件兜底；幂等，可反复调用）
local function EnsurePlayerHooks(player)
    if player == nil or not player:IsValid() then
        return
    end
    _G.pcall(WrapPlayerDrop, player)
    _G.pcall(EnsurePlayerListener, player)
end

-- 对当前所有在线玩家补齐接管
function Stacker.EnsureAllPlayers()
    if _G.TheWorld == nil or not _G.TheWorld.ismastersim then
        return
    end
    for _, player in ipairs(_G.AllPlayers or {}) do
        EnsurePlayerHooks(player)
    end
end

-- 类级钩子：hook Inventory.DropItem（每个玩家丢弃都会走到；只装一次）
local function InstallInventoryClassHook()
    if CLASS_HOOKED then
        return
    end
    local ok, Inventory = _G.pcall(function()
        return _G.require("components/inventory")
    end)
    if not ok or Inventory == nil or Inventory.DropItem == nil then
        DPrint("Inventory 类级钩子安装失败：%s", tostring(Inventory))
        return
    end
    CLASS_HOOKED = true
    local old_DropItem = Inventory.DropItem
    Inventory.DropItem = function(self, item, wholestack, randomdir, pos, keepoverstacked)
        local dropped = old_DropItem(self, item, wholestack, randomdir, pos, keepoverstacked)
        if dropped ~= nil and self ~= nil and self.inst ~= nil
            and self.inst:HasTag("player") then
            _G.pcall(MarkPlayerDrop, dropped, "类钩子")
        end
        return dropped
    end
    DPrint("Inventory.DropItem 类级钩子已安装")
end

-- 能否参与合堆；返回 (是否可合, 原因)
-- 原因用于调试日志：drop_protect:<剩余秒> / drop_no_stack / full / held / ...
local function CanStackReason(inst, now)
    if inst == nil or not inst:IsValid() then
        return false, "invalid"
    end
    if NO_STACK[inst.prefab or ""] then
        return false, "no_stack_list"
    end
    local inv = inst.components.inventoryitem
    if inv == nil then
        return false, "no_inventoryitem"
    end
    if inv.owner ~= nil or inv:IsHeld() then
        return false, "held"
    end
    local st = inst.components.stackable
    if st == nil then
        return false, "not_stackable"
    end
    if st:IsFull() then
        return false, "full"
    end
    if inst:HasTag("INLIMBO") then
        return false, "inlimbo"
    end
    if inst:HasTag("mob") then
        return false, "mob"
    end
    if inst.components.trap ~= nil
        or inst.components.health ~= nil
        or inst.components.mine ~= nil
        or inst.components.locomotor ~= nil then
        return false, "special_component"
    end
    local bait = inst.components.bait
    if bait ~= nil and not bait:IsFree() then
        return false, "bait_attached"
    end
    local fu = inst.components.finiteuses
    if fu ~= nil and fu:GetPercent() < 1 then
        return false, "durability_not_full"
    end
    if inst.dcl_no_stack then
        return false, "drop_no_stack"
    end
    local droppedAt = inst.dcl_stack_dropped_at
    if droppedAt ~= nil and (now - droppedAt) < STACK_PLAYER_DROP_SECONDS then
        return false, _G.string.format("drop_protect:%.1f", STACK_PLAYER_DROP_SECONDS - (now - droppedAt))
    end
    return true, "ok"
end

local function CanStack(inst, now)
    return (CanStackReason(inst, now))
end

-- 两件物品能否合并成一堆
local function CanMerge(a, b, now)
    if a == b or not CanStack(a, now) or not CanStack(b, now) then
        return false
    end
    if a.prefab ~= b.prefab or a.skinname ~= b.skinname or a.lockerid ~= b.lockerid then
        return false
    end
    if (a.components.finiteuses == nil) ~= (b.components.finiteuses == nil) then
        return false
    end
    return true
end

-- 找离给定坐标最近的玩家坐标（找不到返回 nil）
local function NearestPlayerPos(x, z)
    local bestX, bestZ, bestD = nil, nil, nil
    for _, player in ipairs(_G.AllPlayers or {}) do
        if player ~= nil and player:IsValid() then
            local px, _, pz = player.Transform:GetWorldPosition()
            if px ~= nil and pz ~= nil then
                local d = (px - x) * (px - x) + (pz - z) * (pz - z)
                if bestD == nil or d < bestD then
                    bestX, bestZ, bestD = px, pz, d
                end
            end
        end
    end
    return bestX, bestZ
end

-- 在 (x, z) 周围扫描并合堆；目标堆优先选离 (preferX, preferZ)（玩家）最近的一件
local function StackAroundPoint(x, y, z, preferX, preferZ, trigger)
    local now = _G.GetTime()
    local ents = _G.TheSim:FindEntities(x, y, z, SCAN_DIST,
        { "_inventoryitem" }, { "INLIMBO", "NOCLICK", "catchable", "fire" })

    -- 按 prefab|skin|lockerid 分组（一次扫描分组，避免同一堆被反复处理）
    local groups = {}
    local order = {}
    local skipped = {}
    local okCount = 0
    for _, inst in ipairs(ents) do
        local ok, reason = CanStackReason(inst, now)
        if ok then
            okCount = okCount + 1
            local key = (inst.prefab or "") .. "|" .. (inst.skinname or "")
                .. "|" .. tostring(inst.lockerid or "")
            local group = groups[key]
            if group == nil then
                group = {}
                groups[key] = group
                order[#order + 1] = group
            end
            group[#group + 1] = inst
        else
            -- 只重点记录与玩家丢弃相关的跳过项，其他原因做汇总
            local tag = _G.string.sub(reason, 1, 12)
            skipped[tag] = (skipped[tag] or 0) + 1
            if reason == "drop_no_stack"
                or _G.string.sub(reason, 1, 12) == "drop_protect" then
                DPrint("%s：跳过 %s(GUID %s)：%s", tostring(trigger), tostring(inst.prefab),
                    GUIDOf(inst), reason)
            end
        end
    end

    if DEBUG_LOG and #ents > 0 then
        local parts = {}
        for tag, n in pairs(skipped) do
            parts[#parts + 1] = tag .. "=" .. tostring(n)
        end
        _G.table.sort(parts)
        DPrint("%s扫描(%.1f, %.1f)：可拾取物 %d 件，可参与 %d 件，分组 %d 个%s",
            tostring(trigger), x, z, #ents, okCount, #order,
            #parts > 0 and ("；排除：" .. _G.table.concat(parts, ", ")) or "")
    end

    for _, group in ipairs(order) do
        if #group > 1 then
            local target, targetDist = nil, nil
            local usePrefer = preferX ~= nil and preferZ ~= nil
            for _, inst in ipairs(group) do
                if target == nil then
                    target = inst
                end
                if usePrefer then
                    local ix, _, iz = inst.Transform:GetWorldPosition()
                    if ix ~= nil and iz ~= nil then
                        local d = (ix - preferX) * (ix - preferX) + (iz - preferZ) * (iz - preferZ)
                        if targetDist == nil or d < targetDist then
                            target, targetDist = inst, d
                        end
                    end
                end
            end
            if target ~= nil then
                for _, inst in ipairs(group) do
                    if inst ~= target and target:IsValid() and inst:IsValid()
                        and CanMerge(target, inst, now) then
                        local targetSt = target.components.stackable
                        local srcSt = inst.components.stackable
                        local targetBefore = targetSt:StackSize()
                        local srcBefore = srcSt:StackSize()
                        local prefab = inst.prefab
                        local srcGUID = GUIDOf(inst)
                        targetSt:Put(inst)
                        local targetAfter = target:IsValid() and targetSt:StackSize() or -1
                        if inst:IsValid() then
                            DPrint("%s：合堆未完成 %s(源 %d -> 剩 %d)，目标 %d -> %d（目标已满或皮肤/耐久不一致）",
                                tostring(trigger), tostring(prefab), srcBefore,
                                srcSt:StackSize(), targetBefore, targetAfter)
                        else
                            DPrint("%s：合堆成功 %s 源%d件(GUID %s) -> 目标 %d -> %d",
                                tostring(trigger), tostring(prefab), srcBefore, srcGUID,
                                targetBefore, targetAfter)
                        end
                    end
                end
            end
        end
    end
end

local function DoStackAround(inst, trigger)
    local ok = _G.pcall(function()
        if inst == nil or not inst:IsValid() then
            return
        end
        local x, y, z = inst.Transform:GetWorldPosition()
        if x == nil or z == nil then
            return
        end
        local px, pz = NearestPlayerPos(x, z)
        StackAroundPoint(x, y, z, px or x, pz or z, trigger or "掉落触发")
    end)
    return ok
end

-- 扫描每个玩家周围并合堆（只影响玩家附近的物品，不扰动远处摆放）
function Stacker.ScanPlayers()
    if _G.TheWorld == nil or not _G.TheWorld.ismastersim then
        return
    end
    -- 每轮都补齐一次玩家丢弃接管（玩家可能在任意时刻加入，或被其它模组替换外层）
    Stacker.EnsureAllPlayers()
    for _, player in ipairs(_G.AllPlayers or {}) do
        if player ~= nil and player:IsValid() then
            local x, y, z = player.Transform:GetWorldPosition()
            if x ~= nil and z ~= nil then
                _G.pcall(StackAroundPoint, x, y, z, x, z, "周期扫描(30s)")
            end
        end
    end
end

-- 挂接玩家丢弃识别（供 modmain 的 AddPlayerPostInit 调用；幂等）
function Stacker.HookPlayer(player, stackPlayerDrop)
    if player == nil or not player:IsValid() then
        return
    end
    if _G.TheWorld == nil or not _G.TheWorld.ismastersim then
        return
    end
    if stackPlayerDrop ~= nil and (stackPlayerDrop == true) ~= STACK_PLAYER_DROP then
        STACK_PLAYER_DROP = stackPlayerDrop == true
    end
    EnsurePlayerHooks(player)
end

-- 安装堆叠（幂等）。只在 ismastersim 环境调用。
-- opts = { stackPlayerDrop = boolean, debug = boolean }
function Stacker.Install(opts)
    if installed then
        return
    end
    installed = true
    STACK_PLAYER_DROP = opts ~= nil and opts.stackPlayerDrop == true or false
    DEBUG_LOG = opts ~= nil and opts.debug == true or false

    -- 1) 玩家丢弃识别：类级钩子 + 立即接管在线玩家 + 延迟补挂
    local okClass, errClass = _G.pcall(InstallInventoryClassHook)
    local okPlayers, errPlayers = _G.pcall(Stacker.EnsureAllPlayers)
    if _G.TheWorld ~= nil then
        _G.TheWorld:DoTaskInTime(1, function()
            _G.pcall(Stacker.EnsureAllPlayers)
        end)
        _G.TheWorld:DoTaskInTime(5, function()
            _G.pcall(Stacker.EnsureAllPlayers)
        end)
    end
    DPrint("玩家丢弃识别安装：类级钩子=%s 在线接管=%s",
        tostring(okClass), tostring(okPlayers))
    if not okClass then
        DPrint("类级钩子错误：%s", tostring(errClass))
    end
    if not okPlayers then
        DPrint("在线接管错误：%s", tostring(errPlayers))
    end

    -- 2) FlingItem hook：官方当前签名为 (loot, pt)，第3参 bouncedcb 兼容旧版透传
    local okFling, errFling = _G.pcall(function()
        local LootDropper = _G.require("components/lootdropper")
        if LootDropper ~= nil and LootDropper.FlingItem ~= nil then
            local old_FlingItem = LootDropper.FlingItem
            function LootDropper:FlingItem(loot, pt, bouncedcb)
                local ok = _G.pcall(function()
                    if loot ~= nil and loot:IsValid() and (self.inst:IsValid() or pt ~= nil) then
                        -- 原逻辑照常执行（透传全部参数），延迟合堆
                        old_FlingItem(self, loot, pt, bouncedcb)
                        DPrint("FlingItem 触发：%s（0.4 秒后局部合堆）", tostring(loot.prefab))
                        loot:DoTaskInTime(0.4, function(inst)
                            _G.pcall(Stacker.EnsureAllPlayers)
                            DoStackAround(inst, "FlingItem(0.4s)")
                        end)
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
    end)
    if not okFling then
        DPrint("FlingItem hook 安装错误：%s", tostring(errFling))
    end

    -- 3) 周期扫描：只扫玩家周围（替代全图 Ents 遍历），兜底合堆
    local okScan, errScan = _G.pcall(function()
        Stacker.scanTask = _G.TheWorld:DoPeriodicTask(SCAN_INTERVAL, function()
            _G.pcall(Stacker.ScanPlayers)
        end)
    end)
    if not okScan then
        DPrint("周期扫描任务安装错误：%s", tostring(errScan))
    end

    DPrint("自动堆叠已安装：玩家丢弃物参与堆叠=%s，扫描半径=%.1f 格，周期=%d 秒",
        STACK_PLAYER_DROP and "开（丢弃后10秒保护）" or "关（丢弃物永不合并）",
        SCAN_DIST, SCAN_INTERVAL)
end

-- 卸载（世界重载时由 modmain 调用，只撤销自己的 task 与监听）
-- 类级钩子与实例包裹保留（幂等、无害；重装时仍能接管丢弃）
function Stacker.Shutdown()
    if Stacker.scanTask ~= nil then
        _G.pcall(function() Stacker.scanTask:Cancel() end)
        Stacker.scanTask = nil
    end
    for _, player in ipairs(_G.AllPlayers or {}) do
        if player ~= nil and player.dcl_stack_drop_hooked then
            local handler = player.dcl_stack_drop_handler
            if handler ~= nil then
                _G.pcall(function() player:RemoveEventCallback("dropitem", handler) end)
            end
            player.dcl_stack_drop_handler = nil
            player.dcl_stack_drop_hooked = nil
        end
    end
    installed = false
end

return Stacker
