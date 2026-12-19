-- 吞噬清理 配置清单
-- 纯配置页定义；业务逻辑见 modmain.lua 与 scripts/。
-- 所有清理开关只影响「散落在地面/洞穴地面、远离玩家、无主人」的可拾取物品，
-- 箱子、背包、鼹鼠洞内的物品不受影响。

name = "吞噬清理"
author = "江湖书生敏而好学"
version = "1.0.1"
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

-- 辅助函数：生成「开/关」型开关
local function switch(default)
    return {
        { description = "开启", data = true },
        { description = "关闭", data = false },
    }, default
end

-- 辅助函数：三态开关（关闭 / 仅活动期清理 / 始终清理）
local function triSwitch(default)
    return {
        { description = "关闭", data = 0 },
        { description = "仅活动期清理", data = 1 },
        { description = "清理", data = 2 },
    }, default
end

-- 辅助函数：分组标题（不可点击，仅作视觉分隔）
local function section(title, tip)
    return {
        name = "",
        label = title,
        hover = tip or "",
        options = { { description = "", data = false } },
        default = false,
    }
end

configuration_options = {
    -- ===== 基础设置 =====
    section("【基础设置】", "清理周期与安全距离。定时清除按周期全清，计时清除按落地天数清，两者各自独立、可分别开关。"),
    {
        name = "dcl_timed_days",
        label = "定时清除（周期全清）",
        hover = "每隔设定天数，把安全距离外的白名单地面物品一次清光，不看它落地多久。\n"
            .. "与计时清除各自独立运行：可单独开，也可同时开；同时开时，定时清除会连未满计时天数的物品一起清掉。\n"
            .. "选「关闭（默认）」则停用。",
        options = {
            { description = "关闭（默认）", data = 0 },
            { description = "5 天", data = 5 },
            { description = "10 天", data = 10 },
            { description = "15 天", data = 15 },
            { description = "20 天", data = 20 },
            { description = "30 天", data = 30 },
        },
        default = 0,
    },
    {
        name = "dcl_count_days",
        label = "计时清除（落地天数）",
        hover = "物品远离玩家、连续落地满设定天数后清除（每 1 游戏日巡检一次）。\n"
            .. "与定时清除搭配：计时清除负责按落地天数慢慢清，定时清除到点则不看天数一次清光；两者各跑各的，可单独开关。\n"
            .. "选「关闭」则停用。",
        options = {
            { description = "关闭", data = 0 },
            { description = "1 天", data = 1 },
            { description = "2 天", data = 2 },
            { description = "3 天（默认）", data = 3 },
            { description = "4 天", data = 4 },
            { description = "5 天", data = 5 },
        },
        default = 3,
    },
    {
        name = "dcl_safe_distance",
        label = "安全距离（格）",
        hover = "玩家周围这个半径内的物品，计时清除与定时清除都不碰；计时清除还会把范围内的落地计时清零，离开范围重新算。默认 25 格。\n"
            .. "建家在资源点旁、垃圾常堆在身边时可选 5 格：把不要的东西丢到 5 格外就能正常计时，满天数或到周期后自动清除。",
        options = {
            { description = "5 格", data = 5 },
            { description = "10 格", data = 10 },
            { description = "15 格", data = 15 },
            { description = "20 格", data = 20 },
            { description = "25 格（默认）", data = 25 },
            { description = "35 格", data = 35 },
            { description = "50 格", data = 50 },
        },
        default = 25,
    },
    {
        name = "dcl_stack",
        label = "自动堆叠",
        hover = "把地面上散落的同类可堆叠物品合并成堆，减少实体数量、缓解卡顿。不影响清理功能，默认关闭。",
        options = switch(false), default = false,
    },

    -- ===== 活动专区 · 万圣夜 =====
    section("【万圣夜】", "活动期大量掉落的糖果、糖袋、南瓜道具等。"),
    {
        name = "dcl_halloween_candy",
        label = "【万圣夜】糖果",
        hover = "清理14种万圣节糖果（糖果苹果、糖果玉米、鬼魂棒棒糖等）。活动期大量产出，建议开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_halloween_bag",
        label = "【万圣夜】糖果袋",
        hover = "万圣节糖果袋：只能装万圣节物品的背包（可装备）。丢在地上的会被清理；背在身上或放在容器内的不受影响。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_halloween_bomb",
        label = "【万圣夜】南瓜炸弹",
        hover = "清理未使用的南瓜炸弹。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_halloween_pumpkin",
        label = "【万圣夜】南瓜道具",
        hover = "清理南瓜雕刻刀（勺/刀/锯）和尖种子。雕刻刀与猪王交易会大量产出；尖种子可种出南瓜。",
        options = switch(true), default = true,
    },

    -- ===== 活动专区 · 冬季盛宴 =====
    section("【冬季盛宴】", "冬日食物、烤炉料理与节日装饰。"),
    {
        name = "dcl_feast_food",
        label = "【冬季盛宴】节日食物",
        hover = "清理9种冬日食物（小姜饼、糖曲奇饼、拐杖糖、水果蛋糕等）以及节日欢愉（烤炉燃料）。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_feast_cooking",
        label = "【冬季盛宴】烤炉料理",
        hover = "清理盛宴烤炉制作的18种料理（比宾卡米糕、烤火鸡、南瓜派、饕餮馅饼等）。都是烤炉产物，非建筑，丢弃后会堆积。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_feast_snowball",
        label = "【冬季盛宴】雪球",
        hover = "清理雪球。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_feast_decor",
        label = "【冬季盛宴】圣诞装饰",
        hover = "清理圣诞小玩意、圣诞灯等节日装饰。装饰偏收藏向，默认关闭，需要时再开。",
        options = switch(false), default = false,
    },

    -- ===== 活动专区 · 农历新年 =====
    section("【农历新年】", "猪年/兔年专属产出，以及各年都会掉落的活动幸运物。"),
    {
        name = "dcl_lunar_pig_food",
        label = "【农历新年】猪年食物",
        hover = "清理猪年贡品食物（贡品烤肉、八宝泥馅饼、鱼头串）。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_lunar_rabbit_food",
        label = "【农历新年】兔人年食物",
        hover = "清理兔人年食物（兔子卷、月饼、月冻、泡芙串）。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_lunar_golden_belt",
        label = "【农历新年】金腰带",
        hover = "猪会掉落金腰带：平时概率 1%，猪年活动期间 50%，活动期极易堆积。\n"
            .. "「仅活动期清理」= 任一农历新年（生肖年）活动开启时清除，用官方活动开关判断；「清理」= 任何时候都清；「关闭」= 不清。\n"
            .. "活动期覆盖猪王之年、兔人之年、龙蝇之年、发条骑士之年等所有生肖年，只要其中一个开启就生效。",
        options = triSwitch(1), default = 1,
    },
    {
        name = "dcl_lunar_lucky",
        label = "【农历新年】幸运金块与红包",
        hover = "清理幸运金块，以及各年活动的红包（打开后即废弃物）。\n"
            .. "来源横跨多个春节活动：各年红包开出、锦鲤、洞穴蠕虫之年的蠕虫直接掉落、比赛奖励等。\n"
            .. "三态同金腰带：「仅活动期清理」在任一生肖年活动开启时生效；默认「清理」即任何时候都清。",
        options = triSwitch(2), default = 2,
    },

    -- ===== 通用物品区 =====
    section("【通用物品】", "日常游玩中常见的散落材料与装备。"),
    {
        name = "dcl_fertilizer",
        label = "【通用】肥料类",
        hover = "清理地上的粪肥、鸟粪、腐烂物、腐烂鸟蛋、变质的鱼等可作肥料原料的东西。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_plant",
        label = "【通用】植物类",
        hover = "清理地上的作物种子、松果、多枝树种、桦树果、木头、树枝、草、芦苇、树苗（含月亮树苗）、草丛（草根）、各类可挖灌木（浆果/多汁浆果/香蕉/尖刺/猴尾草/石果）、花瓣与蕨叶（含干品）、苔藓、灰烬、木炭、树根、浮木桩、公牛海带茎、荧光果、多肉植物、火荨麻叶、犁地草、必忘我、月树花（后六种含干品）。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_ore",
        label = "【通用】矿石类",
        hover = "清理地上的石头、燧石、硝石、盐晶、骨头碎片、化石碎片、冰块、大理石等普通材料。石砖已移入「合成类」；金块、月岩、宝石等贵重矿物请在「稀有类」单独设置。默认开启。",
        options = switch(true), default = true,
    },
    {
        name = "dcl_creature",
        label = "【通用】生物掉落",
        hover = "清理地上的蜘蛛丝、蜘蛛腺、犬牙、针刺、触手皮、蚊子血囊、兔绒、牛毛、牛角、黑/红/蓝/黄羽毛、蛞蝓龟黏液、外壳碎片、脓鼻涕、格罗姆的黏液、噩梦燃料、蜜脾，以及洞穴地热螨掉落的火腺等生物掉落材料。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_food",
        label = "【通用】食物类",
        hover = "清理地上的肉、小肉、熟肉、蛙腿、生鱼肉、鸟蛋、怪物肉、浆果、香蕉、胡萝卜、鱼、蜂蜜、烤南瓜、烤胡萝卜、仙人掌花、仙人掌肉、海带叶、乳白物（双子魔眼掉落）、怪物千层饼、彩虹糖豆，以及采摘下的红/绿/蓝蘑菇与月亮蘑菇（种在地里的蘑菇不清）。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_tool",
        label = "【通用】工具类",
        hover = "清理地上的斧头、鹤嘴锄、铲子、锤子、干草叉、园艺锄、捕虫网、钓竿等旧工具，黄金系列（斧/锄/铲/园艺锄），以及热能工具（炽热斧、炎头锤、烈焰鹤嘴锄、呲啦铲、烧灼园艺锄）。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_weapon",
        label = "【通用】武器类",
        hover = "清理地上的触手尖刺、火腿棒、长矛、战斗长矛、暗夜剑、木头短剑、回旋镖等旧武器，以及全部6种吹箭。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_parts",
        label = "【通用】零件与玩具",
        hover = "清理地上的齿轮与全部46种可换金块的旧玩具（小玩意，含万圣节款）。默认关闭。\n"
            .. "注意：熔化的弹珠（弹弓弹药）、硬化橡胶塞（海钓浮标）、弯曲的叉子（海钓鱼饵）另有用途，也一并清理。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_refine",
        label = "【通用】合成类",
        hover = "清理地上的合成中间材料：绳子、木板、石砖、莎草纸、电子元件（玩家俗称电线）、蜡纸、蜂蜡、捆绑包装、铥矿——由基础资源合成、又是大量配方的原料。噩梦燃料归生物掉落类。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_equip",
        label = "【通用】装备类",
        hover = "清理地上的草甲、木甲、橄榄球头盔等旧基础装备。长矛、火腿棒等武器在武器类。陷阱与捕鸟陷阱不清理（地面上的陷阱都是已布置状态，可能带诱饵或夹着猎物，永远保护）。默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_nautical",
        label = "【通用】航海类",
        hover = "清理地上的桨、浮木桨、战桨、利爪船桨等船桨类物品。船套装、锚套装、桅杆套装等船体部件不包含。默认关闭。",
        options = switch(false), default = false,
    },

    -- ===== 稀有类（全部默认关闭）=====
    section("【稀有物品】", "获取难度较高的材料，全部默认关闭，请按需开启。"),
    {
        name = "dcl_rare_gem",
        label = "【稀有】宝石矿物",
        hover = "清理地上零散的红/蓝/紫/黄/绿/橙宝石与彩虹宝石。较珍贵，默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_rare_metal",
        label = "【稀有】贵重金属",
        hover = "清理地上的金块、月亮碎片、月岩。默认关闭。注意：月亮石周围的装饰碎石（月亮石碎块）不清理。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_rare_boss",
        label = "【稀有】Boss掉落",
        hover = "清理地上的独眼巨鹿眼球、熊皮、鳞片、邪天翁羽毛、麋鹿鹅羽毛、海象牙、蜂王浆、暗影心房、亮茄外壳等。获取困难，默认关闭，谨慎开启。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_rare_relic",
        label = "【稀有】钥匙护符",
        hover = "清理远古钥匙、活木头、一角鲸的角、船长的三角帽，以及寒冰/懒人/建造/魔光/梦魇护符等。极其珍贵，默认关闭。",
        options = switch(false), default = false,
    },
    {
        name = "dcl_rare_rift",
        label = "【稀有】裂隙材料",
        hover = "清理暗影碎布、绝望石、纯粹辉煌、纯粹恐惧。暗影/月相裂隙玩法的高级材料，获取不易，默认关闭。",
        options = switch(false), default = false,
    },

    -- ===== 危险清理 =====
    section("【危险清理】", "针对其他 Mod 产生、本清单未收录的未知地上物品。默认关闭，请谨慎使用。"),
    {
        name = "dcl_danger",
        label = "危险清理（清未知物品）",
        hover = "开启后，凡不在本 Mod 任何清理清单里的地上物品都会被清理——用于应对其他 Mod 大量产出、而你不知道其内部名称的物品。\n"
            .. "【受保护，不会清】上面清单里列出的物品（无论开关是否开启）、固定白名单物品（萤火虫、吞噬者背包、礼物、眼骨、星空、瓦器人、捆绑物资）、陷阱与捕鸟陷阱、生物、植物、树木、箱子/背包/鼹鼠洞内的物品、玩家身边的物品。\n"
            .. "【同样遵守】远离所有玩家 + 无主人。仅清地表与洞穴地面散落物：计时清除需落地满天数，定时清除到点即清。默认关闭。",
        options = switch(false), default = false,
    },

    -- ===== 调试 =====
    section("【调试】", "排查问题时使用，不影响正常清理与播报。"),
    {
        name = "dcl_debug_log",
        label = "调试日志",
        hover = "开启后，把配置读取、任务注册、每轮清理的扫描/命中/跳过/实际清除数量，以及危险清理命中的未知物品名打印到游戏日志文件（client_log.txt / 服务端日志），方便排查是否正常运行。\n"
            .. "在日志中搜索「吞噬清理·调试」即可定位。默认关闭，不影响玩家播报。",
        options = switch(false),
        default = false,
    },
}
