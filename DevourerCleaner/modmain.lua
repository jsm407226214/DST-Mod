--[[
吞噬清理 · 入口装配层
================================================
职责：读配置 → 装配开关表 → 注册周期任务 → 播报。业务逻辑不写在这里。
字段前缀统一 dcl_，避免与其他 Mod 的字段冲突。
只在 ismastersim 执行；地面与洞穴各自跑自己的任务；只由主分片播报。
]]

local Cleaner = require("cleaner")
local Stacker = require("stacker")
local Cleanlist = require("cleanlist")

-- ============ 读配置 ============
local function cfg(name, default)
    local v = GetModConfigData(name)
    if v == nil then return default end
    return v
end

local TIMED_DAYS    = cfg("dcl_timed_days", 0)   -- 定时清除：0=关闭
local COUNT_DAYS    = cfg("dcl_count_days", 3)   -- 计时清除：0=关闭
local SAFE_DIST     = cfg("dcl_safe_distance", 25)
local STACK_ENABLED = cfg("dcl_stack", false)
local STACK_PLAYER_DROP = cfg("dcl_stack_player_drop", 0) -- 0=永不合并 / 1=10秒保护后 / 2=立刻合并
local STACK_RADIUS = cfg("dcl_stack_radius", 20) -- 自动堆叠搜索半径（距离单位，4单位=1地皮；默认20=5地皮）
local DANGER_MODE   = cfg("dcl_danger", false)
local DEBUG_LOG     = cfg("dcl_debug_log", false) -- 调试日志：默认关闭

-- 调试日志输出：仅在开启时写入游戏日志（print → client_log.txt / 服务端日志），不影响玩家播报
-- 玩家丢弃物三态名称（兼容旧布尔配置：true 视为 1）
local function DropModeName(v)
    if v == true or v == 1 then
        return "10秒保护后合堆"
    elseif v == 2 then
        return "立刻合堆"
    end
    return "永不自动合堆"
end

local function DLog(fmt, ...)
    if DEBUG_LOG then
        GLOBAL.print("[吞噬清理·调试] " .. GLOBAL.string.format(fmt, ...))
    end
end

-- 活动 + 通用 + 稀有：所有开关名集中在这里读一次
local CONFIG_KEYS = {
    "dcl_halloween_candy", "dcl_halloween_bag", "dcl_halloween_bomb", "dcl_halloween_pumpkin",
    "dcl_feast_food", "dcl_feast_cooking", "dcl_feast_snowball", "dcl_feast_decor",
    "dcl_lunar_pig_food", "dcl_lunar_rabbit_food", "dcl_lunar_golden_belt", "dcl_lunar_lucky",
    "dcl_fertilizer", "dcl_plant", "dcl_ore", "dcl_creature", "dcl_food", "dcl_tool", "dcl_weapon", "dcl_parts", "dcl_refine",
    "dcl_equip", "dcl_nautical",
    "dcl_rare_gem", "dcl_rare_metal", "dcl_rare_boss", "dcl_rare_relic", "dcl_rare_rift",
}

local DEFAULTS = {
    dcl_lunar_golden_belt = 1, -- 三态：0=关 / 1=仅活动期 / 2=始终
    dcl_lunar_lucky = 2,       -- 三态：默认始终清理
}
local enabled = {}
for _, key in ipairs(CONFIG_KEYS) do
    enabled[key] = cfg(key, DEFAULTS[key] ~= nil and DEFAULTS[key] or false)
end

-- ============ 运行参数 ============
local TUNING = GLOBAL.TUNING
local SAFE_DIST_SQ = SAFE_DIST * SAFE_DIST

local dcl_count_task = nil -- 计时清除专属任务字段
local dcl_timed_task = nil -- 定时清除专属任务字段
local dcl_count_notice_task = nil -- 计时清除·提前公告专属字段
local dcl_timed_notice_task = nil -- 定时清除·提前公告专属字段
local NOTICE_ADVANCE = 120 -- 清理前提前公告秒数（固定）

-- 是否为主分片（防地面/洞穴双播报）
local function IsMasterShard()
    return GLOBAL.TheNet ~= nil
        and (GLOBAL.TheShard == nil or GLOBAL.TheShard:IsMaster())
end

-- 播报：按类别聚合为一条消息，绝不逐件刷屏
local function AnnounceResult(label, nextDays, stats, total)
    if not IsMasterShard() then
        return
    end
    local detail = Cleaner.FormatStats(stats, total)
    if total ~= nil and total > 0 then
        GLOBAL.TheNet:Announce(GLOBAL.string.format(
            "[%s] 本轮清除 %d 件：%s。下次 %d 天后再检查。",
            label, total, detail, nextDays))
    else
        GLOBAL.TheNet:Announce(GLOBAL.string.format(
            "[%s] 本轮无需清除（地下世界独立运行）。下次 %d 天后再检查。",
            label, nextDays))
    end
end

-- 清理前提前公告（简洁一行；仅主分片播报）
local function AnnounceBefore(mode)
    if not IsMasterShard() then
        return
    end
    if mode == "timed" then
        GLOBAL.TheNet:Announce(GLOBAL.string.format(
            "[定时清除] %d 秒后清理安全距离外的散落物，请及时收回。", NOTICE_ADVANCE))
    else
        GLOBAL.TheNet:Announce(GLOBAL.string.format(
            "[计时清除] %d 秒后检查并清理落地满期的散落物，请及时收回。", NOTICE_ADVANCE))
    end
end

-- 新玩家加入时补挂「玩家主动丢弃」监听（仅自动堆叠开启时需要）
AddPlayerPostInit(function(player)
    if STACK_ENABLED then
        GLOBAL.pcall(Stacker.HookPlayer, player, STACK_PLAYER_DROP)
    end
end)

-- 读取当前开启的年度活动（每轮实时读，活动切换后无需重载 Mod）
-- IsSpecialEventActive / SPECIAL_EVENTS / IsAny_YearOfThe_EventActive 均为官方 constants.lua 全局
local YOT_KEYS = {
    "YOTP", "YOTR", "YOTC", "YOTB", "YOTG", "YOTV",
    "YOT_CATCOON", "YOTD", "YOTS", "YOTH",
}

local function ReadEventActive()
    local active = {}
    if GLOBAL.IsSpecialEventActive ~= nil and GLOBAL.SPECIAL_EVENTS ~= nil then
        for _, key in ipairs(YOT_KEYS) do
            local event = GLOBAL.SPECIAL_EVENTS[key]
            if event ~= nil and GLOBAL.IsSpecialEventActive(event) then
                active[key] = true
            end
        end
    end
    -- 「任一农历新年（生肖年）活动开启」：官方接口同时检查主活动与额外活动，
    -- 只要其中一个启动就生效（红包、幸运金块、锦鲤等来源横跨多个年份）。
    if GLOBAL.IsAny_YearOfThe_EventActive ~= nil then
        active.ANY_YOT = GLOBAL.IsAny_YearOfThe_EventActive() and true or false
    else
        active.ANY_YOT = false
        for _, key in ipairs(YOT_KEYS) do
            if active[key] then
                active.ANY_YOT = true
                break
            end
        end
    end
    return active
end

-- 单轮清理（pcall 容错：某轮异常不会让定时任务永久停摆）
local function RunCleanup(mode, label, nextDays, periodSeconds)
    local events = ReadEventActive()
    if DEBUG_LOG then
        local keys = {}
        for key, on in GLOBAL.pairs(events) do
            if on then
                keys[#keys + 1] = key
            end
        end
        table.sort(keys)
        DLog("触发「%s」mode=%s 设定=%d天(periodSeconds=%s) 安全距离平方=%d 危险清理=%s 当前开启活动=[%s]",
            label, mode, nextDays, tostring(periodSeconds), SAFE_DIST_SQ,
            DANGER_MODE and "开" or "关", #keys > 0 and table.concat(keys, ",") or "无")
    end
    local ok, stats, total = GLOBAL.pcall(Cleaner.Run, {
        mode = mode,
        periodSeconds = periodSeconds,
        safeDistSq = SAFE_DIST_SQ,
        enabled = enabled,
        eventActive = events,
        dangerMode = DANGER_MODE,
        debug = DEBUG_LOG,
    })
    if GLOBAL.collectgarbage ~= nil then
        GLOBAL.pcall(GLOBAL.collectgarbage, "collect")
    end
    if ok then
        if DEBUG_LOG then
            if total ~= nil and total > 0 then
                DLog("「%s」完成：本轮共清除 %d 件：%s", label, total, Cleaner.FormatStats(stats, total))
            else
                DLog("「%s」完成：本轮无需清除", label)
            end
        end
        AnnounceResult(label, nextDays, stats, total)
    else
        if DEBUG_LOG then
            DLog("「%s」执行出错：%s", label, tostring(stats))
        end
        if IsMasterShard() then
            GLOBAL.TheNet:Announce(GLOBAL.string.format("[%s] 本轮清除未完成，下个周期会继续尝试。", label))
        end
    end
end

-- ============ 世界初始化 ============
AddSimPostInit(function()
    if GLOBAL.TheWorld == nil or not GLOBAL.TheWorld.ismastersim then
        return
    end

    -- 先撤销自己的旧任务（世界重载时防重复注册）
    if dcl_count_task ~= nil then
        GLOBAL.pcall(function() dcl_count_task:Cancel() end)
        dcl_count_task = nil
    end
    if dcl_timed_task ~= nil then
        GLOBAL.pcall(function() dcl_timed_task:Cancel() end)
        dcl_timed_task = nil
    end
    if dcl_count_notice_task ~= nil then
        GLOBAL.pcall(function() dcl_count_notice_task:Cancel() end)
        dcl_count_notice_task = nil
    end
    if dcl_timed_notice_task ~= nil then
        GLOBAL.pcall(function() dcl_timed_notice_task:Cancel() end)
        dcl_timed_notice_task = nil
    end
    GLOBAL.pcall(function() Stacker.Shutdown() end)

    if DEBUG_LOG then
        local onKeys = {}
        for key, value in GLOBAL.pairs(enabled) do
            if value == true or value == 1 or value == 2 then
                onKeys[#onKeys + 1] = key
            end
        end
        table.sort(onKeys)
        DLog("世界初始化：定时清除=%s 计时清除=%s 安全距离=%d格 自动堆叠=%s 危险清理=%s 调试日志=开",
            TIMED_DAYS > 0 and (tostring(TIMED_DAYS) .. "天") or "关闭",
            COUNT_DAYS > 0 and (tostring(COUNT_DAYS) .. "天") or "关闭",
            SAFE_DIST, STACK_ENABLED and "开" or "关", DANGER_MODE and "开" or "关")
        DLog("已启用类目开关（含仅活动期/始终三态）：%s",
            #onKeys > 0 and table.concat(onKeys, ", ") or "无")
        DLog("固定白名单（永不清理，%d 项）：%s",
            #Cleanlist.FIXED_PROTECTED, table.concat(Cleanlist.FIXED_PROTECTED, ", "))
    end

    -- 定时清除：每隔设定天数把安全距离外的白名单物品一次清光，不看落地时间
    if TIMED_DAYS > 0 then
        local timedSeconds = TUNING.TOTAL_DAY_TIME * TIMED_DAYS
        dcl_timed_task = GLOBAL.TheWorld:DoPeriodicTask(timedSeconds, function()
            RunCleanup("timed", "定时清除", TIMED_DAYS, 0)
        end, timedSeconds)
        if timedSeconds > NOTICE_ADVANCE then
            dcl_timed_notice_task = GLOBAL.TheWorld:DoPeriodicTask(timedSeconds, function()
                GLOBAL.pcall(AnnounceBefore, "timed")
            end, timedSeconds - NOTICE_ADVANCE)
        end
        DLog("已注册定时清除任务：每 %d 游戏日（%d 秒）执行一次", TIMED_DAYS, timedSeconds)
    else
        DLog("定时清除未注册：配置为关闭")
    end

    -- 计时清除：落地满设定天数才清；巡检间隔固定 1 游戏日，首次延迟 = 一个周期
    if COUNT_DAYS > 0 then
        local countSeconds = TUNING.TOTAL_DAY_TIME * COUNT_DAYS
        local tick = TUNING.TOTAL_DAY_TIME -- 每日巡检一次，满天数即清
        dcl_count_task = GLOBAL.TheWorld:DoPeriodicTask(tick, function()
            RunCleanup("count", "计时清除", COUNT_DAYS, countSeconds)
        end, countSeconds)
        if countSeconds > NOTICE_ADVANCE and tick > NOTICE_ADVANCE then
            dcl_count_notice_task = GLOBAL.TheWorld:DoPeriodicTask(tick, function()
                GLOBAL.pcall(AnnounceBefore, "count")
            end, countSeconds - NOTICE_ADVANCE)
        end
        DLog("已注册计时清除任务：每 1 游戏日（%d 秒）巡检一次，落地满 %d 天清除，首次延迟 %d 游戏日",
            TUNING.TOTAL_DAY_TIME, COUNT_DAYS, COUNT_DAYS)
    else
        DLog("计时清除未注册：配置为关闭")
    end

    -- 堆叠子系统（独立开关，装不装都不影响清理）
    if STACK_ENABLED then
        GLOBAL.pcall(function() Stacker.Install({ stackPlayerDrop = STACK_PLAYER_DROP, stackRadius = STACK_RADIUS, debug = DEBUG_LOG }) end)
        DLog("自动堆叠已安装（玩家丢弃物=%s，堆叠范围=%s 单位≈%.1f 地皮）", DropModeName(STACK_PLAYER_DROP), tostring(STACK_RADIUS), (GLOBAL.tonumber(STACK_RADIUS) or 0) / 4)
    end
end)
