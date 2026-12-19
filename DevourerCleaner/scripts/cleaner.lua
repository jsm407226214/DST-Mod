--[[
吞噬清理 · 清理核心
================================================
职责：判定候选 → 打落地时间戳 → 先收集后删 → 按类别聚合统计。
不碰其他 mod 的 task / 缓存；不遍历容器 inventory；不做任何业务配置读取（由 modmain 传入）。

两种清除模式：
  count 计时清除：物品远离玩家连续落地满设定天数才清；玩家附近清戳重算。
  timed 定时清除：每到周期，安全距离外的白名单物品直接全清，不看落地时间。
  两者共用同一套白名单判定、保护判定与聚合统计，互不干扰。

落地时间戳机制（仅 count 模式）：
  每轮巡检对「命中已开启类目」的物品：
    - 受保护 / 玩家附近 → 清掉时间戳（下次重新计时）
    - 首次见到 → 打戳，本轮不清
    - 有戳且已超过周期 → 加入候选
  这样精确名、前缀匹配、后缀匹配、标签匹配四类物品用同一套计时逻辑，无需预先枚举全名。
]]

local C = require("cleanlist")

local Cleaner = {}

-- 安全保护判定：受保护的物品不清理
local function IsProtected(inst)
    if C.IsFixedProtected(inst) then
        return true -- 固定白名单：永远不清理
    end
    -- 陷阱类（陷阱/捕鸟陷阱）：官方只有单一 prefab，地面上的都是已布置状态(trap.isset)，
    -- 可能带诱饵或夹着猎物，删除会一起丢；未布置的在背包/物品栏内(owner 非空)也已受保护。
    if inst.components.trap ~= nil then
        return true
    end
    if inst:HasTag("INLIMBO") or inst:HasTag("irreplaceable") then
        return true
    end
    local item = inst.components.inventoryitem
    if item == nil then
        return true -- 不是可拾取物品，根本不碰
    end
    if item.owner ~= nil or item:IsHeld() then
        return true -- 在容器/背包里、或被拿着（owner 指向容器，天然排除箱子/鼹鼠洞）
    end
    -- 双重保险：带血量/AI 的活体不碰（白名单本就不含它们）
    if inst.components.health ~= nil or inst.components.brain ~= nil then
        return true
    end
    return false
end

-- 是否靠近任意玩家（用距离平方比较，不开方）
local function IsNearAnyPlayer(inst, safeDistSq)
    for _, player in ipairs(_G.AllPlayers or {}) do
        if player ~= nil and player:IsValid()
            and player:GetDistanceSqToInst(inst) < safeDistSq then
            return true
        end
    end
    return false
end

--[[
执行一次清理。
参数 opts = {
  mode          = "count" | "timed", -- 计时清除 / 定时清除
  periodSeconds = number,   -- count 模式：落地需满的秒数（TOTAL_DAY_TIME × 天数）
  safeDistSq    = number,   -- 玩家安全距离平方（格数^2）
  enabled       = table,    -- { dcl_xxx = true/false/0/1/2 }
  eventActive   = table,    -- { YOTP = true/false, ... } 当前开启的活动
  dangerMode    = boolean,  -- 危险清理：连清单外的未知地上物品也清
  debug         = boolean,  -- 调试日志：开启后向日志打印扫描/命中/跳过/清除明细
}
返回 stats（类别中文名 -> 件数）, total（总件数）

判定优先级：
  1. 命中已开启类目        → 正常清理
  2. 危险模式 + 不在任何清单类目 → 未知物品，归「危险清理」类
  3. 其余（含清单内但开关关闭的类目、受保护物）→ 不碰
]]
local DANGER_LABEL = "危险清理"

-- 返回该物品本轮应归入的类别；nil 表示本轮不处理它。
local function ResolveCategory(inst, opts)
    if C.IsFixedProtected(inst) then
        return nil -- 固定白名单：永远保护，正常类目与危险清理都不处理
    end
    local cat = C.GetActiveCategory(inst, opts.enabled, opts.eventActive)
    if cat ~= nil then
        return cat -- 已开启类目：正常清理
    end
    if opts.dangerMode and not C.IsInAnyCategory(inst) then
        -- 危险模式：完全不在清单里的未知物品
        return { label = DANGER_LABEL }
    end
    return nil
end

function Cleaner.Run(opts)
    local now = _G.GetTime()
    local candidates = {}
    local dbg = opts.debug == true -- 调试统计仅在开启「调试日志」时累计，关闭时零开销
    local scanned, hits, skippedProtected, skippedNear, resetTimed = 0, 0, 0, 0, 0
    local fixedSkipped = 0
    local stamped, pending = 0, 0
    local seenLabels = {} -- 命中已开启类目的物品分布（未计堆叠）
    local dangerSeen = {} -- 危险清理命中的未知物品 prefab
    local fixedSeen = {}  -- 固定白名单保护的物品 prefab

    if dbg then
        _G.print(_G.string.format(
            "[吞噬清理·调试] 开始巡检 mode=%s 计时周期(秒)=%s 安全距离平方=%s 危险清理=%s 当前游戏时间=%.0f",
            tostring(opts.mode), tostring(opts.periodSeconds), tostring(opts.safeDistSq),
            opts.dangerMode and "开" or "关", now))
    end

    -- 第一轮：判定 + 打戳 + 收集候选（此轮绝不删除）
    for _, inst in _G.pairs(_G.Ents) do
        if inst ~= nil and inst:IsValid() then
            if dbg then
                scanned = scanned + 1
            end
            local fixedProtected = C.IsFixedProtected(inst)
            if fixedProtected then
                -- 固定白名单：永远不清理，也不打戳（旧戳一并清掉）
                if dbg then
                    fixedSkipped = fixedSkipped + 1
                    local prefab = inst.prefab or "?"
                    fixedSeen[prefab] = (fixedSeen[prefab] or 0) + 1
                    if inst.dcl_ground_since ~= nil then
                        resetTimed = resetTimed + 1
                    end
                end
                inst.dcl_ground_since = nil
            end
            local cat = (not fixedProtected) and ResolveCategory(inst, opts) or nil
            if cat ~= nil then
                if dbg then
                    hits = hits + 1
                    seenLabels[cat.label] = (seenLabels[cat.label] or 0) + 1
                    if cat.label == DANGER_LABEL then
                        local prefab = inst.prefab or "?"
                        dangerSeen[prefab] = (dangerSeen[prefab] or 0) + 1
                    end
                end
                local protected = IsProtected(inst)
                local nearPlayer = (not protected) and IsNearAnyPlayer(inst, opts.safeDistSq)
                if protected or nearPlayer then
                    -- 有主人 / 在玩家身边 / 受保护 → 清戳；两种模式都不碰它
                    if dbg then
                        if protected then
                            skippedProtected = skippedProtected + 1
                        else
                            skippedNear = skippedNear + 1
                        end
                        if inst.dcl_ground_since ~= nil then
                            resetTimed = resetTimed + 1
                        end
                    end
                    inst.dcl_ground_since = nil
                elseif opts.mode == "timed" then
                    -- 定时清除：安全距离外直接清，不看落地时间
                    candidates[#candidates + 1] = { inst = inst, label = cat.label }
                else
                    -- 计时清除：首次见到只打戳，满周期才清
                    if inst.dcl_ground_since == nil then
                        inst.dcl_ground_since = now
                        if dbg then
                            stamped = stamped + 1
                        end
                    elseif now - inst.dcl_ground_since >= opts.periodSeconds then
                        candidates[#candidates + 1] = { inst = inst, label = cat.label }
                    elseif dbg then
                        pending = pending + 1
                    end
                end
            end
        end
    end

    -- 第二轮：统一删除 + 按类别聚合计数
    local stats = {}
    local total = 0
    local deletedLabels = {} -- 实际清除分布（堆叠计件）
    local dangerNames = {}   -- 危险清理实际清除的未知物品 prefab（堆叠计件）
    for _, entry in _G.ipairs(candidates) do
        local inst = entry.inst
        if inst:IsValid() then
            local n = 1
            if inst.components.stackable ~= nil then
                n = inst.components.stackable:StackSize()
            end
            stats[entry.label] = (stats[entry.label] or 0) + n
            total = total + n
            if dbg then
                deletedLabels[entry.label] = (deletedLabels[entry.label] or 0) + n
                if entry.label == DANGER_LABEL then
                    local prefab = inst.prefab or "?"
                    dangerNames[prefab] = (dangerNames[prefab] or 0) + n
                end
            end
            inst:Remove()
        end
    end

    if dbg then
        local function FormatMap(map)
            local keys = {}
            for key in _G.pairs(map) do
                keys[#keys + 1] = key
            end
            if #keys == 0 then
                return "无"
            end
            table.sort(keys)
            local parts = {}
            for _, key in _G.ipairs(keys) do
                parts[#parts + 1] = _G.string.format("%s=%d", tostring(key), map[key])
            end
            return table.concat(parts, " / ")
        end
        _G.print(_G.string.format(
            "[吞噬清理·调试] 巡检结束 mode=%s 扫描实体=%d 命中已开类目=%d 候选=%d 实际清除=%d件",
            tostring(opts.mode), scanned, hits, #candidates, total))
        _G.print(_G.string.format(
            "[吞噬清理·调试] 跳过：受保护/容器内=%d 玩家安全距离内=%d 固定白名单=%d；计时：新打戳=%d 未满天数=%d 距离内清零=%d",
            skippedProtected, skippedNear, fixedSkipped, stamped, pending, resetTimed))
        _G.print("[吞噬清理·调试] 命中分布：" .. FormatMap(seenLabels))
        if total > 0 then
            _G.print("[吞噬清理·调试] 实际清除分布：" .. FormatMap(deletedLabels))
        end
        if next(fixedSeen) ~= nil then
            _G.print("[吞噬清理·调试] 固定白名单保护（prefab=次数）：" .. FormatMap(fixedSeen))
        end
        if next(dangerNames) ~= nil then
            _G.print("[吞噬清理·调试] 危险清理清除的未知物品（prefab=件数）：" .. FormatMap(dangerNames))
        elseif next(dangerSeen) ~= nil then
            _G.print("[吞噬清理·调试] 危险模式遇到但未清除的未知物品（受保护/在玩家身边）：" .. FormatMap(dangerSeen))
        end
    end

    return stats, total
end

-- 供播报拼装：把 stats 变成 "肥料类12 / 植物类8 / ..."，过长则折叠为「其他」
function Cleaner.FormatStats(stats, total)
    if total == nil or total <= 0 then
        return ""
    end
    local order = {}
    for label, _ in _G.pairs(stats) do
        order[#order + 1] = label
    end
    table.sort(order, function(a, b) return (stats[a] or 0) > (stats[b] or 0) end)

    local parts = {}
    local shown = 0
    local rest = 0
    for _, label in _G.ipairs(order) do
        if shown < 6 then
            parts[#parts + 1] = _G.string.format("%s %d", label, stats[label])
            shown = shown + 1
        else
            rest = rest + stats[label]
        end
    end
    if rest > 0 then
        parts[#parts + 1] = _G.string.format("其他 %d", rest)
    end
    return table.concat(parts, " / ")
end

return Cleaner
