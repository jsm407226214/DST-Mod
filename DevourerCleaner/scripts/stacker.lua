--[[
吞噬清理 · 自动堆叠子系统（可选，默认关闭）
================================================
只做安全的事：
  1) 玩家周围扫描合堆：找附近同类可堆叠物品合并，减少实体数；
  2) FlingItem hook：掉落物 0.4 秒后就近合堆；
  3) 玩家丢弃物三态处理（dcl_stack_player_drop）：
       0 = 关闭：玩家丢弃物永不参与任何自动合堆（默认）
       1 = 开启：丢弃后保护 10 秒，10 秒到期立即就地尝试合堆（另有周期扫描兜底）
       2 = 开启：丢弃后立刻就近合堆（无保护期）
     注意：原版部分物品（犬牙、腐烂食物、怪物肉、藤壶、万圣糖果、冬季盛宴料理、
     针刺等）自带 selfstacker 组件，落地会自动和 20 格内同类合并。模式 0/1 会
     通过 SelfStacker.CanSelfStack 与 Stackable.CanStackWith 钩子拦截它们，
     只在「两件都在地面且至少一件处于保护状态」时拦截，不影响背包/容器内合堆。
     模式 2 不拦截，并由本模组在丢弃后 0.1 秒触发一次局部合堆。

可堆叠判定条件：地面无主（INLIMBO 的背包/手持物天然排除）+ 同类 prefab
+ 同皮肤 + 同 lockerid + 都未满；带 health/mine/locomotor/trap 的特殊物不参与；
陷阱上已挂的诱饵、耐久不满的工具、便便（原版按实体个数判密度）不参与。
所有 hook 用 pcall 包裹，出错也不影响清理主功能。

玩家丢弃的识别（三重保险，全部幂等）：
  A) 类级钩子：hook Inventory.DropItem（所有玩家丢弃最终都会经过它）；
  B) 实例包裹：包裹 player.components.inventory.DropItem 最外层，
     防止其它模组（如吞噬者背包）提前缓存原版函数而绕过 A；
  C) 事件兜底：player 的 dropitem 事件（原版 DropItem 尾部会 PushEvent）。
挂载时机不依赖 AddPlayerPostInit 单次调用：Install / 周期扫描 / 掉落触发时
都会反复对在线玩家补齐，避免玩家创建时序导致的漏挂。

诊断日志：
  - 前缀 [吞噬清理·堆叠]：每次安装、以及进世界后前 3 次有效扫描无条件打印
    （即使调试日志关闭）；安装/扫描异常也会无条件打印一行；
  - 配置项 dcl_debug_log 开启时（前缀 [吞噬清理·调试]）：完整输出丢弃打标来源、
    每轮扫描、保护跳过、原版合堆拦截、每次合堆成功/未完成明细。
]]

local Stacker = {}
local installed = false
local STACK_PLAYER_DROP_MODE = 0 -- 0=永不合并, 1=10秒保护后合并, 2=立刻合并
local STACK_PLAYER_DROP_SECONDS = 10
local DROP_MODE_NAMES = {
    [0] = "关闭（永不自动合堆）",
    [1] = "开启（10秒保护后合堆）",
    [2] = "开启（立刻合堆）",
}
local SCAN_DIST = 20 -- 合堆搜索半径（世界距离单位，1 地皮=4 单位；可由 dcl_stack_radius 覆盖）
local SCAN_INTERVAL = 10 -- 玩家周围周期扫描间隔（秒）
local DIAG_LEFT = 3 -- 无条件诊断日志剩余轮数（进世界后前几次有效扫描）
local DEBUG_LOG = false
local CLASS_HOOKED = false
local STACKABLE_HOOKED = false
local SELFSTACKER_HOOKED = false

-- 原版按「实体个数」而不是堆叠数量做密度判定，合并会破坏机制（牛会无限拉屎）
local NO_STACK = {
    poop = true,
}

local DoStackAround -- 前向声明：MarkPlayerDrop（模式2/1）与 Install 都会用

local function DPrint(fmt, ...)
    if DEBUG_LOG then
        _G.print("[吞噬清理·调试] " .. _G.string.format(fmt, ...))
    end
end

-- 无条件诊断（只在安装和进世界后前几次扫描输出，不依赖调试开关）
local function Diag(fmt, ...)
    _G.print("[吞噬清理·堆叠] " .. _G.string.format(fmt, ...))
end

local function VPrint(diag, fmt, ...)
    if DEBUG_LOG then
        DPrint(fmt, ...)
    elseif diag then
        Diag(fmt, ...)
    end
end

local function GUIDOf(inst)
    return (inst ~= nil and inst.GUID ~= nil) and tostring(inst.GUID) or "?"
end

-- 兼容旧配置布尔值：true → 1（10秒保护），false/nil → 0（永不合并），数字 0/1/2 原样
local function NormalizeDropMode(v)
    if v == true then
        return 1
    end
    if v == false or v == nil then
        return 0
    end
    if _G.type(v) == "string" then
        v = _G.tonumber(v) or 0
    end
    if v ~= 0 and v ~= 1 and v ~= 2 then
        return 0
    end
    return v
end

-- 该物品当前是否处于「禁止自动合堆」状态
local function IsDropBlocked(inst, now)
    if inst == nil then
        return false
    end
    if STACK_PLAYER_DROP_MODE == 0 then
        return inst.dcl_no_stack == true
    elseif STACK_PLAYER_DROP_MODE == 1 then
        local droppedAt = inst.dcl_stack_dropped_at
        return droppedAt ~= nil and (now - droppedAt) < STACK_PLAYER_DROP_SECONDS
    end
    return false
end

-- 记录一次玩家主动丢弃（幂等）
-- source 标注是哪一层钩子触发的（类钩子 / 实例包裹 / 事件）
local function MarkPlayerDrop(item, source)
    if item == nil or not item:IsValid() then
        return
    end
    local now = _G.GetTime()
    local lastLog = item.dcl_drop_log_t
    local shouldLog = lastLog == nil or (now - lastLog) > 0.05

    if STACK_PLAYER_DROP_MODE == 0 then
        item.dcl_no_stack = true
        item.dcl_stack_dropped_at = nil
        if shouldLog then
            DPrint("玩家丢弃[%s]：%s (GUID %s) -> 永久不合并，t=%.2f",
                tostring(source), tostring(item.prefab), GUIDOf(item), now)
        end
    elseif STACK_PLAYER_DROP_MODE == 1 then
        local prevAt = item.dcl_stack_dropped_at
        -- 同一次丢弃会被多层钩子连续打标；0.5 秒内的重复打标不延后保护起点
        if item.dcl_no_stack or prevAt == nil or (now - prevAt) > 0.5 then
            item.dcl_stack_dropped_at = now
            item.dcl_no_stack = nil
            -- 10 秒保护到期后立刻就地尝试一次合堆（不必等下一次周期扫描）
            if DoStackAround ~= nil then
                item:DoTaskInTime(STACK_PLAYER_DROP_SECONDS + 0.05, function(inst)
                    _G.pcall(function()
                        if inst ~= nil and inst:IsValid() then
                            DoStackAround(inst, "10秒保护到期")
                        end
                    end)
                end)
            end
        end
        if shouldLog then
            DPrint("玩家丢弃[%s]：%s (GUID %s) -> 10秒保护，到期后自动尝试合堆，t=%.2f",
                tostring(source), tostring(item.prefab), GUIDOf(item), now)
        end
    else -- mode 2：立刻合堆
        item.dcl_no_stack = nil
        item.dcl_stack_dropped_at = nil
        local lastSched = item.dcl_imm_sched
        if lastSched == nil or (now - lastSched) > 0.2 then
            item.dcl_imm_sched = now
            if DoStackAround ~= nil then
                item:DoTaskInTime(0.1, function(inst)
                    _G.pcall(function()
                        DoStackAround(inst, "立刻合堆(丢弃)")
                    end)
                end)
            end
        end
        if shouldLog then
            DPrint("玩家丢弃[%s]：%s (GUID %s) -> 立刻合堆，t=%.2f",
                tostring(source), tostring(item.prefab), GUIDOf(item), now)
        end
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
        Diag("Inventory 类级钩子安装失败：%s", tostring(Inventory))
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

-- 原版自带自动合堆的拦截：
--  1) SelfStacker.CanSelfStack：被保护的丢弃物不主动找同伴合堆；
--  2) Stackable.CanStackWith：两件都在地面且有一件受保护时拒绝合并
--     （同时挡住自唤醒方反向拉取受保护物品；背包/容器内 owner~=nil 不受影响）。
local function InstallStackableHooks()
    if not STACKABLE_HOOKED then
        local ok, Stackable = _G.pcall(function()
            return _G.require("components/stackable")
        end)
        if ok and Stackable ~= nil and Stackable.CanStackWith ~= nil then
            STACKABLE_HOOKED = true
            local old_CanStackWith = Stackable.CanStackWith
            Stackable.CanStackWith = function(self, item)
                if not old_CanStackWith(self, item) then
                    return false
                end
                if STACK_PLAYER_DROP_MODE == 2 then
                    return true
                end
                local a = self ~= nil and self.inst or nil
                local b = item
                if a == nil or b == nil then
                    return true
                end
                local ai = a.components ~= nil and a.components.inventoryitem or nil
                local bi = b.components ~= nil and b.components.inventoryitem or nil
                if ai == nil or bi == nil then
                    return true
                end
                local aGround = ai.owner == nil and not a:HasTag("INLIMBO")
                local bGround = bi.owner == nil and not b:HasTag("INLIMBO")
                if aGround and bGround then
                    local now = _G.GetTime()
                    if IsDropBlocked(a, now) or IsDropBlocked(b, now) then
                        DPrint("CanStackWith 拦截：%s / %s（丢弃保护中，阻止原版合堆）",
                            tostring(a.prefab), tostring(b.prefab))
                        return false
                    end
                end
                return true
            end
            DPrint("Stackable.CanStackWith 钩子已安装（拦截原版对受保护丢弃物的合并）")
        else
            Diag("Stackable.CanStackWith 钩子安装失败：%s", tostring(Stackable))
        end
    end

    if not SELFSTACKER_HOOKED then
        local ok, SelfStacker = _G.pcall(function()
            return _G.require("components/selfstacker")
        end)
        if ok and SelfStacker ~= nil and SelfStacker.CanSelfStack ~= nil then
            SELFSTACKER_HOOKED = true
            local old_CanSelfStack = SelfStacker.CanSelfStack
            SelfStacker.CanSelfStack = function(self)
                if not old_CanSelfStack(self) then
                    return false
                end
                local inst = self ~= nil and self.inst or nil
                if inst ~= nil and IsDropBlocked(inst, _G.GetTime()) then
                    DPrint("SelfStacker 拦截：%s（丢弃保护中，不自动找同伴合堆）",
                        tostring(inst.prefab))
                    return false
                end
                return true
            end
            DPrint("SelfStacker.CanSelfStack 钩子已安装")
        else
            Diag("SelfStacker.CanSelfStack 钩子安装失败：%s", tostring(SelfStacker))
        end
    end
end

-- 能否参与合堆；返回 (是否可合, 原因)
-- 原因用于调试日志：drop_protect:<剩余秒> / drop_no_stack / full / held / ...
local function CanStackReason(inst, now)
    if inst == nil or not inst:IsValid() then
        return false, "invalid"
    end
    local prefab = inst.prefab or ""
    if NO_STACK[prefab] then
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
    if STACK_PLAYER_DROP_MODE == 0 and inst.dcl_no_stack then
        return false, "drop_no_stack"
    end
    if STACK_PLAYER_DROP_MODE == 1 then
        local droppedAt = inst.dcl_stack_dropped_at
        if droppedAt ~= nil and (now - droppedAt) < STACK_PLAYER_DROP_SECONDS then
            return false, _G.string.format("drop_protect:%.1f",
                STACK_PLAYER_DROP_SECONDS - (now - droppedAt))
        end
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
-- 注意：FindEntities 的 musttags 传 nil，仅用 Lua 侧组件判定（components.inventoryitem +
-- components.stackable），避免依赖引擎下划线标签；半径默认 20 单位（5 地皮，可配置，同原版 selfstacker）。
local function StackAroundPoint(x, y, z, preferX, preferZ, trigger, diag)
    local now = _G.GetTime()
    local ents = _G.TheSim:FindEntities(x, y, z, SCAN_DIST,
        nil, { "INLIMBO", "NOCLICK", "catchable", "fire" })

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
                VPrint(diag, "%s：跳过 %s(GUID %s)：%s", tostring(trigger),
                    tostring(inst.prefab), GUIDOf(inst), reason)
            end
        end
    end

    local skipText = ""
    do
        local parts = {}
        for tag, n in pairs(skipped) do
            parts[#parts + 1] = tag .. "=" .. tostring(n)
        end
        _G.table.sort(parts)
        if #parts > 0 then
            skipText = "；排除：" .. _G.table.concat(parts, ", ")
        end
    end
    VPrint(diag, "%s扫描(%.1f, %.1f)：候选实体 %d 件，可参与 %d 件，分组 %d 个%s",
        tostring(trigger), x, z, #ents, okCount, #order, skipText)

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
                            VPrint(diag, "%s：合堆未完成 %s(源 %d -> 剩 %d)，目标 %d -> %d（被 CanStackWith 拒绝或已满）",
                                tostring(trigger), tostring(prefab), srcBefore,
                                srcSt:StackSize(), targetBefore, targetAfter)
                        else
                            VPrint(diag, "%s：合堆成功 %s 源%d件(GUID %s) -> 目标 %d -> %d",
                                tostring(trigger), tostring(prefab), srcBefore, srcGUID,
                                targetBefore, targetAfter)
                        end
                    end
                end
            end
        end
    end
end

DoStackAround = function(inst, trigger)
    local ok = _G.pcall(function()
        if inst == nil or not inst:IsValid() then
            return
        end
        -- 已不在场景中（被拾取/装入容器/INLIMBO）就不扫，防止按 (0,0,0) 误扫
        local inv = inst.components ~= nil and inst.components.inventoryitem or nil
        if inst:HasTag("INLIMBO") or (inv ~= nil and (inv.owner ~= nil or inv:IsHeld())) then
            return
        end
        local x, y, z = inst.Transform:GetWorldPosition()
        if x == nil or z == nil then
            return
        end
        local px, pz = NearestPlayerPos(x, z)
        StackAroundPoint(x, y, z, px or x, pz or z, trigger or "掉落触发", false)
    end)
    if not ok then
        Diag("%s出错", tostring(trigger))
    end
    return ok
end

-- 扫描每个玩家周围并合堆（只影响玩家附近的物品，不扰动远处摆放）
function Stacker.ScanPlayers()
    if _G.TheWorld == nil or not _G.TheWorld.ismastersim then
        return
    end
    -- 每轮都补齐一次玩家丢弃接管（玩家可能在任意时刻加入，或被其它模组替换外层）
    Stacker.EnsureAllPlayers()
    local players = _G.AllPlayers or {}
    local diag = false
    if #players > 0 and DIAG_LEFT > 0 then
        diag = true
        DIAG_LEFT = DIAG_LEFT - 1
    end
    VPrint(diag, "周期扫描开始：t=%.1f，在线玩家 %d 名", _G.GetTime(), #players)
    for _, player in ipairs(players) do
        if player ~= nil and player:IsValid() then
            local x, y, z = player.Transform:GetWorldPosition()
            if x ~= nil and z ~= nil then
                local ok, err = _G.pcall(StackAroundPoint, x, y, z, x, z,
                    _G.string.format("周期扫描(%ds)", SCAN_INTERVAL), diag)
                if not ok then
                    Diag("周期扫描出错：%s", tostring(err))
                end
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
    if stackPlayerDrop ~= nil then
        STACK_PLAYER_DROP_MODE = NormalizeDropMode(stackPlayerDrop)
    end
    EnsurePlayerHooks(player)
end

-- 安装堆叠（幂等）。只在 ismastersim 环境调用。
-- opts = { stackPlayerDrop = 0/1/2 或 boolean, stackRadius = 数字（格）, debug = boolean }
function Stacker.Install(opts)
    if installed then
        return
    end
    installed = true
    DIAG_LEFT = 3
    STACK_PLAYER_DROP_MODE = NormalizeDropMode(opts ~= nil and opts.stackPlayerDrop or 0)
    local radius = opts ~= nil and _G.tonumber(opts.stackRadius) or nil
    if radius ~= nil and radius > 0 then
        SCAN_DIST = _G.math.max(1, _G.math.min(radius, 40))
    end
    DEBUG_LOG = opts ~= nil and opts.debug == true or false

    -- 1) 玩家丢弃识别与拦截：类级钩子 + 原版自动合堆钩子 + 立即接管在线玩家 + 延迟补挂
    local okClass = _G.pcall(InstallInventoryClassHook)
    local okStack = _G.pcall(InstallStackableHooks)
    local okPlayers = _G.pcall(Stacker.EnsureAllPlayers)
    local okTasks = true
    if _G.TheWorld ~= nil then
        okTasks = _G.pcall(function()
            _G.TheWorld:DoTaskInTime(1, function()
                _G.pcall(Stacker.EnsureAllPlayers)
            end)
            _G.TheWorld:DoTaskInTime(5, function()
                _G.pcall(Stacker.EnsureAllPlayers)
            end)
        end)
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
        Diag("FlingItem hook 安装错误：%s", tostring(errFling))
    end

    -- 3) 周期扫描：只扫玩家周围（替代全图 Ents 遍历），兜底合堆
    local okScan, errScan = _G.pcall(function()
        Stacker.scanTask = _G.TheWorld:DoPeriodicTask(SCAN_INTERVAL, function()
            local ok, err = _G.pcall(Stacker.ScanPlayers)
            if not ok then
                Diag("周期扫描任务出错：%s", tostring(err))
            end
        end)
    end)

    -- 安装摘要（无条件一行，便于排查；详细日志由 dcl_debug_log 控制）
    Diag("已安装：玩家丢弃物=%s 调试日志=%s 扫描半径=%.1f格 周期=%d秒 类钩子=%s 原版拦截=%s 在线接管=%s 延迟补齐=%s 扫描任务=%s%s",
        DROP_MODE_NAMES[STACK_PLAYER_DROP_MODE] or tostring(STACK_PLAYER_DROP_MODE),
        DEBUG_LOG and "开" or "关", SCAN_DIST, SCAN_INTERVAL,
        okClass and "成功" or "失败", okStack and "成功" or "失败",
        okPlayers and "成功" or "失败", okTasks and "成功" or "失败",
        okScan and "已注册" or "注册失败",
        okScan and "" or ("（" .. tostring(errScan) .. "）"))
end

-- 卸载（世界重载时由 modmain 调用，只撤销自己的 task 与监听）
-- 类级钩子与实例包裹保留（幂等、无害；重装时仍能接管丢弃）
function Stacker.Shutdown()
    DPrint("Stacker.Shutdown：取消旧任务（scanTask=%s）", tostring(Stacker.scanTask ~= nil))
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
