local config = {}

-- 能力勋章联动模块（检测是否加载了能力勋章、提供月光工具/玻璃钓竿的联动逻辑）
local devourer_medal_compat = require("devourer_medal_compat")

-- 永不妥协(Uncompromising Mode)联动：浮木钓竿 driftwoodfishingrod 由永不妥协提供，
-- 没装这个 mod 时不把浮木钓竿加进吞噬列表（避免列表里出现不存在的物品/报错）
local function HasDriftwoodFishingRodMod()
    if KnownModIndex == nil then
        return false
    end
    local ok, res = pcall(function()
        if KnownModIndex.IsModEnabled ~= nil then
            if KnownModIndex:IsModEnabled("workshop-2039181790")
                or KnownModIndex:IsModEnabled("workshop-3193922031") then
                return true
            end
        end
        if KnownModIndex.GetModsToLoad ~= nil then
            for _, dir in pairs(KnownModIndex:GetModsToLoad(true)) do
                local info = KnownModIndex.GetModInfo ~= nil and KnownModIndex:GetModInfo(dir) or nil
                local name = info ~= nil and tostring(info.name or "") or ""
                if name:find("Uncompromising") ~= nil then
                    return true
                end
            end
        end
        return false
    end)
    return ok and res == true
end

config.percent_effects = {
    speed = true,               -- 移动速度
    waterproof = true,          -- 防水
    hunger_rate = true,         -- 饥饿速度
    preserver = true,           -- 食物保鲜
    defense = true,             -- 防御力
    externaldamage = true,      -- 额外伤害
    saresistance = true,        -- 理智抗性
    bloodsucking = true,        -- 吸血
    firedreduction = true,      -- 火焰抗性
    specialreflect = true,      -- 百分比攻击者生命值反射伤害
    predamage = true,           -- 百分比生命值攻击伤害
    axe_work = true,            -- 砍树工作效率
    pickaxe_work = true,        -- 挖矿工作效率
    oar_work = true,            -- 划船工作效率
    mightiness = true,          -- 力量流失减少
    food_add = true,            -- 进食恢复
    ingredientmod = true,       -- 建造消耗减少
    fishtime = true,            -- 钓鱼时间减少
    shovel_work = true,         -- 铲子工作效率
    hammer_work = true,         -- 锤子工作效率
    use_reduce = true,          -- 耐久消耗减少（能力勋章月光玻璃工具）
    lightmult = true,           -- 发光范围倍率加成

    damagetype_shadow = true,  -- 对暗影敌人增伤
    damagetype_lunar = true,   -- 对月亮敌人增伤
}
config.excluded_attrs =  {
    enab = true,
    max = true,
    cur = true,
    mod = true,
    role = true,
    show = true,
}

-- ⚠ 注意：本表（config.upgrade_effects）目前没有被任何代码引用，属于历史遗留的死表，改这里不会生效。
-- 实际生效的三张表在下面：手杖 = config.hand_devour_items、帽子 = config.head_devour_items、身体 = config.body_devour_items。
-- 例如奔雷矛 / 充能奔雷矛 / 晨星锤的 electricattack，写在下方的 hand_devour_items 里（本表 179/180 行没有写，不影响功能）。
-- 升级物品效果表（哈希表结构方便快速查询）
config.upgrade_effects = {
    rocks = {  }, -- 石头/Rocks
    -- flint = {  }, -- 燧石/Flint
    goldnugget = {  }, -- 金块/Gold Nugget
    moonrocknugget = {  }, -- 月岩/Moon Rock
    stinger = {  }, -- 蜂刺/Stinger
    nightmarefuel = {  }, -- 噩梦燃料/Nightmare Fuel
    houndstooth = {  }, -- 犬牙/Hound's Tooth
    pigskin = {},       -- 猪皮/Pig Skin

    boat_cannon_kit = { monkey_token = 1 }, -- 大炮套装/Cannon Kit
    cannonball_rock_item = { monkey_token = 1 }, -- 炮弹/Cannonball
    dock_kit = { monkey_token = 1 }, -- 码头套装/Dock Kit
    dock_woodposts_item = { monkey_token = 1 }, -- 码头桩/Dock Piling
    turf_monkey_ground = { monkey_token = 1 }, -- 月亮码头海滩地皮/Moon Quay Beach Turf
    
    heatrock = { kw = 30, kc = 30 },         -- 暖石/Thermal Stone
    
    cane = { speed = 0.10 },         -- 步行手杖/Walking Cane


    opalpreciousgem = { kw = 60, kc = 60, light = 1, preserver = 0.1, speed = 0.05, dapperness = 1, health = 1, saresistance = 0.1, nightvision = 1   }, -- 彩虹宝石/Iridescent Gem
    blueamulet = { kc = 30, firedreduction = 0.25, fastbuilder = 1 },            -- 寒冰护符/Chilled Amulet
    
    raincoat = { waterproof = 0.5 },  -- 雨衣/Rain Coat
    walrushat = { kw = 30, dapperness = 1 },  -- 贝雷帽/Tam o' Shanter
    yellowstaff = { kw = 60, dapperness = 1, freeze_res = 1 },  -- 唤星者魔杖/Star Caller's Staff
    opalstaff = { kc = 60, dapperness = 1, firedreduction = 0.25 },  -- 唤月者魔杖/Moon Caller's Staff

    molehat = { light = 1, nightvision = 1 },  -- 鼹鼠帽/Moggles
    
    -- pig_token = { devourer_pig_friend = true },
    
    armorslurper = { hunger_rate = 0.2 },-- 饥饿腰带/Belt of Hunger

    beargerfur_sack = { preserver = 0.5 },  -- 极地熊獾桶/Polar Bearger Bin
    -- gears = { preserver = 0.01, max = 20},-- 齿轮/Gears
    -- saltrock = { preserver = 0.01, max = 20 },-- 盐晶/Salt Crystals
    
    orangestaff = { speed = 0.15 },  -- 懒人魔杖/The Lazy Explorer
    
    slurtlehat = { defense = 0.05, snail = 1 },  -- 背壳头盔/Shelmet
    armorsnurtleshell = { defense = 0.05, snail = 1 },  -- 蜗壳护甲/Snurtle Shell Armor
    armorskeleton = { defense = 0.05, resistance = true, shadow = 1, overlord = 1 },  -- 骨头盔甲/Bone Armor
    skeletonhat = { defense = 0.05, shadowdominance = true, shadow = 1, overlord = 1 },    -- 骨头头盔/Bone Helm
    lunarplanthat = { defense = 0.05, planardefense = 2.5, lunarplant = 1, overlord = 1 },  -- 亮茄头盔/Brightshade Helm
    armor_lunarplant = { defense = 0.05, planardefense = 2.5, lunarplant = 1, overlord = 1 },-- 亮茄盔甲/Brightshade Armor
    armormarble = { defense = 0.05, heavyarmor = true }, -- 大理石甲/Marble Suit
    dreadstonehat = { defense = 0.05, planardefense = 2.5, dreadstone = 1, overlord = 1 },  -- 绝望石头盔/Dreadstone Helm
    armordreadstone = { defense = 0.05, planardefense = 2.5, dreadstone = 1, overlord = 1 },-- 绝望石盔甲/Dreadstone Armor
    armor_sanity = { defense = 0.05, shadow = 1 },-- 暗夜甲/Night Armor
    armorruins = { defense = 0.05, dapperness = 1, ruins = 1, overlord = 1 },     -- 铥矿甲/Thulecite Suit
    ruinshat = { defense = 0.05, forcefield = true, ruins = 1, overlord = 1 },       -- 铥矿皇冠/Thulecite Crown
    voidclothhat = { defense = 0.05, planardefense = 2.5, miasmaimmune = 1, overlord = 1 },   -- 虚空风帽/Void Cowl
    armor_voidcloth = { defense = 0.05, planardefense = 2.5, miasmaimmune = 1, overlord = 1 },-- 虚空长袍/Void Robe
    hivehat = { defense = 0.05, dapperness = 1, saresistance = 0.1,devourer_bee = true, insect = true }, -- 蜂王冠/Bee Queen Crown
    wagpunkhat = { defense = 0.05, externaldamage = 0.05, warbis = 1 }, -- W.A.R.B.I.S.头戴齿轮/W.A.R.B.I.S. Head Gear
    armorwagpunk = { defense = 0.05, speed = 0.05, warbis = 1 }, -- W.A.R.B.I.S.盔甲/W.A.R.B.I.S. Armor
    shieldofterror = { defense = 0.05, hunger_rate = 0.1, terraria = 1 }, -- 恐怖盾牌/Shield of Terror
    eyemaskhat = { defense = 0.05, hunger_rate = 0.1, terraria = 1 }, -- 眼面具/Eye Mask
    cookiecutterhat = { defense = 0.05, basereflect = 5, aoereflect = 1 }, -- 饼干切割机帽子/Cookie Cutter Cap
    scraphat = { defense = 0.05, junk = true, preserver = 0.1 }, -- 拾荒尖帽/Scrappy Chapauldron

    
    staff_tornado = { externaldamage = 0.05, damage = 1 }, -- 天气风向标/Weather Pain
    featherfan = { kc = 30, saresistance = 0.1, level = 1, season = 1 },            -- 羽毛扇/Luxury Fan
    armordragonfly = { defense = 0.05, kw = 30, saresistance = 0.1, level = 1, freeze_res = 1, season = 1 }, -- 鳞甲/Scalemail
    beargervest = { kw = 30, hunger_rate = 0.1, saresistance = 0.1, level = 1, season = 1 }, -- 熊皮背心/Hibearnation Vest
    eyebrellahat = { waterproof = 0.5, insulated = true, kc = 30, saresistance = 0.1, level = 1, firedreduction = 0.25, season = 1 }, -- 眼球伞/Eyebrella


    gelblob_bottle = { preserver = 0.1 },                  -- 恶液罐/Icker Jar
    gelblob_storage_kit = { preserver = 0.2 },                  -- 恶液储存箱套件/Icker Preserve Kit
    bootleg = { walkice = true },                                       -- 出逃腿靴/Bootleg Getaway



    ruins_bat = { damage = 1, stronggrip = 1 },    -- 铥矿棒/Thulecite Club
    tentaclespike = { damage = 1, stronggrip = 1 },  -- 触手尖刺/Tentacle Spike
    hambat = { damage = 1, stronggrip = 1 },  -- 火腿棒/Ham Bat
    glasscutter = { damage = 1 },  -- 玻璃刀/Glass Cutter
    multitool_axe_pickaxe = { axe_work = 0.1,pickaxe_work = 0.1 },  --多用斧镐/Pick/Axe
    moonglassaxe = { axe_work = 0.2 },  --月光玻璃斧/Moon Glass Axe
    shadow_battleaxe = { axe_work = 0.15, bloodsucking = 0.02 },  --暗影槌/Shadow Maul
    thurible = { predamage = 0.005, shadowlevel = 1, shadow = 1 },  --暗影香炉/Shadow Thurible
    voidcloth_scythe = { spdamage = 1, shadowlevel = 1, scythe = true },  --暗影收割者/Shadow Reaper

    pickaxe_lunarplant = { pickaxe_work = 0.1, hammerwork = 0.1  },  -- 亮茄粉碎者/Brightshade Smasher
    -- shovel_lunarplant = { spdamage = 1  },  -- 亮茄锄铲/Brightshade Shoevel
    sword_lunarplant = { spdamage = 1 },  -- 亮茄剑/Brightshade Sword
    staff_lunarplant = { spdamage = 1 },  -- 亮茄魔杖/Brightshade Staff
    houndstooth_blowpipe = { damage = 1, spdamage = 1 },              -- 嚎弹炮/Howlitzer


    nightsword = { damage = 1, shadowlevel = 1, shadow = 1, stronggrip = 1  }, -- 暗夜剑/Dark Sword
    rabbitkingspear = { manrabbitscarer = true, predamage = 0.005  }, -- 兔王棍/Rabbit King Cudgel
    trident = { externaldamage = 0.05, predamage = 0.005, treadwater = 1 }, -- 刺耳三叉戟/Strident Trident
    batbat = { bloodsucking = 0.01, stronggrip = 1 }, -- 蝙蝠棒/Bat Bat
    nightstick = { electricattack = true, light = 1, stronggrip = 1, nightvision = 1 }, -- 晨星锤/Morning Star
    
    armor_carrotlure = { hidesmeats = true },         -- 胡萝卜外套/Coat of Carrots
    deserthat = { goggles = true },          -- 沙漠护目镜/Desert Goggles
    moonstorm_goggleshat = { goggles = true, wagstaff_detector = true }, -- 星象护目镜/Astroggles
    yellowamulet = { speed = 0.1, light = 1, nightvision = 1, fastbuilder = 1 }, -- 魔光护符/Magiluminescence
    chestupgrade_stacksize = { stacksize = true }, -- 弹性空间制造器/Elastispacer
    voidcloth_umbrella = { acidrainimmune = true }, -- 暗影伞/Umbralla
    amulet = { health = 1, rebirth = true, fastbuilder = 1 }, -- 重生护符/Life Giving Amulet
    orangeamulet = { dapperness = 1, fastbuilder = 1 }, -- 懒人护符/The Lazy Forager
    greenamulet = { ingredientmod = 0.05, max = 10, fastbuilder = 1 }, -- 建造护符/Construction Amulet
    purpleamulet = { zerosanity = true, shadowlevel = 1, shadow = 1, fastbuilder = 1 }, -- 梦魇护符/Nightmare Amulet
    scrap_monoclehat = { extraview = 5, max = 3 }, -- 视界扩展器/Horizon Expandinator
    spiderhat = { creep = true, spiderdisguise = true }, -- 蜘蛛帽/Spiderhat
    icestaff = { firedreduction = 0.25 }, -- 冰魔杖/Ice Staff
    firestaff = { freeze_res = 1 }, -- 火魔杖/Fire Staff
    rabbithat = { rabbitdisguise = true }, -- 洞穴花环/Warren Wreath
    lavae_egg = { freeze_res = 1 }, -- 岩浆虫卵/Lavae Egg
    -- lavae_egg_cracked = { freeze_res = 1 }, -- 正在孵化的岩浆虫卵/Lavae Egg
    malbatross_feathered_weave = { treadwater = 1 }, -- 羽毛帆布/Feathery Canvas
    shadowheart = { voidwalk = 1 }, -- 暗影心房/Shadow Atrium
    shadowheart_infused = { voidwalk = 1 }, -- 附身暗影心房/Possessed Shadow Atrium
    panflute = { sleep_res = 5 }, -- 排箫/Pan Flute
    atrium_key = { voidwalk = 1, not_remove = true }, -- 远古钥匙/Ancient Key
    antlionhat = { walksinkhole = true }, -- 刮地皮头盔/Turf-Raiser Helm
    wagdrone_rolling = { axe_work = 0.2, pickaxe_work = 0.2 },   -- 螨地爬/Terramite
    
    alterguardianhat = { dapperness = 1, gestaltprotection = true, light = 1, gestaltattack = true, saresistance = 0.1 }, -- 启迪之冠/Enlightened Crown
    lunar_seed = { lunar = 1, max = 5 },     -- 天体珠宝/Celestial Jewel

    
    monkey_smallhat = { master_crewman = true },     -- 海盗头巾/Pirate's Bandana
    monkey_mediumhat = { boat_health_buffer = true },     -- 船长的三角帽/Captain's Tricorn
    onemanband = { tend = true },     -- 独奏乐器/One-man Band
    

    -- 沃拓克斯专属（小恶魔）
    wortox_nabbag = { damage = 1, role = "wortox" },  -- 强抢袋/Knabsack
    -- wortox_souljar = { souljar = true, role = "wortox" }, -- 灵魂罐/Soul Jar

    -- 薇格弗德专属（女武神）
    spear_wathgrithr = { damage = 1, role = "wathgrithr" },  -- 战斗长矛/Battle Spear
    wathgrithr_shield = { damage = 1, role = "wathgrithr" },  -- 战斗圆盾/Battle Rönd
    wathgrithr_improvedhat = { defense = 0.05, role = "wathgrithr"  },  -- 统帅头盔/Commander's Helm
    spear_wathgrithr_lightning = { damage = 1, role = "wathgrithr" },  -- 奔雷矛/Elding Spear
    spear_wathgrithr_lightning_charged = { spdamage = 2, role = "wathgrithr" },  -- 充能奔雷矛/Elding Spear Charged

    -- 沃尔夫冈专属（大力士）
    dumbbell_gem = { mightiness = 0.2, role = "wolfgang"  }, -- 宝石哑铃/Gembell
    dumbbell_heat = { kc = 5,kw = 5, mightiness = 0.1, role = "wolfgang"  }, -- 热铃/Thermbell
    dumbbell_redgem = { kw = 10, mightiness = 0.1, role = "wolfgang"  }, -- 火铃/Firebell
    dumbbell_bluegem = { kc = 10, mightiness = 0.1, role = "wolfgang"  }, -- 冰铃/Icebell

    -- 伍迪专属
    lucy = { axe_work = 0.2, damage = 1,not_remove = true, role = "woodie"  },  --露西斧/Lucy the Axe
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
    wx78module_taser = { insulated = true, basereflect = 5,  role = "wx78"  }, -- 电气化电路/Electrification Circuit
    wx78module_cold = { kw = 30, role = "wx78"  }, -- 制冷电路/Refrigerant Circuit
    wx78module_heat = { kc = 30, role = "wx78"  }, -- 热能电路/Thermal Circuit
    wx78module_movespeed2 = { speed = 0.1, role = "wx78"  }, -- 超级加速电路/Super-Acceleration Circuit
    wx78module_movespeed = { speed = 0.05, role = "wx78"  }, -- 加速电路/Acceleration Circuit

    -- 沃特专属（小鱼妹）
    -- mermhat = { mermdisguise = true },-- 聪明的伪装/Clever Disguise

    -- 沃姆伍德专属（植物人）
    armor_bramble = { defense = 0.05, bramble_resistant = true, basereflect = 5, aoereflect = 1, role = "wormwood"  }, -- 荆棘外壳/Bramble Husk
    armor_lunarplant_husk = { defense = 0.05, planardefense = 5, basereflect = 5, planarreflect = 5, specialreflect = 0.01, role = "wormwood"  }, -- 荆棘茄甲/Brambleshade Armor

    -- 薇洛
    lighter = { freeze_res = 1, light = 1, role = "willow" },  -- 薇洛的打火机/Willow's Lighter

    -- 沃利
    -- spicepack = { preserver = 0.1 }  -- 厨师袋/Chef Pouch
    portableblender_item = { food_add = 0.1, role = "warly"  },  -- 便携研磨器/Portable Grinding Mill
    portablespicer_item = { food_add = 0.1, role = "warly"  },  -- 便携香料站/Portable Seasoning Station
    portablecookpot_item = { food_add = 0.1, role = "warly"  },  -- 便携烹饪锅/Portable Crock Pot

    -- 麦斯威尔
    waxwelljournal = { damage = 1, spdamage = 1, shadowlevel = 1, role = "waxwell"  },  --暗影秘典/Codex Umbra

    
    hermit_pearl = { light = 1, saresistance = 0.1, dapperness = 1, waterproof = 0.5, kw = 30, kc = 30, speed = 0.05, health = 1, treadwater = 1, not_remove = true }, -- 珍珠的珍珠/Pearl's Pearl


    -- goose_feather = { level = 1, kc = 10 }, -- 麋鹿鹅羽毛/Down Feather
    -- dragon_scales = { level = 1, kw = 10 }, -- 鳞片/Scales
    -- bearger_fur = { level = 1, kw = 10 }, -- 熊皮/Thick Fur
    -- deerclops_eyeball = { level = 1, kc = 10 }, -- 独眼巨鹿眼球/Deerclops Eyeball
    minotaurhorn = { beefalo = true, saresistance = 0.1, level = 1 }, -- 守护者之角/Guardian's Horn

    -- deerclopseyeball_sentryward_kit = { kc = 60, preserver = 0.1 },  -- 冰眼结晶器套装/Ice Crystaleyezer Kit

    trunkvest_winter = { kw = 30 },         -- 松软背心/Puffy Vest
    beefalohat = { kw = 30 },               -- 牛角帽/Beefalo Hat
    icehat = { kc = 30 },                   -- 冰帽/Ice Cube

    pig_coin = { fightpig = true },         -- 猪鼻铸币/Pig Coin

    
    sweatervest = { houndfriend = true },  -- 犬牙背心/Dapper Vest


    -- 勋章兼容
    sanityrock_mace = { chaos_damage = 1, mod = "medal" }, -- 方尖锏
    armor_medal_obsidian = { chaos_defense = 1, mod = "medal" }, -- 红晶甲
    armor_blue_crystal = { chaos_defense = 1, mod = "medal" }, -- 蓝晶甲
    immortal_gem = { chaos_bonus = 1,max = 5, mod = "medal"},-- 不朽宝石

    -- SPECIAL_EVENTS =
    -- {
    --     NONE = "none",
    --     HALLOWED_NIGHTS = "hallowed_nights",
    --     WINTERS_FEAST = "winters_feast",
    --     CARNIVAL = "crow_carnival",
    --     YOTG = "year_of_the_gobbler",
    --     YOTV = "year_of_the_varg",
    --     YOTP = "year_of_the_pig",
    --     YOTC = "year_of_the_carrat",
    --     YOTB = "year_of_the_beefalo",
    --     YOT_CATCOON = "year_of_the_catcoon",
    --     YOTR = "year_of_the_bunnyman",
    --     YOTD = "year_of_the_dragonfly",
    --     YOTS = "year_of_the_snake",
    -- }

    -- 万圣节活动物品
    halloweenpotion_bravery_large = { bravery_buff = true, event = "HALLOWED_NIGHTS" },  -- 终止恐惧的药液/Brew of Phobic Abrogation

    -- 鸦年华活动物品
    -- carnival_vest_a = { kw = 10 },  -- 叽叽喳喳围巾/Chirpy Scarf
    carnival_vest_b = { kc = 30, event = "CARNIVAL" },  -- 叽叽喳喳斗篷/Chirpy Cloak
    carnival_vest_c = { kc = 30, event = "CARNIVAL" },  -- 叽叽喳喳小披肩/Chirpy Capelet
}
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
    voltgoatjelly = { hunger = 1.3, sanity = 0.7, externaldamage = 0.01 }, -- 伏特羊肉冻/Volt Goat Chaud-Froid
    dragonchilisalad = { hunger = 1.0, sanity = 0.7, kw = 10 }, -- 辣龙椒沙拉/Hot Dragon Chili Salad
    gazpacho = { hunger = 1.0, sanity = 0.7, kc = 10 }, -- 芦笋冷汤/Asparagazpacho
    glowberrymousse = { hunger = 1.3, sanity = 0.7, light = 0.3 }, -- 发光浆果慕斯/Glow Berry Mousse
    moqueca = { hunger = 2.7, hp = 2.0, sanity = 1.5 }, -- 海鲜杂烩/Moqueca
    bonesoup = { hunger = 3.3, hp = 1.3 }, -- 骨头汤/Bone Bouillon
    monstertartare = { hunger = 1.9 }, -- 怪物鞑靼/Monster Tartare
    potatosouffle = { hunger = 1.3, hp = 1.0, sanity = 0.9 }, -- 蓬松土豆蛋奶酥/Puffed Potato Soufflé
    freshfruitcrepes = { hunger = 3.3, hp = 2.0, sanity = 0.9 }, -- 鲜果可丽饼/Fresh Fruit Crepes
    nightmarepie = { sanity = 1.0, hp = 1.0 }, -- 恐怖国王饼/Grim Galette

    -- 特殊食物,固定加成
    powcake = { hunger = 0.2 },  -- 芝士蛋糕/Powdercake
    beefalofeed = { hunger = 0.2 },  -- 蒸树枝/Steamed Twigs
    beefalotreat = { hunger = 0.2 },  -- 皮弗娄牛零食/Beefalo Treats
    sweettea = { sanity = 0.5 },  -- 舒缓茶/Soothing Tea
    wetgoop = { hunger = 0.2 },  -- 潮湿黏糊/Wet Goop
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

config.suits = {
    season = 4,
    lunarplant = 2,
    dreadstone = 2,
    miasmaimmune = 2,
    overlord = 10,
    monkey_token = 5,
    terraria = 2,
    season_fish = 4,
    shadow = 6,
    stronggrip = 6,
    snail = 2,
    warbis = 2,
    nightvision = 4,
    fastbuilder = 6,
    yellowstaff = 2,
    opalstaff = 2,
    greenstaff = 2,
    lunar_weapon = 5,
    shadow_weapon = 5,

    area_attack = 4, -- 海洋之力（范围伤害）
}
config.hand_suits = {
    yellowstaff = 2,
    opalstaff = 2,
}
config.mod_check = {
    medal = "",    -- 能力勋章
}
--AOE伤害不造成伤害清单
config.AreaAttack_EXCLUDE_TAGS_PVP={
	"INLIMBO",--在容器里的
	"notarget",--无法选中目标的
	"noattack",--无法攻击的
	"flight",--飞行中的
	"invisible",--看不见的
	"playerghost",--玩家变成的鬼
	"abigail",--阿比盖尔
	"glommer",--格罗姆
	"companion",--同伴
    "FX",       -- 特效
    "DECOR", --装饰物
    -- "NOCLICK", --无法点击的
    -- "notarget", --无法选中目标的
    "decoy", -- 诱饵（譬如小恶魔的分身）
}
config.AreaAttack_EXCLUDE_TAGS=shallowcopy(config.AreaAttack_EXCLUDE_TAGS_PVP)

table.insert(config.AreaAttack_EXCLUDE_TAGS, "player")
-- table.insert(config.AreaAttack_EXCLUDE_TAGS, "wall")

config.special_bank_hats = {
    "batnosehat", -- 牛奶帽
    "voidclothhat", -- 虚空风帽
    "inspectacleshat", -- 检查专用镜
    "lunarplanthat", -- 亮茄头盔
    "wagpunkhat", -- W.A.R.B.I.S.头戴齿轮
    
    "rabbithat", -- 洞穴花环
    "shadow_thrall_parasitehat", -- 虚空面具
}
config.special_init_devour_items = {
    torch = true,
    grass_umbrella = true,minifan = true,axe = true,pickaxe = true,
    strawhat = true,flowerhat = true,earmuffshat = true,
    armorgrass = true,
}

config.tip_devour_items = {
    log = true,
}

config.hand_spellbook_effect = {
    axe = true,
    pickaxe = true,
    hammer = true,
    shovel = true,
    pitchfork = true,
    farm_hoe = true,
    bugnet = true,
    brush = true,
    oar = true,
    trident = true,          -- 刺耳三叉戟的炸鱼功能（炸鱼+照料20码的农田，虽然照料感觉没屁用）
    wateringcan = true,
    fishingrod = function(stats)
        -- 吞噬者钓竿：吞过淡水钓竿 / 海钓竿 / 玻璃钓竿任意一种即解锁（海钓能力仍需要单独吞海钓竿）
        return stats and (stats.fishingrod or stats.oceanfishingrod)
    end,
    scythe = true,
    orangestaff = true,          -- 手部专用的传送魔杖的传送方法
    
    yellowstaff = function(stats)--清除工具信息
        return stats and stats.yellowstaff and stats.yellowstaff >= 2
    end,        -- 唤星，需要吞噬魔杖本身+矮星
    opalstaff = function(stats)--清除工具信息
        return stats and stats.opalstaff and stats.opalstaff >= 2
    end,          -- 唤月，需要吞噬魔杖本身+极光
    greenstaff = function(stats)--清除工具信息
        return stats and stats.greenstaff and stats.greenstaff >= 2
    end,          -- 拆解，需要吞噬拆解魔杖+建造护符，并且有使用时间限制，就是为了避免超模（虽然这样也挺超模。。。）

    mult_four = function(stats)--清除工具信息
        return stats and stats.mult_four and stats.axe and stats.pickaxe and stats.hammer and stats.shovel
    end,  -- 四合一
}

config.hand_devour_items = {
    -- "torch", -- 火把
    -- "grass_umbrella", -- 花伞
    -- "minifan", -- 旋转的风扇
    torch = { freeze_res = 1 },
    grass_umbrella = { waterproof = 0.05, kc = 10 },minifan = { kc = 5 },

    -- 工具
    -- "axe", -- 斧头
    axe = { axe = true },
    -- "goldenaxe", -- 黄金斧头
    goldenaxe = { axe = true, axe_work = 0.05, durability = 25 },
    -- "moonglassaxe", -- 月光玻璃斧
    moonglassaxe = { axe = true, axe_work = 0.1, durability = 50 },  --月光玻璃斧/Moon Glass Axe
    -- "lucy", -- 露西斧
    lucy = { axe = true, axe_work = 0.2, damage = 1, not_remove = true, role = "woodie", durability = 100, not_remove = true  },  --露西斧/Lucy the Axe
    -- "pickaxe", -- 鹤嘴锄
    pickaxe = { pickaxe = true },
    -- "goldenpickaxe", -- 黄金鹤嘴锄
    goldenpickaxe = { pickaxe = true, pickaxe_work = 0.1, durability = 25 },
    -- "multitool_axe_pickaxe", -- 多用斧镐
    multitool_axe_pickaxe = { pickaxe = true, axe = true, axe_work = 0.1, pickaxe_work = 0.2, durability = 50, damage = 1, tough_work = true, mult_four = true },  --多用斧镐/Pick/Axe
    -- "hammer", -- 锤子
    hammer = { hammer = true },
    -- "shovel", -- 铲子
    shovel = { shovel = true },
    -- "goldenshovel", -- 黄金铲子
    goldenshovel = { shovel = true, durability = 25 },
    -- "pitchfork", -- 干草叉
    pitchfork = { pitchfork = true },
    -- "goldenpitchfork", -- 黄金干草叉
    goldenpitchfork = { pitchfork = true, durability = 25 },
    -- "farm_hoe", -- 园艺锄
    farm_hoe = { farm_hoe = true },
    -- "golden_farm_hoe", -- 黄金园艺锄
    golden_farm_hoe = { farm_hoe = true, durability = 25 },
    -- "bugnet", -- 捕虫网
    bugnet = { bugnet = true },
    -- "thulecitebugnet", -- 铥矿捕虫网
    thulecitebugnet = { bugnet = true, durability = 50 },
    -- "wortox_nabbag", -- 强抢袋
    wortox_nabbag = { bugnet = true, durability = 50 },
    -- "brush", -- 刷子
    brush = { brush = true },
    -- "oar", -- 桨
    oar = { oar = true },
    -- "oar_driftwood", -- 浮木桨
    oar_driftwood = { oar = true, durability = 25, oar_work = 0.1 },
    -- "yotd_oar", -- 利爪船桨
    yotd_oar = { oar = true, durability = 25, oar_work = 0.2 },
    -- "oar_monkey", -- 战桨
    oar_monkey = { oar = true, durability = 25, oar_work = 0.2 },
    -- "malbatross_beak", -- 邪天翁喙
    malbatross_beak = { oar = true, durability = 50, oar_work = 0.5 },
    -- "wateringcan", -- 浇水壶
    wateringcan = { wateringcan = true },
    -- "premiumwateringcan", -- 鸟嘴壶
    premiumwateringcan = { wateringcan = true, durability = 50  },
    -- "fishingrod", -- 淡水钓竿
    fishingrod = { fishingrod = true },
    -- "oceanfishingrod", -- 海钓竿
    oceanfishingrod = { oceanfishingrod = true },
    -- oceanfishingrod = { },
    -- "reskin_tool", -- 清洁扫把
    reskin_tool = { },
    
    -- "wurt_swampitem_lunar", -- 光芒投泥带
    wurt_swampitem_lunar = {},
    -- "wurt_swampitem_shadow", -- 绝望投泥带
    wurt_swampitem_shadow = {},

    
    -- "sword_lunarplant", -- 亮茄剑
    sword_lunarplant = { damage = 3, spdamage = 3, lunar_weapon = 1, damagetype_shadow = 0.01 },
    -- "bomb_lunarplant", -- 亮茄炸弹
    bomb_lunarplant = { spdamage = 5, lunar_weapon = 1, damagetype_shadow = 0.01 },
    -- "pickaxe_lunarplant", -- 亮茄粉碎者
    pickaxe_lunarplant = { hammer = true, pickaxe = true, durability = 50, pickaxe_work = 0.2, spdamage = 1, tough_work = true, lunar_weapon = 1, damagetype_shadow = 0.01 },
    -- "shovel_lunarplant", -- 亮茄锄铲
    shovel_lunarplant = { shovel = true, durability = 100, spdamage = 1, lunar_weapon = 1, damagetype_shadow = 0.01 },
    -- "staff_lunarplant", -- 亮茄魔杖
    staff_lunarplant = { spdamage = 1, attack_range = 0.5, lunar_weapon = 1, damagetype_shadow = 0.01 },

    

    -- "nightsword", -- 暗夜剑
    nightsword = { damage = 1, shadowlevel = 1 }, -- 暗夜剑/Dark Sword
    -- "voidcloth_umbrella", -- 暗影伞
    voidcloth_umbrella = { acidrainimmune = true, shadowlevel = 1, waterproof = 0.1, kc = 20, shadow_weapon = 1, damagetype_lunar = 0.01 }, -- 暗影伞/Umbralla
    -- "voidcloth_scythe", -- 暗影收割者
    voidcloth_scythe = { damage = 1, spdamage = 1, shadowlevel = 1, scythe = true, shadow_weapon = 1, damagetype_lunar = 0.01 },  --暗影收割者/Shadow Reaper
    -- "shadow_battleaxe", -- 暗影槌
    shadow_battleaxe = { axe = true, axe_work = 0.2, shadowlevel = 1, bloodsucking = 0.02, spdamage = 1, damage = 1, durability = 50, tough_work = true, shadow_weapon = 1, damagetype_lunar = 0.01 },
    -- "thurible", -- 暗影香炉
    thurible = { predamage = 0.005, shadowlevel = 1, shadow_weapon = 1, damagetype_lunar = 0.01, light = 1 },  --暗影香炉/Shadow Thurible
    -- "voidcloth_boomerang", -- 阴郁回旋镖
    voidcloth_boomerang = { attack_range = 0.5, shadowlevel = 1, shadow_weapon = 1, spdamage = 2, damage = 2, damagetype_lunar = 0.01 },

    
    -- "telestaff", -- 传送魔杖
    telestaff = { telestaff = true },   -- 传送魔杖/Telestaff：解锁传送功能（消耗见 devourer_tunings）
    -- "greenstaff", -- 拆解魔杖
    greenstaff = { greenstaff = 1 },    -- 拆解魔杖/Green Staff
    greenamulet = { greenstaff = 1 },   -- 建造护符/Green Amulet

    -- "icestaff", -- 冰魔杖
    icestaff = { kc = 10, firedreduction = 0.25 },
    -- "firestaff", -- 火魔杖
    firestaff = { freeze_res = 2, kw = 10 },

    -- "king_cane", -- 国王魔杖/King's Staff
    king_cane = { staffboost = 1, externaldamage = 0.05, damage = 2, spdamage = 2 }, -- 魔杖强化（消耗/冷却减半）+ 攻击倍率5% + 攻击力2 + 位面2
    -- "queen_torch", -- 女王火炬/Queen's Torch
    queen_torch = { queen_torch = true, lightmult = 1, externaldamage = 0.05, damage = 2, spdamage = 2 }, -- 暗影退避 + 发光范围翻倍 + 攻击倍率5% + 攻击力2 + 位面2

    -- "yellowstaff", -- 唤星者魔杖
    yellowstaff = { kw = 30, freeze_res = 2, starandmoon = 1, yellowstaff = 1, light = 0.5 },
    stafflight = { kw = 30, dapperness = 1, controlled_burner = true, starandmoon = 1, yellowstaff = 1, light = 0.5 }, -- 矮星
    -- "opalstaff", -- 唤月者魔杖
    opalstaff = { kc = 30, firedreduction = 0.25, starandmoon = 1, opalstaff = 1, light = 0.5 },
    staffcoldlight = { kc = 30, dapperness = 1, freeze = 1, starandmoon = 1, opalstaff = 1, light = 0.5 }, -- 极光

    -- "orangestaff", -- 懒人魔杖
    orangestaff = { speed = 0.15, orangestaff = true },  -- 懒人魔杖/The Lazy Explorer

    -- "gnarwail_horn", -- 一角鲸的角
    gnarwail_horn = {},
    -- "whip", -- 三尾猫鞭
    whip = { damage = 1 },
    -- "winona_telebrella", -- 传送伞
    winona_telebrella = {},
    -- "bernie_inactive", -- 伯尼
    bernie_inactive = { kw = 10, dapperness = 0.5 },
    -- "rabbitkingspear", -- 兔王棍
    rabbitkingspear = { manrabbitscarer = true, predamage = 0.005  }, -- 兔王棍/Rabbit King Cudgel
    -- "bullkelp_root", -- 公牛海带茎
    bullkelp_root = {},
    -- "bootleg", -- 出逃腿靴
    bootleg = { walkice = true },                                       -- 出逃腿靴/Bootleg Getaway
    -- "trident", -- 刺耳三叉戟
    trident = { externaldamage = 0.05, predamage = 0.005, trident = true }, -- 刺耳三叉戟/Strident Trident
    -- "merm_tool_upgraded", -- 不那么劣质的工具
    merm_tool_upgraded = {},
    -- "merm_tool", -- 劣质工具
    merm_tool = {},

    -- "slingshot", -- 可靠的弹弓
    slingshot = { attack_range = 0.5, role = "walter" },  -- 可靠的弹弓/Trusty Slingshot

    trinket_1 = { damage = 0.5, role = "walter" }, -- 熔化的弹珠（沃尔特可以当子弹,这里特意加上）
    -- slingshotammo_rock = { damage = 0.1, role = "walter" }, -- 鹅卵石
    -- slingshotammo_gold = { damage = 0.2, role = "walter" }, -- 黄金弹药
    -- slingshotammo_marble = { damage = 0.2, role = "walter" }, -- 大理石弹
    -- slingshotammo_poop = { damage = 0.2, role = "walter" }, -- 便便弹
    -- slingshotammo_freeze = { damage = 0.2, role = "walter" }, -- 冰冻弹药
    -- slingshotammo_slow = { slowdown = 0.1, role = "walter" }, -- 减速弹药
    -- slingshotammo_thulecite = { shadowtentacle = 0.1, role = "walter" }, -- 诅咒弹药
    -- slingshotammo_thulecite = { damage = 0.4, role = "walter" }, -- 蜂刺弹
    -- slingshotammo_moonglass = { damage = 0.5, role = "walter" }, -- 月亮弹
    -- slingshotammo_honey = { slowdown = 0.15, role = "walter" }, -- 黏黏弹
    -- slingshotammo_scrapfeather = { damage = 0.5, role = "walter" }, -- 电击废料弹
    -- slingshotammo_gunpowder = { damage = 0.5, role = "walter" }, -- 轰轰弹
    -- slingshotammo_dreadstone = { damage = 0.5, spdamage = 0.2, lunnar_attack = 0.01, role = "walter" }, -- 绝望小石
    -- slingshotammo_horrorfuel = { damage = 0.5, spdamage = 0.2, lunnar_attack = 0.01, role = "walter" }, -- 纯粹恐惧弹药
    -- slingshotammo_gelblob = { slowdown = 0.2, role = "walter" }, -- 恶液弹
    -- slingshotammo_lunarplanthusk = { damage = 0.5, spdamage = 0.2, shadow_attack = 0.01, role = "walter" }, -- 亮茄外壳弹药
    -- slingshotammo_purebrilliance = { damage = 0.5, spdamage = 0.2, shadow_attack = 0.01, role = "walter" }, -- 纯粹辉煌弹药

    slingshotmodkit = { damage = 0.5, role = "walter" }, -- 弹弓野外作业包
    -- slingshot_band_pigskin = { attack_speed = 0.1, role = "walter" }, -- 猪皮弹弓皮筋
    -- slingshot_band_tentacle = { attack_speed = 0.1, role = "walter" }, -- 甩尾弹弓皮筋
    -- slingshot_band_mimic = { attack_range = 0.1, role = "walter" }, -- 附身弹弓皮筋
    -- slingshot_frame_bone = { damage = 0.2, role = "walter" }, -- 骨制弹弓框
    -- slingshot_frame_gems = { damage = 0.5, role = "walter" }, -- 铥矿弹弓框
    -- slingshot_frame_wagpunk_0 = { damage = 0.2, role = "walter" }, -- 废料弹弓框
    -- slingshot_frame_wagpunk = { damage = 0.5, role = "walter" }, -- 加量废料弹弓框
    -- slingshot_handle_silk = { attack_speed = 0.2, role = "walter" }, -- 弹弓手柄缠带
    -- slingshot_handle_sticky = { attack_speed = 0.1, role = "walter" }, -- 粘性弹弓手柄
    -- slingshot_handle_jelly = { attack_speed = 0.3, damage = 0.5, role = "walter" }, -- 蜂王浆弹弓手柄
    -- slingshot_handle_voidcloth = { attack_speed = 0.2, spdamage = 0.5, role = "walter" }, -- 虚空弹弓手柄


    -- 吹箭
    -- "blowdart_pipe", -- 吹箭
    blowdart_pipe = { damage = 2 },
    -- "blowdart_fire", -- 火焰吹箭
    blowdart_fire = { damage = 2 },
    -- "blowdart_sleep", -- 催眠吹箭
    blowdart_sleep = { damage = 2 },
    -- "blowdart_yellow", -- 雷电吹箭
    blowdart_yellow = { damage = 2 },

    -- 沃尔夫冈哑铃
    -- "dumbbell", -- 哑铃
    dumbbell = { mightiness = 0.05, damage = 1, role = "wolfgang" },
    -- "dumbbell_golden", -- 黄金哑铃
    dumbbell_golden = { mightiness = 0.1, damage = 1, role = "wolfgang" },
    -- "dumbbell_marble", -- 大理石哑铃
    dumbbell_marble = { mightiness = 0.1, damage = 1, role = "wolfgang" },
    -- "dumbbell_redgem", -- 火铃
    -- "dumbbell_heat", -- 热铃
    -- "dumbbell_bluegem", -- 冰铃
    -- "dumbbell_gem", -- 宝石哑铃
    dumbbell_gem = { mightiness = 0.2, damage = 1, role = "wolfgang"  }, -- 宝石哑铃/Gembell
    dumbbell_heat = { kc = 5,kw = 5, damage = 1, mightiness = 0.1, role = "wolfgang"  }, -- 热铃/Thermbell
    dumbbell_redgem = { kw = 10, damage = 1, mightiness = 0.1, role = "wolfgang"  }, -- 火铃/Firebell
    dumbbell_bluegem = { kc = 10, damage = 1, mightiness = 0.1, role = "wolfgang"  }, -- 冰铃/Icebell
    
    -- "houndstooth_blowpipe", -- 嚎弹炮
    houndstooth_blowpipe = { attack_range = 0.5, damage = 3, spdamage = 3 },
    -- "boomerang", -- 回旋镖
    boomerang = { damage = 1 },
    -- "staff_tornado", -- 天气风向标
    staff_tornado = { externaldamage = 0.05, damage = 1 }, -- 天气风向标/Weather Pain
    -- "spear_wathgrithr", -- 战斗长矛
    -- "wathgrithr_shield", -- 战斗圆盾
    -- "spear_wathgrithr_lightning", -- 奔雷矛
    -- "spear_wathgrithr_lightning_charged", -- 充能奔雷矛
    spear_wathgrithr = { damage = 1, role = "wathgrithr" },  -- 战斗长矛/Battle Spear
    wathgrithr_shield = { damage = 1, role = "wathgrithr" },  -- 战斗圆盾/Battle Rönd
    spear_wathgrithr_lightning = { damage = 1, electricattack = true, role = "wathgrithr" },  -- 奔雷矛/Elding Spear
    spear_wathgrithr_lightning_charged = { damage = 1, spdamage = 2, electricattack = true, role = "wathgrithr" },  -- 充能奔雷矛/Elding Spear Charged
    -- "gestalt_cage", -- 幻灵捕获机
    gestalt_cage = {},
    -- "shieldofterror", -- 恐怖盾牌
    shieldofterror = { damage = 3, hunger_rate = 0.1 }, -- 恐怖盾牌/Shield of Terror
    -- shieldofterror = { damage = 3, hunger_rate = 0.1, terraria = 1 }, -- 恐怖盾牌/Shield of Terror
    -- "gelblob_bottle", -- 恶液罐
    gelblob_bottle = { damage = 1 },                  -- 恶液罐/Icker Jar
    -- "compass", -- 指南针
    compass = {},
    -- "lantern", -- 提灯
    lantern = { freeze_res = 1, light = 1 },
    -- "nightstick", -- 晨星锤
    nightstick = { electricattack = true, damage = 1, light = 1 }, -- 晨星锤/Morning Star

    -- "cutless", -- 木头短剑
    cutless = {},
    -- "walking_stick", -- 木手杖
    walking_stick = { speed = 0.05, role = "woodie"  },  -- 木手杖/Wooden Walking Stick
    -- -- "handpillow_petals", -- 花朵枕头
    -- handpillow_petals = {},
    -- -- "handpillow_kelp", -- 海带枕头
    -- handpillow_kelp = {},
    -- -- "handpillow_steelwool", -- 钢丝绵枕头
    -- handpillow_steelwool = {},
    -- -- "handpillow_beefalowool", -- 皮弗娄牛毛枕头
    -- handpillow_beefalowool = {},
    -- "fence_rotator", -- 栅栏击剑
    fence_rotator = { damage = 1 },
    -- "cane", -- 步行手杖
    cane = { speed = 0.1 },         -- 步行手杖/Walking Cane

    -- 维斯气球
    -- "balloonspeed", -- 迅捷气球
    balloonspeed = { speed = 0.05 },
    -- -- "balloon", -- 气球
    -- balloon = {},
    -- -- "balloonparty", -- 派对气球
    -- balloonparty = {},

    -- "waterballoon", -- 水球
    waterballoon = {},
    -- "firepen", -- 火焰笔
    firepen = { freeze_res = 1, kw = 10 },
    -- "hambat", -- 火腿棒
    hambat = { damage = 2 },
    -- "glasscutter", -- 玻璃刀
    glasscutter = { damage = 3 },
    -- "sleepbomb", -- 睡袋
    sleepbomb = { sleep_res = 5 },
    panflute = { sleep_res = 5 }, -- 排箫/Pan Flute
    -- "waterplant_bomb", -- 种壳
    waterplant_bomb = { damage = 1 },
    -- "redlantern", -- 红灯笼
    redlantern = { freeze_res = 1 },
    -- "lighter", -- 薇洛的打火机
    lighter = { freeze_res = 1, role = "willow" },  -- 薇洛的打火机/Willow's Lighter
    -- "mosquitobomb", -- 蚊子炸弹
    mosquitobomb = {},
    -- "batbat", -- 蝙蝠棒
    batbat = { bloodsucking = 0.01 },
    -- "tentaclespike", -- 触手尖刺
    tentaclespike = { damage = 2 },
    -- "pocketwatch_weapon", -- 警钟
    pocketwatch_weapon = { damage = 5 },
    -- "ruins_bat", -- 铥矿棒
    ruins_bat = { damage = 3 },
    -- "spear", -- 长矛
    spear = { damage = 1 },
    -- "beeswax_spray", -- 防腐喷雾
    beeswax_spray = {},
    -- "umbrella", -- 雨伞
    umbrella = { waterproof = 0.09, kc = 10 },
    -- -- "moonstorm_static_catcher", -- 静电约束仪
    -- moonstorm_static_catcher = {},
    -- "saddlehorn", -- 鞍角
    saddlehorn = {},
    -- "chum", -- 鱼食
    chum = {},
    -- "featherfan", -- 羽毛扇
    featherfan = { kc = 30, saresistance = 0.1, season = 1 },            -- 羽毛扇/Luxury Fan

    -- 各种鱼
    pondfish = { fishtime = 0.05 }, -- 淡水鱼
    pondeel = { fishtime = 0.05 }, -- 活鳗鱼
    oceanfish_small_1_inv = { fishtime = 0.05 }, -- 小孔雀鱼
    oceanfish_small_2_inv = { fishtime = 0.05 }, -- 针鼻喷墨鱼
    oceanfish_small_3_inv = { fishtime = 0.05 }, -- 小饵鱼
    oceanfish_small_4_inv = { fishtime = 0.05 }, -- 三文鱼苗
    oceanfish_small_5_inv = { fishtime = 0.05 }, -- 爆米花鱼
    oceanfish_small_6_inv = { fishtime = 0.05 }, -- 落叶比目鱼
    oceanfish_small_7_inv = { waterproof = 0.1, area_attack = 1, fishtime = 0.05 },      -- 花朵金枪鱼/Bloomfin Tuna
    oceanfish_small_8_inv = { kw = 30, area_attack = 1, fishtime = 0.05 },               -- 炽热太阳鱼/Scorching Sunfish
    oceanfish_small_6_inv = { hunger_rate = 0.1, area_attack = 1, fishtime = 0.05 },       -- 落叶比目鱼/Fallounder
    oceanfish_medium_8_inv = { kc = 30, area_attack = 1, fishtime = 0.05 },              -- 冰鲷鱼/Ice Bream
    oceanfish_small_9_inv = { fishtime = 0.05 }, -- 口水鱼
    oceanfish_medium_1_inv = { fishtime = 0.05 }, -- 泥鱼
    oceanfish_medium_2_inv = { fishtime = 0.05 }, -- 斑鱼
    oceanfish_medium_3_inv = { fishtime = 0.05 }, -- 浮夸狮子鱼
    oceanfish_medium_4_inv = { fishtime = 0.05 }, -- 黑鲶鱼
    oceanfish_medium_5_inv = { fishtime = 0.05 }, -- 玉米鳕鱼
    oceanfish_medium_9_inv = { fishtime = 0.05 }, -- 甜味鱼
    oceanfish_medium_6_inv = { fishtime = 0.05 }, -- 花锦鲤
    oceanfish_medium_7_inv = { fishtime = 0.05 }, -- 金锦鲤

    

    -- 发条骑士之年活动物品
    yoth_lance = { damage = 1, joustsource = true, event = "YOTH" },

    -- -- 浮标
    -- oceanfishingbobber_ball = { oceanfish_distance = 1, }, -- 木球浮标
    -- oceanfishingbobber_oval = { oceanfish_distance = 1, }, -- 硬物浮标
    -- oceanfishingbobber_crow = { oceanfish_distance = 1, }, -- 黑羽浮标
    -- oceanfishingbobber_robin = { oceanfish_distance = 1, }, -- 红羽浮标
    -- oceanfishingbobber_robin_winter = { oceanfish_distance = 1, }, -- 蔚蓝羽浮标
    -- oceanfishingbobber_canary = { oceanfish_distance = 1, }, -- 黄羽浮标
    -- oceanfishingbobber_goose = { oceanfish_distance = 1, }, -- 鹅羽浮标
    -- oceanfishingbobber_malbatross = { oceanfish_distance = 1, }, -- 邪天翁羽浮标
    -- -- 鱼饵
    -- oceanfishinglure_spoon_red = {}, -- 日出匙型假饵
    -- oceanfishinglure_spoon_green = {}, -- 黄昏匙型假饵
    -- oceanfishinglure_spoon_blue = {}, -- 夜间匙型假饵
    -- oceanfishinglure_spinner_red = {}, -- 日出旋转亮片
    -- oceanfishinglure_spinner_green = {}, -- 黄昏旋转亮片
    -- oceanfishinglure_spinner_blue = {}, -- 夜间旋转亮片
    -- oceanfishinglure_hermit_rain = {}, -- 雨天鱼饵
    -- oceanfishinglure_hermit_snow = {}, -- 雪天鱼饵
    -- oceanfishinglure_hermit_drowsy = {}, -- 麻醉鱼饵
    -- oceanfishinglure_hermit_heavy = {}, -- 重量级鱼饵


    -- 雕塑草图，部分草图不知道为什么没显示名称，还有就是草图需要调用专门的方法读取code，prefab都是一样的sketch
    -- chesspiece_sharkboi_sketch = { damage = 1 }, -- 大霜鲨雕塑草图
    -- chesspiece_warg_mutated_sketch = { damage = 1 }, -- 附身座狼雕塑草图
    -- chesspiece_bearger_mutated_sketch = { damage = 1 }, -- 装甲熊獾雕塑草图
    -- chesspiece_deerclops_mutated_sketch = { damage = 1 }, -- 晶体独眼巨鹿雕塑草图
    -- chesspiece_daywalker2_sketch = { damage = 1 }, -- 拾荒疯猪雕塑草图
    -- chesspiece_daywalker_sketch = { damage = 1 }, -- 梦魇疯猪雕塑草图
    -- chesspiece_twinsofterror_sketch = { damage = 1 }, -- 双子魔眼雕塑草图
    -- chesspiece_eyeofterror_sketch = { damage = 1 }, -- 恐怖之眼雕塑草图
    -- chesspiece_crabking_sketch = { damage = 1 }, -- 帝王蟹雕塑草图
    -- chesspiece_malbatross_sketch = { damage = 1 }, -- 邪天翁雕塑草图
    -- chesspiece_stalker_sketch = { damage = 1 }, -- 远古织影者雕塑草图
    -- chesspiece_antlion_sketch = { damage = 1 }, -- 蚁狮雕塑草图
    -- chesspiece_klaus_sketch = { damage = 1 }, -- 克劳斯雕塑草图
    -- chesspiece_beequeen_sketch = { damage = 1 }, -- 蜂王雕塑草图
    -- chesspiece_toadstool_sketch = { damage = 1 }, -- 毒菌蟾蜍雕塑草图
    -- chesspiece_minotaur_sketch = { damage = 1 }, -- 远古守护者雕塑草图
    -- chesspiece_dragonfly_sketch = { damage = 1 }, -- 龙蝇雕塑草图
    -- chesspiece_moosegoose_sketch = { damage = 1 }, -- 麋鹿鹅雕塑草图
    -- chesspiece_bearger_sketch = { damage = 1 }, -- 熊獾雕塑草图
    -- chesspiece_deerclops_sketch = { damage = 1 }, -- 独眼巨鹿雕塑草图

    -- chesspiece_guardianphase3_sketch = { spdamage = 1 }, -- 天体英雄雕塑草图
}

-- 能力勋章联动：只有启用了能力勋章(workshop-1909182187)才把这四件月光玻璃工具加进吞噬列表
-- （没加载能力勋章时吞噬列表里完全不出现；数值为按手杖体系折算的平衡版，可按需调整）
--   月光玻璃铲/锤/网/玻璃钓竿：分别解锁/强化 铲/锤/网/钓竿 形态，
--   并带对应勋章的专属能力：月光移植 / 月光破坏 / 月亮孢子捕获 / 玻璃钓竿（岩浆池钓鱼 + 遗失塑料袋）
if devourer_medal_compat.HasMedalMod() then
    config.hand_devour_items.medal_moonglass_shovel = {
        shovel = true,
        shovel_work = 0.5,
        durability = 50,
        use_reduce = 0.1,
        moon_shovel = true,
        mod = "medal",
    }
    config.hand_devour_items.medal_moonglass_hammer = {
        hammer = true,
        hammer_work = 0.5,
        durability = 50,
        use_reduce = 0.1,
        moon_hammer = true,
        mod = "medal",
    }
    config.hand_devour_items.medal_moonglass_bugnet = {
        bugnet = true,
        durability = 40,
        use_reduce = 0.1,
        moon_bugnet = true,
        mod = "medal",
    }
    config.hand_devour_items.medal_fishingrod = {
        fishingrod = true,
        durability = 20,
        use_reduce = 0.1,
        straintime = 5, -- 僵持时间（咬钩后收线窗口）两端各 +5 秒：0~5 → 5~10
        glass_rod = true,
        mod = "medal",
    }
end

-- 永不妥协联动：浮木钓竿（driftwoodfishingrod，淡水钓竿）
-- 吞了给：解钓鱼竿形态 + 耐久上限 +20 + 耐久消耗 -5%（温和数值，可按需调整）
if HasDriftwoodFishingRodMod() then
    config.hand_devour_items.driftwoodfishingrod = {
        fishingrod = true,
        durability = 20,
        use_reduce = 0.05,
    }
end

config.head_devour_items = {
    -- "strawhat", -- 草帽
    -- "flowerhat", -- 花环
    -- "earmuffshat", -- 兔耳罩 -- 初始的制作材料的三个物品
    strawhat = { waterproof = 0.02, kc = 6 }, flowerhat = { dapperness = 0.13 }, earmuffshat = { kw = 6 },
    -- "tophat", -- 高礼帽
    tophat = { waterproof = 0.06, dapperness = 0.33 },
    -- "skeletonhat", -- 骨头头盔
    skeletonhat = { defense = 0.07, waterproof = 0.02, shadowdominance = true, shadow = 1, overlord = 1 },    -- 骨头头盔/Bone Helm
    -- "cookiecutterhat", -- 饼干切割机帽子
    cookiecutterhat = { defense = 0.07, basereflect = 5, waterproof = 0.03 }, -- 饼干切割机帽子/Cookie Cutter Cap

    -- "mask_sagehat", "mask_halfwithat", "mask_toadyhat", -- 面具
    mask_sagehat = { mask = 1 }, mask_halfwithat = { mask = 1 }, mask_toadyhat = { mask = 1 },
    -- "mask_dollhat", "mask_dollbrokenhat", "mask_dollrepairedhat", "mask_blacksmithhat",
    --      "mask_kinghat", "mask_mirrorhat", "mask_foolhat", "mask_queenhat", "mask_treehat", -- 戏服
    mask_dollhat = { mask = 1 },mask_dollbrokenhat = { mask = 1 },mask_dollrepairedhat = {},mask_blacksmithhat = { mask = 1 },mask_kinghat = { mask = 1 },
        mask_mirrorhat = { mask = 1 },mask_foolhat = { mask = 1 },mask_queenhat = { mask = 1 },mask_treehat = { mask = 1 },
    -- "eyemaskhat", -- 眼面具
    eyemaskhat = { defense = 0.08, waterproof = 0.02, hunger_rate = 0.1, terraria = 1, mask = 1 }, -- 眼面具/Eye Mask

    -- "rainhat", -- 雨帽
    rainhat = { waterproof = 0.07 },
    -- "ruinshat", -- 铥矿皇冠
    ruinshat = { defense = 0.09, forcefield = true, ruins = 1, overlord = 1 },       -- 铥矿皇冠/Thulecite Crown
    -- "walrushat", -- 贝雷帽
    walrushat = { kw = 12, dapperness = 0.66 },  -- 贝雷帽/Tam o' Shanter
    -- "scrap_monoclehat", -- 视界扩展器
    scrap_monoclehat = { extraview = 5, max = 3 }, -- 视界扩展器/Horizon Expandinator
    -- "watermelonhat", -- 西瓜帽
    watermelonhat = { waterproof = 0.02, kc = 12 },
    -- "spiderhat", -- 蜘蛛帽
    spiderhat = { creep = true, spiderdisguise = true, waterproof = 0.02 }, -- 蜘蛛帽/Spiderhat

    -- "beehat", -- 养蜂帽
    beehat = {},
    -- "hivehat", --蜂王冠
    hivehat = { defense = 0.07, dapperness = 1, saresistance = 0.1,devourer_bee = true, insect = true, waterproof = 0.02 }, -- 蜂王冠/Bee Queen Crown
    
    -- "red_mushroomhat", "green_mushroomhat", "blue_mushroomhat", -- 红绿蓝蘑菇帽
    red_mushroomhat = { waterproof = 0.02, kc = 6, hunger_rate = 0.02, mushroom = 1 }, 
    green_mushroomhat = { waterproof = 0.02, kc = 6, hunger_rate = 0.02, mushroom = 1 }, 
    blue_mushroomhat = { waterproof = 0.02, kc = 6, hunger_rate = 0.02, mushroom = 1 },
    -- "moon_mushroomhat", -- 月亮蘑菇帽
    moon_mushroomhat = { spore_moon = true, waterproof = 0.02, kc = 6, hunger_rate = 0.02, mushroom = 1 },
    -- "monkey_mediumhat", -- 船长的三角帽
    monkey_mediumhat = { boat_health_buffer = true, waterproof = 0.02 },     -- 船长的三角帽/Captain's Tricorn
    -- "slurtlehat", -- 背壳头盔
    slurtlehat = { defense = 0.09, snail = 1, waterproof = 0.02 },  -- 背壳头盔/Shelmet
    -- "mermhat", -- 聪明的伪装
    mermhat = {},
    -- "plantregistryhat", "nutrientsgoggleshat", -- 耕作先驱帽/高级耕作先驱帽
    plantregistryhat = {}, nutrientsgoggleshat = {},
    -- "featherhat", -- 羽毛帽
    featherhat = { dapperness = 0.2, birddisguise = true },
    -- "dreadstonehat", -- 绝望石头盔
    dreadstonehat = { defense = 0.09, planardefense = 0.5, dreadstone = 1, overlord = 1, waterproof = 0.02 },  -- 绝望石头盔/Dreadstone Helm
    -- "woodcarvedhat", -- 硬木帽
    woodcarvedhat = { defense = 0.07, role = "woodie"  },  -- 硬木帽/Hardwood Hat
    -- "minerhat", -- 矿工帽
    minerhat = { waterproof = 0.02, light = 1 },
    -- "nightcaphat", -- 睡帽
    nightcaphat = {},
    -- "eyebrellahat", -- 眼球伞
    eyebrellahat = { waterproof = 0.1, insulated = true, kc = 24, saresistance = 0.1, level = 1, firedreduction = 0.25, season = 1 }, -- 眼球伞/Eyebrella
    -- "roseglasseshat", -- 玫瑰色眼镜
    roseglasseshat = { dapperness = 0.13 },
    -- "catcoonhat", -- 猫帽
    catcoonhat = { dapperness = 0.33, kw = 6 },
    -- "beefalohat", -- 牛角帽
    beefalohat = { kw = 24, waterproof = 0.02 },               -- 牛角帽/Beefalo Hat
    -- "bushhat", -- 灌木丛帽
    bushhat = {},
    -- "kelphat", -- 海花环
    kelphat = { dapperness = 0.13 },
    -- "monkey_smallhat", -- 海盗头巾
    monkey_smallhat = { master_crewman = true },     -- 海盗头巾/Pirate's Bandana
    -- "polly_rogershat", -- 波莉·罗杰的帽子
    polly_rogershat = { birdhelp = true, waterproof = 0.03 },
    -- "mermarmorhat", -- 沼泽斗士头盔
    -- "mermarmorupgradedhat", -- 沼泽战士头盔
    mermarmorhat = {}, mermarmorupgradedhat = {},
    -- "goggleshat", -- 时髦的护目镜
    goggleshat = { dapperness = 0.33  },
    -- "deserthat", -- 沙漠护目镜
    deserthat = { goggles = true, waterproof = 0.02, kc = 12, dapperness = 0.33 },          -- 沙漠护目镜/Desert Goggles
    -- "balloonhat", -- 气球帽
    balloonhat = { dapperness = 0.13, waterproof = 0.02 },
    -- "footballhat", -- 橄榄球头盔
    footballhat = { waterproof = 0.02, defense = 0.08 },
    -- "walterhat", -- 松树先锋队帽子
    walterhat = { waterproof = 0.02, kc = 6, dapperness = 0.2 },
    -- "scraphat", -- 拾荒尖帽
    scraphat = { defense = 0.08, junk = true, preserver = 0.1, waterproof = 0.02 }, -- 拾荒尖帽/Scrappy Chapauldron

    -- "wathgrithrhat", -- 战斗头盔
    wathgrithrhat = { defense = 0.08, waterproof = 0.02, role = "wathgrithr" },
    -- "wathgrithr_improvedhat", -- 统帅头盔
    wathgrithr_improvedhat = { defense = 0.08, waterproof = 0.03, kw = 6, role = "wathgrithr" },

    -- "ghostflowerhat", -- 幽魂花冠
    ghostflowerhat = { ghost_ally = true, dapperness = 0.33, role = "wendy" }, -- 幽魂花冠/Wraith's Wreath

    -- "dragonheadhat", "dragonbodyhat", "dragontailhat", -- 幸运兽脑袋/躯体/尾巴
    dragonheadhat = { dragonhat = 1 },dragonbodyhat = { dragonhat = 1 },dragontailhat = { dragonhat = 1 },

    -- "alterguardianhat", -- 启迪之冠
    alterguardianhat = { dapperness = 1, gestaltprotection = true, light = 1, gestaltattack = true, saresistance = 0.1 }, -- 启迪之冠/Enlightened Crown
    -- "antlionhat", -- 刮地皮头盔
    antlionhat = { walksinkhole = true, waterproof = 0.02 }, -- 刮地皮头盔/Turf-Raiser Helm
    -- "icehat", -- 冰帽
    icehat = { kc = 24 },                   -- 冰帽/Ice Cube
    -- "winterhat", -- 冬帽
    winterhat = { kw = 12, dapperness = 0.13 },
    -- "batnosehat", -- 牛奶帽
    batnosehat = { hunger_rate = 0.1 },  -- 牛奶帽/Milkmade Hat

    -- "voidclothhat", -- 虚空风帽
    voidclothhat = { defense = 0.08, planardefense = 1, miasmaimmune = 1, overlord = 1 },   -- 虚空风帽/Void Cowl
    -- "inspectacleshat", -- 检查专用镜
    -- "lunarplanthat", -- 亮茄头盔
    lunarplanthat = { defense = 0.08, planardefense = 1, waterproof = 0.03, lunarplant = 1, overlord = 1 },  -- 亮茄头盔/Brightshade Helm
    -- "wagpunkhat", -- W.A.R.B.I.S.头戴齿轮
    wagpunkhat = { defense = 0.08, planardefense = 0.5, externaldamage = 0.05, warbis = 1 }, -- W.A.R.B.I.S.头戴齿轮/W.A.R.B.I.S. Head Gear

    -- "rabbithat", -- 洞穴花环
    rabbithat = { rabbitdisguise = true, dapperness = 0.13 }, -- 洞穴花环/Warren Wreath
    -- "shadow_thrall_parasitehat", -- 虚空面具(这个皮肤显示有问题,先搁置)

    -- 下面是配套的其他东西
    lunar_seed = { lunar = 1, max = 5 },     -- 天体珠宝/Celestial Jewel
}

config.body_devour_items = {
    -- "armorgrass", -- 草甲
    armorgrass = { defense = 0.06 },
    -- "armormarble", -- 大理石甲
    armormarble = { defense = 0.09, heavyarmor = true }, -- 大理石甲/Marble Suit
    
    -- 护符
    -- "blueamulet", -- 寒冰护符
    blueamulet = { kc = 30, firedreduction = 0.25, fastbuilder = 1 },            -- 寒冰护符/Chilled Amulet
    -- "greenamulet", -- 建造护符
    greenamulet = { ingredientmod = 0.05, max = 10, fastbuilder = 1 }, -- 建造护符/Construction Amulet
    -- "orangeamulet", -- 懒人护符
    orangeamulet = { dapperness = 1, fastbuilder = 1 }, -- 懒人护符/The Lazy Forager
    -- "amulet", -- 重生护符
    amulet = { health = 1, rebirth = true, fastbuilder = 1 }, -- 重生护符/Life Giving Amulet
    -- "yellowamulet", -- 魔光护符
    yellowamulet = { speed = 0.1, light = 1, nightvision = 1, fastbuilder = 1 }, -- 魔光护符/Magiluminescence
    -- "purpleamulet", -- 梦魇护符
    purpleamulet = { zerosanity = true, shadowlevel = 1, shadow = 1, fastbuilder = 1 }, -- 梦魇护符/Nightmare Amulet

    -- 戏服
    -- "costume_blacksmith_body", -- 铁匠服
    costume_blacksmith_body = { costume = 1 },
    -- "costume_king_body", -- 国王服
    costume_king_body = { costume = 1 },
    -- "costume_fool_body", -- 小丑服
    costume_fool_body = { costume = 1 },
    -- "costume_queen_body", -- 女王服
    costume_queen_body = { costume = 1 },
    -- "costume_doll_body", -- 玩偶服
    costume_doll_body = { costume = 1 },
    -- "costume_tree_body", -- 树木服
    costume_tree_body = { costume = 1 },
    -- "costume_mirror_body", -- 镜子服
    costume_mirror_body = { costume = 1 },

    -- "armorwagpunk", -- W.A.R.B.I.S.盔甲
    armorwagpunk = { defense = 0.08, speed = 0.05, planardefense = 0.5, warbis = 1 }, -- W.A.R.B.I.S.盔甲/W.A.R.B.I.S. Armor
    -- "armor_lunarplant", -- 亮茄盔甲
    armor_lunarplant = { defense = 0.08, planardefense = 1, lunarplant = 1, overlord = 1 },-- 亮茄盔甲/Brightshade Armor
    -- "armor_sanity", -- 暗夜甲
    armor_sanity = { defense = 0.09, shadow = 1 },-- 暗夜甲/Night Armor
    -- "armorwood", -- 木甲
    armorwood = { defense = 0.08 },-- 暗夜甲/Night Armor
    -- "trunkvest_winter", -- 松软背心
    trunkvest_winter = { kw = 24, dapperness = 0.2 },         -- 松软背心/Puffy Vest
    -- "bodypillow_kelp", -- 海带枕头盔甲
    bodypillow_kelp = { bodypillow = 1 },
    -- "bodypillow_petals", -- 花朵枕头盔甲
    bodypillow_petals = { bodypillow = 1 },
    -- "bodypillow_steelwool", -- 钢丝绵枕头盔甲
    bodypillow_steelwool = { bodypillow = 1 },
    -- "bodypillow_beefalowool", -- 皮弗娄牛枕头盔甲
    bodypillow_beefalowool = { bodypillow = 1 },
    -- "balloonvest", -- 充气背心
    balloonvest = {},
    -- "reflectivevest", -- 清凉夏装
    reflectivevest = { kc = 12, waterproof = 0.02 },
    -- "beargervest", -- 熊皮背心
    beargervest = { kw = 24, hunger_rate = 0.1, saresistance = 0.1, level = 1, season = 1, dapperness = 0.44  }, -- 熊皮背心/Hibearnation Vest
    -- "sweatervest", -- 犬牙背心
    sweatervest = { houndfriend = true, kw = 6, dapperness = 0.33 },  -- 犬牙背心/Dapper Vest
    -- "onemanband", -- 独奏乐器
    onemanband = { tend = true },     -- 独奏乐器/One-man Band
    -- "armordreadstone", -- 绝望石盔甲
    armordreadstone = { defense = 0.09, planardefense = 0.5, dreadstone = 1, overlord = 1 },-- 绝望石盔甲/Dreadstone Armor
    -- "armor_carrotlure", -- 胡萝卜外套
    armor_carrotlure = { hidesmeats = true, dapperness = 0.13 },         -- 胡萝卜外套/Coat of Carrots
    -- "hawaiianshirt", -- 花衬衫
    hawaiianshirt = { kc = 24, dapperness = 0.33 },
    -- "armor_bramble", -- 荆棘外壳
    armor_bramble = { defense = 0.08, bramble_resistant = true, basereflect = 5, aoereflect = 1, role = "wormwood"  }, -- 荆棘外壳/Bramble Husk
    -- "armor_lunarplant_husk", -- 荆棘茄甲
    armor_lunarplant_husk = { defense = 0.08, planardefense = 1, basereflect = 5, planarreflect = 5, specialreflect = 0.01, aoereflect = 1, role = "wormwood"  }, -- 荆棘茄甲/Brambleshade Armor
    -- "armor_voidcloth", -- 虚空长袍
    armor_voidcloth = { defense = 0.08, planardefense = 1, miasmaimmune = 1, overlord = 1 },-- 虚空长袍/Void Robe
    -- "armorsnurtleshell", -- 蜗壳护甲
    armorsnurtleshell = { defense = 0.06, snail = 1 },  -- 蜗壳护甲/Snurtle Shell Armor
    -- "trunkvest_summer", -- 透气背心
    trunkvest_summer = { kw = 6, dapperness = 0.2, waterproof = 0.02 },
    -- "armorruins", -- 铥矿甲
    armorruins = { defense = 0.09, dapperness = 0.33, ruins = 1, overlord = 1 },     -- 铥矿甲/Thulecite Suit
    -- "raincoat", -- 雨衣
    raincoat = { waterproof = 0.1, insulated = true },  -- 雨衣/Rain Coat
    -- "armorslurper", -- 饥饿腰带
    armorslurper = { hunger_rate = 0.2 },-- 饥饿腰带/Belt of Hunger
    -- "armorskeleton", -- 骨头盔甲
    armorskeleton = { resistance = true, shadow = 1, overlord = 1 },  -- 骨头盔甲/Bone Armor
    -- "armordragonfly", -- 鳞甲
    armordragonfly = { defense = 0.07, kw = 24, saresistance = 0.1, level = 1, freeze_res = 1, season = 1 }, -- 鳞甲/Scalemail
    -- "carnival_vest_a", -- 叽叽喳喳围巾
    carnival_vest_a = { kw = 12, dapperness = 0.2 },
    -- "carnival_vest_b", -- 叽叽喳喳斗篷
    carnival_vest_b = { kw = 24, dapperness = 0.2 },
    -- "carnival_vest_c", -- 叽叽喳喳小披肩
    carnival_vest_c = { kw = 24, dapperness = 0.2 },
}

local function init_devour(prefab, effect)
    if config.special_init_devour_items[prefab] then -- 特殊物品则初始启用
        effect.enab = true
    else 
        effect.enab = false
    end
    if effect.max and not effect.cur then
        effect.cur = 0
    end
    -- 默认 show = false（除非至少有一个 key 通过）
    -- effect.show = false
    effect.show = true
    -- -- 遍历 effect 的所有 key（如 kw, kc, light 等）
    -- for effectKey, _ in pairs(effect) do
    --     if not config.excluded_attrs[effectKey] then
    --         -- 获取 TUNING.DEVOURER_BODY_EFFECT 里的对应值
    --         local tuning_key
    --         local tuning_value
    --         if effectKey == "hp" or effectKey == "hunger" or effectKey == "sanity" then
    --             tuning_value = TUNING.DEVOURER_BODY_FOOD_MAX
    --         else  
    --             tuning_key = string.upper(effectKey)
    --             tuning_value = TUNING.DEVOURER_BODY_EFFECT[tuning_key]
    --         end
    --         local passKey
    --         -- 判断是否通过：
    --         -- 1. 如果 tuning_value 不存在 → 默认通过
    --         -- 2. 如果 tuning_value 是 true → 通过
    --         -- 3. 如果 tuning_value 是数值且 ≠ 0 → 通过
    --         -- 其他情况（false 或 0）→ 不通过
    --         local is_passed = false
    --         if tuning_value == nil then
    --             is_passed = true  -- 不存在默认通过
    --             passKey = effectKey
    --         elseif tuning_value == true then
    --             is_passed = true  -- true 通过
    --             passKey = effectKey
    --         elseif type(tuning_value) == "number" and tuning_value ~= 0 then
    --             is_passed = true  -- 非零数值通过
    --             passKey = effectKey
    --         end
            
    --         -- 如果当前 key 通过,则整个 effect.show = true
    --         if is_passed then
    --             effect.show = true
    --             break  -- 只要有一个 key 通过,就可以跳出循环
    --         end
    --     end
    -- end
end
-- 初始化 enab,show 字段
for prefabKey, effect in pairs(config.hand_devour_items) do
    init_devour(prefabKey, effect)
end
-- 初始化 enab,show 字段
for prefabKey, effect in pairs(config.head_devour_items) do
    init_devour(prefabKey, effect)
end
-- 初始化 enab,show 字段
for prefabKey, effect in pairs(config.body_devour_items) do
    init_devour(prefabKey, effect)
end

config.special_hand_default_skins = {
    -- "torch", -- 火把
    -- "grass_umbrella", -- 花伞
    -- "minifan", -- 旋转的风扇
    torch = { build = "swap_torch" },
    grass_umbrella = { bank = "parasol", build = "parasol", swap = "swap_parasol" }, 
    minifan = { bank = "minifan", build = "minifan", swap = "swap_minifan" },

    -- "umbrella", -- 雨伞
    umbrella = { bank = "umbrella", build = "umbrella", swap = "swap_umbrella" },

    -- 工具
    -- "axe", -- 斧头
    axe = { bank = "axe", build = "axe", swap = "swap_axe" },
    -- "goldenaxe", -- 黄金斧头
    goldenaxe = { bank = "goldenaxe", build = "goldenaxe", swap = "swap_goldenaxe" },
    -- "moonglassaxe", -- 月光玻璃斧
    moonglassaxe = { bank = "glassaxe", build = "glassaxe", swap = "swap_glassaxe" },  --月光玻璃斧/Moon Glass Axe
    -- "lucy", -- 露西斧
    lucy = { bank = "Lucy_axe", build = "Lucy_axe", swap = "swap_lucy_axe" },  --露西斧/Lucy the Axe
    -- "pickaxe", -- 鹤嘴锄
    pickaxe = { bank = "pickaxe", build = "pickaxe", swap = "swap_pickaxe" },
    -- "goldenpickaxe", -- 黄金鹤嘴锄
    goldenpickaxe = { bank = "goldenpickaxe", build = "goldenpickaxe", swap = "swap_goldenpickaxe" },
    -- "multitool_axe_pickaxe", -- 多用斧镐
    multitool_axe_pickaxe = { bank = "multitool_axe_pickaxe", build = "multitool_axe_pickaxe", swap = "swap_multitool_axe_pickaxe" },
    -- "hammer", -- 锤子
    hammer = { build = "swap_hammer" },
    -- "shovel", -- 铲子
    shovel = { bank = "shovel", build = "shovel", swap = "swap_shovel" },
    -- "goldenshovel", -- 黄金铲子
    goldenshovel = { bank = "goldenshovel", build = "goldenshovel", swap = "swap_goldenshovel" },
    -- "pitchfork", -- 干草叉
    pitchfork = { bank = "pitchfork", build = "pitchfork", swap = "swap_pitchfork" },
    -- "goldenpitchfork", -- 黄金干草叉
    goldenpitchfork = { bank = "goldenpitchfork", build = "goldenpitchfork", swap = "swap_goldenpitchfork" },
    -- "farm_hoe", -- 园艺锄
    farm_hoe = { bank = "quagmire_hoe", build = "quagmire_hoe", swap = {
        skin1 = "swap_quagmire_hoe", skin2 = "quagmire_hoe", default1 = "quagmire_hoe", default2 = "swap_quagmire_hoe"
    } },
    -- "golden_farm_hoe", -- 黄金园艺锄
    golden_farm_hoe = { bank = "goldenhoe", build = "goldenhoe", swap = "swap_goldenhoe" },
    -- "bugnet", -- 捕虫网
    bugnet = { bank = "bugnet", build = "swap_bugnet", swap = "swap_bugnet" },
    -- "thulecitebugnet", -- 铥矿捕虫网
    thulecitebugnet = { bank = "thulecitebugnet", build = "thulecitebugnet", swap = {
        skin1 = "swap_object", skin2 = "thulecitebugnet", default1 = "thulecitebugnet", default2 = "swap_object"
    } },
    -- "wortox_nabbag", -- 强抢袋
    wortox_nabbag = { bank = "wortox_nabbag", build = "wortox_nabbag", swap = {
        skin1 = "swap_wortox_nabbag", skin2 = "swap_wortox_nabbag", default1 = "swap_wortox_nabbag", default2 = "swap_wortox_nabbag_empty"
    }, idle = "idle_empty" },
    -- "brush", -- 刷子
    brush = { bank = "beefalobrush", build = "beefalobrush", swap = "swap_beefalobrush" },
    -- "oar", -- 桨
    oar = { bank = "oar", build = "oar", swap = "swap_oar" },
    -- "oar_driftwood", -- 浮木桨
    oar_driftwood = { bank = "oar_driftwood", build = "oar_driftwood", swap = "swap_oar_driftwood" },
    -- "yotd_oar", -- 利爪船桨
    yotd_oar = { bank = "yotd_oar", build = "yotd_oar", swap = {
        skin1 = "yotd_oar", skin2 = "swap_oar", default1 = "yotd_oar", default2 = "swap_oar"
    } },
    -- "oar_monkey", -- 战桨
    oar_monkey = { bank = "oar_monkey", build = "oar_monkey", swap = "swap_oar_monkey" },
    -- "malbatross_beak", -- 邪天翁喙
    malbatross_beak = { bank = "malbatross_beak", build = "malbatross_beak", swap = "swap_malbatross_beak" },
    -- "wateringcan", -- 浇水壶
    wateringcan = { bank = "wateringcan", build = "wateringcan", swap = "swap_wateringcan" },
    -- "premiumwateringcan", -- 鸟嘴壶
    premiumwateringcan = { bank = "premiumwateringcan", build = "premiumwateringcan", swap = "swap_premiumwateringcan"  },
    -- "fishingrod", -- 淡水钓竿
    fishingrod = { bank = "fishingrod", build = "fishingrod", swap = "swap_fishingrod" },
    -- "oceanfishingrod", -- 海钓竿
    oceanfishingrod = { bank = "fishingrod_ocean", build = "fishingrod_ocean", swap = "swap_fishingrod_ocean" },
    -- "reskin_tool", -- 清洁扫把
    reskin_tool = { bank = "reskin_tool", build = "reskin_tool", swap = "swap_reskin_tool" },
    
    -- "wurt_swampitem_lunar", -- 光芒投泥带
    wurt_swampitem_lunar = { bank = "wurt_swampbomb", build = "wurt_swampbomb", swap = {
        skin1 = "swap_wurt_swampbomb", skin2 = "swap_lunar", default1 = "swap_wurt_swampbomb", default2 = "swap_lunar"
    }, idle = "swampitem_lunar_idle" },
    -- "wurt_swampitem_shadow", -- 绝望投泥带
    wurt_swampitem_shadow = { bank = "wurt_swampbomb", build = "wurt_swampbomb", swap = {
        skin1 = "swap_wurt_swampbomb", skin2 = "swap_shadow", default1 = "swap_wurt_swampbomb", default2 = "swap_shadow"
    }, idle = "swampitem_shadow_idle" },

    
    -- "bomb_lunarplant", -- 亮茄炸弹
    bomb_lunarplant = { bank = "bomb_lunarplant", build = "bomb_lunarplant", swap = {
        skin1 = "swap_bomb_lunarplant", skin2 = "bomb_lunarplant", default1 = "bomb_lunarplant", default2 = "swap_bomb_lunarplant"
    } },
    -- "pickaxe_lunarplant", -- 亮茄粉碎者
    pickaxe_lunarplant = { bank = "pickaxe_lunarplant", build = "pickaxe_lunarplant", swap = {
        skin1 = "swap_pickaxe_lunarplant", skin2 = "pickaxe_lunarplant", default1 = "pickaxe_lunarplant", default2 = "swap_pickaxe_lunarplant"
    } },
    -- "shovel_lunarplant", -- 亮茄锄铲
    shovel_lunarplant = { bank = "shovel_lunarplant", build = "shovel_lunarplant", swap = {
        skin1 = "swap_shovel_lunarplant", skin2 = "shovel_lunarplant", default1 = "shovel_lunarplant", default2 = "swap_shovel_lunarplant"
    } },
    -- 这两个拿着的显示有问题？
    -- "sword_lunarplant", -- 亮茄剑
    sword_lunarplant = { bank = "sword_lunarplant", build = "sword_lunarplant", swap = {
        skin1 = "swap_sword_lunarplant", skin2 = "sword_lunarplant", default1 = "sword_lunarplant", default2 = "swap_sword_lunarplant"
    } },
    -- "staff_lunarplant", -- 亮茄魔杖
    staff_lunarplant = { bank = "staff_lunarplant", build = "staff_lunarplant", swap = {
        skin1 = "swap_staff_lunarplant", skin2 = "staff_lunarplant", default1 = "staff_lunarplant", default2 = "swap_staff_lunarplant"
    } },
    
    -- "telestaff", -- 传送魔杖
    telestaff = { bank = "staffs", build = "staffs", swap = {
        skin1 = "swap_purplestaff", skin2 = "swap_staffs", default1 = "swap_staffs", default2 = "swap_purplestaff"
    }, idle = "purplestaff" },
    -- "icestaff", -- 冰魔杖
    icestaff = { bank = "staffs", build = "staffs", swap = {
        skin1 = "swap_bluestaff", skin2 = "swap_staffs", default1 = "swap_staffs", default2 = "swap_bluestaff"
    }, idle = "bluestaff" },
    -- "yellowstaff", -- 唤星者魔杖
    yellowstaff = { bank = "staffs", build = "staffs", swap = {
        skin1 = "swap_yellowstaff", skin2 = "swap_staffs", default1 = "swap_staffs", default2 = "swap_yellowstaff"
    }, idle = "yellowstaff" },
    -- "opalstaff", -- 唤月者魔杖
    opalstaff = { bank = "staffs", build = "staffs", swap = {
        skin1 = "swap_opalstaff", skin2 = "swap_staffs", default1 = "swap_staffs", default2 = "swap_opalstaff"
    }, idle = "opalstaff" },
    -- "orangestaff", -- 懒人魔杖
    orangestaff = { bank = "staffs", build = "staffs", swap = {
        skin1 = "swap_orangestaff", skin2 = "swap_staffs", default1 = "swap_staffs", default2 = "swap_orangestaff"
    }, idle = "orangestaff" },
    -- "greenstaff", -- 拆解魔杖
    greenstaff = { bank = "staffs", build = "staffs", swap = {
        skin1 = "swap_greenstaff", skin2 = "swap_staffs", default1 = "swap_staffs", default2 = "swap_greenstaff"
    }, idle = "greenstaff" },
    -- "firestaff", -- 火魔杖
    firestaff = { bank = "staffs", build = "staffs", swap = {
        skin1 = "swap_redstaff", skin2 = "swap_staffs", default1 = "swap_staffs", default2 = "swap_redstaff"
    }, idle = "redstaff" },
    -- "king_cane", -- 国王魔杖/King's Staff
    king_cane = { bank = "king_cane", build = "king_cane", swap = "swap_king_cane", idle = "idle" },
    -- "queen_torch", -- 女王火炬/Queen's Torch
    queen_torch = { bank = "queen_torch", build = "queen_torch", swap = "swap_queen_torch", idle = "idle" },

    -- "gnarwail_horn", -- 一角鲸的角
    gnarwail_horn = { bank = "gnarwail_horn", build = "gnarwail_horn", swap = {
        skin1 = "gnarwail_horn", skin2 = "swap_gnarwailhorn", default1 = "gnarwail_horn", default2 = "swap_gnarwailhorn"
    } },
    -- "whip", -- 三尾猫鞭
    whip = { bank = "whip", build = "whip", swap = {
        skin1 = "swap_whip", skin2 = "swap_whip", default1 = "swap_whip", default2 = "swap_whip"
    } },
    -- "winona_telebrella", -- 传送伞
    winona_telebrella = { bank = "winona_telebrella", build = "winona_telebrella", swap = {
        skin1 = "winona_telebrella", skin2 = "swap_winona_telebrella", default1 = "winona_telebrella", default2 = "swap_winona_telebrella"
    } },
    -- "bernie_inactive", -- 伯尼
    bernie_inactive = { bank = "bernie", build = "bernie_build", swap = {
        skin1 = "swap_bernie_dead", skin2 = "bernie_build", default1 = "bernie_build", default2 = "swap_bernie_dead"
    }, idle = "inactive" },
    -- "rabbitkingspear", -- 兔王棍
    rabbitkingspear = { bank = "rabbitkingspear", build = "rabbitkingspear", swap = "swap_rabbitkingspear" },
    -- "bullkelp_root", -- 公牛海带茎
    bullkelp_root = { bank = "bullkelp", build = "bullkelp", swap = {
        skin1 = "swap_bullkelproot", skin2 = "swap_whip", default1 = "swap_bullkelproot", default2 = "swap_whip"
    } },
    -- "bootleg", -- 出逃腿靴
    bootleg = { bank = "bootleg", build = "bootleg", swap = "swap_bootleg" },
    -- "trident", -- 刺耳三叉戟
    trident = { bank = "trident", build = "trident", swap = "swap_trident" },
    -- "merm_tool_upgraded", -- 不那么劣质的工具
    merm_tool_upgraded = { bank = "mermtool_upgraded", build = "mermtool_upgraded", swap = {
        skin1 = "swap_mermtool_upgraded", skin2 = "mermtool_upgraded", default1 = "mermtool_upgraded", default2 = "swap_mermtool_upgraded"
    } },
    -- "merm_tool", -- 劣质工具
    merm_tool = { bank = "mermtool", build = "mermtool", swap = {
        skin1 = "swap_mermtool", skin2 = "mermtool", default1 = "mermtool", default2 = "swap_mermtool"
    } },
    -- 这个太麻烦了,先搁置
    -- -- "slingshot", -- 可靠的弹弓
    -- slingshot = { bank = "slingshot", build = "slingshot", swap = {
    --     skin1 = "swap_bullkelproot", skin2 = "swap_whip", default1 = "swap_bullkelproot", default2 = "swap_whip"
    -- } },

    -- 吹箭
    -- "blowdart_pipe", -- 吹箭
    blowdart_pipe = { bank = "blow_dart", build = "blow_dart", swap = {
        skin1 = "swap_blowdart_pipe", skin2 = "swap_blowdart_pipe", default1 = "swap_blowdart_pipe", default2 = "swap_blowdart_pipe"
    }, idle = "idle_pipe" },
    -- "blowdart_fire", -- 火焰吹箭
    blowdart_fire = { bank = "blow_dart", build = "blow_dart", swap = {
        skin1 = "swap_blowdart", skin2 = "swap_blowdart", default1 = "swap_blowdart", default2 = "swap_blowdart"
    }, idle = "idle_red" },
    -- "blowdart_sleep", -- 催眠吹箭
    blowdart_sleep = { bank = "blow_dart", build = "blow_dart", swap = {
        skin1 = "swap_blowdart", skin2 = "swap_blowdart", default1 = "swap_blowdart", default2 = "swap_blowdart"
    }, idle = "idle_purple" },
    -- "blowdart_yellow", -- 雷电吹箭
    blowdart_yellow = { bank = "blow_dart", build = "blow_dart", swap = {
        skin1 = "swap_blowdart", skin2 = "swap_blowdart", default1 = "swap_blowdart", default2 = "swap_blowdart"
    }, idle = "idle_yellow" },

    -- 沃尔夫冈哑铃
    -- "dumbbell", -- 哑铃
    dumbbell = { bank = "dumbbell", build = "dumbbell" },
    -- "dumbbell_redgem", -- 火铃
    dumbbell_redgem = { bank = "dumbbell_redgem", build = "dumbbell_redgem" },
    -- "dumbbell_golden", -- 黄金哑铃
    dumbbell_golden = { bank = "dumbbell_golden", build = "dumbbell_golden" },
    -- "dumbbell_marble", -- 大理石哑铃
    dumbbell_marble = { bank = "dumbbell_marble", build = "dumbbell_marble" },
    -- "dumbbell_heat", -- 热铃
    dumbbell_heat = { bank = "dumbbell_heat", build = "dumbbell_heat" },
    -- "dumbbell_bluegem", -- 冰铃
    dumbbell_bluegem = { bank = "dumbbell_bluegem", build = "dumbbell_bluegem" },
    -- "dumbbell_gem", -- 宝石哑铃
    dumbbell_gem = { bank = "dumbbell_gem", build = "dumbbell_gem" },
    
    -- "houndstooth_blowpipe", -- 嚎弹炮
    houndstooth_blowpipe = { bank = "blow_dart", build = "blow_dart", swap = {
        skin1 = "swap_houndstooth_blowpipe", skin2 = "swap_blowdart_pipe", default1 = "swap_houndstooth_blowpipe", default2 = "swap_blowdart_pipe"
    }, idle = "idle_houndstooth" },
    -- "boomerang", -- 回旋镖
    boomerang = { build = "boomerang" },
    -- "staff_tornado", -- 天气风向标
    staff_tornado = { bank = "tornado_stick", build = "tornado_stick", swap = "swap_tornado_stick" },
    -- "spear_wathgrithr", -- 战斗长矛
    spear_wathgrithr = { bank = "spear_wathgrithr", build = "swap_spear_wathgrithr", swap = {
        skin1 = "swap_spear_wathgrithr", skin2 = "swap_spear_wathgrithr", default1 = "swap_spear_wathgrithr", default2 = "swap_spear_wathgrithr"
    } },
    -- "spear_wathgrithr_lightning", -- 奔雷矛
    spear_wathgrithr_lightning = { bank = "spear_wathgrithr_lightning", build = "spear_wathgrithr_lightning", swap = {
        skin1 = "swap_spear_wathgrithr_lightning", skin2 = "spear_wathgrithr_lightning", default1 = "spear_wathgrithr_lightning", default2 = "swap_spear_wathgrithr_lightning"
    } },
    -- "spear_wathgrithr_lightning_charged", -- 充能奔雷矛
    spear_wathgrithr_lightning_charged = { bank = "spear_wathgrithr_lightning", build = "spear_wathgrithr_lightning", swap = {
        skin1 = "swap_spear_wathgrithr_lightning", skin2 = "spear_wathgrithr_lightning", default1 = "spear_wathgrithr_lightning", default2 = "swap_spear_wathgrithr_lightning"
    } },
    -- "gestalt_cage", -- 幻灵捕获机
    gestalt_cage = { bank = "gestalt_cage", build = "gestalt_cage", swap = {
        skin1 = "gestalt_cage", skin2 = "swap_object", default1 = "gestalt_cage", default2 = "swap_object"
    } },
    -- "shieldofterror", -- 恐怖盾牌
    shieldofterror = { bank = "eye_shield", build = "eye_shield"},
    -- "gelblob_bottle", -- 恶液罐
    gelblob_bottle = { bank = "bottle", build = "bottle", swap = {
        skin1 = "swap_gelblobbottle", skin2 = "swap_bottle", default1 = "swap_gelblobbottle", default2 = "swap_bottle"
    }, idle = "idle_gelblob" },
    -- "compass", -- 指南针
    -- compass = {},
    -- "nightstick", -- 晨星锤
    nightstick = { build = "nightstick" },
    -- "nightsword", -- 暗夜剑
    nightsword = { bank = "nightmaresword", build = "nightmaresword", swap = "swap_nightmaresword" },
    -- "voidcloth_umbrella", -- 暗影伞
    voidcloth_umbrella = { bank = "umbrella_voidcloth", build = "umbrella_voidcloth", swap = {
        skin1 = "swap_umbrella", skin2 = "umbrella_voidcloth", default1 = "umbrella_voidcloth", default2 = "swap_umbrella"
    } },
    -- "cutless", -- 木头短剑
    cutless = { swap = {
        skin1 = "cutless", skin2 = "swap_cutless", default1 = "cutless", default2 = "swap_cutless"
    } },
    -- "walking_stick", -- 木手杖
    walking_stick = { swap = {
        skin1 = "walking_stick", skin2 = "swap_walking_stick", default1 = "walking_stick", default2 = "swap_walking_stick"
    } },
    -- -- "thurible", -- 暗影香炉
    thurible = { idle = "idle_loop" },
    -- "fence_rotator", -- 栅栏击剑
    fence_rotator = { swap = {
        skin1 = "fence_rotator", skin2 = "swap_fence_rotator", default1 = "fence_rotator", default2 = "swap_fence_rotator"
    } },
    -- "cane", -- 步行手杖
    cane = { build = "swap_cane" },

    -- "waterballoon", -- 水球
    -- waterballoon = {},
    -- "firepen", -- 火焰笔
    firepen = { swap = {
        skin1 = "firepen", skin2 = "swap_firepen", default1 = "firepen", default2 = "swap_firepen"
    } },
    -- -- "hambat", -- 火腿棒
    hambat = { bank = "ham_bat", build = "ham_bat",swap = "swap_ham_bat" },
    -- -- "glasscutter", -- 玻璃刀
    -- glasscutter = { build = "glasscutter" },
    -- "redlantern", -- 红灯笼
    -- redlantern = { swap = {
    --     skin1 = "yots_swap_redlantern", skin2 = "redlantern_overlay", default1 = "yots_swap_redlantern", default2 = "redlantern_overlay"
    -- } },
    -- "lighter", -- 薇洛的打火机
    -- lighter = {},
    -- "batbat", -- 蝙蝠棒
    -- batbat = {},
    -- "tentaclespike", -- 触手尖刺
    tentaclespike = { bank = "spike", build = "tentacle_spike", swap = "swap_spike" },
    -- "pocketwatch_weapon", -- 警钟
    pocketwatch_weapon = { swap = {
        skin1 = "pocketwatch_weapon", skin2 = "swap_object", default1 = "pocketwatch_weapon", default2 = "swap_object"
    } },
    -- "ruins_bat", -- 铥矿棒
    ruins_bat = { build = "swap_ruins_bat" },
    -- "spear", -- 长矛
    spear = { build = "swap_spear" },
    -- "beeswax_spray", -- 防腐喷雾
    beeswax_spray = { bank = "plant_spray", build = "plant_spray", swap = {
        skin1 = "plant_spray", skin2 = "swap_plant_spray", default1 = "plant_spray", default2 = "swap_plant_spray"
    } },
    -- "voidcloth_boomerang", -- 阴郁回旋镖
    -- voidcloth_boomerang = {},
    -- "saddlehorn", -- 鞍角
    -- saddlehorn = {},
    -- "chum", -- 鱼食
    chum = { bank = "chum_pouch", build = "chum_pouch", swap = "swap_chum_pouch" },
    -- -- "sleepbomb", -- 睡袋
    -- sleepbomb = {},
    -- -- "mosquitobomb", -- 蚊子炸弹
    -- mosquitobomb = {},

    -- 这几个不知道为什么手持不显示
    -- -- "handpillow_petals", -- 花朵枕头
    -- handpillow_petals = { bank = "yotr_pillows_hand", build = "yotr_pillows_hand", swap = {
    --     skin1 = "swap_pillows_petals", skin2 = "swap_object", default1 = "swap_pillows_", default2 = "swap_object"
    -- }, idle = "petals" },
    -- -- "handpillow_kelp", -- 海带枕头
    -- handpillow_kelp = { bank = "yotr_pillows_hand", build = "yotr_pillows_hand", swap = {
    --     skin1 = "swap_pillows_kelp", skin2 = "swap_object", default1 = "swap_pillows_", default2 = "swap_object"
    -- }, idle = "kelp" },
    -- -- "handpillow_steelwool", -- 钢丝绵枕头
    -- handpillow_steelwool = { bank = "yotr_pillows_hand", build = "yotr_pillows_hand", swap = {
    --     skin1 = "swap_pillows_steelwool", skin2 = "swap_object", default1 = "swap_pillows_", default2 = "swap_object"
    -- }, idle = "steelwool" },
    -- -- "handpillow_beefalowool", -- 皮弗娄牛毛枕头
    -- handpillow_beefalowool = { bank = "yotr_pillows_hand", build = "yotr_pillows_hand", swap = {
    --     skin1 = "swap_pillows_beefalowool", skin2 = "swap_object", default1 = "swap_pillows_", default2 = "swap_object"
    -- }, idle = "beefalowool" },
    -- "voidcloth_scythe", -- 暗影收割者
    voidcloth_scythe = { bank = "scythe_voidcloth", build = "scythe_voidcloth", swap = {
        skin1 = "swap_scythe", skin2 = "scythe_voidcloth", default1 = "scythe_voidcloth", default2 = "swap_scythe"
    }, loop = true },
    -- "shadow_battleaxe", -- 暗影槌
    shadow_battleaxe = { bank = "nightmare_axe", build = "nightmare_axe", idle = "idle_level1" },
    -- 这个需要特殊处理
    -- "lantern", -- 提灯
    -- lantern = { build = "lantern", idle = "idle_off" },

    -- 这些一下子找不到
    -- -- "moonstorm_static_catcher", -- 静电约束仪
    -- moonstorm_static_catcher = {},
    
    -- -- 这几个不支持
    -- -- 维斯气球
    -- -- "balloonspeed", -- 迅捷气球
    -- balloonspeed = { bank = "balloon2", build = "balloon2" },
    -- -- "balloon", -- 气球
    -- balloon = {},
    -- -- "balloonparty", -- 派对气球
    -- balloonparty = {},
    -- -- "waterplant_bomb", -- 种壳
    -- waterplant_bomb = {},
}

-- 定义需要共享的Prefab列表
config.shared_hand_prefabs = 
{
    -- "torch", -- 火把
    "grass_umbrella", -- 花伞
    "minifan", -- 旋转的风扇
    
    "axe", -- 斧头
    "goldenaxe", -- 黄金斧头
    "moonglassaxe", -- 月光玻璃斧
    "lucy", -- 露西斧
    "pickaxe", -- 鹤嘴锄
    "goldenpickaxe", -- 黄金鹤嘴锄
    "multitool_axe_pickaxe", -- 多用斧镐
    "hammer", -- 锤子
    "shovel", -- 铲子
    "goldenshovel", -- 黄金铲子
    "pitchfork", -- 干草叉
    "goldenpitchfork", -- 黄金干草叉
    "farm_hoe", -- 园艺锄
    "golden_farm_hoe", -- 黄金园艺锄
    "bugnet", -- 捕虫网
    "thulecitebugnet", -- 铥矿捕虫网
    "wortox_nabbag", -- 强抢袋
    "brush", -- 刷子
    "oar", -- 桨
    "oar_driftwood", -- 浮木桨
    "yotd_oar", -- 利爪船桨
    "oar_monkey", -- 战桨
    "malbatross_beak", -- 邪天翁喙
    "wateringcan", -- 浇水壶
    "premiumwateringcan", -- 鸟嘴壶
    "fishingrod", -- 淡水钓竿
    "oceanfishingrod", -- 海钓竿
    "reskin_tool", -- 清洁扫把
    
    "wurt_swampitem_lunar", -- 光芒投泥带
    "wurt_swampitem_shadow", -- 绝望投泥带

    
    "bomb_lunarplant", -- 亮茄炸弹
    "pickaxe_lunarplant", -- 亮茄粉碎者
    "shovel_lunarplant", -- 亮茄锄铲
    
    "icestaff", -- 冰魔杖
    "yellowstaff", -- 唤星者魔杖
    "opalstaff", -- 唤月者魔杖
    "orangestaff", -- 懒人魔杖
    "greenstaff", -- 拆解魔杖
    "firestaff", -- 火魔杖
    "king_cane", -- 国王魔杖/King's Staff
    "queen_torch", -- 女王火炬/Queen's Torch

    "gnarwail_horn", -- 一角鲸的角
    "whip", -- 三尾猫鞭
    "winona_telebrella", -- 传送伞
    "bernie_inactive", -- 伯尼
    "rabbitkingspear", -- 兔王棍
    "bullkelp_root", -- 公牛海带茎
    "bootleg", -- 出逃腿靴
    "trident", -- 刺耳三叉戟
    "merm_tool_upgraded", -- 不那么劣质的工具
    "merm_tool", -- 劣质工具

    "blowdart_pipe", -- 吹箭
    "blowdart_fire", -- 火焰吹箭
    "blowdart_sleep", -- 催眠吹箭
    "blowdart_yellow", -- 雷电吹箭

    "dumbbell", -- 哑铃
    "dumbbell_redgem", -- 火铃
    "dumbbell_golden", -- 黄金哑铃
    "dumbbell_marble", -- 大理石哑铃
    "dumbbell_heat", -- 热铃
    "dumbbell_bluegem", -- 冰铃
    "dumbbell_gem", -- 宝石哑铃
    
    "houndstooth_blowpipe", -- 嚎弹炮
    "boomerang", -- 回旋镖
    "staff_tornado", -- 天气风向标
    "spear_wathgrithr_lightning", -- 奔雷矛
    "wathgrithr_shield", -- 战斗圆盾
    "shieldofterror", -- 恐怖盾牌
    "gelblob_bottle", -- 恶液罐
    "spear_wathgrithr", -- 战斗长矛
    "compass", -- 指南针
    "nightstick", -- 晨星锤
    "nightsword", -- 暗夜剑
    "cutless", -- 木头短剑
    "walking_stick", -- 木手杖
    "fence_rotator", -- 栅栏击剑
    "cane", -- 步行手杖

    "thurible", -- 暗影香炉
    "waterballoon", -- 水球
    "firepen", -- 火焰笔
    "hambat", -- 火腿棒
    "glasscutter", -- 玻璃刀
    "lighter", -- 薇洛的打火机
    "batbat", -- 蝙蝠棒
    "tentaclespike", -- 触手尖刺
    "pocketwatch_weapon", -- 警钟
    "ruins_bat", -- 铥矿棒
    "spear", -- 长矛
    "beeswax_spray", -- 防腐喷雾
    "umbrella", -- 雨伞
    "saddlehorn", -- 鞍角
    "chum", -- 鱼食
    "mosquitobomb", -- 蚊子炸弹
    "sleepbomb", -- 睡袋
    
    "voidcloth_scythe", -- 暗影收割者
    "telestaff", -- 传送魔杖
    "sword_lunarplant", -- 亮茄剑
    "voidcloth_umbrella", -- 暗影伞
    -- "shadow_battleaxe", -- 暗影槌
    -- "moonstorm_static_catcher", -- 静电约束仪
    -- "waterplant_bomb", -- 种壳
    -- "balloonspeed", -- 迅捷气球
    -- "balloon", -- 气球
    -- "balloonparty", -- 派对气球

    -- 这两个都有切换皮肤的报错问题,传送魔杖只需要增加传送组件,但是充能奔雷矛就麻烦多了,搁置
    -- "spear_wathgrithr_lightning_charged", -- 充能奔雷矛
    
    -- 这几个因为动画特殊,所以无法显示手持的样子
    -- "staff_lunarplant", -- 亮茄魔杖
    -- "slingshot", -- 可靠的弹弓
    -- "gestalt_cage", -- 幻灵捕获机
    -- "lantern", -- 提灯
    -- "redlantern", -- 红灯笼
    -- "voidcloth_boomerang", -- 阴郁回旋镖

    -- 不知道为什么没显示手持,明明没问题
    -- "handpillow_petals", -- 花朵枕头
    -- "handpillow_kelp", -- 海带枕头
    -- "handpillow_steelwool", -- 钢丝绵枕头
    -- "handpillow_beefalowool", -- 皮弗娄牛毛枕头

}
config.shared_head_prefabs = 
{
    "strawhat", "flowerhat", "earmuffshat", -- 初始的制作材料的三个物品
    "tophat", -- 高礼帽
    "skeletonhat", -- 骨头头盔
    "cookiecutterhat", -- 饼干切割机帽子
    "mask_sagehat", "mask_halfwithat", "mask_toadyhat", -- 面具
    "rainhat", -- 雨帽
    "ruinshat", -- 铥矿皇冠
    "walrushat", -- 贝雷帽
    "scrap_monoclehat", -- 视界扩展器
    "watermelonhat", -- 西瓜帽
    "spiderhat", -- 蜘蛛帽
    "hivehat", --蜂王冠
    "red_mushroomhat", "green_mushroomhat", "blue_mushroomhat", -- 红绿蓝蘑菇帽
    "monkey_mediumhat", -- 船长的三角帽
    "slurtlehat", -- 背壳头盔
    "mermhat", -- 聪明的伪装
    "plantregistryhat", "nutrientsgoggleshat", -- 耕作先驱帽/高级耕作先驱帽
    "featherhat", -- 羽毛帽
    "wathgrithr_improvedhat", -- 统帅头盔
    "dreadstonehat", -- 绝望石头盔
    "woodcarvedhat", -- 硬木帽
    "minerhat", -- 矿工帽
    "nightcaphat", -- 睡帽
    "eyemaskhat", -- 眼面具
    "eyebrellahat", -- 眼球伞
    "roseglasseshat", -- 玫瑰色眼镜
    "catcoonhat", -- 猫帽
    "beefalohat", -- 牛角帽
    "batnosehat", -- 牛奶帽
    "bushhat", -- 灌木丛帽
    "kelphat", -- 海花环
    "monkey_smallhat", -- 海盗头巾
    "polly_rogershat", -- 波莉·罗杰的帽子
    "mermarmorhat", -- 沼泽斗士头盔
    "mermarmorupgradedhat", -- 沼泽战士头盔
    "deserthat", -- 沙漠护目镜
    "balloonhat", -- 气球帽
    "footballhat", -- 橄榄球头盔
    "walterhat", -- 松树先锋队帽子
    "moon_mushroomhat", -- 月亮蘑菇帽
    "goggleshat", -- 时髦的护目镜
    "scraphat", -- 拾荒尖帽
    "wathgrithrhat", -- 战斗头盔
    "mask_dollhat", "mask_dollbrokenhat", "mask_dollrepairedhat", "mask_blacksmithhat",
         "mask_kinghat", "mask_mirrorhat", "mask_foolhat", "mask_queenhat", "mask_treehat", -- 戏服
    "ghostflowerhat", -- 幽魂花冠
    "dragonheadhat", "dragonbodyhat", "dragontailhat", -- 幸运兽脑袋/躯体/尾巴
    "alterguardianhat", -- 启迪之冠
    "antlionhat", -- 刮地皮头盔
    "icehat", -- 冰帽
    "winterhat", -- 冬帽
    "beehat", -- 养蜂帽

    
    "shadow_thrall_parasitehat", -- 虚空面具
    "rabbithat", -- 洞穴花环
    "voidclothhat", -- 虚空风帽
    "inspectacleshat", -- 检查专用镜
    "lunarplanthat", -- 亮茄头盔
    "wagpunkhat", -- W.A.R.B.I.S.头戴齿轮
}

config.tool_skins = {
    axe = {
        axe = true,
        goldenaxe = true,
        moonglassaxe = true,
        lucy = true,
        multitool_axe_pickaxe = true,
        shadow_battleaxe = true,
    },
    pickaxe = {
        pickaxe = true,
        goldenpickaxe = true,
        multitool_axe_pickaxe = true,
        pickaxe_lunarplant = true,
    },
    hammer = {
        hammer = true,
        pickaxe_lunarplant = true,
    },
    shovel = {
        shovel = true,
        goldenshovel = true,
        shovel_lunarplant = true,
    },
    pitchfork = {
        pitchfork = true,
        goldenpitchfork = true,
    },
    farm_hoe = {
        farm_hoe = true,
        golden_farm_hoe = true,
    },
    bugnet = {
        bugnet = true,
        thulecitebugnet = true,
        wortox_nabbag = true,
    },
    oar = {
        oar = true,
        oar_driftwood = true,
        yotd_oar = true,
        oar_monkey = true,
        malbatross_beak = true,
    },
    orangestaff = {
        orangestaff = true,
    },
    wateringcan = {
        wateringcan = true,
        premiumwateringcan = true,
    },
    fishingrod = {
        fishingrod = true,
        oceanfishingrod = true, -- 海钓竿外观也归到合并后的吞噬者钓竿形态下
    },
    brush = {
        brush = true,
    },
    greenstaff = {
        greenstaff = true,
    },
    yellowstaff = {
        yellowstaff = true,
    },
    opalstaff = {
        opalstaff = true,
    },
    telestaff = {
        telestaff = true,
    },
    scythe = {
        voidcloth_scythe = true,
    },
    trident = {
        trident = true,
    },
    mult_four = { -- 多功能四合一可以使用对应工具的皮肤
        multitool_axe_pickaxe = true,
        axe = true,
        goldenaxe = true,
        moonglassaxe = true,
        lucy = true,
        shadow_battleaxe = true,
        
        shovel = true,
        goldenshovel = true,
        shovel_lunarplant = true,

        pickaxe = true,
        goldenpickaxe = true,
        pickaxe_lunarplant = true,
        
        hammer = true,
    }
}

-- 用于解锁工具的时候排序
config.ordered_tools = {
    "weapon",       -- 小风扇/初始武器
    "axe",          -- 斧头
    "pickaxe",      -- 鹤嘴锄/镐
    "hammer",       -- 锤子
    "shovel",       -- 铲子
    "mult_four",    -- 四合一工具（斧镐锤铲）
    "bugnet",       -- 捕虫网
    "farm_hoe",     -- 园艺锄
    "pitchfork",    -- 干草叉
    "brush",        -- 刷子
    "oar",          -- 船桨
    "scythe",       -- 镰刀
    "orangestaff",  -- 懒人魔杖
    "wateringcan",  -- 浇水壶
    "fishingrod",   -- 吞噬者钓竿（原淡水钓竿+海钓竿合并）
    "yellowstaff",  -- 唤星者魔杖
    "opalstaff",    -- 唤月者魔杖
    "greenstaff",   -- 拆解魔杖
    "telestaff",    -- 传送魔杖
    "trident"       -- 三叉戟
}

-- 工具轮盘，切换工具形态，抄的勋章的暗影工具
config.tool_spellbook = {
	{--小风扇，当做武器的初始皮肤
        name = "weapon",
		str=STRINGS.DEVOURER_HAND_TOOL.WEAPON,
		image="minifan",--物品栏贴图名
		bank="minifan",
		build="minifan",
		anim="idle",
        swap = "swap_minifan",
        atlas = "images/devourer_hand_spell.xml",
		normal="spear.tex",--选项贴图
		actionfn = function(inst, devourerhand)
            inst.AddWeapon(inst, devourerhand)
        end,--动作
		clearfn=function(inst, is_broken)--清除工具信息
            inst.ClearWeapon(inst, is_broken)
        end,
        checkfn=function(inst, devourerhand)
            return true
        end
	},
	{--斧头
        name = "axe",
		str=STRINGS.DEVOURER_HAND_TOOL.AXE,
		image="axe",--物品栏贴图名
		bank="axe",
		build="axe",
		anim="idle",
        swap = "swap_axe",
        atlas = "images/devourer_hand_spell.xml",
		normal="axe.tex",--选项贴图
		actionfn = function(inst, devourerhand)
            local stats = devourerhand and devourerhand.stats or {}
            inst.components.tool:SetAction(ACTIONS.CHOP, TUNING.DEVOURER.HAND.EFFICIENCY + (stats.axe_work or 0)) -- 斧头工作效率
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.CHOP, TUNING.DEVOURER.HAND.CONSUME.CHOP) -- 砍树（斧头）
            end
        end,--动作
		clearfn=function(inst, is_broken)--清除工具信息
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.CHOP, nil) -- 砍树（斧头）
            end
        end,
	},
	{--鹤嘴锄
        name = "pickaxe",
		str=STRINGS.DEVOURER_HAND_TOOL.PICKAXE,
		image="pickaxe",
		bank="pickaxe",
		build="pickaxe",
		anim="idle",
        swap = "swap_pickaxe",
        atlas = "images/devourer_hand_spell.xml",
		normal="pickaxe.tex",
		actionfn = function(inst, devourerhand)
            local stats = devourerhand and devourerhand.stats or {}
            inst.components.tool:SetAction(ACTIONS.MINE, TUNING.DEVOURER.HAND.EFFICIENCY + (stats.pickaxe_work or 0)) -- 镐子工作效率
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.MINE, TUNING.DEVOURER.HAND.CONSUME.MINE) -- 挖矿（镐子）
            end
        end,--动作
		clearfn=function(inst, is_broken)--清除工具信息
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.MINE, nil)
            end
        end,
	},
	{--锤子
        name = "hammer",
		str=STRINGS.DEVOURER_HAND_TOOL.HAMMER,
		image="hammer",
		bank="hammer",
		build="swap_hammer",
		anim="idle",
        swap = "swap_hammer",
        atlas = "images/devourer_hand_spell.xml",
		normal="hammer.tex",
		actionfn = function(inst, devourerhand)
            local stats = devourerhand and devourerhand.stats or {}
            inst.components.tool:SetAction(ACTIONS.HAMMER, TUNING.DEVOURER.HAND.EFFICIENCY + (stats.hammer_work or 0)) -- 锤子工作效率
            if not inst:HasTag("hammer") then
                inst:AddTag("hammer")
            end
            if inst:HasTag("sharp") then
                inst:RemoveTag("sharp")
            end
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.HAMMER, TUNING.DEVOURER.HAND.CONSUME.HAMMER) -- 锤击（锤子）
            end
            -- 能力勋章·月光玻璃锤：追加月光破坏动作（月光时由 devourer_medal_compat 挂 MEDALHAMMER_tool 标签，
            -- 右键特殊破坏 MEDALSPECIALHAMMER 由勋章的组件动作自动识别）
            if stats.moon_hammer and ACTIONS.MEDALHAMMER ~= nil then
                inst.components.tool:SetAction(ACTIONS.MEDALHAMMER, 1)
                if inst.components.finiteuses then
                    inst.components.finiteuses:SetConsumption(ACTIONS.MEDALHAMMER, 1)
                end
            end
        end,--动作
		clearfn=function(inst, is_broken)--清除工具信息
            if not inst:HasTag("sharp") then
                inst:AddTag("sharp")
            end
            if inst:HasTag("hammer") then
                inst:RemoveTag("hammer")
            end
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.HAMMER, nil) -- 锤子
                if ACTIONS.MEDALHAMMER ~= nil then
                    inst.components.finiteuses:SetConsumption(ACTIONS.MEDALHAMMER, nil)
                end
            end
        end,
	},
	{--铲子
        name = "shovel",
		str=STRINGS.DEVOURER_HAND_TOOL.SHOVEL,
		image="shovel",
		bank="shovel",
		build="shovel",
		anim="idle",
        swap = "swap_shovel",
        atlas = "images/devourer_hand_spell.xml",
		normal="shovel.tex",
		actionfn = function(inst, devourerhand)
            local stats = devourerhand and devourerhand.stats or {}
            inst.components.tool:SetAction(ACTIONS.DIG, TUNING.DEVOURER.HAND.EFFICIENCY + (stats.shovel_work or 0)) -- 铲子工作效率   
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.DIG, TUNING.DEVOURER.HAND.CONSUME.DIG) -- 挖掘（铲子）
            end
            -- 能力勋章·月光玻璃铲：追加月光移植 / 普通移植动作（月光时由 devourer_medal_compat 挂 MEDALTRANSPLANT_tool 等）
            if stats.moon_shovel and ACTIONS.MEDALTRANSPLANT ~= nil and ACTIONS.MEDALNORMALTRANSPLANT ~= nil then
                inst.components.tool:SetAction(ACTIONS.MEDALTRANSPLANT, 1)
                inst.components.tool:SetAction(ACTIONS.MEDALNORMALTRANSPLANT, 1)
                if inst.components.finiteuses then
                    inst.components.finiteuses:SetConsumption(ACTIONS.MEDALTRANSPLANT, 1)
                    inst.components.finiteuses:SetConsumption(ACTIONS.MEDALNORMALTRANSPLANT, 1)
                end
            end
        end,--动作
		clearfn=function(inst, is_broken)--清除工具信息
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.DIG, nil)
                if ACTIONS.MEDALTRANSPLANT ~= nil then
                    inst.components.finiteuses:SetConsumption(ACTIONS.MEDALTRANSPLANT, nil)
                end
                if ACTIONS.MEDALNORMALTRANSPLANT ~= nil then
                    inst.components.finiteuses:SetConsumption(ACTIONS.MEDALNORMALTRANSPLANT, nil)
                end
            end
        end,
	},
	{   -- 斧镐锤铲
        name = "mult_four",
		str=STRINGS.DEVOURER_HAND_TOOL.MULT_FOUR,
		image="multitool_axe_pickaxe",
		bank="multitool_axe_pickaxe",
		build="multitool_axe_pickaxe",
		anim="idle",
        swap = "swap_multitool_axe_pickaxe",
        atlas = "images/devourer_hand_spell.xml",
		normal="multitool_axe_pickaxe.tex",
		actionfn = function(inst, devourerhand)
            local stats = devourerhand and devourerhand.stats or {}
            inst.components.tool:SetAction(ACTIONS.CHOP, TUNING.DEVOURER.HAND.EFFICIENCY + (stats.axe_work or 0)) -- 斧头工作效率
            inst.components.tool:SetAction(ACTIONS.DIG, TUNING.DEVOURER.HAND.EFFICIENCY + (stats.shovel_work or 0)) -- 铲子工作效率   
            inst.components.tool:SetAction(ACTIONS.MINE, TUNING.DEVOURER.HAND.EFFICIENCY + (stats.pickaxe_work or 0)) -- 镐子工作效率
            inst.components.tool:SetAction(ACTIONS.HAMMER, TUNING.DEVOURER.HAND.EFFICIENCY + (stats.hammer_work or 0)) -- 锤子工作效率
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.CHOP, TUNING.DEVOURER.HAND.CONSUME.CHOP) -- 砍树（斧头）
                inst.components.finiteuses:SetConsumption(ACTIONS.MINE, TUNING.DEVOURER.HAND.CONSUME.MINE) -- 挖矿（镐子）
                inst.components.finiteuses:SetConsumption(ACTIONS.DIG, TUNING.DEVOURER.HAND.CONSUME.DIG) -- 挖掘（铲子）
                inst.components.finiteuses:SetConsumption(ACTIONS.HAMMER, TUNING.DEVOURER.HAND.CONSUME.HAMMER) -- 锤击（锤子）
            end
            -- 四合一也带 "hammer" 标签：敲鼹鼠/龙虾等 whackable 目标时，原版按"手持物有 hammer 标签"放行（见 componentactions 的 weapon 判定）
            if not inst:HasTag("hammer") then
                inst:AddTag("hammer")
            end
            -- 能力勋章·月光玻璃铲/锤：四合一同时承担铲和锤（解锁四合一后单独的铲/锤形态会被隐藏）
            if stats.moon_shovel and ACTIONS.MEDALTRANSPLANT ~= nil and ACTIONS.MEDALNORMALTRANSPLANT ~= nil then
                inst.components.tool:SetAction(ACTIONS.MEDALTRANSPLANT, 1)
                inst.components.tool:SetAction(ACTIONS.MEDALNORMALTRANSPLANT, 1)
                if inst.components.finiteuses then
                    inst.components.finiteuses:SetConsumption(ACTIONS.MEDALTRANSPLANT, 1)
                    inst.components.finiteuses:SetConsumption(ACTIONS.MEDALNORMALTRANSPLANT, 1)
                end
            end
            if stats.moon_hammer and ACTIONS.MEDALHAMMER ~= nil then
                inst.components.tool:SetAction(ACTIONS.MEDALHAMMER, 1)
                if inst.components.finiteuses then
                    inst.components.finiteuses:SetConsumption(ACTIONS.MEDALHAMMER, 1)
                end
            end
        end,--动作
		clearfn=function(inst, is_broken)--清除工具信息
            if inst:HasTag("hammer") then
                inst:RemoveTag("hammer")
            end
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.CHOP, nil)
                inst.components.finiteuses:SetConsumption(ACTIONS.MINE, nil)
                inst.components.finiteuses:SetConsumption(ACTIONS.DIG, nil)
                inst.components.finiteuses:SetConsumption(ACTIONS.HAMMER, nil)
                if ACTIONS.MEDALTRANSPLANT ~= nil then
                    inst.components.finiteuses:SetConsumption(ACTIONS.MEDALTRANSPLANT, nil)
                end
                if ACTIONS.MEDALNORMALTRANSPLANT ~= nil then
                    inst.components.finiteuses:SetConsumption(ACTIONS.MEDALNORMALTRANSPLANT, nil)
                end
                if ACTIONS.MEDALHAMMER ~= nil then
                    inst.components.finiteuses:SetConsumption(ACTIONS.MEDALHAMMER, nil)
                end
            end
        end,
        checkfn=function(inst, devourerhand) -- 多用斧稿+同时解锁斧头、镐子、铲子、锤子
            local stats = devourerhand and devourerhand.stats or {}
            local check = stats and stats.mult_four and stats.axe and stats.shovel and stats.pickaxe and stats.hammer
            if not check then
                return false, STRINGS.DEVOURER_HAND_TOOL.SWITCH.mult_four_disabled
            end
            return true
        end
	},
	{--捕虫网
        name = "bugnet",
		str=STRINGS.DEVOURER_HAND_TOOL.BUGNET,
		image="bugnet",
		bank="bugnet",
		build="swap_bugnet",
		anim="idle",
        swap = "swap_bugnet",
        atlas = "images/devourer_hand_spell.xml",
		normal="bugnet.tex",
		actionfn = function(inst, devourerhand)   
            inst.components.tool:SetAction(ACTIONS.NET) -- 捕捉（捕虫网）捕虫网一下抓一只，没有效率一说（应该吧）
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.NET, TUNING.DEVOURER.HAND.CONSUME.NET) -- 捕捉（捕虫网）
            end
        end,--动作
		clearfn=function(inst, is_broken)--清除工具信息
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.NET, nil) -- 捕捉
            end
        end,
	},
	{--园艺锄
        name = "farm_hoe",
		str=STRINGS.DEVOURER_HAND_TOOL.FARM_HOE,
		image="farm_hoe",
		bank="quagmire_hoe",
		build="quagmire_hoe",
		anim="idle",
		swap = {
            skin1 = "swap_quagmire_hoe", skin2 = "quagmire_hoe", default1 = "quagmire_hoe", default2 = "swap_quagmire_hoe"
        },
        atlas = "images/devourer_hand_spell.xml",
		normal="farm_hoe.tex",
		actionfn = function(inst, devourerhand)     
            -- 耕地相关组件和逻辑
            inst:AddInherentAction(ACTIONS.TILL)
            
            -- 自定义farmtiller组件，实现3*3耕地
            inst:AddComponent("farmtiller")
            
            -- 保存原始的Till方法
            local original_till = inst.components.farmtiller.Till
            
            -- 重写Till方法，实现3*3耕地
            inst.components.farmtiller.Till = function(self, pt, doer)
                -- 调用原始方法，确保基本功能正常
                original_till(self, pt, doer)
                
                -- 3*3耕地逻辑
                local cx, cy, cz = TheWorld.Map:GetTileCenterPoint(pt.x, pt.y, pt.z)
                local spacing = 1.3 -- 土堆间距
                local TILLSOIL_IGNORE_TAGS = { "NOBLOCK", "player", "FX", "INLIMBO", "DECOR", "WALKABLEPLATFORM", "soil", "devourer_hand", "flying", "companion", "_inventoryitem" }
                
                -- 清除这块地皮上多余的土堆
                local ents = TheWorld.Map:GetEntitiesOnTileAtPoint(cx, 0, cz)
                for _, ent in ipairs(ents) do
                    if ent ~= inst and ent:HasTag("soil") then
                        ent:PushEvent("collapsesoil")
                    end
                end
                
                -- 生成3*3的土堆
                for i = 0, 2 do
                    for j = 0, 2 do
                        local nx = cx + spacing * i - spacing
                        local nz = cz + spacing * j - spacing
                        
                        -- 检查位置是否可以部署
                        if TheWorld.Map:IsDeployPointClear(Vector3(nx, 0, nz), nil, GetFarmTillSpacing(), nil, nil, nil, TILLSOIL_IGNORE_TAGS) then
                            -- 生成土堆
                            local farm_soil = SpawnPrefab("farm_soil")
                            farm_soil.Transform:SetPosition(nx, 0, nz)
                            farm_soil:PushEvent("on_planted", {in_soil = true, doer = doer})
                        end
                    end
                end
            end
            
            inst:AddTag("farmtiller")
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.TILL, TUNING.DEVOURER.HAND.CONSUME.TILL) -- 耕地（园艺锄）
            end
        end,
		clearfn=function(inst, is_broken)--清除工具信息
			if inst:CanDoAction(ACTIONS.TILL) then
				inst:RemoveInherentAction(ACTIONS.TILL)
				if inst.components.farmtiller ~= nil then
					inst:RemoveComponent("farmtiller")
				end
			end
            if inst:HasTag("farmtiller") then
                inst:RemoveTag("farmtiller")
            end
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.TILL, nil) -- 锄头
            end
        end,
	},
	{--干草叉
        name = "pitchfork",
		str=STRINGS.DEVOURER_HAND_TOOL.PITCHFORK,
		image="pitchfork",
		bank="pitchfork",
		build="pitchfork",
		anim="idle",
		swap="swap_pitchfork",
        atlas = "images/devourer_hand_spell.xml",
		normal="pitchfork.tex",
		actionfn = function(inst, devourerhand)
            inst:AddInherentAction(ACTIONS.TERRAFORM)
			if inst.components.terraformer == nil then
				inst:AddComponent("terraformer")
			end
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.TERRAFORM, TUNING.DEVOURER.HAND.CONSUME.TERRAFORM) -- 草叉
            end
		end,
		clearfn=function(inst, is_broken)--清除工具信息
			--清除草叉动作
			if inst:CanDoAction(ACTIONS.TERRAFORM) then
				inst:RemoveInherentAction(ACTIONS.TERRAFORM)
				if inst.components.terraformer ~= nil then
					inst:RemoveComponent("terraformer")
				end
			end
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.TERRAFORM, nil) -- 草叉
            end
		end,
	},
	{--刷子
        name = "brush",
		str=STRINGS.DEVOURER_HAND_TOOL.BRUSH,
		image="brush",
        bank = "beefalobrush", 
        build = "beefalobrush", 
		anim="idle",
        swap = "swap_beefalobrush", 
        atlas = "images/devourer_hand_spell.xml",
		normal="brush.tex",
		actionfn = function(inst, devourerhand)
            if not inst.components.brush then
                inst:AddComponent("brush")
            end
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.BRUSH, TUNING.DEVOURER.HAND.CONSUME.BRUSH)
            end
		end,
		clearfn=function(inst, is_broken)--清除工具信息
            if inst.components.brush then
                inst:RemoveComponent("brush")
            end
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.BRUSH, nil)
            end
		end,
	},
	{--船桨
        name = "oar",
		str=STRINGS.DEVOURER_HAND_TOOL.OAR,
		image="oar",
		bank="oar",
		build="oar",
		anim="idle",
		swap="swap_oar",
        atlas = "images/devourer_hand_spell.xml",
		normal="oar.tex",
		actionfn = function(inst, devourerhand)
            local stats = devourerhand and devourerhand.stats or {}
            if not inst:HasTag("allow_action_on_impassable") then
	            inst:AddTag("allow_action_on_impassable")
            end
            if not inst.components.oar then
                inst:AddComponent("oar")
            end
            inst.components.oar.force = TUNING.DEVOURER.HAND.OAR.BaseForce * (1 + (stats.oar_work or 0))
            inst.components.oar.max_velocity = 3 -- 划船速度上限
            inst.components.finiteuses:SetConsumption(ACTIONS.ROW, TUNING.DEVOURER.HAND.CONSUME.OAR.BASE)
            inst.components.finiteuses:SetConsumption(ACTIONS.ROW_CONTROLLER, TUNING.DEVOURER.HAND.CONSUME.OAR.BASE)
            inst.components.finiteuses:SetConsumption(ACTIONS.ROW_FAIL, TUNING.DEVOURER.HAND.CONSUME.OAR.FAIL) --划船过快失败消耗的耐久
            inst.components.finiteuses:SetModifyUseConsumption(inst.tool_OarUseModifier) -- 如果有特殊标签，则划船耐久度消耗减半
		end,
		clearfn=function(inst, is_broken)--清除工具信息
            if inst.components.oar ~= nil then
                inst:RemoveComponent("oar")
            end
            if inst:HasTag("allow_action_on_impassable") then
	            inst:RemoveTag("allow_action_on_impassable")
            end
            if inst.components.finiteuses.modifyuseconsumption then -- 去除特殊处理方法的代码
                inst.components.finiteuses.modifyuseconsumption = nil
            end
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.ROW, nil) -- 划船
                inst.components.finiteuses:SetConsumption(ACTIONS.ROW_CONTROLLER, nil) -- 划船控制
                inst.components.finiteuses:SetConsumption(ACTIONS.ROW_FAIL, nil) --划船过快失败消耗的耐久
                inst.components.finiteuses:SetModifyUseConsumption(nil) -- 如果有特殊标签，则划船耐久度消耗减半
            end
		end,
	},
	{--镰刀
        name = "scythe",
		str=STRINGS.DEVOURER_HAND_TOOL.SCYTHE,
		-- image="voidcloth_scythe",
        image = "voidcloth_scythe",
        bank = "scythe_voidcloth",
        build = "scythe_voidcloth", 
		anim="idle",
        loop=true,
        swap = {
            skin1 = "swap_scythe", skin2 = "scythe_voidcloth", default1 = "scythe_voidcloth", default2 = "swap_scythe"
        },
        atlas = "images/devourer_hand_spell.xml",
		normal="voidcloth_scythe.tex",
		actionfn = function(inst, devourerhand)
            inst.components.tool:SetAction(ACTIONS.SCYTHE) -- 设置镰刀专属动作
            inst.DoScythe = inst.tool_DoScythe
            if inst.components.finiteuses then
	            inst.components.finiteuses:SetConsumption(ACTIONS.SCYTHE, TUNING.DEVOURER.HAND.CONSUME.SCYTHE)-- 收割（镰刀）
            end
		end,
		clearfn=function(inst, is_broken)--清除工具信息
            inst.DoScythe = nil
            if inst.components.finiteuses then
                inst.components.finiteuses:SetConsumption(ACTIONS.SCYTHE, nil)
            end
		end,
	},
	{--懒人魔杖
        name = "orangestaff",
		str=STRINGS.DEVOURER_HAND_TOOL.ORANGESTAFF,
		image="orangestaff",
        bank = "staffs", 
        build = "staffs", 
        anim = "orangestaff",
        swap = {
            skin1 = "swap_orangestaff", skin2 = "swap_staffs", default1 = "swap_staffs", default2 = "swap_orangestaff"
        }, 
        atlas = "images/devourer_hand_spell.xml",
		normal="orangestaff.tex",
		actionfn = function(inst, devourerhand)
            if not inst.components.blinkstaff then
                inst:AddComponent("blinkstaff")
            end
            if not inst:HasTag("devourer_orangestaff") then
                inst:AddTag("devourer_orangestaff")
            end
            inst.components.reticule.twinstickrange = 15
            inst.spelltype = nil
            inst.components.blinkstaff:SetFX("sand_puff_large_front", "sand_puff_large_back")
            inst.components.blinkstaff.onblinkfn = inst.tool_onblink
		end,
		clearfn=function(inst, is_broken)--清除工具信息
            if inst.components.blinkstaff then
                inst:RemoveComponent("blinkstaff")
            end
            if inst:HasTag("devourer_orangestaff") then
                inst:RemoveTag("devourer_orangestaff")
            end
		end,
	},
	{--浇水壶
        name = "wateringcan",
		str=STRINGS.DEVOURER_HAND_TOOL.WATERINGCAN,
		image="wateringcan",
		bank="wateringcan",
		build="wateringcan",
		anim="idle",
		swap="swap_wateringcan",
        atlas = "images/devourer_hand_spell.xml",
		normal="wateringcan.tex",
		actionfn = function(inst, devourerhand)
            if not inst:HasTag("wateringcan") then
                inst:AddTag("wateringcan")
            end
            inst:AddComponent("wateryprotection")
            inst.components.wateryprotection.extinguishheatpercent = TUNING.WATERINGCAN_EXTINGUISH_HEAT_PERCENT
            inst.components.wateryprotection.temperaturereduction = TUNING.WATERINGCAN_TEMP_REDUCTION
            inst.components.wateryprotection.witherprotectiontime = TUNING.WATERINGCAN_PROTECTION_TIME
            inst.components.wateryprotection.addwetness = TUNING.WATERINGCAN_WATER_AMOUNT
            inst.components.wateryprotection.protection_dist = TUNING.WATERINGCAN_PROTECTION_DIST
            inst.components.wateryprotection:AddIgnoreTag("player")
            inst.components.wateryprotection.onspreadprotectionfn = inst.tool_wateringcan_onuse

            inst:AddComponent("fillable")
            inst.components.fillable.overrideonfillfn = inst.tool_wateringcan_OnFill
            inst.components.fillable.showoceanaction = true
            inst.components.fillable.acceptsoceanwater = false
            inst.components.fillable.oceanwatererrorreason = "UNSUITABLE_FOR_PLANTS"

            if inst.components.finiteuses then
	            inst.components.finiteuses:SetConsumption(ACTIONS.WATER_TOSS, TUNING.DEVOURER.HAND.CONSUME.WATERINGCAN)-- 浇水
            end
		end,
		clearfn=function(inst, is_broken)--清除工具信息
            if is_broken then return end -- 浇水壶的耐久没了，就不能去掉组件，不然没法通过装水补充耐久
            if inst.components.wateryprotection then
                inst:RemoveComponent("wateryprotection")
            end
            if inst.components.fillable then
                inst:RemoveComponent("fillable")
            end
            if inst:HasTag("wateringcan") then
                inst:RemoveTag("wateringcan")
            end
            if inst.components.finiteuses then
	            inst.components.finiteuses:SetConsumption(ACTIONS.WATER_TOSS, nil)-- 浇水
            end
		end,
	},
	{--吞噬者钓竿（原淡水鱼竿 + 海钓竿合并；吞任意一种即解锁，能力按已吞噬的工具分别启用）
        name = "fishingrod",
		str=STRINGS.DEVOURER_HAND_TOOL.FISHINGROD,
		image="fishingrod",
		bank="fishingrod",
		build="fishingrod",
		anim="idle",
		swap="fishingrod",
        atlas = "images/devourer_hand_spell.xml",
		normal="fishingrod.tex",
		checkfn = function(inst, devourerhand)
            local stats = devourerhand and devourerhand.stats or {}
            if not (stats.fishingrod or stats.oceanfishingrod) then
                return false, STRINGS.DEVOURER_HAND_TOOL.SWITCH.fishingrod_disabled
            end
            return true
        end,
		actionfn = function(inst, devourerhand)
            local stats = devourerhand and devourerhand.stats or {}
            local has_freshwater = stats.fishingrod and true or false   -- 淡水钓竿/玻璃钓竿（都可淡水钓）
            local has_glass = stats.glass_rod and true or false         -- 能力勋章·玻璃钓竿
            local has_ocean = stats.oceanfishingrod and true or false   -- 海钓竿

            if not inst:HasTag("allow_action_on_impassable") then
	            inst:AddTag("allow_action_on_impassable")
            end

            -- 淡水钓（池塘）
            if has_freshwater or has_glass then
                if not inst.components.fishingrod then
                    inst:AddComponent("fishingrod")
                end
                if not inst:HasTag("devourer_fishingrod") then
                    inst:AddTag("devourer_fishingrod")
                end
                inst:RemoveEventCallback("fishingcollect", inst.tool_onfished)
                inst:ListenForEvent("fishingcollect", inst.tool_onfished) -- 钓鱼耐久消耗
                inst.components.finiteuses.onfinished = nil
                -- 玻璃钓竿：等待时间基数用勋章原值(2~38)，否则原版(4~40)；两者都吃 fishtime 减免
                local base_min = 4
                local base_max = 40
                if has_glass then
                    local medal_tuning = rawget(GLOBAL, "TUNING_MEDAL")
                    local rod_tuning = medal_tuning ~= nil and medal_tuning.MEDAL_FISHINGROD or nil
                    base_min = (rod_tuning ~= nil and rod_tuning.WAIT_TIME_MIN) or 2
                    base_max = (rod_tuning ~= nil and rod_tuning.WAIT_TIME_MAX) or 38
                end
                local minWaitTime = math.max(1, base_min * (1-(stats.fishtime or 0)))
                local maxWaitTime = math.max(1, base_max * (1-(stats.fishtime or 0)))
                -- 僵持时间（咬钩后收线窗口）：基础 0~5，再叠 stats.straintime（秒，两端同加）；来源物品可各自提供
                local strain_add = stats.straintime or 0
                local minStrainTime = 0 + strain_add
                local maxStrainTime = math.max(1, 5 * (1-(stats.fishtime or 0))) + strain_add
                inst.components.fishingrod:SetWaitTimes(minWaitTime, maxWaitTime)
                inst.components.fishingrod:SetStrainTimes(minStrainTime, maxStrainTime)
            elseif inst.components.fishingrod then
                -- 只吞了海钓竿：不需要淡水钓组件
                inst:RemoveComponent("fishingrod")
                inst:RemoveEventCallback("fishingcollect", inst.tool_onfished)
            end

            -- 海钓（抛竿）
            if has_ocean then
                if not inst:HasTag("accepts_oceanfishingtackle") then
                    inst:AddTag("accepts_oceanfishingtackle")
                end
                if not inst:HasTag("devourer_ocean_fishing") then
                    inst:AddTag("devourer_ocean_fishing")
                end
                inst.components.reticule.twinstickrange = TUNING.OCEANFISHING_TACKLE.BASE.dist_max
                if not inst.components.oceanfishingrod then
                    inst:AddComponent("oceanfishingrod")
                end
                inst.components.oceanfishingrod:SetDefaults("oceanfishingbobber_none_projectile", TUNING.OCEANFISHING_TACKLE.BASE, TUNING.OCEANFISHING_LURE.HOOK, {build = "oceanfishing_hook", symbol = "hook"})
                inst.components.oceanfishingrod.oncastfn = inst.tool_ocean_OnStartedFishing
                inst.components.oceanfishingrod.ondonefishing = inst.tool_ocean_OnDoneFishing
                inst.components.oceanfishingrod.onnewtargetfn = inst.tool_ocean_OnHookedSomething
                inst.components.oceanfishingrod.gettackledatafn = inst.tool_ocean_GetTackle

                inst:RemoveEventCallback("itemget", inst.tool_ocean_OnTackleChanged)
                inst:RemoveEventCallback("itemlose", inst.tool_ocean_OnTackleChanged)
                inst:RemoveEventCallback("fishcaught", inst.tool_ocean_fishcaught)
                inst:ListenForEvent("itemget", inst.tool_ocean_OnTackleChanged)
                inst:ListenForEvent("itemlose", inst.tool_ocean_OnTackleChanged)
                inst:ListenForEvent("fishcaught", inst.tool_ocean_fishcaught)
            else
                -- 没吞海钓竿：移除海钓组件与标签（初始化时默认挂上的那个也清掉）
                inst:RemoveEventCallback("itemget", inst.tool_ocean_OnTackleChanged)
                inst:RemoveEventCallback("itemlose", inst.tool_ocean_OnTackleChanged)
                inst:RemoveEventCallback("fishcaught", inst.tool_ocean_fishcaught)
                if inst.components.oceanfishingrod then
                    inst:RemoveComponent("oceanfishingrod")
                end
                if inst:HasTag("accepts_oceanfishingtackle") then
	                inst:RemoveTag("accepts_oceanfishingtackle")
                end
                if inst:HasTag("devourer_ocean_fishing") then
	                inst:RemoveTag("devourer_ocean_fishing")
                end
            end

            -- 容器格数与开关：0(只有淡水竿) / 1(只吞玻璃竿，1格鱼饵) / 2(吞了海钓竿，浮标+鱼饵)
            if inst.tool_UpdateRodContainer ~= nil then
                inst:tool_UpdateRodContainer()
            end
		end,
		clearfn=function(inst, is_broken)--清除工具信息
            inst:RemoveEventCallback("fishingcollect", inst.tool_onfished)
            inst:RemoveEventCallback("itemget", inst.tool_ocean_OnTackleChanged) -- 移除监听
            inst:RemoveEventCallback("itemlose", inst.tool_ocean_OnTackleChanged) -- 移除监听
            inst:RemoveEventCallback("fishcaught", inst.tool_ocean_fishcaught)
            if inst.components.oceanfishingrod then
                -- 不能停止，避免Insight或者自动海钓等辅助mod报错
                -- if inst.components.oceanfishingrod.target ~= nil then
                --     inst.components.oceanfishingrod:StopFishing("linetooloose")
                -- end
                inst:RemoveComponent("oceanfishingrod")
            end
            if inst.components.fishingrod then
                inst:RemoveComponent("fishingrod")
            end
            if inst:HasTag("allow_action_on_impassable") then
                inst:RemoveTag("allow_action_on_impassable")
            end
            if inst:HasTag("accepts_oceanfishingtackle") then
	            inst:RemoveTag("accepts_oceanfishingtackle")
            end
            if inst:HasTag("devourer_ocean_fishing") then
	            inst:RemoveTag("devourer_ocean_fishing")
            end
            if inst:HasTag("devourer_fishingrod") then
                inst:RemoveTag("devourer_fishingrod")
            end
            if inst.components.container ~= nil then --切换成其他工具，需要关闭
                inst.components.container:Close()
            end
		end,
		change_checkfn = function(inst)-- 切换成其他工具时的检查函数
            -- 淡水垂钓中不允许切换
            local fishing_component = inst.components.fishingrod
            if fishing_component ~= nil and fishing_component.fisherman ~= nil then
                return false, STRINGS.DEVOURER_HAND_TOOL.SWITCH.fishingrod_use
            end
            -- 海钓抛竿/上钩中不允许切换
            local ocean_component = inst.components.oceanfishingrod
            local is_line_cast = ocean_component and ocean_component.target ~= nil 
                and ocean_component.target:IsValid()
                and (ocean_component.target:HasTag("projectile")  -- 浮标
                    or ocean_component.target.components.oceanfishable ~= nil)  -- 上钩的鱼
            if is_line_cast then
                return false, STRINGS.DEVOURER_HAND_TOOL.SWITCH.oceanfishingrod_use
            end
            return true
		end,
	},
	{--唤星者魔杖
        name = "yellowstaff",
		str=STRINGS.DEVOURER_HAND_TOOL.YELLOWSTAFF,
		image="yellowstaff",
        bank = "staffs", 
        build = "staffs", 
		anim="yellowstaff",
        swap = {
            skin1 = "swap_yellowstaff", skin2 = "swap_staffs", default1 = "swap_staffs", default2 = "swap_yellowstaff"
        }, 
        atlas = "images/devourer_hand_spell.xml",
		normal="yellowstaff.tex",
		actionfn = function(inst, devourerhand)
            if not inst:HasTag("devourer_yellowstaff") then
                inst:AddTag("devourer_yellowstaff")
            end
            inst.components.reticule.twinstickrange = 15
            inst.spelltype = nil
            inst.fxcolour = {223/255, 208/255, 69/255}
            inst.castsound = "dontstarve/common/staffteleport"
            if not inst.components.spellcaster then
                inst:AddComponent("spellcaster")
            end
            inst.components.spellcaster.canuseonpoint = true
            inst.components.spellcaster.canuseonpoint_water = true
            inst.components.spellcaster:SetSpellFn(inst.tool_createlight)
		end,
		clearfn=function(inst, is_broken)--清除工具信息
            if inst:HasTag("devourer_yellowstaff") then
                inst:RemoveTag("devourer_yellowstaff")
            end
            if inst.components.spellcaster then
                inst:RemoveComponent("spellcaster")
            end
            inst.fxcolour = nil
            inst.castsound = nil
		end,
        checkfn=function(inst, devourerhand)
            local stats = devourerhand and devourerhand.stats or {}
            return stats and stats.yellowstaff and stats.yellowstaff >= 2
        end
	},
	{--唤月者魔杖
		
        name = "opalstaff",
		str=STRINGS.DEVOURER_HAND_TOOL.OPALSTAFF,
		image="opalstaff",
        bank = "staffs", 
        build = "staffs", 
		anim="opalstaff",
        swap = {
            skin1 = "swap_opalstaff", skin2 = "swap_staffs", default1 = "swap_staffs", default2 = "swap_opalstaff"
        },
        atlas = "images/devourer_hand_spell.xml",
		normal="opalstaff.tex",
		actionfn = function(inst, devourerhand)
            if not inst:HasTag("devourer_opalstaff") then
                inst:AddTag("devourer_opalstaff")
            end
            inst.components.reticule.twinstickrange = 15
            inst.spelltype = nil
            inst.fxcolour = {64/255, 64/255, 208/255}
            inst.castsound = "dontstarve/common/staffteleport"
            if not inst.components.spellcaster then
                inst:AddComponent("spellcaster")
            end
            inst.components.spellcaster.canuseonpoint = true
            inst.components.spellcaster.canuseonpoint_water = true
            inst.components.spellcaster:SetSpellFn(inst.tool_createlight)
		end,
		clearfn=function(inst, is_broken)--清除工具信息
            if inst:HasTag("devourer_opalstaff") then
                inst:RemoveTag("devourer_opalstaff")
            end
            if inst.components.spellcaster then
                inst:RemoveComponent("spellcaster")
            end
            inst.fxcolour = nil
            inst.castsound = nil
		end,
        checkfn=function(inst, devourerhand)
            local stats = devourerhand and devourerhand.stats or {}
            return stats and stats.opalstaff and stats.opalstaff >= 2
        end
	},
	{--拆解魔杖
        name = "greenstaff",
		str=STRINGS.DEVOURER_HAND_TOOL.GREEFSTAFF,
		image="greenstaff",
        bank = "staffs", 
        build = "staffs", 
		anim="greenstaff",
        swap = {
            skin1 = "swap_greenstaff", skin2 = "swap_staffs", default1 = "swap_staffs", default2 = "swap_greenstaff"
        },
        atlas = "images/devourer_hand_spell.xml",
		normal="greenstaff.tex",
		actionfn = function(inst, devourerhand)
            if not inst:HasTag("devourer_greenstaff") then
                inst:AddTag("devourer_greenstaff")
            end

            inst.fxcolour = {51/255,153/255,51/255}
            if not inst.components.spellcaster then
                inst:AddComponent("spellcaster")
            end
            inst.components.spellcaster.canuseontargets = true
            inst.components.spellcaster.canonlyuseonrecipes = true
            inst.components.spellcaster:SetSpellFn(inst.tool_destroystructure)
		end,
		clearfn=function(inst, is_broken)--清除工具信息
            if inst:HasTag("devourer_greenstaff") then
                inst:RemoveTag("devourer_greenstaff")
            end
            if inst.components.spellcaster then
                inst:RemoveComponent("spellcaster")
            end
            inst.fxcolour = nil
		end,
        checkfn=function(inst, devourerhand)
            local stats = devourerhand and devourerhand.stats or {}
            return stats and stats.greenstaff and stats.greenstaff >= 2
        end
	},
	{--传送魔杖（功能同官方 telestaff：传送到最近的传送焦点，没焦点就随机传送）
        name = "telestaff",
		str=STRINGS.DEVOURER_HAND_TOOL.TELESTAFF,
		image="telestaff",
        bank = "staffs",
        build = "staffs",
		anim="purplestaff",
        swap = {
            skin1 = "swap_purplestaff", skin2 = "swap_staffs", default1 = "swap_staffs", default2 = "swap_purplestaff"
        },
        -- 轮盘图标用官方图集：mod 自己的 devourer_hand_spell 里没有传送魔杖的贴图
        atlas = "images/inventoryimages.xml",
		normal="telestaff.tex",
		actionfn = function(inst, devourerhand)
            if not inst:HasTag("devourer_telestaff") then
                inst:AddTag("devourer_telestaff")
            end
            inst.spelltype = nil
            inst.fxcolour = {104/255, 40/255, 121/255} -- 官方传送魔杖的紫色特效
            inst.castsound = "dontstarve/common/staffteleport"
            inst.components.reticule.twinstickrange = 15
            if not inst.components.spellcaster then
                inst:AddComponent("spellcaster")
            end
            inst.components.spellcaster:SetSpellFn(inst.tool_teleport) -- 具体实现在 devourer_hand.lua
            inst.components.spellcaster.canuseontargets = true            -- 对着目标施法
            -- 手杖本身是武器，右键生物会优先攻击，所以额外允许原地施法：
            -- 对着地面右键 = 传送自己（官方传送法杖是右键物品栏里的法杖传送自己，效果一致）
            inst.components.spellcaster.canuseonpoint = true
            inst.components.spellcaster.canusefrominventory = true
            inst.components.spellcaster.canonlyuseonlocomotorspvp = true  -- 官方：自己/PVP 下的玩家或生物
		end,
		clearfn=function(inst, is_broken)--清除工具信息
            if inst:HasTag("devourer_telestaff") then
                inst:RemoveTag("devourer_telestaff")
            end
            if inst.components.spellcaster then
                inst:RemoveComponent("spellcaster")
            end
            inst.fxcolour = nil
            inst.castsound = nil
		end,
	},
	{--三叉戟
        name = "trident",
		str=STRINGS.DEVOURER_HAND_TOOL.TRIDENT,
		image="trident",
        bank = "trident", 
        build = "trident",
        swap = "swap_trident",
        atlas = "images/devourer_hand_spell.xml",
		normal="trident.tex",
		actionfn = function(inst, devourerhand)
            if not inst:HasTag("devourer_trident") then -- 这个标签用于自己判断
                inst:AddTag("devourer_trident")
            end
            if not inst:HasTag("guitar") then -- 这个标签用于让角色做弹吉他的动作
                inst:AddTag("guitar")
            end
            if not inst:HasTag("allow_action_on_impassable") then -- 这个标签用于让角色可以在水上使用三叉戟
                inst:AddTag("allow_action_on_impassable")
            end
            if not inst.components.spellcaster then
                inst:AddComponent("spellcaster")
            end
            inst.spelltype = "MUSIC" -- 这里是为了让显示的文本变成 演奏
            inst.components.reticule.twinstickrange = 15
            inst.DoWaterExplosionEffect = inst.tool_do_water_explosion_effect
            inst.components.spellcaster:SetSpellFn(inst.tool_create_water_explosion)
            inst.components.spellcaster.canuseonpoint_water = true
		end,
		clearfn=function(inst, is_broken)--清除工具信息
            if inst:HasTag("devourer_trident") then
                inst:RemoveTag("devourer_trident")
            end
            if inst:HasTag("guitar") then
                inst:RemoveTag("guitar")
            end
            if inst:HasTag("allow_action_on_impassable") then
                inst:RemoveTag("allow_action_on_impassable")
            end
            if inst.components.spellcaster then
                inst:RemoveComponent("spellcaster")
            end
            inst.DoWaterExplosionEffect = nil
		end,
	},
}

local ICON_SCALE = .6
local ICON_RADIUS = 50

config.INIT_HAND_SPELLS ={}
config.HAND_SPELLS ={}       -- 全量列表（未过滤，仅作模板/兜底）
config.HAND_SPELL_ITEMS ={}  -- name -> 单项，供按解锁状态重建时复用

for i, v in ipairs(config.tool_spellbook) do
    local atlas = "images/inventoryimages.xml" -- 这里和normal是一起的，这是图标的路径，这里直接用官方的
    if v.atlas then -- 特殊的用特殊设置
        atlas = v.atlas
    end
	--加入动作轮盘
	local item = {
		name = v.name, -- 名字，用于按解锁状态过滤轮盘
		label = v.str,
		execute = function(inst)
			-- mod RPC 不能传实体（会报 Invalid RPC data type），只传工具名，服务端按玩家当前装备的手杖切换
			SendModRPCToServer(MOD_RPC.devourer_rpc.HandToolSwitch, v.name)
		end,
		atlas = atlas,
		normal = v.normal,
		widget_scale = ICON_SCALE,
		hit_radius = ICON_RADIUS,
	}
	table.insert(config.HAND_SPELLS, item)
	config.HAND_SPELL_ITEMS[v.name] = item
end

-- 按「已解锁工具名集合」重建轮盘列表（顺序沿用 tool_spellbook）
-- unlocked == nil 时返回全量（客户端还没收到同步前用，避免轮盘突然打不开）
function config.BuildHandSpellItems(unlocked)
    if unlocked == nil then
        return config.HAND_SPELLS
    end
    local items = {}
    for _, v in ipairs(config.tool_spellbook) do
        local item = config.HAND_SPELL_ITEMS[v.name]
        if item ~= nil and unlocked[v.name] then
            table.insert(items, item)
        end
    end
    return items
end

return config