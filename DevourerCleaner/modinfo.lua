-- 吞噬清理 配置清单
-- 纯配置页定义；业务逻辑见 modmain.lua 与 scripts/。
-- 所有清理开关只影响「散落在地面/洞穴地面、远离玩家、无主人」的可拾取物品，
-- 箱子、背包、鼹鼠洞内的物品不受影响。
--
-- 注意：配置页顶部 hover 说明区只能容纳约两行中文（约 40 个汉字），
-- 超长会被裁切甚至整段不显示，所以每条 hover 都需保持简短。

name = "吞噬清理"
author = "江湖书生敏而好学"
version = "1.0.9"
description = ([[
[版本: %s]
定期清理远离玩家的地面散落物，可选自动堆叠，缓解卡顿。
【范围】仅地表/洞穴地面；箱子、背包、鼹鼠洞、生物、植物、树木不动；只清安全距离外、无主人的清单物品。
【固定白名单】萤火虫、吞噬者背包、礼物、眼骨、星空、瓦器人、捆绑物资，永不清理。
【方式】定时清除＝每 N 天全清；计时清除＝落地满 N 天才清；两者独立可开关。周期单位：游戏日（1 日≈8 分钟）。
]]):format(version)
api_version = 10
dst_compatible = true
dont_starve_compatible = false
all_clients_require_mod = false
client_only_mod = false
icon_atlas = "modicon.xml"
icon = "modicon.tex"

-- 辅助函数：生成「开/关」型开关（on_hover / off_hover 为下拉值的悬停说明）
local function switch(default, on_hover, off_hover)
    return {
        { description = "开启", data = true, hover = on_hover or "开启，清理此类物品" },
        { description = "关闭", data = false, hover = off_hover or "关闭，不清理此类物品" },
    }, default
end

-- 辅助函数：三态开关（关闭 / 仅活动期清理 / 始终清理）
local function triSwitch(default, off_hover, event_hover, always_hover)
    return {
        { description = "关闭", data = 0, hover = off_hover or "关闭，不清理" },
        { description = "仅活动期清理", data = 1, hover = event_hover or "仅活动期开启时清理" },
        { description = "清理", data = 2, hover = always_hover or "任何时候都清理" },
    }, default
end

-- 辅助函数：分组标题（不可点击，仅作视觉分隔）
local function section(title, tip)
    return {
        name = "",
        label = title,
        hover = tip or "",
        options = { { description = "", data = false, hover = tip or "" } },
        default = false,
    }
end

configuration_options = {
    -- ===== 基础设置 =====
    section("【基础设置】", "清理周期与安全距离设置。"),
    {
        name = "dcl_timed_days",
        label = "定时清除（周期全清）",
        hover = "每隔设定天数，全清安全距离外的地面物品；与计时清除独立。默认关闭。",
        options = {
            { description = "关闭（默认）", data = 0, hover = "不启用定时清除" },
            { description = "5 天", data = 5, hover = "每 5 游戏日全清一次" },
            { description = "10 天", data = 10, hover = "每 10 游戏日全清一次" },
            { description = "15 天", data = 15, hover = "每 15 游戏日全清一次" },
            { description = "20 天", data = 20, hover = "每 20 游戏日全清一次" },
            { description = "30 天", data = 30, hover = "每 30 游戏日全清一次" },
        },
        default = 0,
    },
    {
        name = "dcl_count_days",
        label = "计时清除（落地天数）",
        hover = "物品远离玩家、落地满设定天数后清除；与定时清除独立。默认 3 天。",
        options = {
            { description = "关闭", data = 0, hover = "不启用计时清除" },
            { description = "1 天", data = 1, hover = "落地满 1 游戏日清除" },
            { description = "2 天", data = 2, hover = "落地满 2 游戏日清除" },
            { description = "3 天（默认）", data = 3, hover = "落地满 3 游戏日清除（默认）" },
            { description = "4 天", data = 4, hover = "落地满 4 游戏日清除" },
            { description = "5 天", data = 5, hover = "落地满 5 游戏日清除" },
        },
        default = 3,
    },
    {
        name = "dcl_safe_distance",
        label = "安全距离（格）",
        hover = "玩家周围此半径内的物品不清理；计时清除也会在此重置。默认 25 格。",
        options = {
            { description = "5 格", data = 5, hover = "玩家 5 格内受保护不清理" },
            { description = "10 格", data = 10, hover = "玩家 10 格内受保护不清理" },
            { description = "15 格", data = 15, hover = "玩家 15 格内受保护不清理" },
            { description = "20 格", data = 20, hover = "玩家 20 格内受保护不清理" },
            { description = "25 格（默认）", data = 25, hover = "玩家 25 格内受保护不清理（默认）" },
            { description = "35 格", data = 35, hover = "玩家 35 格内受保护不清理" },
            { description = "50 格", data = 50, hover = "玩家 50 格内受保护不清理" },
        },
        default = 25,
    },
    {
        name = "dcl_stack",
        label = "自动堆叠",
        hover = "自动合并玩家周围地面同类可堆叠物品，减少实体数。默认关闭。",
        options = switch(false, "开启自动堆叠", "关闭自动堆叠（默认）"), default = false,
    },
    {
        name = "dcl_stack_radius",
        label = "堆叠范围（地皮）",
        hover = "以玩家为中心自动合堆的半径；1 地皮=4 距离单位。默认 5 地皮。",
        options = {
            { description = "2 地皮（近）", data = 8, hover = "约 2 格地皮范围" },
            { description = "3 地皮", data = 12, hover = "约 3 格地皮范围" },
            { description = "4 地皮", data = 16, hover = "约 4 格地皮范围" },
            { description = "5 地皮（默认）", data = 20, hover = "约 5 格地皮，同原版自动合并范围" },
            { description = "7.5 地皮", data = 30, hover = "约 7.5 格地皮范围" },
            { description = "10 地皮", data = 40, hover = "约 10 格地皮范围" },
        },
        default = 20,
    },
    {
        name = "dcl_stack_player_drop",
        label = "堆叠玩家丢弃物",
        hover = "开：保护10秒后合堆或立刻合堆；关：永不自动合堆。默认关。",
        options = {
            { description = "关闭（永不自动合堆）", data = 0, hover = "玩家丢弃物永不自动合堆（默认）" },
            { description = "开启（10秒保护后合堆）", data = 1, hover = "丢出后保护10秒，到期立刻尝试合堆" },
            { description = "开启（立刻合堆）", data = 2, hover = "丢出后立即就近合堆，无保护期" },
        },
        default = 0,
    },

    -- ===== 活动专区 · 万圣夜 =====
    section("【万圣夜】", "万圣夜活动掉落物与道具。"),
    {
        name = "dcl_halloween_candy",
        label = "【万圣夜】糖果",
        hover = "清理 14 种万圣节糖果。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_halloween_bag",
        label = "【万圣夜】糖果袋",
        hover = "清理丢在地上的万圣节糖果袋，放在身上或容器内不受影响。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_halloween_bomb",
        label = "【万圣夜】南瓜炸弹",
        hover = "清理未使用的南瓜炸弹。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_halloween_pumpkin",
        label = "【万圣夜】南瓜道具",
        hover = "清理南瓜雕刻刀与尖种子。默认开启。",
        options = switch(true), default = true,
    },

    -- ===== 活动专区 · 冬季盛宴 =====
    section("【冬季盛宴】", "冬日食物、烤炉料理与装饰。"),
    {
        name = "dcl_feast_food",
        label = "【冬季盛宴】节日食物",
        hover = "清理 9 种冬日食物与节日欢愉（烤炉燃料）。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_feast_cooking",
        label = "【冬季盛宴】烤炉料理",
        hover = "清理盛宴烤炉制作的 18 种料理。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_feast_snowball",
        label = "【冬季盛宴】雪球",
        hover = "清理雪球。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_feast_decor",
        label = "【冬季盛宴】圣诞装饰",
        hover = "清理圣诞小玩意、圣诞灯等装饰。默认关闭。",
        options = switch(false), default = false,
    },

    -- ===== 活动专区 · 农历新年 =====
    section("【农历新年】", "生肖年活动产出与幸运物。"),
    {
        name = "dcl_lunar_pig_food",
        label = "【农历新年】猪年食物",
        hover = "清理猪年贡品烤肉、八宝泥馅饼、鱼头串。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_lunar_rabbit_food",
        label = "【农历新年】兔人年食物",
        hover = "清理兔人年兔子卷、月饼、月冻、泡芙串。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_lunar_golden_belt",
        label = "【农历新年】金腰带",
        hover = "清理猪掉落的金腰带；「仅活动期」＝任一农历新年活动期。默认仅活动期。",
        options = triSwitch(1, "不清理金腰带", "仅任一农历新年活动期清理", "任何时候都清理金腰带"), default = 1,
    },
    {
        name = "dcl_lunar_lucky",
        label = "【农历新年】幸运金块与红包",
        hover = "清理幸运金块与各年红包；「仅活动期」判定同金腰带。默认始终清理。",
        options = triSwitch(2, "不清理幸运金块与红包", "仅任一农历新年活动期清理", "任何时候都清理（默认）"), default = 2,
    },

    -- ===== 通用物品区 =====
    section("【通用物品】", "日常散落材料与装备。"),
    {
        name = "dcl_fertilizer",
        label = "【通用】肥料类",
        hover = "清理粪肥、鸟粪、腐烂物、腐烂鸟蛋、变质鱼等。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_plant",
        label = "【通用】植物类",
        hover = "清理种子、木头、树枝、草、芦苇、花瓣、树根等植物材料。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_ore",
        label = "【通用】矿石类",
        hover = "清理石头、燧石、硝石、盐晶、骨片、化石、冰块、大理石等。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_creature",
        label = "【通用】生物掉落",
        hover = "清理蜘蛛丝、腺体、犬牙、触手皮、羽毛、噩梦燃料等掉落物。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_food",
        label = "【通用】食物类",
        hover = "清理肉、蛋、浆果、香蕉、胡萝卜、蜂蜜、蘑菇等食物。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_tool",
        label = "【通用】工具类",
        hover = "清理旧工具、黄金工具与热能工具。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_weapon",
        label = "【通用】武器类",
        hover = "清理触手尖刺、长矛、火腿棒、暗夜剑等武器与 6 种吹箭。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_parts",
        label = "【通用】零件与玩具",
        hover = "清理齿轮与全部 46 种可换金块的旧玩具。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_refine",
        label = "【通用】合成类",
        hover = "清理绳子、木板、石砖、纸、电子元件、蜂蜡、铥矿等合成材料。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_equip",
        label = "【通用】装备类",
        hover = "清理草甲、木甲、头盔等旧装备；陷阱与捕鸟陷阱永不清理。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_nautical",
        label = "【通用】航海类",
        hover = "清理桨、浮木桨、战桨、利爪船桨等船桨。默认关闭。",
        options = switch(false), default = false,
    },

    -- ===== 稀有类（全部默认关闭）=====
    section("【稀有物品】", "高价值材料，默认全部关闭。"),
    {
        name = "dcl_rare_gem",
        label = "【稀有】宝石矿物",
        hover = "清理各色宝石与彩虹宝石。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_rare_metal",
        label = "【稀有】贵重金属",
        hover = "清理金块、月亮碎片、月岩。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_rare_boss",
        label = "【稀有】Boss 掉落",
        hover = "清理巨鹿眼球、熊皮、鳞片、蜂王浆、暗影心房等。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_rare_relic",
        label = "【稀有】钥匙护符",
        hover = "清理远古钥匙、活木头、一角鲸角、船长帽与各类护符。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_rare_rift",
        label = "【稀有】裂隙材料",
        hover = "清理暗影碎布、绝望石、纯粹辉煌与纯粹恐惧。默认关闭。",
        options = switch(false), default = false,
    },

    -- ===== 危险清理 =====
    section("【危险清理】", "清理清单外的未知物品。"),
    {
        name = "dcl_danger",
        label = "危险清理（清未知物品）",
        hover = "清理清单外未知物品；清单内物品、陷阱、容器与身边物受保护。默认关闭。",
        options = switch(false, "开启危险清理，清清单外物品", "关闭危险清理（默认）"), default = false,
    },

    -- ===== 调试 =====
    section("【调试】", "排查问题时使用。"),
    {
        name = "dcl_debug_log",
        label = "调试日志",
        hover = "开启后在游戏日志打印清理统计，搜索「吞噬清理·调试」。默认关闭。",
        options = switch(false, "开启调试日志，打印到日志文件", "关闭调试日志（默认）"),
        default = false,
    },
}
