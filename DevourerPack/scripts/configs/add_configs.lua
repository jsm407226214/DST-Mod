local config = {}

config.percent_effects = {
    speed = true,               -- 移动速度
    waterproof = true,          -- 防水
    hunger_rate = true,         -- 饥饿速度
    preserver = true,           -- 食物保鲜
    defense = true,             -- 防御力
    externaldamage = true,      -- 额外伤害
    chess_damage_bonus = true,  -- 棋圣：对发条生物的追加伤害比例
    saresistance = true,        -- 理智抗性
    penalty_regen = true,       -- 最大生命值上限(惩罚血量)恢复，每分钟百分比
    bloodsucking = true,        -- 吸血
    firedreduction = true,      -- 火焰抗性
    specialreflect = true,      -- 百分比攻击者生命值反射伤害
    predamage = true,           -- 百分比生命值攻击伤害
    chopwork = true,            -- 砍树工作效率
    minework = true,            -- 挖矿工作效率
    hammerwork = true,          -- 锤击工作效率
    mightiness = true,          -- 力量流失减少
    food_add = true,            -- 进食恢复
    ingredientmod = true,       -- 建造消耗减少
    teleport_discount = true,   -- 传送消耗减少
    health_absor = true,        -- 额外减伤
    shadow_aoe = true,          -- 暗影套装范围伤害

    siv_blood_l_reducer = true, -- 窃血抵抗
}
config.slot_specical_items = {
    dragonflyfurnace = true,  -- 龙鳞火炉/Scaled Furnace
    deerclopseyeball_sentryward_kit = true,  -- 冰眼结晶器套装/Ice Crystaleyezer Kit
    wagpunkbits_kit = true,  -- 自动修理机/Auto-Mat-O-Chanic
    voidcloth_kit = true,  -- 虚空修补套件/Void Repair Kit
    lunarplant_kit = true,  -- 亮茄修补套件/Brightshade Repair Kit
    -- gelblob_storage_kit = true, -- 恶液储存箱套件/Icker Preserve Kit
    -- gelblob_storage = true, -- 恶液储存箱/Icker Preserve
    chester_eyebone = true, -- 眼骨/Eye Bone
    hutch_fishbowl = true, -- 星空/Star-sky
    icepack = true,         -- 保鲜背包/Insulated Pack
    spicepack = true,       -- 厨师袋/Chef Pouch
    piggyback = true,        -- 猪皮包/Piggyback
    krampus_sack = true,     -- 坎普斯背包/Krampus Sack
}
-- 解锁 4x9 背包特殊格子(加热/制冷/修理)的物品
-- 用于吞噬列表给这些物品加血红色边框提示
config.special_unlock_items = {
    dragonflyfurnace = true,                 -- 龙鳞火炉：加热格
    deerclopseyeball_sentryward_kit = true,  -- 冰眼结晶器套装：制冷格
    wagpunkbits_kit = true,                  -- 自动修理机：修理格
    voidcloth_kit = true,                    -- 虚空修补套件：修理格
    lunarplant_kit = true,                   -- 亮茄修补套件：修理格
}
-- 参与“符文之力”套装的六种护符(按种类计数，同种多吞不叠加)
config.rune_amulets = {
    greenamulet = true,      -- 建造护符/Construction Amulet
    blueamulet = true,       -- 寒冰护符/Chilled Amulet
    yellowamulet = true,     -- 魔光护符/Magiluminescence
    amulet = true,           -- 重生护符/Life Giving Amulet
    orangeamulet = true,     -- 懒人护符/The Lazy Forager
    purpleamulet = true,     -- 梦魇护符/Nightmare Amulet
}
-- 地图传送(吞噬 telestaff 解锁)的消耗；teleport_discount 按“百分点”直接减
config.map_teleport = {
    gem_prefab = "purplegem", -- 紫宝石/Purple Gem(prefab 是 purplegem，不是 gem)
    gem_amount = 1,
    sanity_pct = 0.9,         -- 最大精神的 90%
    hunger_pct = 0.9,         -- 最大饥饿的 90%
    -- 宝石格里放着紫宝石时的额外口径(三个都是最终值，不做换算)：
    -- 免扣紫宝石，并再按百分点减消耗；吃了国王权杖的宝石增幅就取翻倍那档
    enchant_gem_amount = 0,
    enchant_discount = 0.15,
    enchant_discount_boosted = 0.30,
}
-- 制冷格最多存多少个冰块：每 60 秒 +1，格子里的数量到这个数就停，把这一堆取走才会重新产。
-- 冰自身的堆叠上限是 20，要一拿一大摞就得让格子里能堆到比 20 多，所以直接拿它当格内上限。
config.ice_slot_cap = 100
-- 不受超过100%防御影响的属性
config.excluded_extra_defense =  {
    defense = true,
    add_slot_cols = true,
    bloodsucking = true,            -- 吸血不吃界限突破(用户要求)
    fixed_bloodsucking = true,      -- 固定吸血同样不吃
    sanitysucking = true,           -- 精神吸取(固定值，不吃界限突破)
    -- shadowlevel = true,
    season = true,
    ruins = true,
    skeleton = true,
    lunarplant = true,
    dreadstone = true,
    miasmaimmune = true,
    overlord = true,
    monkey_token = true,
    terraria = true,
    season_fish = true,
    shadow = true,
    stronggrip = true,
    stronghead = true,
    snail = true,
    warbis = true,
    nightvision = true,
    fastbuilder = true,
    runepower = true,
    magic_suit = true,
    electric_suit = true,           -- 套装件数，不参与界限突破加成
    penalty_regen = true,           -- 强心针生命上限恢复，固定比例不吃界限突破
    health_absor = true,            -- 额外减伤(用户要求：所有 health_absor 都不吃界限突破)
    forcefield_free = true,         -- 铥矿2件套免伤盾免神耗(0/1 标记)
    shield_cd_reduce = true,        -- 骸骨套盾冷却减少(秒)，不吃界限突破
    shadowlure = true,              -- 暗影香炉"吸引影怪"开关的资格标记，不吃界限突破
    abyss_summon = true,            -- 铥矿棒"深渊召唤"资格标记，不吃界限突破
    tentacle_bonus = true,          -- 铥矿套2件套：每次召唤触手+1，不吃界限突破
    chain_range_add = true,         -- 电击连锁距离加值(整数米)
    chain_count_add = true,         -- 电击连锁目标加值(整数个)
    pig_guard_suit = true,          -- 猪人守护件数，不参与界限突破加成
    pig_level_cap = true,           -- 猪人等级上限(整数级，被加成会变成小数)
    chess_suit = true,              -- 棋圣件数，不参与界限突破加成
    football_suit = true,           -- 橄榄球套装件数，不参与界限突破加成
    chess_bonus = true,             -- 发条跟随上限加值(整数，被加成会变成小数)
    chess_noaggro = true,           -- 棋圣标签开关(0/1)
    chess_noresist = true,          -- 电击无视触电防抖开关(0/1)
    teleport_discount = true,
    recipe1 = true,
    recipe1_boat = true,
    recipe1_magic = true,
    recipe2 = true,
    recipe2_magic = true,
    recipe1_moon = true,
    recipe_ancient = true,
    recipe_lunar = true,
    recipe_shadow = true,
    recipe2_moon = true,
    repair_slot = true,
    luck = true,
    badluck = true,
    fixed_bloodsucking = true,
    bloodsucking_suit = true,
    bloodsucking_mult = true,
    health_absor = true,
    shadow_aoe = true,          -- 暗影范围伤害
    gem_boost = true,
    -- 以下都是"件数"键(config.suits 里带 max)，加成后会变成小数并可能越过 CheckSuit 的 >= 门槛，用不足件数触发套装
    repair_suit = true,
    princess_suit = true,
    knight_suit = true,
    princessandknight = true,
    mightiness_mighty = true,
    vegetarian = true,
    carnivore = true,
    appetizer = true,
    notraptrigger = true,   -- 风之力(件数)
    glide = true,           -- 滑行点数是件数计数，不吃界限突破
}

config.level_up = {
    lv1 = {
        item = {
            heatrock = true,                    -- 暖石/Thermal Stone
            tentaclespike = true,               -- 触手尖刺/Tentacle Spike
            hambat = true,                      -- 火腿棒/Ham Bat
            -- amulet = true,                   -- 重生护符/Life Giving Amulet(复活用掉后 enab=false 会使 CalcLevel 掉回1级，不再作为升级需求)
            blueamulet = true,                  -- 寒冰护符/Chilled Amulet
            purpleamulet = true,                -- 梦魇护符/Nightmare Amulet
            batbat = true,                      -- 蝙蝠棒/Bat Bat
            nightstick = true,                  -- 晨星锤/Morning Star
            icestaff = true,                    -- 冰魔杖/Ice Staff
            firestaff = true,                   -- 火魔杖/Fire Staff
            panflute = true,                    -- 排箫/Pan Flute
            raincoat = true,                    -- 雨衣/Rain Coat
            armor_sanity = true,                -- 暗夜甲/Night Armor
            nightsword = true,                  -- 暗夜剑/Dark Sword
            armormarble = true,                 -- 大理石甲/Marble Suit
        },
        effect = {
            chess_suit = true,                  -- 棋圣(发条棋子套装，1 级解锁)
            notraptrigger = true,               -- 风之力套装(1 级就允许 CheckSuit 判定；之前误加到 2 级)
            lunarplant_tool = true,             -- 亮茄工具套装(1 级就允许 CheckSuit 判定)
            tend = true,                        -- 照顾农作物
            defense = true,                     -- 基础防御
            waterproof = true,                  -- 防水
            speed = true,                       -- 移动速度
            insulated = true,                   -- 绝缘
            kw = true,                          -- 保暖
            kc = true,                          -- 隔热
            light = true,                       -- 发光
            rebirth = true,                     -- 复活
            dapperness = true,                  -- 精神恢复
            penalty_regen = true,               -- 强心针生命上限恢复(1 级生效)
            add_slot_cols = true,                -- 背包栏位
            mightiness = true,                  -- 力量流失减缓
            souljar = true,                     -- 灵魂罐
            ghost_ally = true,                  -- 幽灵朋友
            chopwork = true,                    -- 砍树工作效率
            minework = true,                    -- 挖矿工作效率
            hammerwork = true,                  -- 锤击工作效率
            damage = true,                      -- 额外固定伤害
            basereflect = true,                 -- 物理反弹伤害
            zerosanity = true,                  -- 0精神状态
            food_add = true,                    -- 进食恢复
            hp = true,                          -- 三维·生命上限(吞噬食物加三维，1级即可修改)
            sanity = true,                      -- 三维·理智上限(吞噬食物加三维，1级即可修改)
            hunger = true,                      -- 三维·饱食上限(吞噬食物加三维，1级即可修改)
            shadowlevel = true,                 -- 暗影等级
            shadowlure = true,                  -- 暗影香炉"吸引影怪"开关(1 级即允许)
            abyss_summon = true,                -- 铥矿棒"深渊召唤"(1 级即允许)
            hidesmeats = true,                  -- 肉类隐藏
            pig_guard_suit = true,              -- 猪人守护套装(猪皮制品，解锁召唤并给等级上限)
            football_suit = true,               -- 橄榄球套装(橄榄球头盔+木甲+火腿棒，1 级生效)
            pighouse_regen = true,              -- 猪屋：吞噬者猪人回血翻倍(1 级生效)
            bravery_buff = true,                -- 勇气buff
            chaos_damage = true,                -- 混沌伤害开关
            chaos_defense = true,               -- 混沌防御开关
            chaos_bonus = true,                 -- 混沌伤害/防御倍率
            siv_blood_l_reducer = true,         -- 窃血抵抗
            recipe1 = true,                     -- 科学机器
            recipe1_boat = true,                -- 智囊团
            recipe1_magic = true,               -- 灵子分解器
            repair_slot = true,                 -- 自动修理
            repair_suit = true,                 -- 修理套装
            luck = true,                        -- 幸运值
            princess_suit = true,               -- 公主套装(幸运翻倍，移速+5%)
            knight_suit = true,                 -- 骑士套装(幸运翻倍，免伤+5%)
            princessandknight = true,           -- 公主和骑士(公主和骑士套加成翻倍)
            vegetarian = true,                  -- 素食者(女武神可以吃素食)
            carnivore = true,                   -- 肉食者(小鱼妹可以吃肉食)
            appetizer = true,                   -- 开胃菜(不挑食)
            badluck = true,                     -- 霉运
            night_sleep = true,                 -- 夜晚睡眠
            daytime_sleep = true,               -- 白天睡眠
            sleep_health = true,                -- 睡觉回血
            sleep_sanity = true,               -- 睡觉恢复精神
            sleep_hunger_cost = true,          -- 睡觉饥饿消耗
            dp_spore_immunity = true,          -- 孢子腐烂免疫
            bwb_fungus_immune = true,          -- 毒蕈免疫(深埋之下联动：毒蕈孢子与饥饿上限惩罚免疫)
            devourer_pack_willow_ember = true, -- 余烬背包
            rocky_block_sound = true,           -- 格挡音效(1级生效)
            health_absor = true,                -- 额外减伤(1级生效)
            glide = true,                       -- 滑行点数(1级即可解锁)
            scarytooceanprey = true,            -- 鲨鱼伪装(1级生效)
        }
    },
    lv2 = {
        item = {
            -- shadowheart = true,                  -- 暗影心房/Shadow Atrium
            -- minotaurhorn = true,                 -- 守护者之角/Guardian's Horn
            
            cane = true,                        -- 步行手杖/Walking Cane
            molehat = true,                     -- 鼹鼠帽/Moggles
            walrushat = true,                   -- 贝雷帽/Tam o' Shanter
            orangestaff = true,                 -- 懒人魔杖/The Lazy Explorer
            multitool_axe_pickaxe = true,       -- 多用斧镐/Pick/Axe
            cookiecutterhat = true,             -- 饼干切割机帽子/Cookie Cutter Cap
            armorruins = true,                  -- 铥矿甲/Thulecite Suit
            ruinshat = true,                    -- 铥矿皇冠/Thulecite Crown

            staff_tornado = true,               -- 天气风向标/Weather Pain
            featherfan = true,                  -- 羽毛扇/Luxury Fan
            armordragonfly = true,              -- 鳞甲/Scalemail
            beargervest = true,                 -- 熊皮背心/Hibearnation Vest
            eyebrellahat = true,                -- 眼球伞/Eyebrella
            spiderhat = true,                   -- 蜘蛛帽/Spiderhat

            yellowstaff = true,                 -- 唤星者魔杖/Star Caller's Staff
            opalstaff = true,                   -- 唤月者魔杖/Moon Caller's Staff
            orangeamulet = true,                -- 懒人护符/The Lazy Forager
            deserthat = true,                   -- 沙漠护目镜/Desert Goggles
            antlionhat = true,                  -- 刮地皮头盔/Turf-Raiser Helm
        },
        effect = {
            freeze_res = true,                  -- 冰冻抗性
            monkey_token = true,                -- 诅咒解析
            planardefense = true,               -- 位面防御
            saresistance = true,                -- 理智下降抗性
            preserver = true,                   -- 减缓腐烂
            heavyarmor = true,                  -- 免疫击退
            shadowdominance = true,             -- 影怪无仇恨
            beefalo = true,                     -- 发情牛不攻击
            creep = true,                       -- 蜘蛛巢不减速
            batdisguise = true,                 -- 蝙蝠伪装(2级生效)
            bloodsucking = true,                -- 吸血
            firedreduction = true,              -- 火焰伤害减免
            sleep_res = true,                   -- 催眠抗性
            manrabbitscarer = true,             -- 兔人不攻击
            
            planarreflect = true,               -- 位面反弹伤害
            spdamage = true,                    -- 额外位面伤害
            externaldamage = true,              -- 攻击倍率(额外伤害开关，2级生效)
            predamage = true,                   -- 百分比最大生命伤害(额外伤害开关，2级生效)
            forcefield = true,                  -- 力场护盾(铥矿头)
            health = true,                      -- 自动回复血量
            rabbitdisguise = true,              -- 兔子伪装
            electricattack_nigth = true,           -- 夜间电击攻击(晨星锤)
            electricattack_day = true,             -- 白昼电击攻击(羊角冻/充能奔雷矛)
            goggles = true,                     -- 防风沙
            bramble_resistant = true,           -- 免疫荆棘伤害
            ingredientmod = true,               -- 建造消耗减少
            walksinkhole = true,                -- 如履平地
            walkice = true,                     -- 踏雪无痕
            season = true,                      -- 四季套装
            ruins = true,                       -- 铥矿套装
            terraria = true,                    -- 泰拉瑞亚套装
            season_fish = true,                 -- 四季鱼套装
            master_crewman = true,              -- 海盗水手
            boat_health_buffer = true,          -- 海盗船长
            shadow = true,                      -- 暗影套装(aoe攻击)
            lunarplant = true,                  -- 亮茄套装
            dreadstone = true,                  -- 绝望石套装
            miasmaimmune = true,                -- 虚空套装
            stronggrip = true,                  -- 武器套装(强握，武器不会被击落)
            stronghead = true,                  -- 帽子套装(头部装备不会被击落，减伤+5%)
            snail = true,                       -- 蜗牛套装(减伤+5%)
            warbis = true,                      -- warbis套装(移速+5%，攻击倍率+5%)
            nightvision = true,                 -- 夜视套装
            fastbuilder = true,                 -- 快速建造套装(建造护符+分解魔杖)
            runepower = true,                   -- 符文之力套装(六种护符按种类叠加)
            magic_suit = true,                  -- 魔法无边套装(魔杖系列)
            electric_suit = true,               -- 奔雷之契(电击系套装，2 级解锁)
            teleport_discount = true,           -- 传送消耗降低
            mapteleport = true,                 -- 全图传送(传送魔杖)
            houndfriend = true,                 -- 狗狗朋友
            devourer_bee = true,                -- 蜜蜂之友
            insect = true,                      -- 蜜蜂之友(两个组合在一起的，一个让杀人蜂和采摘蜂箱不打你，一个让普通春天蜜蜂不打你)
            spiderdisguise = true,              -- 蜘蛛伪装
            -- devourer_pig_friend = true,         -- 猪人之友
            recipe2 = true,                     -- 炼金引擎
            recipe2_magic = true,               -- 暗影操控器
            recipe1_moon = true,                -- 天体宝珠
            fire_slot = true,                   -- 加热格子
            -- snow_slot = true,                   -- 制冷格子
            bloodsucking_suit = true,           -- 吸血套件数(2级生效)
            fixed_bloodsucking = true,          -- 固定吸血(2级生效)
            sanitysucking = true,               -- 精神吸取(2级生效)
            wintersfeast_scare = true,          -- 叮当盔甲：受击恐慌周围普通生物(2级生效)
            devilplant_immune = true,           -- 恶魔植物免疫(为爽而虐联动：不被恶魔植物诱捕，恶魔果实无负面，2级生效)
        }
    },
    lv3 = {
        item = {
        },
        effect = {
            
        }
    }
}

config.excluded_attrs =  {
    enab = true,
    max = true,
    cur = true,
    mod = true,
    role = true,
    show = true,
    except = true,
    suit_once = true,   -- 元数据：该物品在套装件数上只算 1，不参与属性聚合(弹窗仍按 EFFECTS.suit_once 显示)
    two_way = true,     -- 元数据：吞噬方式说明，只在物品弹窗显示，不进左侧已生效效果列表
}
config.NotShowUnItems = {
    rocks = true,               -- 石头/Rocks
    -- flint = {  },            -- 燧石/Flint
    goldnugget = true,          -- 金块/Gold Nugget
    moonrocknugget = true,      -- 月岩/Moon Rock
    stinger = true,             -- 蜂刺/Stinger
    houndstooth = true,         -- 犬牙/Hound's Tooth
    nightmarefuel = true,       -- 噩梦燃料/Nightmare Fuel
    pigskin = true,             -- 猪皮/Pig Skin
}

-- 吞噬者炮塔的"领域扩距"物品：每种只算一层(吞多次不叠加)，吞掉即消耗
-- 半径阶梯见 components/devourer_turret_data.lua 的 DOMAIN_RADIUS(0..9 层 = 8 → 32)
-- 种类数要和那边的 MAX_RANGE_LEVEL 对齐：多出来的种类永远喂不上层数
config.turret_range_items = {
    cotl_tabernacle_level3 = true,  -- 完美无瑕咩咩雕像/Immaculate Lamb Idol
    beargerfur_sack = true,         -- 极地熊獾桶/Polar Bearger Bin
    lightning_rod = true,           -- 避雷针/Lightning Rod：同时给炮塔避雷 1 级(见 turret_modules)
    firesuppressor = true,          -- 雪球机/Thermal Measurer：同时给炮塔灭火 1 级(见 turret_modules)
    dragonflyfurnace = true,        -- 龙鳞火炉/Scaled Furnace：同时给升温领域(见 turret_modules)
    deerclopseyeball_sentryward_kit = true, -- 冰眼结晶器套装/Ice Crystaleyezer Kit：同时给降温领域
    voidcloth_umbrella = true,      -- 暗影伞/Umbralla：同时给酸雨护罩(见 turret_modules)
    moonrockseed = true,            -- 天体宝球/Celestial Orb：同时给炮塔防流星雨(见 turret_modules)
    orangeamulet = true,            -- 懒人护符/The Lazy Forager：纯扩距(不再给精神恢复)
}

-- 吞噬者炮塔的强化材料：adds 直接写"喂一次给哪个字段加多少"，feeds = 这种材料最多喂几次。
-- 数字是累加(攻击力、等级)，布尔是直接打开(升温领域这种开关型能力)。
-- 不设属性总上限(有啥加啥)；只有物理减伤按之前定的 75% 硬夹，见数据组件 ABSORB_CAP。
config.turret_modules = {
    -- 火力：直接加攻击力(基础 40)
    deerclops_eyeball = { adds = { dmg_bonus = 20 }, feeds = 2 },                 -- 独眼巨鹿眼球/Deerclops Eyeball
    dragon_scales = { adds = { dmg_bonus = 10 }, feeds = 2 },                     -- 龙鳞/Scales
    bearger_fur = { adds = { dmg_bonus = 10 }, feeds = 2 },                       -- 熊皮/Thick Fur
    goose_feather = { adds = { dmg_bonus = 2 }, feeds = 10 },                     -- 麋鹿鹅羽毛/Down Feather
    malbatross_feather = { adds = { dmg_bonus = 2 }, feeds = 10 },                -- 邪天翁羽毛/Malbatross Feather
    -- 装甲：直接加生命上限和物理减伤
    minotaurhorn = { adds = { hp_bonus = 800 }, feeds = 5 },                      -- 守护者之角/Guardian's Horn：只加生命
    thulecite = { adds = { absorb_bonus = 0.005 }, feeds = 100 },                 -- 铥矿/Thulecite：只加减伤，1个0.5%、100个=50%
    -- 位面攻击：加几点就是几点位面伤害
    purebrilliance = { adds = { planar_atk = 1 }, feeds = 5 },                    -- 纯粹辉煌/Pure Brilliance
    lunarplant_husk = { adds = { planar_atk = 1 }, feeds = 5 },                   -- 亮茄外壳/Brightshade Husk
    security_pulse_cage = { adds = { planar_atk = 5 }, feeds = 1 },               -- 空的火花柜/Spark Ark
    security_pulse_cage_full = { adds = { planar_atk = 5 }, feeds = 1 },          -- 充能火花柜/Spark Ark
    -- 位面防御：加几点就减几点位面伤害
    horrorfuel = { adds = { planar_def = 1 }, feeds = 5 },                        -- 纯粹恐惧/Pure Horror
    dreadstone = { adds = { planar_def = 1 }, feeds = 5 },                        -- 绝望石/Dreadstone
    shadowheart = { adds = { planar_def = 5 }, feeds = 1 },                       -- 暗影心房/Shadow Atrium
    shadowheart_infused = { adds = { planar_def = 5 }, feeds = 1 },               -- 附身暗影心房/Possessed Shadow Atrium
    -- 避雷(1 级回血 5%、2 级回血 10%，领域内落雷被中和)
    lightning_rod = { adds = { rod_lv = 1 }, feeds = 1 },                         -- 避雷针/Lightning Rod
    mastupgrade_lightningrod_item = { adds = { rod_lv = 1 }, feeds = 1 },         -- 避雷导线/Lightning Conductor
    -- 灭火(冷却 2s → 1.5s → 1s)
    firesuppressor = { adds = { firefight_lv = 1 }, feeds = 1 },                  -- 雪球机/Ice Flingomatic
    waterballoon = { adds = { firefight_lv = 1 }, feeds = 1 },                    -- 水球/Waterballoon(蚊子血囊做的，官方灭火用球)
    -- 开关型能力：一个材料解锁一类保护(adds 里的布尔字段是直接赋值，数字字段是累加)
    voidcloth_umbrella = { adds = { acid_lv = 1 }, feeds = 1 },                   -- 暗影伞/Umbralla：领域内防雨+防酸雨
    antlionhat = { adds = { quake_lv = 1 }, feeds = 1 },                          -- 刮地皮头盔/Turf-Raiser Helm：地表蚁狮陷坑不生成(地下交给石支柱)
    support_pillar = { adds = { cavequake_lv = 1 }, feeds = 1 },                  -- 石支柱/Support Pillar：地下小地震碎石不落入领域
    support_pillar_dreadstone = { adds = { cavequake_lv = 1, bigquake_lv = 1 }, feeds = 1 }, -- 绝望石支柱/Dreadstone Pillar：升级版，小+大地震都挡
    moonrockseed = { adds = { meteor_lv = 1 }, feeds = 1 },                       -- 天体宝球/Celestial Orb：防流星雨(挂官方 meteor_protection)
    dragonflyfurnace = { adds = { has_heat = true, ice_lv = 1 }, feeds = 1 },     -- 龙鳞火炉/Scaled Furnace：升温领域 + 领域内不结冰/不生成迷你冰川
    featherfan = { adds = { smog_guard = 1 }, feeds = 1, um_only = true },        -- 羽毛扇/Luxury Fan：领域内不允许永不妥协的烟雾(smog)存在(只在装了永不妥协时可供炮塔)
    lureplantbulb = { adds = { lure_guard = true }, feeds = 1 },                   -- 食人花种子/Lureplant Bulb：领域内不生成食人花(种不出)与眼球草(见 init/domain_protection.lua)
    -- 农活(曲线：间隔 max(6, 22-2×级) 秒，每 2 级 +1 株；满配 8 级 = 6 秒 5 株)
    wateringcan = { adds = { farm_lv = 1 }, feeds = 2 },                          -- 浇水壶/Watering Can
    premiumwateringcan = { adds = { farm_lv = 2 }, feeds = 1 },                   -- 鸟嘴壶/Premium Watering Can
    onemanband = { adds = { farm_lv = 1 }, feeds = 1 },                           -- 独奏乐器/One-man Band
    guano = { adds = { farm_lv = 1 }, feeds = 1 },                                -- 蝙蝠粪/Guano
    compost = { adds = { farm_lv = 1 }, feeds = 1 },                              -- 堆肥/Compost
    fertilizer = { adds = { farm_lv = 1 }, feeds = 1 },                           -- 肥料/Fertilizzator
    -- 生命恢复光环：直接加"每秒回血"
    mosquitosack = { adds = { hp_regen = 0.05 }, feeds = 1 },                     -- 蚊子血囊/Mosquito Sack
    healingsalve = { adds = { hp_regen = 0.05 }, feeds = 1 },                     -- 治疗药膏/Healing Salve
    bandage = { adds = { hp_regen = 0.05 }, feeds = 1 },                          -- 绷带/Bandage
    amulet = { adds = { hp_regen = 0.1 }, feeds = 1 },                            -- 重生护符/Life Giving Amulet
    -- 精神恢复光环：直接加"每秒回精神"
    yellowamulet = { adds = { san_regen = 0.05 }, feeds = 1 },                    -- 魔光护符/Magiluminescence
    alterguardianhat = { adds = { san_regen = 0.1 }, feeds = 1 },                 -- 启迪之冠/Enlightened Crown
    -- 珍珠的珍珠：回血+回精神双光环；治疗光环自带每秒 0.1% 生命上限(黑血)恢复，见 devourer_turret DomainTick
    hermit_pearl = { adds = { hp_regen = 0.05, san_regen = 0.05 }, feeds = 1 },   -- 珍珠的珍珠/Pearl's Pearl
}

-- 面板详情里要显示的"炮塔用途"：prefab → STRINGS.DP_DevourerPack 的文案键
-- 对应吞噬逻辑见 components/devourer.lua 的 OnDevourer 分支(_ApplyTurretFeed)
config.turret_panel_effects = {
    eyeturret_item = "TURRET_EFFECT_SELF",
    deerclops_eyeball = "TURRET_EFFECT_EYEBALL",
    dragon_scales = "TURRET_EFFECT_SCALE",
    bearger_fur = "TURRET_EFFECT_SCALE",
    goose_feather = "TURRET_EFFECT_FEATHER",
    malbatross_feather = "TURRET_EFFECT_FEATHER",
    minotaurhorn = "TURRET_EFFECT_HORN",
    thulecite = "TURRET_EFFECT_THULE",
    lightning_rod = "TURRET_EFFECT_ROD",
    firesuppressor = "TURRET_EFFECT_FIREFIGHT",
    deerclopseyeball_sentryward_kit = "TURRET_EFFECT_CRYSTALEYE",
    purebrilliance = "TURRET_EFFECT_PATK",
    lunarplant_husk = "TURRET_EFFECT_PATK",
    security_pulse_cage = "TURRET_EFFECT_PATK_BIG",
    security_pulse_cage_full = "TURRET_EFFECT_PATK_BIG",
    horrorfuel = "TURRET_EFFECT_PDEF",
    dreadstone = "TURRET_EFFECT_PDEF",
    shadowheart = "TURRET_EFFECT_PDEF_BIG",
    shadowheart_infused = "TURRET_EFFECT_PDEF_BIG",
    mastupgrade_lightningrod_item = "TURRET_EFFECT_ROD",
    antlionhat = "TURRET_EFFECT_QUAKE",
    support_pillar = "TURRET_EFFECT_CAVEQUAKE",
    support_pillar_dreadstone = "TURRET_EFFECT_BIGQUAKE",
    moonrockseed = "TURRET_EFFECT_METEOR",
    voidcloth_umbrella = "TURRET_EFFECT_ACID",
    dragonflyfurnace = "TURRET_EFFECT_HEAT",
    lureplantbulb = "TURRET_EFFECT_LURE",   -- 食人花种子：领域内不生成食人花与眼球草
    medal_origin_tree = "TURRET_EFFECT_ORIGINTREE",   -- 能力勋章：本源之树(时空塌陷免疫)
    waterballoon = "TURRET_EFFECT_FIREFIGHT",
    wateringcan = "TURRET_EFFECT_FARM",
    premiumwateringcan = "TURRET_EFFECT_FARM_2",
    onemanband = "TURRET_EFFECT_FARM_2",
    guano = "TURRET_EFFECT_FARM",
    compost = "TURRET_EFFECT_FARM",
    fertilizer = "TURRET_EFFECT_FARM",
    healingsalve = "TURRET_EFFECT_HPREGEN",
    bandage = "TURRET_EFFECT_HPREGEN",
    mosquitosack = "TURRET_EFFECT_HPREGEN",
    amulet = "TURRET_EFFECT_HPREGEN_BIG",
    yellowamulet = "TURRET_EFFECT_SANREGEN",
    alterguardianhat = "TURRET_EFFECT_SANREGEN_BIG",
    hermit_pearl = "TURRET_EFFECT_PEARL",
}
-- 扩距物品同时也可以是能力材料(龙鳞火炉/冰眼结晶器/暗影伞)：说明文字追加成多行，不覆盖原有那条
for prefab in pairs(config.turret_range_items) do
    local existing = config.turret_panel_effects[prefab]
    if existing == nil then
        config.turret_panel_effects[prefab] = "TURRET_EFFECT_RANGE"
    elseif type(existing) == "table" then
        table.insert(existing, "TURRET_EFFECT_RANGE")
    else
        config.turret_panel_effects[prefab] = { existing, "TURRET_EFFECT_RANGE" }
    end
end

-- 炮塔的「模组/非原版」附加功能说明(物品 → 展示串)。
-- um_only = true 的条目只在装了「永不妥协」时显示(由 utils/mod_compat 探测，
-- 看 UM 独有的 snowpile / hound_lightning prefab 是否注册，不看 mod id)。
-- 沙尘暴是官方天气，不依赖 UM，所以 um_only = false，始终显示。
config.turret_um_panel_effects = {
    lightning_rod = { key = "TURRET_EFFECT_ROD_UM", um_only = true },
    mastupgrade_lightningrod_item = { key = "TURRET_EFFECT_ROD_UM", um_only = true },
    dragonflyfurnace = { key = "TURRET_EFFECT_HEAT_UM", um_only = true },
    featherfan = { key = "TURRET_EFFECT_SMOG_UM", um_only = true },
    antlionhat = { key = "TURRET_EFFECT_QUAKE_UM", um_only = false },
}

-- 炮塔额外主动索敌的标签(不需要喂任何材料)：永不妥协的老鼠(raidrat)会偷玩家/箱子里的东西，
-- 但它们不攻击玩家，原本不满足炮塔的索敌条件。只在装了 UM 时才有实体带这个标签，纯净档无影响。
config.turret_extra_target_tags = { "raidrat" }

-- 会喂给炮塔的物品(材料 + 能力建筑 + 扩距建筑)：吞噬时先结算炮塔效果，
-- 消耗和背包记账仍走普通吞噬流程，所以没绑炮塔也能吞，只是没有强化对象。
-- eyeturret_item 自己走 _DevourTurret(造炮塔)，不在这张表里。
config.turret_feed_items = {
    deerclopseyeball_sentryward_kit = { field = "has_crystaleye", msg = "TURRET_CRYSTALEYE" }, -- 冰眼结晶器：降温领域
    medal_origin_tree = { field = "has_origintree", msg = "TURRET_ORIGINTREE" }, -- 能力勋章本源之树：领域内免疫时空塌陷
}
-- 一件物品可以同时是"能力材料 + 扩距材料"，所以下面两个循环只补标记、不整表覆盖
for prefab in pairs(config.turret_range_items) do
    local feed = config.turret_feed_items[prefab]
    if feed == nil then
        config.turret_feed_items[prefab] = { range = true }
    else
        feed.range = true
    end
end
for prefab, mod in pairs(config.turret_modules) do
    local feed = config.turret_feed_items[prefab]
    if feed == nil then
        config.turret_feed_items[prefab] = { module = true, um_only = mod.um_only }
    else
        feed.module = true
        feed.um_only = mod.um_only or feed.um_only
    end
end

-- 升级物品效果表(哈希表结构方便快速查询)
config.upgrade_effects = {
    goldnugget = {  }, -- 金块/Gold Nugget
    moonrocknugget = {  }, -- 月岩/Moon Rock
    eyeturret_item = { show = true, max = 1 }, -- 吞噬者炮塔/Devourer Turret(吞官方眼球炮塔，逻辑见 components/devourer.lua)

    boat_cannon_kit = { monkey_token = 1 }, -- 大炮套装/Cannon Kit
    cannonball_rock_item = { monkey_token = 1 }, -- 炮弹/Cannonball
    dock_kit = { monkey_token = 1 }, -- 码头套装/Dock Kit
    dock_woodposts_item = { monkey_token = 1 }, -- 码头桩/Dock Piling
    turf_monkey_ground = { monkey_token = 1 }, -- 月亮码头海滩地皮/Moon Quay Beach Turf
    
    heatrock = { kw = 30, kc = 30 },         -- 暖石/Thermal Stone
    
    cane = { speed = 0.10 },         -- 步行手杖/Walking Cane
    king_cane = { gem_boost = 1, magic_suit = 1, not_remove = true }, -- 国王魔杖/King Cane(吞噬后保留，宝石格效果翻倍)
    queen_torch = { light = 1, queen_torch = true, not_remove = true }, -- 女王火炬/Queen Torch(吞噬后保留)
    bat_bosscorpsehat = { fixed_bloodsucking = 3, bloodsucking_suit = 1, batdisguise = true, max = 1 }, -- 蝙蝠帽/Bat Boss Corpse Hat(只能吞一次)
    armor_rocky = { defense = 0.05, health_absor = 0.05, rocky_block_sound = true }, -- 嶙峋甲壳/Rocky Armor


    siving_mask = { siv_blood_l_reducer = 0.125, mod = "legion" }, -- 子圭·汲
    siving_boxopener = { siv_blood_l_reducer = 0.125, dapperness = 1, mod = "legion" }, -- 子圭·系
    siving_mask_gold = { siv_blood_l_reducer = 0.25, mod = "legion" }, -- 子圭·歃


    opalpreciousgem = { kw = 60, kc = 60, light = 1, preserver = 0.1, speed = 0.05, dapperness = 1, health = 1, saresistance = 0.1, nightvision = 1   }, -- 彩虹宝石/Iridescent Gem
    blueamulet = { kc = 30, firedreduction = 0.25 },            -- 寒冰护符/Chilled Amulet

    -- 深埋之下(BWB)联动：吞噬净化护符 → 免疫毒蕈孢子与饥饿上限惩罚(见 init/other_patches.lua)
    cyanamulet = { bwb_fungus_immune = true, mod = "bwb" },     -- 净化护符/Purification Amulet
    
    raincoat = { waterproof = 0.5 },  -- 雨衣/Rain Coat
    walrushat = { kw = 30, dapperness = 1, stronghead = 1 },  -- 贝雷帽/Tam o' Shanter
    yellowstaff = { kw = 60, dapperness = 1, freeze_res = 1, magic_suit = 1 },  -- 唤星者魔杖/Star Caller's Staff
    opalstaff = { kc = 60, dapperness = 1, firedreduction = 0.25, magic_suit = 1 },  -- 唤月者魔杖/Moon Caller's Staff

    molehat = { light = 1, nightvision = 1 },  -- 鼹鼠帽/Moggles

    strawhat = { stronghead = 1 },  -- 草帽/Straw Hat
    flowerhat = { stronghead = 1 },  -- 花环/Flower Hat
    earmuffshat = { stronghead = 1, kw = 5 },  -- 兔耳罩/Earmuffs
    tophat = { stronghead = 1 },  -- 高礼帽/Top Hat
    rainhat = { stronghead = 1 },  -- 雨帽/Rain Hat
    featherhat = { stronghead = 1 },  -- 羽毛帽/Feather Hat
    watermelonhat = { stronghead = 1, kc = 15 },  -- 西瓜帽/Watermelon Hat
    hawaiianshirt = { kc = 30 },                 -- 花衬衫/Floral Shirt(隔热30)
    minerhat = { stronghead = 1, light = 0.5, nightvision = 1 },  -- 矿工头盔/Miner Hat（夜视套装第5件，4件即可解锁）
    catcoonhat = { stronghead = 1, kw = 5 },  -- 猫帽/Cat Cap
    beefalohat = { stronghead = 1, kw = 30, beefalo = true }, -- 牛角帽/Beefalo Hat(牛牛伪装)
    icehat = { stronghead = 1, kc = 30 },                   -- 冰帽/Ice Cube
    bushhat = { stronghead = 1 },  -- 灌木丛帽/Bush Hat
    winterhat = { stronghead = 1, kw = 5 },  -- 冬帽/Winter Hat

    
    -- pig_token = { devourer_pig_friend = true },
    
    armorslurper = { hunger_rate = 0.2 },-- 饥饿腰带/Belt of Hunger

    beargerfur_sack = { preserver = 0.5 },  -- 极地熊獾桶/Polar Bearger Bin
    -- gears = { preserver = 0.01, max = 20},-- 齿轮/Gears
    -- saltrock = { preserver = 0.01, max = 20 },-- 盐晶/Salt Crystals
    
    orangestaff = { speed = 0.15, magic_suit = 1 },  -- 懒人魔杖/The Lazy Explorer
    
    slurtlehat = { defense = 0.05, snail = 1, stronghead = 1 },  -- 背壳头盔/Shelmet
    armorsnurtleshell = { defense = 0.05, snail = 1 },  -- 蜗壳护甲/Snurtle Shell Armor
    armorskeleton = { defense = 0.05, resistance = true, shadow = 1, overlord = 1, skeleton = 1 },  -- 骨头盔甲/Bone Armor
    skeletonhat = { defense = 0.05, shadowdominance = true, shadow = 1, overlord = 1, skeleton = 1 },    -- 骨头头盔/Bone Helm
    lunarplanthat = { defense = 0.05, planardefense = 2.5, lunarplant = 1, overlord = 1 },  -- 亮茄头盔/Brightshade Helm
    armor_lunarplant = { defense = 0.05, planardefense = 2.5, lunarplant = 1, overlord = 1 },-- 亮茄盔甲/Brightshade Armor
    armormarble = { defense = 0.05, heavyarmor = true }, -- 大理石甲/Marble Suit
    dreadstonehat = { defense = 0.05, planardefense = 2.5, dreadstone = 1, overlord = 1 },  -- 绝望石头盔/Dreadstone Helm
    armordreadstone = { defense = 0.05, planardefense = 2.5, dreadstone = 1, overlord = 1 },-- 绝望石盔甲/Dreadstone Armor
    armor_sanity = { defense = 0.05, shadow = 1 },-- 暗夜甲/Night Armor
    armorruins = { defense = 0.05, dapperness = 1, ruins = 1, overlord = 1 },     -- 铥矿甲/Thulecite Suit
    ruinshat = { defense = 0.05, forcefield = true, ruins = 1, overlord = 1, stronghead = 1 },       -- 铥矿皇冠/Thulecite Crown
    voidclothhat = { defense = 0.05, planardefense = 2.5, miasmaimmune = 1, overlord = 1 },   -- 虚空风帽/Void Cowl
    armor_voidcloth = { defense = 0.05, planardefense = 2.5, miasmaimmune = 1, overlord = 1 },-- 虚空长袍/Void Robe
    hivehat = { defense = 0.05, dapperness = 1, saresistance = 0.1,devourer_bee = true, insect = true, stronghead = 1 }, -- 蜂王冠/Bee Queen Crown
    wagpunkhat = { defense = 0.05, externaldamage = 0.05, warbis = 1 }, -- W.A.R.B.I.S.头戴齿轮/W.A.R.B.I.S. Head Gear
    armorwagpunk = { defense = 0.05, speed = 0.05, warbis = 1 }, -- W.A.R.B.I.S.盔甲/W.A.R.B.I.S. Armor
    shieldofterror = { defense = 0.05, hunger_rate = 0.1, terraria = 1 }, -- 恐怖盾牌/Shield of Terror
    eyemaskhat = { defense = 0.05, hunger_rate = 0.1, terraria = 1, stronghead = 1 }, -- 眼面具/Eye Mask
    cookiecutterhat = { defense = 0.05, basereflect = 10, aoereflect = 1, stronghead = 1 }, -- 饼干切割机帽子/Cookie Cutter Cap
    scraphat = { defense = 0.05, junk = true, preserver = 0.1 }, -- 拾荒尖帽/Scrappy Chapauldron

    staff_tornado = { externaldamage = 0.05, damage = 1, notraptrigger = 1 }, -- 天气风向标/Weather Pain(风之力套装)
    featherfan = { kc = 30, saresistance = 0.1, season = 1, notraptrigger = 1 },            -- 羽毛扇/Luxury Fan(风之力套装)
    armordragonfly = { defense = 0.05, kw = 30, saresistance = 0.1, freeze_res = 1, season = 1 }, -- 鳞甲/Scalemail
    beargervest = { kw = 30, hunger_rate = 0.1, saresistance = 0.1, season = 1 }, -- 熊皮背心/Hibearnation Vest
    eyebrellahat = { waterproof = 0.5, insulated = true, kc = 30, saresistance = 0.1, firedreduction = 0.25, season = 1, stronghead = 1 }, -- 眼球伞/Eyebrella


    gelblob_bottle = { preserver = 0.1 },                  -- 恶液罐/Icker Jar
    gelblob_storage_kit = { preserver = 0.1, except = "gelblob_storage" }, -- 恶液储存箱套件/Icker Preserve Kit
    gelblob_storage = { no_move = true, preserver = 0.1, except = "gelblob_storage_kit" }, -- 恶液储存箱/Icker Preserve
    chester_eyebone = { add_slot_cols = 1, not_remove = true }, -- 眼骨/Eye Bone
    hutch_fishbowl = { add_slot_cols = 1, not_remove = true }, -- 星空/Star-sky
    oceanfish_small_7_inv = { waterproof = 0.5, season_fish = 1 },      -- 花朵金枪鱼/Bloomfin Tuna
    oceanfish_small_8_inv = { kw = 30, season_fish = 1 },               -- 炽热太阳鱼/Scorching Sunfish
    oceanfish_small_6_inv = { hunger_rate = 0.1, season_fish = 1 },       -- 落叶比目鱼/Fallounder
    oceanfish_medium_8_inv = { kc = 30, season_fish = 1 },              -- 冰鲷鱼/Ice Bream
    oceanfish_medium_4_inv = { badluck = 0.1, max = 30 },             -- 黑鲶鱼/Black Catfish
    bootleg = { walkice = true },                                       -- 出逃腿靴/Bootleg Getaway

    boomerang = { damage = 1 }, -- 回旋镖/Boomerang
    cutless = { damage = 1 }, -- 木头短剑/Cutless
    fence_rotator = { damage = 1 }, -- 栅栏击剑/Fencing Sword
    ruins_bat = { damage = 1, stronggrip = 1, ruins = 1, abyss_summon = 1 },    -- 铥矿棒/Thulecite Club(abyss_summon=深渊召唤：攻击概率召小触手)
    tentaclespike = { damage = 1, stronggrip = 1 },  -- 触手尖刺/Tentacle Spike
    hambat = { damage = 1, stronggrip = 1, pig_guard_suit = 1, football_suit = 1 },  -- 火腿棒/Ham Bat
    glasscutter = { damage = 2 },  -- 玻璃刀/Glass Cutter
    multitool_axe_pickaxe = { damage = 1, chopwork = 0.1,minework = 0.1 },  --多用斧镐/Pick/Axe
    moonglassaxe = { chopwork = 0.2 },  --月光玻璃斧/Moon Glass Axe
    shadow_battleaxe = { damage = 1, spdamage = 1, chopwork = 0.15, bloodsucking = 0.02, bloodsucking_suit = 1 },  --暗影槌/Shadow Maul
    thurible = { shadowlevel = 1, shadow = 1, skeleton = 1, shadowlure = 1 },  --暗影香炉/Shadow Thurible(去掉额外最大生命伤害；参与骸骨套；可开"吸引影怪")
    voidcloth_scythe = { damage = 1, spdamage = 1, shadowlevel = 1 },  --暗影收割者/Shadow Reaper
    voidcloth_boomerang = { spdamage = 1, damage = 1 }, -- 阴郁回旋镖/Gloomerang

    bomb_lunarplant = { spdamage = 2 }, -- 亮茄炸弹/Brightshade Bomb
    pickaxe_lunarplant = { minework = 0.1, hammerwork = 0.1, lunarplant_tool = 1 },  -- 亮茄粉碎者/Brightshade Smasher
    shovel_lunarplant = { spdamage = 1, lunarplant_tool = 1 },  -- 亮茄锄铲/Brightshade Shovel
    sword_lunarplant = { spdamage = 1 },  -- 亮茄剑/Brightshade Sword
    staff_lunarplant = { spdamage = 1, magic_suit = 1 },  -- 亮茄魔杖/Brightshade Staff
    houndstooth_blowpipe = { damage = 2, spdamage = 2 },              -- 嚎弹炮/Howlitzer

    blowdart_pipe = { damage = 1 }, -- 吹箭/Blow Dart
    blowdart_fire = { damage = 1, kw = 5 }, -- 火焰吹箭/Fire Dart
    blowdart_sleep = { damage = 1, sleep_res = 1 }, -- 催眠吹箭/Sleep Dart
    blowdart_yellow = { electricattack_day = true, damage = 1, electric_suit = 1 }, -- 雷电吹箭/Electric Dart(吞一支永久解锁，白天也带电)


    spear = { damage = 1 }, -- 长矛/Spear
    nightsword = { damage = 1, shadowlevel = 1, shadow = 1, stronggrip = 1  }, -- 暗夜剑/Dark Sword
    rabbitkingspear = { manrabbitscarer = true, predamage = 0.005  }, -- 兔王棍/Rabbit King Cudgel
    trident = { externaldamage = 0.05, predamage = 0.005, treadwater = 1 }, -- 刺耳三叉戟/Strident Trident
    batbat = { damage = 1, bloodsucking = 0.01, stronggrip = 1, bloodsucking_suit = 1 }, -- 蝙蝠棒/Bat Bat
    nightstick = { electricattack_nigth = true, light = 1, stronggrip = 1, nightvision = 1, electric_suit = 1 }, -- 晨星锤/Morning Star
    
    armor_carrotlure = { hidesmeats = true },         -- 胡萝卜外套/Coat of Carrots
    deserthat = { goggles = true, stronghead = 1 },          -- 沙漠护目镜/Desert Goggles
    moonstorm_goggleshat = { goggles = true, moonstormevent_detector = true }, -- 星象护目镜/Astroggles
    yellowamulet = { speed = 0.1, light = 1, nightvision = 1 }, -- 魔光护符/Magiluminescence
    chestupgrade_stacksize = { stacksize = true }, -- 弹性空间制造器/Elastispacer
    voidcloth_umbrella = { acidrainimmune = true, max = 1 }, -- 暗影伞/Umbralla：背包免酸雨 + 炮塔酸雨护罩(喂法见 turret_modules)
    amulet = { health = 1, rebirth = true }, -- 重生护符/Life Giving Amulet
    lifeinjector = { penalty_regen = 0.06, max = 1 }, -- 强心针/Booster Shot：背包装着每分钟恢复 6% 生命上限(惩罚血量)，不可叠加
    orangeamulet = { dapperness = 1 }, -- 懒人护符/The Lazy Forager
    greenamulet = { ingredientmod = 0.05, max = 5, fastbuilder = 1 }, -- 建造护符/Construction Amulet(最多5个，共-25%建造消耗)
    greenstaff = { ingredientmod = 0.25, fastbuilder = 1, magic_suit = 1 }, -- 拆解魔杖/Deconstruction Staff(-25%建造消耗)
    telestaff = { mapteleport = true, magic_suit = 1 }, -- 传送魔杖/Telelocator Staff(解锁全图传送)
    purpleamulet = { zerosanity = true, shadowlevel = 1, shadow = 1 }, -- 梦魇护符/Nightmare Amulet
    scrap_monoclehat = { extraview = 5, max = 3 }, -- 视界扩展器/Horizon Expandinator
    spiderhat = { creep = true, spiderdisguise = true, stronghead = 1 }, -- 蜘蛛帽/Spiderhat
    icestaff = { firedreduction = 0.25, magic_suit = 1 }, -- 冰魔杖/Ice Staff
    firestaff = { freeze_res = 1, magic_suit = 1 }, -- 火魔杖/Fire Staff
    rabbithat = { rabbitdisguise = true }, -- 洞穴花环/Warren Wreath
    lavae_egg = { freeze_res = 1 }, -- 岩浆虫卵/Lavae Egg
    -- lavae_egg_cracked = { freeze_res = 1 }, -- 正在孵化的岩浆虫卵/Lavae Egg
    malbatross_feathered_weave = { treadwater = 1 }, -- 羽毛帆布/Feathery Canvas
    shadowheart = { voidwalk = 1, sanitysucking = 0.5, devilplant_immune = true, max = 1 }, -- 暗影心房/Shadow Atrium：Voidwalk + 精神吸取0.5/击 + 恶魔植物免疫(为爽而虐) + 炮塔位面防御+5(喂法见 turret_modules)
    shadowheart_infused = { voidwalk = 1, sanitysucking = 0.5, devilplant_immune = true, max = 1 }, -- 附身暗影心房/Possessed Shadow Atrium：同上
    atrium_key = { voidwalk = 1, not_remove = true }, -- 远古钥匙/Ancient Key
    antlionhat = { walksinkhole = true, stronghead = 1 }, -- 刮地皮头盔/Turf-Raiser Helm
    wagdrone_rolling = { chopwork = 0.2, minework = 0.2, no_move = true },   -- 螨地爬/Terramite(非物品实体：拿背包对地上吞)
    
    alterguardianhat = { dapperness = 1, gestaltprotection = true, light = 1, gestaltattack = true, saresistance = 0.1 }, -- 启迪之冠/Enlightened Crown
    lunar_seed = { lunar = 1, max = 5 },     -- 天体珠宝/Celestial Jewel

    
    monkey_smallhat = { master_crewman = true, stronghead = 1 },     -- 海盗头巾/Pirate's Bandana
    monkey_mediumhat = { boat_health_buffer = true, stronghead = 1 },     -- 船长的三角帽/Captain's Tricorn
    onemanband = { turret_feed = true, max = 1 },     -- 独奏乐器/One-man Band：改成喂炮塔农活(原来的背包自动照料搬进领域)
    

    -- 沃拓克斯专属(小恶魔)
    wortox_nabbag = { damage = 1, role = "wortox" },  -- 强抢袋/Knabsack
    wortox_souljar = { souljar = true, role = "wortox" }, -- 灵魂罐/Soul Jar

    -- 薇格弗德专属(女武神)
    spear_wathgrithr = { damage = 1, role = "wathgrithr" },  -- 战斗长矛/Battle Spear
    wathgrithr_shield = { damage = 1, role = "wathgrithr" },  -- 战斗圆盾/Battle Rönd
    wathgrithr_improvedhat = { defense = 0.05, role = "wathgrithr"  },  -- 统帅头盔/Commander's Helm
    spear_wathgrithr_lightning = { damage = 1, role = "wathgrithr" },  -- 奔雷矛/Elding Spear
    spear_wathgrithr_lightning_charged = { damage = 1, spdamage = 2, electricattack_day = true, electric_suit = 1, role = "wathgrithr" },  -- 充能奔雷矛/Elding Spear Charged

    -- 沃尔夫冈专属(大力士)
    dumbbell_gem = { mightiness = 0.2, damage = 1, role = "wolfgang"  }, -- 宝石哑铃/Gembell
    dumbbell_heat = { kc = 5,kw = 5, mightiness = 0.1, role = "wolfgang"  }, -- 热铃/Thermbell
    dumbbell_redgem = { kw = 10, mightiness = 0.1, role = "wolfgang"  }, -- 火铃/Firebell
    dumbbell_bluegem = { kc = 10, mightiness = 0.1, role = "wolfgang"  }, -- 冰铃/Icebell

    -- 伍迪专属
    lucy = { chopwork = 0.2, damage = 2, not_remove = true, role = "woodie", two_way = true },  --露西斧/Lucy the Axe（双向吞噬：伍迪拿着吞，其他人拿背包对地上的斧子吞）
    woodcarvedhat = { defense = 0.05, role = "woodie"  },  -- 硬木帽/Hardwood Hat
    walking_stick = { speed = 0.05, role = "woodie"  },  -- 木手杖/Wooden Walking Stick

    -- 旺达专属
    pocketwatch_weapon = { damage = 2, role = "wanda"  },  -- 警钟/Alarming Clock

    -- 沃尔特专属
    slingshot = { damage = 1, role = "walter" },  -- 可靠的弹弓/Trusty Slingshot

    -- 温蒂专属
    ghostflowerhat = { ghost_ally = true, role = "wendy"  }, -- 幽魂花冠/Wraith's Wreath

    -- WX78专属
    wx78module_light = { light = 1, role = "wx78"  }, -- 照明电路/Illumination Circuit
    wx78module_nightvision = { light = 1, role = "wx78"  }, -- 光电电路/Optoelectronic Circuit
    wx78module_taser = { insulated = true, basereflect = 10,  role = "wx78"  }, -- 电气化电路/Electrification Circuit
    wx78module_cold = { kw = 30, role = "wx78"  }, -- 制冷电路/Refrigerant Circuit
    wx78module_heat = { kc = 30, role = "wx78"  }, -- 热能电路/Thermal Circuit
    wx78module_movespeed2 = { speed = 0.1, role = "wx78"  }, -- 超级加速电路/Super-Acceleration Circuit
    wx78module_movespeed = { speed = 0.05, role = "wx78"  }, -- 加速电路/Acceleration Circuit

    -- 沃特专属(小鱼妹)
    -- mermhat = { mermdisguise = true },-- 聪明的伪装/Clever Disguise

    -- 沃姆伍德专属(植物人)
    armor_bramble = { defense = 0.05, bramble_resistant = true, basereflect = 10, aoereflect = 1, role = "wormwood"  }, -- 荆棘外壳/Bramble Husk
    armor_lunarplant_husk = { defense = 0.05, planardefense = 5, basereflect = 10, planarreflect = 10, specialreflect = 0.01, role = "wormwood"  }, -- 荆棘茄甲/Brambleshade Armor

    -- 薇洛
    lighter = { freeze_res = 1, light = 1, devourer_pack_willow_ember = true, role = "willow" },  -- 薇洛的打火机/Willow's Lighter

    -- 沃利
    -- spicepack = { preserver = 0.1 }  -- 厨师袋/Chef Pouch
    portableblender_item = { food_add = 0.1, role = "warly"  },  -- 便携研磨器/Portable Grinding Mill
    portablespicer_item = { food_add = 0.1, role = "warly"  },  -- 便携香料站/Portable Seasoning Station
    portablecookpot_item = { food_add = 0.1, role = "warly"  },  -- 便携烹饪锅/Portable Crock Pot

    -- 麦斯威尔
    waxwelljournal = { damage = 1, spdamage = 1, shadowlevel = 1, role = "waxwell"  },  --暗影秘典/Codex Umbra

    
    hermit_pearl = { light = 1, saresistance = 0.1, dapperness = 1, waterproof = 0.5, kw = 30, kc = 30, speed = 0.05, health = 1, treadwater = 1, not_remove = true, except = "hermit_cracked_pearl" }, -- 珍珠的珍珠/Pearl's Pearl
    
    hermit_cracked_pearl = { light = 1, saresistance = 0.1, dapperness = 1, waterproof = 0.5, kw = 30, kc = 30, speed = 0.05, health = 1, treadwater = 1, not_remove = true, except = "hermit_pearl" }, -- 开裂珍珠/Cracked Pearl
    

    -- 守护者之角：只作为吞噬者炮塔的材料(见 config.turret_modules)，
    -- 这里不再配置普通吞噬效果，避免没有炮塔时被误吞浪费


    trunkvest_winter = { kw = 30 },         -- 松软背心/Puffy Vest
    reflectivevest = { kc = 15, dapperness = 0.2 }, -- 清凉夏装/Summer Frest

    -- 水面滑行(1级解锁)：两顶帽子各+1点滑行、保暖+10、带鲨鱼伪装
    -- 滑行倍率 = max(7 - 滑行点数, 1) 且只在真正滑行(水面/海冰)时生效；小精灵帽是冬季盛宴活动专属
    iceskaterhat = { kw = 10, glide = 1, scarytooceanprey = true }, -- 霜鳍帽/Frosted Fin Cap(大霜鲨交易)
    iceskater_wfhat = { kw = 10, glide = 1, event = "WINTERS_FEAST" }, -- 小精灵帽/Elf Cap(冬季盛宴)：只保留滑行与保暖

    -- 叮当盔甲(冬季盛宴)：防御+5%、保暖+10；被攻击/格挡时恐慌周围普通生物(2级解锁)
    armor_wintersfeastbug = { defense = 0.05, kw = 10, wintersfeast_scare = true, event = "WINTERS_FEAST" }, -- 叮当盔甲/Chiming Armor

    -- 猪人守护：猪皮制品三件套(橄榄球头盔/火腿棒/猪鼻铸币)，见 config.suits.pig_guard_suit
    footballhat = { defense = 0.025, pig_guard_suit = 1, football_suit = 1 },   -- 橄榄球头盔/Football Helmet(橄榄球套装)
    pig_coin = { pig_guard_suit = 1 },      -- 猪鼻铸币/Pig Coin
    -- 木甲：橄榄球套装之一，单件防御+2.5%
    armorwood = { defense = 0.025, football_suit = 1 },   -- 木甲/Log Suit
    -- 猪屋：吞噬后吞噬者猪人的自动回血翻倍(非战斗回血 + 召回后回血)
    pighouse = { pighouse_regen = true, no_move = true, max = 1 },   -- 猪屋/Pig House

    -- 棋圣：风滚草开出的六枚发条棋子(同一种吞多少都只算 1 件，见 suit_once)，
    -- 机器人的棋圣电路一件顶 3 件，所以满值 6+3=9 层只有机器人能凑到
    trinket_15 = { chess_suit = 1, suit_once = true }, -- 白色主教/White Bishop
    trinket_16 = { chess_suit = 1, suit_once = true }, -- 黑色主教/Black Bishop
    trinket_28 = { chess_suit = 1, suit_once = true }, -- 白色战车/White Rook
    trinket_29 = { chess_suit = 1, suit_once = true }, -- 黑色战车/Black Rook
    trinket_30 = { chess_suit = 1, suit_once = true }, -- 白色骑士/White Knight
    trinket_31 = { chess_suit = 1, suit_once = true }, -- 黑色骑士/Black Knight
    wx78module_chess = { chess_suit = 3, suit_once = true, role = "wx78" }, -- 棋圣电路/Chessmaster Circuit

    
    sweatervest = { houndfriend = true },  -- 犬牙背心/Dapper Vest


    -- 勋章兼容
    sanityrock_mace = { chaos_damage = 1, mod = "medal" }, -- 方尖锏
    armor_medal_obsidian = { chaos_defense = 1, mod = "medal" }, -- 红晶甲
    armor_blue_crystal = { chaos_defense = 1, mod = "medal" }, -- 蓝晶甲
    immortal_gem = { chaos_bonus = 1,max = 5, mod = "medal"},-- 不朽宝石

    -- 万圣节活动物品
    halloweenpotion_bravery_large = { bravery_buff = true, event = "HALLOWED_NIGHTS" },  -- 终止恐惧的药液/Brew of Phobic Abrogation

    -- 鸦年华活动物品
    carnival_vest_a = { kw = 15, event = "CARNIVAL" },  -- 叽叽喳喳围巾/Chirpy Scarf
    carnival_vest_b = { kc = 30, event = "CARNIVAL" },  -- 叽叽喳喳斗篷/Chirpy Cloak
    carnival_vest_c = { kc = 30, event = "CARNIVAL" },  -- 叽叽喳喳小披肩/Chirpy Capelet

    mask_princesshat = { princess_suit = 1, princessandknight = 1, event = "YOTH" },  -- 公主面具/Princess Mask
    costume_princess_body = { princess_suit = 1, princessandknight = 1, event = "YOTH" },      -- 公主服/Princess Costume
    yoth_knighthat = { knight_suit = 1, defense = 0.05,princessandknight = 1, event = "YOTH" },      -- 镀金骑士头盔/Golden Knight Helm
    armor_yoth_knight = { knight_suit = 1, defense = 0.05, princessandknight = 1, event = "YOTH" },      -- 镀金骑士胸甲/Golden Knight Armor
    yoth_lance = { speed = 0.05, damage = 1,event = "YOTH" }, -- 冲锋骑枪/
    horseshoe = { luck = 0.05, max = 15, event = "YOTH" },  -- 幸运马蹄铁/Horseshoe

    shroom_skin = { dp_spore_immunity = true },  -- 蘑菇皮/Shroom Skin


    -- 不可移动的物品
    icepack = { two_way = true, preserver = 0.1, add_slot_cols = 1, skin_unlock = true },         -- 保鲜背包/Insulated Pack(可装备背包：双向吞噬)
    spicepack = { two_way = true, preserver = 0.1, add_slot_cols = 1, skin_unlock = true },       -- 厨师袋/Chef Pouch(可装备背包：双向吞噬)
    piggyback = { two_way = true, add_slot_cols = 1, skin_unlock = true },        -- 猪皮包/Piggyback(可装备背包：双向吞噬)
    krampus_sack = { two_way = true, add_slot_cols = 2, skin_unlock = true },     -- 坎普斯背包/Krampus Sack(可装备背包：双向吞噬)
    seedpouch = { two_way = true, skin_unlock = true },       -- 种子袋/Seed Pouch(只解锁外观；双向吞噬)
    -- backpack = { no_move = true },          -- 背包/Backpack
    
    stafflight = { no_move = true, kw = 30, dapperness = 0.5, light = 0.5 }, -- 矮星
    staffcoldlight = { no_move = true, kc = 30, dapperness = 0.5, light = 0.5 }, -- 极光

    
    dragonflyfurnace = { fire_slot = true, kw = 60, no_move = true },  -- 龙鳞火炉/Scaled Furnace
    deerclopseyeball_sentryward_kit = { snow_slot = true, kc = 60 },  -- 冰眼结晶器套装/Ice Crystaleyezer Kit
    wagpunkbits_kit = { repair_slot = 1, repair_suit = 1 },  -- 自动修理机/Auto-Mat-O-Chanic
    voidcloth_kit = { repair_slot = 2, repair_suit = 1 },  -- 虚空修补套件/Void Repair Kit
    lunarplant_kit = { repair_slot = 2, repair_suit = 1 },  -- 亮茄修补套件/Brightshade Repair Kit

    
    researchlab = { no_move = true, recipe1 = true, base_science = true }, -- 科学机器/Science Machine
    seafaring_prototyper = { no_move = true, recipe1_boat = true, base_science = true }, -- 智囊团/Think Tank
    researchlab4 = { no_move = true, recipe1_magic = true, base_science = true }, -- 灵子分解器/Prestihatitator

    researchlab2 = { no_move = true, recipe2 = true, base_science = true }, -- 炼金引擎/Alchemy Engine
    researchlab3 = { no_move = true, recipe2_magic = true, base_science = true }, -- 暗影操控器/Shadow Manipulator
    moonrockseed = { recipe1_moon = true, not_remove = true }, -- 天体宝球/Celestial Orb

    -- ancient_altar_broken = { no_move = true, ancient_altar = true }, -- 损坏的远古伪科学站/Broken Ancient Pseudoscience Station
    ancient_altar = { no_move = true, recipe_ancient = true, not_remove = true }, -- 远古伪科学站/Ancient Pseudoscience Station
    lunar_forge = { no_move = true, recipe_lunar = true }, -- 辉煌铁匠铺/Brightsmithy
    shadow_forge = { no_move = true, recipe_shadow = true }, -- 暗影术基座/Shadowcraft Plinth
    -- lunar_forge_kit = { lunar_forge = true, except = "lunar_forge" }, -- 辉煌铁匠铺套装/Brightsmithy Kit
    moon_altar = { no_move = true, recipe2_moon = true, not_remove = true }, -- 天体祭坛/Celestial Altar

    -- 随地大小睡
    tent = { no_move = true, night_sleep = true, sleep_health = 0.5, sleep_sanity = 0.25, sleep_hunger_cost = 0.5 }, -- 帐篷/Tent
    portabletent_item = { night_sleep = true, sleep_health = 0.5, sleep_sanity = 0.25, sleep_hunger_cost = 0.5, role = "walter" }, -- 帐篷卷/Tent Roll
    siestahut = { no_move = true, daytime_sleep = true, sleep_health = 0.5, sleep_sanity = 0.25, sleep_hunger_cost = 0.5 }, -- 遮阳篷/Siesta Lean-to
    bedroll_straw = { sleep_health = 0.25, sleep_sanity = 0.25, sleep_hunger_cost = 0.25 }, -- 草席卷/Straw Roll
    bedroll_furry = { sleep_health = 0.5, sleep_sanity = 0.25, sleep_hunger_cost = 0.5 }, -- 毛皮铺盖/Furry Roll
    panflute = { sleep_res = 5, sleep_hunger_cost = -0.5 }, -- 排箫/Pan Flute
    sleepbomb = { sleep_res = 10, sleep_hunger_cost = -0.5 }, --睡袋/Napsack

    -- 炮塔用途物品：不给背包属性，只喂给绑定的炮塔(见 turret_feed_items / turret_panel_effects)。
    -- turret_feed 是个"占位属性"：它不在 TUNING.DEVOURER_PACK_EFFECT 里，按默认通过规则让 show=true，
    -- 这样这些物品能进吞噬列表(NotShowUnItems 兼有"不进推荐池"的语义，不能借用)；
    -- 面板上的说明走 turret_panel_effects，所以它不会被当成背包属性显示。
    deerclops_eyeball = { turret_feed = true, max = 2 },              -- 独眼巨鹿眼球/Deerclops Eyeball：炮塔攻击力+20/个
    dragon_scales = { turret_feed = true, max = 2 },                  -- 龙鳞/Scales：炮塔攻击力+10/个
    bearger_fur = { turret_feed = true, max = 2 },                    -- 熊皮/Thick Fur：炮塔攻击力+10/个
    goose_feather = { turret_feed = true, max = 10 },                 -- 绒羽/Down Feather：炮塔攻击力+2/根
    malbatross_feather = { turret_feed = true, max = 10 },            -- 麋鹿鹅羽毛/Malbatross Feather：炮塔攻击力+2/根
    minotaurhorn = { turret_feed = true, max = 5 },                   -- 守护者之角/Guardian's Horn：炮塔生命+800/个
    thulecite = { turret_feed = true, max = 100 },                    -- 铥矿/Thulecite：炮塔减伤+0.5%/个
    support_pillar = { turret_feed = true, no_move = true, max = 1 }, -- 石支柱/Support Pillar：地下小地震碎石不落入领域
    support_pillar_dreadstone = { turret_feed = true, no_move = true, max = 1 }, -- 绝望石支柱/Dreadstone Pillar：地下大地震(含小地震)
    -- 能力勋章的本源之树：吞了不消失(not_remove)、只能拿背包对着地上吞(no_move)，
    -- 给炮塔「时空塌陷免疫」(has_origintree)。没装能力勋章时这个 prefab 不存在，postinit 不会触发。
    medal_origin_tree = { turret_feed = true, no_move = true, not_remove = true, max = 1, mod = "medal" },
    lightning_rod = { turret_feed = true, no_move = true, max = 1 },  -- 避雷针/Lightning Rod：炮塔引雷 + 领域半径扩大
    firesuppressor = { turret_feed = true, no_move = true, max = 1 },  -- 雪球机/Thermal Measurer：炮塔自动灭火 + 领域半径扩大

    cotl_tabernacle_level3 = { turret_feed = true, no_move = true, max = 1 }, -- 完美无瑕咩咩雕像/Immaculate Lamb Idol：炮塔领域半径扩大

    -- 位面攻防材料：max = 这种材料能喂的次数(见 config.turret_modules 的 cap)
    -- 暗影心房/附身暗影心房已在上面的 voidwalk 条目上合并了 turret_feed
    purebrilliance = { turret_feed = true, max = 5 },           -- 光辉宝石/Pure Brilliance：炮塔位面攻击+1
    lunarplant_husk = { turret_feed = true, max = 5 },          -- 月岩植株壳/Brightshade Husk：炮塔位面攻击+1
    security_pulse_cage = { turret_feed = true, max = 1 },       -- 空的火花柜/Spark Ark：炮塔位面攻击+5
    security_pulse_cage_full = { turret_feed = true, max = 1 },  -- 充能火花柜/Spark Ark：炮塔位面攻击+5
    horrorfuel = { turret_feed = true, max = 5 },               -- 恐惧燃料/Pure Horror：炮塔位面防御+1
    dreadstone = { turret_feed = true, max = 5 },               -- 绝望石/Dreadstone：炮塔位面防御+1
    -- 建家能力材料(同样 turret_feed → 先有炮塔才能吞；max = 能喂的次数，见 config.turret_modules)
    mastupgrade_lightningrod_item = { turret_feed = true, max = 1 },  -- 避雷导线/Lightning Conductor: Lightning Rod：炮塔避雷+1 级
    waterballoon = { turret_feed = true, max = 1 },              -- 水球/Waterballoon：炮塔灭火+1 级/个(max 要和 feeds 对齐)
    wateringcan = { turret_feed = true, max = 2 },               -- 浇水壶/Watering Can：炮塔农活+1 级/个
    premiumwateringcan = { turret_feed = true, max = 1 },        -- 豪华浇水壶/Premium Watering Can：炮塔农活+2 级
    guano = { turret_feed = true, max = 1 },                    -- 蝙蝠粪/Guano：炮塔农活+1 级/个
    compost = { turret_feed = true, max = 1 },                  -- 堆肥/Compost：炮塔农活+1 级/个
    fertilizer = { turret_feed = true, max = 1 },               -- 肥料/Fertilizzator：炮塔农活+1 级/个
    healingsalve = { turret_feed = true, max = 1 },              -- 治疗药膏/Healing Salve：恢复光环+1 级/个
    bandage = { turret_feed = true, max = 1 },                   -- 绷带/Bandage：恢复光环+1 级/个
    mosquitosack = { turret_feed = true, max = 1 },              -- 蚊子血囊/Mosquito Sack：恢复光环+1 级
    lureplantbulb = { turret_feed = true, max = 1 },             -- 食人花种子/Lureplant Bulb：炮塔领域内不生成食人花与眼球草
}

-- 纯炮塔物品(turret_feed，本身没有背包属性)要先有炮塔才允许吞：声明式前置吞噬。
-- 判定见 components/devourer.lua 和 devourer_replica.lua 的 Check，显示走面板的 PRE_DEVOUR_BLOCKED。
for prefab, effect in pairs(config.upgrade_effects) do
    if effect.turret_feed then
        effect.pre_devour = "eyeturret_item"
    end
end
config.food_effects = {
    baconeggs = { hunger = 1.1, hp = 0.5 },  -- 培根煎蛋/Bacon and Eggs
    bananajuice = { hunger = 0.5, hp = 0.3, sanity = 0.7 },  -- 香蕉奶昔/Banana Shake
    bananapop = { kc = 5, hunger = 0.3, hp = 0.5, sanity = 0.7 },  -- 香蕉冻/Banana Pop
    barnaclepita = { hunger = 0.7, hp = 0.5 },  -- 藤壶皮塔饼/Barnacle Pita
    barnaclestuffedfishhead = { hunger = 1.1, hp = 0.5 },  -- 酿鱼头/Stuffed Fish Heads
    barnaclesushi = { hunger = 0.7, hp = 0.8, sanity = 0.4 },  -- 藤壶握寿司/Barnacle Nigiri
    barnaclinguine = { hunger = 1.1, hp = 0.6, sanity = 0.5 },  -- 藤壶中细面/Barnacle Linguine
    bonestew = { hunger = 1.7, hp = 0.4 },  -- 炖肉汤/Meaty Stew
    bunnystew = { hunger = 0.7, hp = 0.5 },  -- 炖兔子/Bunny Stew
    butterflymuffin = { hunger = 0.7, hp = 0.5 },  -- 蝴蝶松饼/Butter Muffin
    californiaroll = { hunger = 0.7, hp = 0.5, sanity = 0.3 },  -- 加州卷/California Roll
    ceviche = { hunger = 0.5, hp = 0.5 },  -- 酸橘汁腌鱼/Ceviche
    dragonpie = { hunger = 1.1, hp = 0.8 },  -- 火龙果派/Dragonpie
    figatoni = { hunger = 0.9, hp = 0.6, sanity = 0.4 },  -- 无花果意面/Figatoni
    figkabab = { hunger = 0.7, hp = 0.5, sanity = 0.3 },  -- 无花果烤串/Figkabab
    fishsticks = { hunger = 0.7, hp = 0.8 },  -- 炸鱼排/Fishsticks
    fishtacos = { hunger = 0.7, hp = 0.5 }, -- 鱼肉玉米卷/Fish Tacos
    flowersalad = { hunger = 0.3, hp = 0.8 },  -- 花沙拉/Flower Salad
    frogglebunwich = { hunger = 0.7, hp = 0.5 },  -- 蛙腿三明治/Froggle Bunwich
    frognewton = { hunger = 0.5, hp = 0.5 },  -- 无花果蛙腿三明治/Figgy Frogwich
    frozenbananadaiquiri = { hunger = 0.4, hp = 0.6, sanity = 0.4 },  -- 冰香蕉冻唇蜜/Frozen Banana Daiquiri
    fruitmedley = { hunger = 0.5, hp = 0.5 },  -- 水果圣代/Fruit Medley
    guacamole = { hunger = 0.7, hp = 0.5 },  -- 鳄梨酱/Guacamole
    honeyham = { hunger = 1.1, hp = 0.6 },  -- 蜜汁火腿/Honey Ham
    honeynuggets = { hunger = 0.7, hp = 0.5 },  -- 蜜汁卤肉/Honey Nuggets
    hotchili = { kw = 5, hunger = 0.7, hp = 0.5 },  -- 辣椒炖肉/Spicy Chili
    icecream = { hunger = 0.5, sanity = 1.0 }, -- 冰淇淋/Ice Cream 
    jammypreserves = { hunger = 0.7 }, -- 果酱/Fist Full of Jam 
    justeggs = { hunger = 0.8 },  -- 普通煎蛋/Plain Omelette
    kabobs = { hunger = 0.7 },  -- 肉串/Kabobs
    koalefig_trunk = { hunger = 1.7, hp = 1.0, sanity = 0.4 },  -- 无花果酿象鼻/Fig-Stuffed Trunk
    leafloaf = { hunger = 0.7, hp = 0.3 },  -- 叶肉糕/Leafy Meatloaf
    leafymeatburger = { hunger = 0.7, hp = 0.6, sanity = 0.7 },  -- 素食堡/Veggie Burger
    leafymeatsouffle = { hunger = 0.7, sanity = 1.0 },  -- 果冻沙拉/Jelly Salad
    lobsterbisque = { hunger = 0.5, hp = 1.0, sanity = 0.3 },  -- 龙虾浓汤/Lobster Bisque
    lobsterdinner = { hunger = 0.7, hp = 1.0, sanity = 1.0 },  -- 龙虾正餐/Lobster Dinner
    mandrakesoup = { sleep_res = 1, hunger = 1.7, hp = 1.4 },  -- 曼德拉草汤/Mandrake Soup
    mashedpotatoes = { hunger = 0.7, hp = 0.5, sanity = 0.7 },  -- 奶油土豆泥/Creamy Potato Purée
    meatballs = { hunger = 0.9 },  -- 肉丸/Meatballs
    meatysalad = { hunger = 1.1, hp = 0.8 },  -- 牛肉绿叶菜/Beefy Greens
    monsterlasagna = { hunger = 0.7 },  -- 怪物千层面/Monster Lasagna
    pepperpopper = { hunger = 0.5, hp = 0.6 },  -- 爆炒填馅辣椒/Stuffed Pepper Poppers
    perogies = { hunger = 0.7, hp = 0.8 },  -- 波兰水饺/Pierogi
    potatotornado = { hunger = 0.7, sanity = 0.4 },  -- 花式回旋块茎/Fancy Spiralled Tubers
    pumpkincookie = { hunger = 0.7, sanity = 0.4 },  -- 南瓜饼干/Pumpkin Cookies
    ratatouille = { hunger = 0.5 },  -- 蔬菜杂烩/Ratatouille
    salsa = { hunger = 0.5, sanity = 0.7 },  -- 生鲜萨尔萨酱/Salsa Fresca
    seafoodgumbo = { hunger = 0.7, hp = 0.8, sanity = 0.5 },  -- 海鲜浓汤/Seafood Gumbo
    shroombait = { sleep_res = 1, hunger = 0.4 }, -- 酿夜帽/Stuffed Night Cap 
    shroomcake = { sleep_res = 1, hunger = 0.5, sanity = 0.3 },  -- 蘑菇蛋糕/Mushy Cake
    stuffedeggplant = { hunger = 0.7 },  -- 酿茄子/Stuffed Eggplant
    surfnturf = { hunger = 0.7, hp = 1.0, sanity = 0.7 },  -- 海鲜牛排/Surf 'n' Turf
    taffy = { hunger = 0.5, sanity = 0.4 }, -- 太妃糖/Taffy
    talleggs = { hunger = 1.7, hp = 1.0 },  -- 苏格兰高鸟蛋/Tall Scotch Eggs
    turkeydinner = { hunger = 1.1, hp = 0.5 },  -- 火鸡正餐/Turkey Dinner
    unagi = { hunger = 0.7, hp = 0.5 },  -- 鳗鱼料理/Unagi
    veggieomlet = { hunger = 0.7, hp = 0.5 },  -- 早餐锅/Breakfast Skillet
    vegstinger = { hunger = 0.5, sanity = 0.7 },  -- 蔬菜鸡尾酒/Vegetable Stinger
    waffles = { hunger = 0.7, hp = 1.0 },  -- 华夫饼/Waffles
    asparagussoup = { hunger = 0.4, hp = 0.5 },  -- 芦笋汤/Asparagus Soup
    watermelonicle = { hunger = 0.3, sanity = 0.5 },  -- 西瓜冰棍/Melonsicle
    trailmix = { hunger = 0.3, hp = 0.6 },  -- 什锦干果/Trail Mix

    -- 大厨料理,加成翻倍
    frogfishbowl = { hunger = 1.3, hp = 1.0 }, -- 蓝带鱼排/Fish Cordon Bleu
    voltgoatjelly = { hunger = 1.3, sanity = 0.7, externaldamage = 0.01, electricattack_day = true, electric_suit = 1, suit_once = true }, -- 伏特羊肉冻/Volt Goat Chaud-Froid(吞多次也只算 1 件套装)
    dragonchilisalad = { hunger = 1.0, sanity = 0.7, kw = 10 }, -- 辣龙椒沙拉/Hot Dragon Chili Salad
    gazpacho = { hunger = 1.0, sanity = 0.7, kc = 10 }, -- 芦笋冷汤/Asparagazpacho
    glowberrymousse = { hunger = 1.3, sanity = 0.7, light = 0.3 }, -- 发光浆果慕斯/Glow Berry Mousse
    moqueca = { hunger = 2.7, hp = 2.0, sanity = 1.5 }, -- 海鲜杂烩/Moqueca
    bonesoup = { hunger = 3.3, hp = 1.3 }, -- 骨头汤/Bone Bouillon
    monstertartare = { hunger = 1.9 }, -- 怪物鞑靼/Monster Tartare
    potatosouffle = { hunger = 1.3, hp = 1.0, sanity = 0.9 }, -- 蓬松土豆蛋奶酥/Puffed Potato Soufflé
    freshfruitcrepes = { hunger = 3.3, hp = 2.0, sanity = 0.9 }, -- 鲜果可丽饼/Fresh Fruit Crepes
    nightmarepie = { sanity = 1.0, hp = 1.0 }, -- 恐怖国王饼/Grim Galette

    -- 特殊食物，固定加成
    powcake = { hunger = 0.2 },  -- 芝士蛋糕/Powdercake
    beefalofeed = { hunger = 0.2 },  -- 蒸树枝/Steamed Twigs
    beefalotreat = { hunger = 0.2 },  -- 皮弗娄牛零食/Beefalo Treats
    sweettea = { sanity = 0.5 },  -- 舒缓茶/Soothing Tea
    wetgoop = { hunger = 0.2 },  -- 潮湿黏糊/Wet Goop
    batnosehat = { sanity = 1 },  -- 牛奶帽/Milkmade Hat
    dustmeringue = { hp = 1, sanity = 1, hunger = 1 }, -- 琥珀美食/Amberosia  
    jellybean = { hp = 1, health = 0.1 },  -- 彩虹糖豆/Jellybeans
    
    -- 冬季盛宴菜肴
    berrysauce = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 快乐浆果酱/Merry Berrysauce
    bibingka = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 比宾卡米糕/Bibingka
    cabbagerolls = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 白菜卷/Cabbage Rolls
    festivefish = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 节庆鱼料理/Festive Fish Dish
    gravy = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 好肉汁/Good Gravy
    latkes = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 土豆饼/Latkes
    lutefisk = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 苏打鱼/Lutefisk
    mulleddrink = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 香料潘趣酒/Mulled Punch
    panettone = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 托尼甜面包/Panettone
    pavlova = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 巴甫洛娃蛋糕/Pavlova
    pickledherring = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 腌鲱鱼/Pickled Herring
    polishcookie = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 波兰饼干/Polish Cookies
    pumpkinpie = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 南瓜派/Pumpkin Pie
    roastturkey = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 烤火鸡/Roasted Turkey
    stuffing = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 烤火鸡面包馅/Stuffing
    sweetpotato = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 红薯焗饭/Sweet Potato Casserole
    tamales = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 塔马利/Tamales
    tourtiere = { hp = 0.5, sanity = 0.5, hunger = 0.5, event = "WINTERS_FEAST" }, -- 饕餮馅饼/Tourtiere


    -- 兔人之年
    yotr_food1 = { hp = 0.3, sanity = 0.1, hunger = 1.1, event = "YOTR" },    -- 兔子卷/Bunny Roll
    yotr_food2 = { hp = 1, sanity = 0.1, hunger = 0.3, event = "YOTR" },    -- 月饼/Moon Cake
    yotr_food3 = { hp = 0.3, sanity = 0.7, hunger = 0.3, event = "YOTR" },    -- 月冻/Moon Jelly

    -- 猪王之年
    yotp_food1 = { hunger = 1.7, event = "YOTP" },    -- 贡品烤肉/Tribute Roast
    yotp_food2   = { hunger = 1.7, event = "YOTP" },    -- 八宝泥馅饼/Eight Treasure Mud Pie
    yotp_food3 = { hunger = 1.1, event = "YOTP" },    -- 鱼头串/Fish Heads on a Stick
}
if TUNING.DEVOURER_PACK_FOOD_MAX > 0 then
    for prefab, effect in pairs(config.food_effects) do
        effect.enab = false
        effect.max = TUNING.DEVOURER_PACK_FOOD_MAX
        if not effect.cr then 
            effect.cur = 0
        end
        config.upgrade_effects[prefab] = effect
    end
end

-- 初始化 enab,show 字段
for prefabKey, effect in pairs(config.upgrade_effects) do
    effect.enab = false
    if effect.max and not effect.cur then
        effect.cur = 0
    end
    -- 默认 show = false(除非表里显式写了 show = true、在 NotShowUnItems 里、或至少有一个属性 key 通过)
    -- 注意：show/max/enab/cur 都在 excluded_attrs 里，只写 { show = true, max = 1 } 这种条目
    -- 光靠下面的属性扫描是过不了的，必须先把显式 show = true 记下来
    local forced_show = effect.show == true
    effect.show = false
    if forced_show or config.NotShowUnItems[prefabKey] or config.level_up.lv1.item[prefabKey] or config.level_up.lv2.item[prefabKey] then
        effect.show = true-- 开关类物品默认开启
    end
    -- 遍历 effect 的所有 key(如 kw, kc, light 等)
    for effectKey, _ in pairs(effect) do
        if not config.excluded_attrs[effectKey] then
            -- 获取 TUNING.DEVOURER_PACK_EFFECT 里的对应值
            local tuning_key
            local tuning_value
            if effectKey == "hp" or effectKey == "hunger" or effectKey == "sanity" then
                tuning_value = TUNING.DEVOURER_PACK_FOOD_MAX
            else  
                tuning_key = string.upper(effectKey)
                tuning_value = TUNING.DEVOURER_PACK_EFFECT[tuning_key]
            end
            local passKey
            -- 判断是否通过：
            -- 1. 如果 tuning_value 不存在 → 默认通过
            -- 2. 如果 tuning_value 是 true → 通过
            -- 3. 如果 tuning_value 是数值且 ≠ 0 → 通过
            -- 其他情况(false 或 0)→ 不通过
            local is_passed = false
            if tuning_value == nil then
                is_passed = true  -- 不存在默认通过
                passKey = effectKey
            elseif tuning_value == true then
                is_passed = true  -- true 通过
                passKey = effectKey
            elseif type(tuning_value) == "number" and tuning_value ~= 0 then
                is_passed = true  -- 非零数值通过
                passKey = effectKey
            end
            
            -- 如果当前 key 通过，则整个 effect.show = true
            if is_passed then
                effect.show = true
                break  -- 只要有一个 key 通过，就可以跳出循环
            end
        end
    end
    
end

config.suits = {
    -- 简单套装：{ max = 数量 } 或直接写数量
    season = { max = 4 },
    ruins = {
        type = "stack",
        tiers = {
            [2] = { tentacle_bonus = 1 },     -- 2 件套：深渊强化(触手+1)
            [3] = { forcefield_free = 1 },    -- 3 件套：力场强化(力场护盾受击不消耗精神)
        },
    },
    skeleton = {
        type = "stack",
        tiers = {
            [2] = { shield_cd_reduce = 5 },   -- 2 件套：骨头盔甲盾冷却 -5 秒
            [3] = { shield_cd_reduce = 10 },  -- 3 件套：再 -10 秒(叠加合计 -15，回到官方 5 秒)
        },
    },
    lunarplant = { max = 2 },
    -- 亮茄工具套装：亮茄粉碎者 + 亮茄锄铲。2 件齐了给炮塔「亮茄寄生免疫」，
    -- 炮塔侧不存字段，读绑定背包的 CheckSuit("lunarplant_tool")(见 devourer_turret_data 的派生字段)
    lunarplant_tool = {
        type = "stack",
        tiers = {
            [2] = { husk_guard = true },
        },
    },
    dreadstone = { max = 2 },
    miasmaimmune = { max = 2 },
    overlord = { max = 10 },
    monkey_token = { max = 5 },
    terraria = { max = 2 },
    season_fish = { max = 4 },
    shadow = {
        type = "max",
        tiers = {
            [3] = { shadow_aoe = 0.25 },
            [6] = { shadow_aoe = 0.50 },
        },
    },
    bloodsucking_suit = {
        type = "stack",
        tiers = {
            [2] = { bloodsucking = 0.01 },
            [3] = { bloodsucking_mult = 2 },
        },
    },
    stronggrip = { max = 6 },
    stronghead = { max = 25 },
    snail = { max = 2 },
    warbis = { max = 2 },
    nightvision = { max = 4 },
    fastbuilder = { max = 6 },
    runepower = {
        type = "stack",
        tiers = {
            [2] = { health_absor = 0.02 },
            [3] = { health_absor = 0.02 },
            [4] = { health_absor = 0.02, health = 1 },
            [5] = { health_absor = 0.02 },
            [6] = { health_absor = 0.02, speed = 0.05 },
        },
    },
    -- 魔杖系列：3件减伤(作用于玩家，非背包防御)、6件降低地图传送消耗(百分点)、9件三维上限+100
    magic_suit = {
        type = "stack",
        tiers = {
            [3] = { health_absor = 0.05 },
            [6] = { teleport_discount = 0.3 },
            [9] = { hp = 100, sanity = 100, hunger = 100 },
        },
    },
    -- 奔雷之契：电击系(晨星锤/羊肉冻/雷电吹箭/充能奔雷矛)，第 1 件为基准，
    -- 之后每多一件 +2 米连锁距离、+1 个连锁目标(羊肉冻吞多次也只算 1 件，见 suit_once)
    electric_suit = {
        type = "stack",
        tiers = {
            [2] = { chain_range_add = 2, chain_count_add = 1 },
            [3] = { chain_range_add = 2, chain_count_add = 1 },
            [4] = { chain_range_add = 2, chain_count_add = 1 },
        },
    },
    -- 猪人守护：猪皮制品(橄榄球头盔/火腿棒/猪鼻铸币)，取最高型
    -- 2 件解锁召唤并把猪人等级上限压到 15，3 件放开到 30(无套装时不设上限)
    pig_guard_suit = {
        type = "max",
        tiers = {
            [2] = { pig_level_cap = 15 },
            [3] = { pig_level_cap = 30 },
        },
    },
    -- 橄榄球套装：橄榄球头盔 + 木甲 + 火腿棒
    -- 2 件：免伤+5%；3 件：伤害+5(两件装备各自的防御+2.5%写在单件上，不在这里)
    football_suit = {
        type = "stack",
        tiers = {
            [2] = { health_absor = 0.05 },
            [3] = { damage = 5 },
        },
    },
    -- 棋圣：发条棋子(六枚风滚草棋子 + 机器人的棋圣电路顶 3 件)，叠加型，满值 9
    -- 3 件＝发条之友(chessbff，完全不索敌)；6 件多带 1 类上限并追加 15% 对发条伤害；
    -- 9 件再多带 1 类上限(bonus 共 6，跨三类共享)，且电击可以连续电倒发条(无视官方防抖)
    chess_suit = {
        type = "stack",
        tiers = {
            [3] = { chess_noaggro = 1 },
            [6] = { chess_bonus = 3, chess_damage_bonus = 0.15 },
            [9] = { chess_bonus = 3, chess_noresist = 1 },
        },
    },
    -- 风之力：羽毛扇 + 天气风向标(2 件凑齐 → 漂浮，不触发地面陷阱；效果在标签层实现)
    notraptrigger = { max = 2 },
    repair_suit = { max = 3 },
    princess_suit = { max = 2 },
    knight_suit = { max = 2 },
    princessandknight = { max = 4 },
    mightiness_mighty = { max = 3 },
    vegetarian = { max = 32 },
    carnivore = { max = 32 },
    appetizer = { max = 11 },

    -- 分段套装示例(叠加型)：
    -- attack_suit = {
    --     type = "stack",  -- 叠加：累加所有达到分段的效果
    --     tiers = {
    --         [1] = { damage = 1 },
    --         [3] = { damage = 3 },
    --         [5] = { damage = 5 },
    --     },
    -- },
    -- 分段套装示例(最大型)：
    -- defense_suit = {
    --     type = "max",  -- 最大：只取最高分段效果
    --     tiers = {
    --         [1] = { defense = 0.05 },
    --         [3] = { defense = 0.15 },
    --         [5] = { defense = 0.25 },
    --     },
    -- },
}
config.pack_slot_set = {
    [1] = Vector3(3,9,1),
    [2] = Vector3(3,8,1),
    [3] = Vector3(3,7,1),
    [4] = Vector3(3,6,1),
    [5] = Vector3(3,5,1),
    [6] = Vector3(2,9,1),
    [7] = Vector3(2,8,1),
    [8] = Vector3(2,7,1),
}
config.mod_check = {
    medal = "",    -- 能力勋章
    bwb = "",      -- 深埋之下
    legion = "",   -- 棱镜
}
config.mod_icon = {
    [1] = "queen_clap_icon",  -- 女王拍手
    [2] = "queen_eat_icon",  -- 女王嚼嚼嚼
    [3] = "elysia_lick_icon", -- 爱莉希雅舔舔舔
    [4] = "heart_lick_icon", -- 流萤舔舔舔
}
-- 世界模型使用的动画(新皮肤动画还没做好时，复用其他动画)
config.mod_icon_build = {
    [1] = "queen_clap_pack", -- 女王拍手地面动画
    [2] = "queen_eat_pack",  -- 女王嚼嚼嚼地面动画
    [3] = "elysia_lick_pack", -- 爱莉希雅舔舔舔 地面动画
    [4] = "heart_lick_pack", -- 流萤舔舔舔地面动画
}
-- 帧动画图标：同一张图集里放多帧，定时切换 imagename 实现动图
config.mod_icon_anim = {
    [1] = {
        atlas = "images/inventoryimages/queen_clap_icon_atlas.xml",
        frames = {
            "queen_clap_icon_1",
            "queen_clap_icon_2",
            "queen_clap_icon_3",
            "queen_clap_icon_4",
        },
        interval = 0.16,
    },
    [2] = {
        atlas = "images/inventoryimages/queen_eat_icon_atlas.xml",
        frames = {
            "queen_eat_icon_1",
            "queen_eat_icon_2",
            "queen_eat_icon_3",
        },
        interval = 0.16,
    },
    [3] = {
        atlas = "images/inventoryimages/elysia_lick_icon_atlas.xml",
        frames = {
            "elysia_lick_icon_1",
            "elysia_lick_icon_2",
            "elysia_lick_icon_3",
            "elysia_lick_icon_4",
            "elysia_lick_icon_5",
        },
        interval = 0.08,
    },
    [4] = {
        atlas = "images/inventoryimages/heart_lick_icon_atlas.xml",
        frames = {
            "heart_lick_icon_1",
            "heart_lick_icon_2",
            "heart_lick_icon_3",
            "heart_lick_icon_4",
            "heart_lick_icon_5",
            "heart_lick_icon_6",
            "heart_lick_icon_7",
            "heart_lick_icon_8",
            "heart_lick_icon_9",
            "heart_lick_icon_10",
        },
        interval = 0.08,
    },
}
--AOE伤害不造成伤害清单
config.ignoreList={
	"INLIMBO",--在容器里的
	"notarget",--无法选中目标的
	"noattack",--无法攻击的
	"flight",--飞行中的
	"invisible",--看不见的
	"playerghost",--玩家变成的鬼
	"abigail",--阿比盖尔
	"glommer",--格罗姆
	"companion",--同伴
    "player",
	"wall",--墙
	"structure",--建筑(蜘蛛巢、蜂房等敌对建筑也带此tag，一并排除)
	"moonstorm_static",--能量静电(瓦格斯塔夫实验目标，打死会让实验失败)
}
config.key_binds = {
    AreaAttack = 1,     -- 范围攻击
    Reflect = 2,        -- 范围反伤
    SanityChange = 3,   -- 精神状态变化
    TreadWater = 4,     -- 踏水
    Summon = 5,         -- 召唤猪人
    NightVision = 6,         -- 夜视
    KeepTemp = 7,         -- 保持温度
    ExtraDamge = 8,         -- 额外伤害
    DevourerBee = 9,         -- 杀人蜂开关
}
-- 反向映射表(索引 -> 功能名)
config.key_binds_by_index = {}
for name, index in pairs(config.key_binds) do
    config.key_binds_by_index[index] = name
end

config.pack_control_list = {} -- TODO 待删：除定义处零引用，AreaAttack/Reflect 的开关文案已经走 STRINGS.DEVOURER_CONTROLS

--------------------------------------------------------------------------
-- 同步用的简写映射(k + 3 位 36 进制)
--
-- 旧做法是按 prefab 排序后的下标 k1..kN：新增或改名任何一个 prefab，后面
-- 所有条目的编号都会整体后移，主机和客户端 mod 版本不一致时不会报错，
-- 只会把 A 物品的已吞噬状态静默写到 B 物品上。
-- 现在改成由 prefab 名字哈希出来的稳定短名：加/删 prefab 基本不影响别人，
-- 万一版本不一致，由 config.effects_signature 检出(见 devourer_replica)。
--------------------------------------------------------------------------
local HASH36_DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"

local function HashCode(text)
    local h = 5381
    for i = 1, #text do
        h = (h * 33 + string.byte(text, i)) % 2147483647
    end
    return h
end

local function Hash36(value, len)
    local out = {}
    for i = 1, len do
        local mod = value % 36
        out[i] = string.sub(HASH36_DIGITS, mod + 1, mod + 1)
        value = math.floor(value / 36)
    end
    return table.concat(out)
end

config.upgrade_effects_short_names = {}
config.upgrade_effects_by_short_name = {}

local short_name_prefabs = {}
for prefab, _ in pairs(config.upgrade_effects) do
    table.insert(short_name_prefabs, prefab)
end
table.sort(short_name_prefabs)

-- 两端都按排序后的名字依次占位，结果与遍历顺序无关
for _, prefab in ipairs(short_name_prefabs) do
    local short_name = nil
    for probe = 0, 63 do
        local seed = probe == 0 and prefab or (prefab .. "/" .. probe)
        local candidate = "k" .. Hash36(HashCode(seed) % 46656, 3)
        -- 既不能撞别人的短名，也不能和某个 prefab 本名相同(否则反查会串)
        if config.upgrade_effects_by_short_name[candidate] == nil
            and config.upgrade_effects[candidate] == nil then
            short_name = candidate
            break
        end
    end
    if short_name == nil then
        short_name = prefab -- 极端冲突时退回原名，至少不会串位
    end
    config.upgrade_effects_short_names[prefab] = short_name
    config.upgrade_effects_by_short_name[short_name] = prefab
end

-- 效果表指纹：只跟 prefab 名字集合有关(改数值不影响映射，所以不参与)
config.effects_signature = HashCode(table.concat(short_name_prefabs, ","))

-- 控制开关按世界取档位：只有水面行走(TreadWater)分世界
-- 地表 关闭(1)/踏水(2)/滑行(3)；洞穴 关闭(1)/开启(2，虚空行走)
-- 面板、快捷键、服务端校验统一走这里，避免三处各写一份
function config.GetControlOptions(key, is_cave)
    local cfg = STRINGS and STRINGS.DEVOURER_CONTROLS and STRINGS.DEVOURER_CONTROLS[key]
    if cfg == nil then
        return {}
    end
    if is_cave and cfg.cave_options ~= nil then
        return cfg.cave_options
    end
    return cfg.options or {}
end

-- 存档里的旧 prefab 名 → 现名(改 key 时往这里加一条，避免老存档丢进度)
config.legacy_prefab_names = {
    deconstructionstaff = "greenstaff", -- 2026-10-26 拆解魔杖改名
}

return config
