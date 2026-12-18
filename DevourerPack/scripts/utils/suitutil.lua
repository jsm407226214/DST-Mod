-- 套装文本：按当前件数只显示已生效的层数，并标注叠加型/取最高型
local add_configs = require("configs/add_configs")

local SuitUtil = {}

local function GetSuitMax(cfg)
    local max = cfg.max
    if not max and cfg.tiers then
        for tier in pairs(cfg.tiers) do
            if not max or tier > max then
                max = tier
            end
        end
    end
    return max or 1
end

local function GetSuitTypeText(cfg)
    if not cfg.tiers then
        return nil
    end
    local suit_type = cfg.type or "max"
    return suit_type == "stack"
        and STRINGS.DP_DevourerPack.SUIT_TYPE_STACK
        or STRINGS.DP_DevourerPack.SUIT_TYPE_MAX
end

local function FormatEffects(fx)
    local parts = {}
    for stat, value in pairs(fx or {}) do
        local fmt = STRINGS.DP_DevourerPack.EFFECTS[stat]
        if fmt then
            if type(value) == "boolean" then
                if value then
                    table.insert(parts, fmt)
                end
            elseif type(value) == "number" and value > 0 then
                local display = add_configs.percent_effects[stat] and value * 100 or value
                table.insert(parts, string.format(fmt, display))
            end
        end
    end
    return table.concat(parts, "，")
end

local function GetActiveTiers(cfg, count)
    local list = {}
    if cfg.tiers then
        for tier in pairs(cfg.tiers) do
            if count >= tier then
                table.insert(list, tier)
            end
        end
        table.sort(list)
    end
    return list
end

-- 全部层数(含还没达成的)：小弹窗用它当"说明书"，左侧汇总列表只用 GetActiveTiers
local function GetAllTiers(cfg)
    local list = {}
    for tier in pairs(cfg.tiers or {}) do
        table.insert(list, tier)
    end
    table.sort(list)
    return list
end

local function GetSuitLevel(suitKey)
    if add_configs.level_up.lv1.effect[suitKey] then
        return 1
    elseif add_configs.level_up.lv2.effect[suitKey] then
        return 2
    end
    return 3
end

-- 返回：标题 + 每个层数一行；show_all=true 时连没达成的层数也列出(标注"未达成")
function SuitUtil.BuildLines(suitKey, count, current_lv, show_all)
    local cfg = add_configs.suits[suitKey]
    if not cfg then
        return {}
    end

    local name = STRINGS.DP_DevourerPack.EFFECTS[suitKey] or suitKey
    name = name:gsub("%s+$", "")

    -- 中文字体里【】会渲染成近似竖线，看起来像多余的分隔符，这里只用空格
    local header = string.format("%s %d/%d", name, count, GetSuitMax(cfg))
    local type_text = GetSuitTypeText(cfg)
    if type_text then
        header = header .. " " .. type_text
    end

    local required_lv = GetSuitLevel(suitKey)
    if current_lv and current_lv < required_lv then
        header = header .. " " .. (required_lv == 2
            and STRINGS.DP_DevourerPack.LEVEL_UP_MSG.UP_LV2_UNLOCK
            or STRINGS.DP_DevourerPack.LEVEL_UP_MSG.UP_LV3_UNLOCK)
    end

    local lines = { header }
    local tiers = show_all and GetAllTiers(cfg) or GetActiveTiers(cfg, count)
    for _, tier in ipairs(tiers) do
        local fx_text = FormatEffects(cfg.tiers[tier])
        if fx_text ~= "" then
            local line = string.format(STRINGS.DP_DevourerPack.SUIT_TIER_FMT, tier, fx_text)
            if show_all and (count or 0) < tier then
                line = line .. (STRINGS.DP_DevourerPack.SUIT_TIER_LOCKED or "")
            end
            table.insert(lines, line)
        end
    end
    return lines
end

-- 单行文本：用于控制面板和月岩提示
function SuitUtil.BuildInline(suitKey, count, current_lv)
    local lines = SuitUtil.BuildLines(suitKey, count, current_lv)
    if #lines == 0 then
        return ""
    elseif #lines == 1 then
        return lines[1]
    end

    local rest = {}
    for i = 2, #lines do
        table.insert(rest, lines[i])
    end
    return lines[1] .. " (" .. table.concat(rest, "; ") .. ")"
end

return SuitUtil
