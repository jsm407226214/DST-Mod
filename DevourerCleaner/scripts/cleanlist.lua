--[[
吞噬清理 · 可清理清单 + 固定白名单
================================================
只有本文件列出的 prefab / 前缀 / 后缀 / 标签会被清理，清单外一律不碰。

另设「固定白名单」（C.FIXED_PROTECTED）：里面的物品永远不清理——
无论类目开关是否开启、无论「危险清理」是否开启、计时/定时都不碰。

结构：大数组 CATEGORIES 里放很多小数组，每个类目一张表：
  {
    config  = "dcl_xxx",   -- 对应 modinfo 的开关名
    label   = "肥料类",     -- 播报用的中文类别名
    prefabs = { ... },      -- 精确 prefab 名（每项行尾中文注释）
    prefixes= { ... },      -- 前缀匹配（自动覆盖一整串编号物品）
    suffixes= { ... },      -- 后缀匹配（如作物种子 carrot_seeds 走 *_seeds）
    tags    = { ... },      -- 标签匹配（比前缀更可靠，如烤炉料理）
    event   = "ANY_YOT",    -- 可选：三态开关「仅活动期清理」用的活动组键，由装配层按官方活动开关填充
  }

中文名不写死：播报时运行期读 STRINGS.NAMES[string.upper(prefab)]（见 GetDisplayName）。
所有 prefab 名均经官方代码 scripts/ 核对存在（工厂函数注册的也算，如 MakeAxe("axe")）。

落地时间戳由清理器统一巡检打戳，精确名/前缀/后缀/标签四类物品用同一套计时，无需预先枚举全名。
]]

local C = {}

-- 取物品官方中文名（运行时读，翻译不可用时回退到 prefab 名）
-- 必须在 AddSimPostInit 之后调用，太早会拿到未翻译的英文。
function C.GetDisplayName(inst)
    if inst == nil then
        return "?"
    end
    local prefab = inst.prefab or ""
    local key = string.upper(prefab)
    local strings = _G.STRINGS
    if strings ~= nil and strings.NAMES ~= nil then
        local name = strings.NAMES[key]
        if name ~= nil and name ~= "" then
            return tostring(name)
        end
    end
    return prefab
end

-- 类别：每个开关一张小表，注释写明官方中文名
C.CATEGORIES = {
    -- ========== 活动专区 · 万圣夜 ==========
    {
        config = "dcl_halloween_candy",
        label = "万圣糖果",
        -- 14种万圣糖果（糖果苹果、糖果玉米、鬼魂棒棒糖……），前缀整组匹配
        prefixes = { "halloweencandy_" },
    },
    {
        config = "dcl_halloween_bag",
        label = "糖果袋",
        -- 万圣节糖果袋（candybag）：可装备的背包容器，只能装万圣节糖果/装饰/小玩意
        prefabs = {
            "candybag", -- 糖果袋（背包）
        },
    },
    {
        config = "dcl_halloween_bomb",
        label = "南瓜炸弹",
        prefabs = {
            "pumpkin_bomb", -- 南瓜炸弹
        },
    },
    {
        config = "dcl_halloween_pumpkin",
        label = "南瓜道具",
        prefabs = {
            "pumpkin_seeds", -- 尖种子（种下去长南瓜）
        },
        -- 南瓜雕刻刀：勺/刀/锯，工厂函数按编号生成，前缀整组匹配
        prefixes = { "pumpkincarver" },
    },

    -- ========== 活动专区 · 冬季盛宴 ==========
    {
        config = "dcl_feast_food",
        label = "节日食物",
        -- 9种冬日食物（小姜饼、糖曲奇饼、拐杖糖……），前缀整组匹配
        prefixes = { "winter_food" },
        prefabs = {
            "wintersfeastfuel", -- 节日欢愉（烤炉燃料）
        },
    },
    {
        config = "dcl_feast_cooking",
        label = "烤炉料理",
        -- 盛宴烤炉做的18种料理都带这个标签（比 wintercooking_ 前缀可靠）
        tags = { "wintersfeastcookedfood" },
    },
    {
        config = "dcl_feast_snowball",
        label = "雪球",
        prefabs = {
            "snowball_item", -- 雪球
        },
    },
    {
        config = "dcl_feast_decor",
        label = "圣诞装饰",
        -- 冬季装饰（小玩意/灯/华丽装饰）：前缀整组匹配
        prefixes = { "winter_ornament" },
    },

    -- ========== 活动专区 · 农历新年 ==========
    {
        config = "dcl_lunar_pig_food",
        label = "猪年食物",
        prefixes = { "yotp_food" }, -- 猪年贡品食物3种
    },
    {
        config = "dcl_lunar_rabbit_food",
        label = "兔人年食物",
        prefixes = { "yotr_food" }, -- 兔人年食物4种
    },
    {
        config = "dcl_lunar_golden_belt",
        label = "金腰带",
        -- 官方中文名「金腰带」（Golden Belt）：猪平时1%概率、猪年活动50%概率携带，
        -- 猪死亡/搬家时掉在地上。三态开关的「仅活动期清理」靠 event 字段判定。
        prefabs = { "pig_token" }, -- 金腰带
        event = "ANY_YOT",
    },
    {
        config = "dcl_lunar_lucky",
        label = "活动幸运物",
        -- 幸运金块 + 各年红包。红包各活动变体（redpouch_yotp/yotc/yotb/yotr/yoth…）
        -- 都用 SetPrefabNameOverride("redpouch") 显示为「红包」，用前缀整组匹配。
        -- 幸运金块来源不只红包：锦鲤、洞穴蠕虫之年的蠕虫、比赛奖励等也会掉落，
        -- 因此「仅活动期清理」按任一生肖年活动开启判定，与金腰带共用同一活动组。
        prefabs = {
            "lucky_goldnugget", -- 幸运金块
        },
        prefixes = { "redpouch" }, -- 红包（各年份变体通吃）
        event = "ANY_YOT",
    },

    -- ========== 通用物品区 ==========
    {
        config = "dcl_fertilizer",
        label = "肥料类",
        -- 易腐烂的厨余与粪肥类（堆肥/肥料原料）
        prefabs = {
            "spoiled_food",   -- 腐烂物
            "poop",           -- 粪肥
            "guano",          -- 鸟粪
            "rottenegg",      -- 腐烂鸟蛋
            "spoiled_fish",   -- 变质的鱼
        },
    },
    {
        config = "dcl_plant",
        label = "植物类",
        -- 基础植物材料、月岛/海产植物（含干品）与燃烧残留：作物种子整组匹配
        -- （15种 <作物>_seeds 走后缀 *_seeds，普通种子/烤种子走前缀 seeds）；
        -- 可挖起的植物、落在地上的花瓣/蕨叶/苔藓、灰烬、木炭也归本类。
        prefixes = { "seeds" },
        suffixes = { "_seeds" },
        prefabs = {
            "pinecone",       -- 松果
            "twiggy_nut",     -- 多枝树种
            "birchnut",       -- 桦树果（桦栗果）
            "log",            -- 木头
            "twigs",          -- 树枝
            "cutgrass",       -- 采下的草
            "cutreeds",       -- 采下的芦苇
            "dug_sapling",    -- 树苗
            "dug_sapling_moon", -- 树苗（月岛月亮树苗，挖起可种回）
            "dug_grass",      -- 草丛（玩家俗称草根）
            "dug_berrybush",  -- 浆果丛
            "dug_berrybush2", -- 浆果丛（变体）
            "dug_berrybush_juicy", -- 多汁浆果丛
            "dug_bananabush", -- 香蕉丛
            "dug_marsh_bush", -- 尖刺灌木
            "dug_monkeytail", -- 猴尾草（挖起的猴尾草，可种回地上，不是根）
            "dug_rock_avocado_bush", -- 石果灌木丛
            "petals",          -- 花瓣
            "petals_evil",     -- 深色花瓣
            "petals_dried",    -- 干花瓣
            "petals_evil_dried", -- 干深色花瓣
            "foliage",         -- 蕨叶
            "foliage_dried",   -- 干蕨叶
            "cutlichen",       -- 苔藓（洞穴苔藓）
            -- 月岛/海产植物类（均可拾取；后六种另有干品，归本类）
            "bullkelp_root",   -- 公牛海带茎（可种回水面长成公牛海带，类似草根；不是食物）
            "lightbulb",       -- 荧光果
            "succulent_picked",-- 多肉植物
            "succulent_picked_dried", -- 干多肉
            "firenettles",     -- 火荨麻叶
            "firenettles_dried", -- 干火荨麻叶
            "tillweed",        -- 犁地草
            "tillweed_dried",  -- 干犁地草
            "forgetmelots",    -- 必忘我
            "forgetmelots_dried", -- 干必忘我
            "moon_tree_blossom", -- 月树花
            "moon_tree_blossom_dried", -- 干月树花
            -- 燃烧残留
            "ash",            -- 灰烬（烧剩的灰，可做土壤改良剂/换资源）
            "charcoal",       -- 木炭（烧树/营火产物，燃料与制作材料）
            "livingtree_root",-- 完全正常的树根（挖起完全正常之树获得的树根，可再种下）
            "driftwood_log",  -- 浮木桩（海面漂来的浮木，可打捞作材料）
        },
    },
    {
        config = "dcl_ore",
        label = "矿石类",
        -- 普通石材与矿物（金块/月岩/宝石等贵重矿物在稀有类；石砖已移入合成类）
        prefabs = {
            "rocks",        -- 石头（无 stackable，按单件计数）
            "flint",        -- 燧石
            "nitre",        -- 硝石
            "saltrock",     -- 盐晶
            "boneshard",    -- 骨头碎片
            "fossil_piece", -- 化石碎片
            "ice",          -- 冰（冰川/雪球等采下的冰块）
            "marble",       -- 大理石（雕像/大理石像掉落）
        },
    },
    {
        config = "dcl_creature",
        label = "生物掉落",
        -- 怪物与生物掉落的基础材料（火腺来自洞穴地热螨；含牛毛、牛角与各色鸟羽）
        prefabs = {
            "tentaclespots",  -- 触手皮
            "silk",           -- 蜘蛛丝
            "spidergland",    -- 蜘蛛腺
            "houndstooth",    -- 犬牙
            "stinger",        -- 针刺
            "mosquitosack",   -- 蚊子血囊
            "manrabbit_tail", -- 兔绒
            "beefalowool",    -- 牛毛（皮弗娄牛掉落/剃毛）
            "horn",           -- 牛角（皮弗娄牛掉落）
            "feather_crow",   -- 黑色羽毛
            "feather_robin",  -- 红色羽毛
            "feather_robin_winter", -- 蓝色羽毛
            "feather_canary", -- 黄色羽毛
            "slurtleslime",   -- 蛞蝓龟黏液
            "slurtle_shellpieces", -- 外壳碎片（蛞蝓龟/蜗牛龟掉落）
            "phlegm",         -- 脓鼻涕
            "glommerfuel",    -- 格罗姆的黏液
            "mitegland",      -- 火腺（洞穴地热螨掉落，做热能工具的材料）
            "nightmarefuel",  -- 噩梦燃料（暗影生物/疯兔等掉落）
            "honeycomb",      -- 蜜脾（蜂后掉落）
        },
    },
    {
        config = "dcl_food",
        label = "食物类",
        -- 普通食物与食物制成品。蘑菇只列采摘下来的 *_cap，不列种在地里的
        -- red_mushroom / green_mushroom / blue_mushroom / moon_mushroom（场景植物）。
        prefabs = {
            "meat",            -- 肉
            "smallmeat",       -- 小肉
            "cookedmeat",      -- 熟肉
            "froglegs",        -- 蛙腿
            "fishmeat",        -- 生鱼肉
            "bird_egg",        -- 鸟蛋（官方 prefab 名为 bird_egg）
            "monstermeat",     -- 怪物肉
            "monsterlasagna",  -- 怪物千层饼
            "pumpkin_cooked",  -- 烤南瓜
            "carrot_cooked",   -- 烤胡萝卜
            "carrot",          -- 胡萝卜
            "berries",         -- 浆果
            "cave_banana",     -- 香蕉
            "cactus_flower",   -- 仙人掌花
            "cactus_meat",     -- 仙人掌肉（仙人掌采集，可烹饪）
            "red_cap",         -- 采摘的红蘑菇
            "green_cap",       -- 采摘的绿蘑菇
            "blue_cap",        -- 采摘的蓝蘑菇
            "moon_cap",        -- 月亮蘑菇
            "kelp",            -- 海带叶
            "fish",            -- 鱼（see: cookedfish 等，fish 为工厂注册名）
            "honey",           -- 蜂蜜
            "milkywhites",     -- 乳白物（双子魔眼掉落）
            "jellybean",       -- 彩虹糖豆
        },
    },
    {
        config = "dcl_tool",
        label = "工具类",
        -- 普通/黄金/热能工具（热能工具靠温度驱动，由火腺制作）
        prefabs = {
            -- 普通工具
            "axe",            -- 斧头
            "pickaxe",        -- 鹤嘴锄
            "shovel",         -- 铲子
            "hammer",         -- 锤子
            "pitchfork",      -- 干草叉
            "bugnet",         -- 捕虫网
            "fishingrod",     -- 淡水钓竿
            "farm_hoe",       -- 园艺锄
            -- 黄金系列
            "goldenaxe",      -- 黄金斧头
            "goldenpickaxe",  -- 黄金鹤嘴锄
            "goldenshovel",   -- 黄金铲子
            "golden_farm_hoe",-- 黄金园艺锄
            -- 热能工具（造价便宜，靠温度驱动，材料是洞穴地热螨的火腺）
            "fumaroleaxe",         -- 炽热斧
            "fumarolehammer",      -- 炎头锤
            "fumarolepickaxe",     -- 烈焰鹤嘴锄
            "fumaroleshovel",      -- 呲啦铲
            "fumarole_farm_hoe",   -- 烧灼园艺锄
        },
    },
    {
        config = "dcl_weapon",
        label = "武器类",
        -- 冷兵器与全部吹箭
        prefabs = {
            "tentaclespike",   -- 触手尖刺
            "hambat",          -- 火腿棒
            "spear",           -- 长矛
            "nightsword",      -- 暗夜剑
            "cutless",         -- 木头短剑
            "spear_wathgrithr",-- 战斗长矛
            "boomerang",       -- 回旋镖
            -- 吹箭（全部6种，工厂/前缀方式注册）
            "blowdart_pipe",   -- 吹箭
            "blowdart_sleep",  -- 催眠吹箭
            "blowdart_fire",   -- 火焰吹箭
            "blowdart_yellow", -- 雷电吹箭
            "blowdart_lava",   -- 熔化吹箭
            "blowdart_lava2",  -- 吹箭(LAVA型)
            -- 注：公牛海带茎(bullkelp_root)已移入植物类（类似草根的种植物）
        },
    },
    {
        config = "dcl_parts",
        label = "零件玩具",
        -- 齿轮 + 全部 46 种可给猪王换金块的旧玩具（小玩意）。
        -- 玩具由官方 trinkets.lua 的 MakeTrinket(1..NUM_TRINKETS=46) 生成，trinket_32~46 为万圣节风格款。
        -- 其中三件另有实际用途，按用户要求也列入本类（配置页 hover 简短提示）：
        --   trinket_1  熔化的弹珠  —— 弹弓弹药
        --   trinket_8  硬化橡胶塞  —— 海钓浮标
        --   trinket_17 弯曲的叉子  —— 海钓鱼饵
        -- 电子元件（transistor）已移入「合成类」。
        prefabs = {
            "gears",      -- 齿轮
            "trinket_1",  -- 熔化的弹珠（弹弓弹药）
            "trinket_2",  -- 假卡祖笛
            "trinket_3",  -- 戈尔迪之结
            "trinket_4",  -- 地精爷爷
            "trinket_5",  -- 迷你火箭
            "trinket_6",  -- 烂电线（玩具）
            "trinket_7",  -- 杯子和球
            "trinket_8",  -- 硬化橡胶塞（海钓浮标）
            "trinket_9",  -- 不搭的纽扣
            "trinket_10", -- 二手假牙
            "trinket_11", -- 机器人玩偶
            "trinket_12", -- 干瘪的触手
            "trinket_13", -- 地精奶奶
            "trinket_14", -- 漏水的茶杯
            "trinket_15", -- 白色主教（国际象棋）
            "trinket_16", -- 黑色主教（国际象棋）
            "trinket_17", -- 弯曲的叉子（海钓鱼饵）
            "trinket_18", -- 玩具木马
            "trinket_19", -- 失衡陀螺
            "trinket_20", -- 痒痒挠
            "trinket_21", -- 破搅拌器
            "trinket_22", -- 磨损的纱线
            "trinket_23", -- 鞋拔子
            "trinket_24", -- 幸运猫扎尔
            "trinket_25", -- 臭气制造器
            "trinket_26", -- 土豆杯
            "trinket_27", -- 钢丝衣架
            "trinket_28", -- 白色战车（国际象棋）
            "trinket_29", -- 黑色战车（国际象棋）
            "trinket_30", -- 白色骑士（国际象棋）
            "trinket_31", -- 黑色骑士（国际象棋）
            "trinket_32", -- 立方氧化锆球
            "trinket_33", -- 蜘蛛指环
            "trinket_34", -- 猴爪
            "trinket_35", -- 空的长生不老药
            "trinket_36", -- 人造尖牙
            "trinket_37", -- 断桩
            "trinket_38", -- 双筒望远镜
            "trinket_39", -- 单只手套
            "trinket_40", -- 蜗牛秤
            "trinket_41", -- 黏液罐
            "trinket_42", -- 玩具眼镜蛇
            "trinket_43", -- 鳄鱼玩具
            "trinket_44", -- 破碎的玻璃罐
            "trinket_45", -- 奇怪的收音机
            "trinket_46", -- 损坏的吹风机
        },
    },
    {
        config = "dcl_refine",
        label = "合成材料",
        -- 可合成的中间材料（精炼物）：由基础资源合成、又是大量配方的原料。
        -- 按用户要求不含噩梦燃料；石砖/莎草纸分别从矿石类/植物类移来，电子元件从零件玩具移来。
        prefabs = {
            "rope",       -- 绳子（草合成）
            "boards",     -- 木板（木头合成）
            "cutstone",   -- 石砖（石头合成）
            "papyrus",    -- 莎草纸（芦苇合成）
            "transistor", -- 电子元件（玩家俗称电线）
            "waxpaper",   -- 蜡纸（莎草纸+蜂蜡）
            "beeswax",    -- 蜂蜡（蜜脾精炼）
            "bundlewrap", -- 捆绑包装（蜡纸+绳子，打包物资用）
            "thulecite",  -- 铥矿（铥矿碎片合成，远古配方材料）
        },
    },
    {
        config = "dcl_equip",
        label = "装备类",
        -- 旧基础装备（默认关）。陷阱(trap)/捕鸟陷阱(birdtrap)不列入：
        -- 官方只有单一 prefab，地面上的都是已布置态（trap.isset），可能带诱饵或夹着猎物；
        -- cleaner.lua 的 IsProtected 永久保护任何带 trap 组件的实体，危险清理也不碰。
        prefabs = {
            "armorgrass",  -- 草甲
            "armorwood",   -- 木甲
            "footballhat", -- 橄榄球头盔
        },
    },
    {
        config = "dcl_nautical",
        label = "航海类",
        -- 船桨类物品（默认关；均来自官方 oar.lua 工厂，属可拾取物品）
        prefabs = {
            "oar",           -- 桨
            "oar_driftwood", -- 浮木桨
            "oar_monkey",    -- 战桨
            "yotd_oar",      -- 利爪船桨
        },
    },

    -- ========== 稀有类（全部默认关闭）==========
    {
        config = "dcl_rare_gem",
        label = "宝石矿物",
        prefabs = {
            "redgem",          -- 红宝石
            "bluegem",         -- 蓝宝石
            "purplegem",       -- 紫宝石
            "yellowgem",       -- 黄宝石
            "greengem",        -- 绿宝石
            "orangegem",       -- 橙宝石
            "opalpreciousgem", -- 彩虹宝石
        },
    },
    {
        config = "dcl_rare_metal",
        label = "贵重金属",
        prefabs = {
            "goldnugget",     -- 金块
            "moonglass",      -- 月亮碎片（官方中文名；月光玻璃是 moonglass_rock，不在本类）
            "moonrocknugget", -- 月岩（官方中文名，可开采掉落的可堆叠资源）
            -- 注意：moonrock_pieces = 月亮石碎块（Moon Rubble），月石周围的静态地形装饰，
            --       开采什么都不掉落，不属于可囤积资源，因此不加入清理白名单。
        },
    },
    {
        config = "dcl_rare_boss",
        label = "Boss掉落",
        prefabs = {
            "deerclops_eyeball", -- 独眼巨鹿眼球
            "bearger_fur",       -- 熊皮
            "dragon_scales",     -- 鳞片
            "goose_feather",     -- 麋鹿鹅羽毛
            "malbatross_feather",-- 邪天翁羽毛
            "walrus_tusk",       -- 海象牙
            "royal_jelly",       -- 蜂王浆（蜂后掉落）
            "shadowheart",       -- 暗影心房
            "lunarplant_husk",   -- 亮茄外壳
        },
    },
    {
        config = "dcl_rare_relic",
        label = "钥匙护符",
        prefabs = {
            "atrium_key",        -- 远古钥匙
            "klaussackkey",      -- 克劳斯袋子钥匙
            "townportaltalisman",-- 沙之石
            "livinglog",         -- 活木头
            "gnarwail_horn",     -- 一角鲸的角
            "saddlehorn",        -- 鞍角
            "monkey_mediumhat",  -- 船长的三角帽
            "polly_rogershat",   -- 波莉·罗杰的帽子
            "blueamulet",        -- 寒冰护符
            "orangeamulet",      -- 懒人护符
            "greenamulet",       -- 建造护符
            "yellowamulet",      -- 魔光护符
            "purpleamulet",      -- 梦魇护符
        },
    },
    {
        config = "dcl_rare_rift",
        label = "裂隙材料",
        prefabs = {
            "voidcloth",      -- 暗影碎布
            "dreadstone",     -- 绝望石
            "purebrilliance", -- 纯粹辉煌
            "horrorfuel",     -- 纯粹恐惧
        },
    },
}

-- ========== 固定白名单（永久保护，任何模式都不清理） ==========
-- 固定写死在这里，默认就有内容，不需要配置开关。
-- 只要 prefab 命中这里：不清理、不计入任何类目、危险清理也当它不存在。
C.FIXED_PROTECTED = {
    "fireflies",       -- 萤火虫（环境光点，可用捕虫网抓；放在地上时也是 inventoryitem）
    "devourer_pack",   -- 吞噬者背包（外部 Mod 物品）
    "gift",            -- 礼物（冬季盛宴/克劳斯礼物包裹，内含物品，删了会丢内容）
    "bundle",          -- 捆绑物资（用捆绑包装把物品打包成的包裹，内含物品，删了会丢内容）
    "chester_eyebone", -- 眼骨（召唤切斯特）
    "hutch_fishbowl",  -- 星空（Star-sky，召唤洞穴哈奇）
    "storage_robot",   -- 瓦器人（W.O.B.O.T.，薇诺娜的跟随机器人）
}

local FIXED_PROTECTED_SET = {}
for _, prefab in ipairs(C.FIXED_PROTECTED) do
    FIXED_PROTECTED_SET[prefab] = true
end

-- 是否在固定白名单内（按 prefab 精确匹配）
function C.IsFixedProtected(inst)
    return inst ~= nil and FIXED_PROTECTED_SET[inst.prefab or ""] == true
end

-- 建立 prefab -> 所属类目列表 的反向索引（一个 prefab 可能落在多个开关里）
-- 同时汇总所有需要打落地时间戳的精确 prefab 名。
C.prefabToCategories = {}
C.allExactPrefabs = {}
for _, cat in ipairs(C.CATEGORIES) do
    for _, prefab in ipairs(cat.prefabs or {}) do
        C.prefabToCategories[prefab] = C.prefabToCategories[prefab] or {}
        table.insert(C.prefabToCategories[prefab], cat)
        C.allExactPrefabs[prefab] = true
    end
end

-- 判断一个实体是否命中某个类目（精确名 / 前缀 / 标签）
function C.Matches(inst, cat)
    if inst == nil or not inst:IsValid() then
        return false
    end
    local prefab = inst.prefab or ""
    for _, p in ipairs(cat.prefabs or {}) do
        if prefab == p then
            return true
        end
    end
    for _, pre in ipairs(cat.prefixes or {}) do
        if string.sub(prefab, 1, #pre) == pre then
            return true
        end
    end
    for _, suf in ipairs(cat.suffixes or {}) do
        if string.sub(prefab, -#suf) == suf then
            return true
        end
    end
    for _, tag in ipairs(cat.tags or {}) do
        if inst:HasTag(tag) then
            return true
        end
    end
    return false
end

-- 判断某个类目的开关状态是否允许在当前活动环境下清理。
-- configValue 支持两种：boolean（普通开/关）与 0/1/2（三态：关/仅活动期/始终）。
-- eventActive = { ANY_YOT = true/false, YOTP = ..., ... }，由装配层从官方活动开关读出。
-- ANY_YOT 表示「任一农历新年（生肖年）活动开启」，其中任一个启动即为 true。
local function CategoryEnabled(configValue, cat, eventActive)
    if configValue == true or configValue == 2 then
        return true -- 始终清理
    elseif configValue == 1 then
        -- 仅活动期清理：类目须声明 event，且对应活动（组）当前开启
        return cat.event ~= nil
            and eventActive ~= nil
            and eventActive[cat.event] == true
    end
    return false -- false / 0 / nil
end

-- 判断一个实体是否命中「当前已开启的」任意类目；返回命中的类目表（用于计数）。
function C.GetActiveCategory(inst, enabledConfig, eventActive)
    for _, cat in ipairs(C.CATEGORIES) do
        if CategoryEnabled(enabledConfig[cat.config], cat, eventActive)
            and C.Matches(inst, cat) then
            return cat
        end
    end
    return nil
end

-- 判断一个实体是否命中「清单内任意类目」，不看开关。
-- 危险清理用它做保护：只要在清单里出现过（哪怕该类目开关是关的），就不当未知物品清。
function C.IsInAnyCategory(inst)
    for _, cat in ipairs(C.CATEGORIES) do
        if C.Matches(inst, cat) then
            return true
        end
    end
    return false
end

return C
