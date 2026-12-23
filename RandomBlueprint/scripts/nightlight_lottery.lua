-- 蓝图抽取统一使用 RBUtil（scripts/rb_util.lua）
local function find_elment_intable(t, elm)
	for i, v in ipairs(t) do
		if v == elm then
			return true
		end
	end
	return false
end
-----------------------------------------
--物品换皮肤方法，从钓鱼mod中截取
local function SetSpellCB(target,player)
    if not target:IsValid() then return false end
    player = player or target.components.inventorytarget.owner
    local target_types = {}
    if PREFAB_SKINS[target.prefab] ~= nil then
        for _,target_type in pairs(PREFAB_SKINS[target.prefab]) do
            if TheInventory:CheckClientOwnership(player.userid, target_type) then
                table.insert(target_types,target_type)
            end
        end
    end
    if #target_types<=0 then
        return false
    end
    TheSim:ReskinEntity( target.GUID, target.skinname, target_types[math.random(#target_types)], nil, player.userid ) --玩家有的随机物品皮肤
end
-----------------------------------------
local Nl_materials_a = {
	"petals",--花瓣
    "foliage",--蕨叶
    "ice",--冰
    "berries","berries_juicy",--浆果
    "red_cap","green_cap","blue_cap","moon_cap",--蘑菇
    "trunk_summer","trunk_winter",--象鼻
    "asparagus","carrot","corn","dragonfruit","durian","eggplant","garlic","onion","pepper","pomegranate","potato","pumpkin","tomato","watermelon",--蔬菜
    "wormlight",--发光浆果
    "wormlight_lesser",--小发光浆果
    "royal_jelly",--蜂王浆
    "cave_banana",--洞穴香蕉
    "cactus_meat",--仙人掌肉
    "cactus_flower",--仙人掌花
    "smallmeat",--小肉
    "meat",--大肉
    "barnacle",--藤壶
    "drumstick",--鸡腿
    "monstermeat",--疯肉
    "batnose",--裸露鼻孔
    "plantmeat",--食人花肉
    "bird_egg",--鸡蛋
    "tallbirdegg",--高鸟蛋
    "fish",--鱼
    "froglegs",--蛙腿
    "batwing",--蝙蝠翅膀
    "honey",--蜂蜜
    "butter",--黄油
    "milkywhites",--乳白物
    "goatmilk",--羊奶
    "fig",--无花果
    "oceanfish_small_1_inv","oceanfish_small_2_inv","oceanfish_small_3_inv","oceanfish_small_4_inv","oceanfish_small_5_inv",
    "oceanfish_medium_1_inv","oceanfish_medium_2_inv","oceanfish_medium_3_inv","oceanfish_medium_4_inv","oceanfish_medium_5_inv",--海鱼
	------------------------------------------------
	"log",--木头
    "charcoal",--木炭
    "flint",--燧石
    "nitre",--硝石
    "rocks",--石头
    "cutgrass",--草
    "twigs",--树枝
    "marble",--大理石
    "goldnugget",--黄金
    "petals_evil",--恶魔花瓣
    "cutreeds",--芦苇
    "boards",--木板
    "cutstone",--石砖
    "papyrus",--纸
    "pigskin",--猪皮
    "manrabbit_tail",--兔毛
    "spidergland",--蜘蛛腺体
    "honeycomb",--蜂巢
    "tentaclespots",--触手皮
    "mosquitosack",--蚊子血囊
    "lightninggoathorn",--闪电羊角
    "glommerfuel",--格罗姆黏液
    "nightmarefuel",--噩梦燃料
    "transistor",--电子元件
    "poop",--便便
    "waxpaper",--蜡纸
    "moonrocknugget",--月石
    "houndstooth",--狗牙
    "stinger",--蜂刺
    "gears",--齿轮
    "boneshard",--骨头碎片
    "feather_crow","feather_robin","feather_robin_winter","feather_canary",--羽毛
    "beefalowool",--牛毛
    "beardhair",--胡子
    "townportaltalisman",--砂石
    "lightbulb",--荧光果
    "lureplantbulb",--食人花
    "slurtleslime",--蜗牛黏液
    "slurtle_shellpieces",--蜗牛壳碎片
    "slurper_pelt",--啜食者皮
    "saltrock",--盐晶
    "seeds",--种子
    "walrus_tusk",--象牙
    "purplegem",--紫宝石
    "bluegem",--蓝宝石
    "moonrockcrater",--带孔月岩
    "moonglass",--月亮碎片
    "redgem",--红宝石
    "steelwool",--钢绒
    "livinglog",--活木
    "orangegem",--橙宝石
    "yellowgem",--黄宝石
    "greengem",--绿宝石
    "thulecite",--铥矿
    "dreadstone",-- 绝望石
    "horrorfuel",-- 纯粹恐惧
    "purebrilliance", --纯粹辉煌
    "lunarplant_husk", --亮茄外壳
    "phlegm",--脓鼻涕        
    "thulecite_pieces",--铥矿碎片
    "voidcloth",--暗影碎布
    "goose_feather",--麋鹿鹅羽毛
    "dragon_scales",--蜻蜓鳞片
    "bearger_fur",--熊皮
    "deerclops_eyeball",--巨鹿眼球
    "opalpreciousgem",--彩虹宝石
    -- "armorwood", --木甲
}

local Nl_materials_b = {
    "sweatervest", -- 犬牙背心
    "minotaurhorn",--远古守护者角
    "shroom_skin",--蛤蟆皮
    "shadowheart",--暗影之心
    "opalpreciousgem",--彩虹宝石
    "mandrake",--曼德拉草
    "premiumwateringcan",--鸟嘴喷壶
    "pickaxe_lunarplant",--亮茄粉碎者
    "shovel_lunarplant",--亮茄铲子
    "heatrock",--暖石
    "alterguardianhatshard",--启迪之冠碎片
    "alterguardianhat",--启迪之冠
    "multitool_axe_pickaxe",--多功能工具
    "klaussackkey",--克劳斯钥匙
    "malbatross_beak",--邪天翁的喙
    "shieldofterror",--恐怖盾牌
    "staff_tornado",--天气风向标
    "walrushat",--贝雷帽
    "featherfan",--羽毛扇
    "cane",--排箫
    "cane",--步行手杖
    "yellowstaff",--唤星者法杖
    "greenstaff",--解构魔杖
    "ruins_bat",--远古棒
    "opalstaff",--唤月法杖
    "sword_lunarplant",--亮茄剑
    "staff_lunarplant",--亮茄魔杖
    "voidcloth_scythe",--暗影收割者
    "voidcloth_umbrella",--暗影伞
    "nightsword",--暗夜剑
    "queen_torch",--女王火炬
    "king_cane",--国王魔杖
    "batbat",--蝙蝠棒
    "spear_wathgrithr",--战斗长矛
    "icestaff",--冰魔杖
    "firestaff",--火魔杖
    "bomb_lunarplant",--亮茄炸弹
    "trident",--三叉戟
    "beefalohat",--牛角帽
    "winterhat",--冬帽
    "krampus_sack",--坎普斯背包
    "icehat",--冰块帽
    "raincoat",--雨衣
    "minerhat",--矿工帽
    "molehat",--鼹鼠帽
    "armormarble",--大理石甲
    "eyemaskhat",--眼面具
    "amulet",--重生护符
    "blueamulet",--寒冰护符
    "purpleamulet",--梦魇护符
    "armordragonfly",--鳞甲
    "deserthat",--沙漠目镜
    "trunkvest_winter",--寒冬背心
    "beargervest",--熊皮背心
    -- "red_mushroomhat","green_mushroomhat","blue_mushroomhat",--红蘑菇帽、绿蘑菇帽、蓝蘑菇帽
    "armor_bramble",--荆棘甲
    "eyebrellahat",--眼球伞
    "ruinshat",--铥矿皇冠
    "orangeamulet",--懒人强盗
    "yellowamulet",--魔光护符
    "greenamulet",--建造护符
    "slurtlehat",--蜗牛帽
    "armorsnurtleshell",--蜗牛盔甲
    "hivehat",--蜂后头冠
    "armorskeleton",--骨头盔甲
    "skeletonhat", -- 骨头头盔
    "armorruins",--铥矿甲
    "antlionhat",--刮地皮头盔
    "armordreadstone",--绝望石盔甲
    "dreadstonehat",--绝望石头盔
    "lunarplanthat", --亮茄头盔
    "armor_lunarplant", --亮茄盔甲
    "voidclothhat", --虚空风帽
    "armor_voidcloth", --虚空长袍
    "lunar_seed", -- 天体珠宝
    "monkey_smallhat", -- 海盗头巾
    "monkey_mediumhat", -- 船长的三角帽
    -- "wagdrone_rolling", -- 螨地爬
    "shadowheart_infused", -- 附身暗影心房
    "malbatross_feathered_weave", -- 羽毛帆布
    "scrap_monoclehat", -- 视界扩展器
    "nightstick", -- 晨星锤
    "rabbitkingspear", -- 兔王棍
    "houndstooth_blowpipe", -- 嚎弹炮
    "thurible", --暗影香炉
    "shadow_battleaxe", -- 暗影槌
    "hambat", -- 火腿棒
    "bootleg", -- 出逃腿靴
    "oceanfish_small_7_inv","oceanfish_small_8_inv","oceanfish_small_6_inv","oceanfish_medium_8_inv", -- 春夏秋冬四季鱼
    "gelblob_storage_kit", -- 恶液储存箱套件
    "cookiecutterhat", -- 饼干切割机帽子
    "wagpunkhat","armorwagpunk", -- W.A.R.B.I.S.套装
    "armorslurper", -- 饥饿腰带
    "beargerfur_sack", -- 极地熊獾桶
    "orangestaff", -- 懒人魔杖
    "armor_sanity", -- 暗夜甲
    "chestupgrade_stacksize", -- 弹性空间制造器
    "eyeturret_item", -- 眼球炮塔
}

local Nl_boss = {
	"shadow_rook",--暗影战车
    "shadow_knight",--暗影骑士
    "shadow_bishop",--暗影主教 
    "spiderqueen",--蜘蛛女王
    "leif",--树精
    "leif_sparse",--树精
    "stalker_forest",--森林守护者
    "stalker_atrium", -- 远古织影者
    "moose",--鹿鸭
    "dragonfly",--龙蝇
    "deerclops",--巨鹿
    "bearger",--熊大
    "warg",--座狼
    "warglet",--年轻座狼
    "klaus",--克劳斯
    "beequeen",--蜂后
    "minotaur",--远古守护者
    "toadstool",--蘑菇蛤
    "toadstool_dark",--毒蘑菇蛤
    "stalker",--复活的骨架
    "alterguardian_phase1",--天体英雄1
    "alterguardian_phase2",--天体英雄2
    "alterguardian_phase3",--天体英雄3
    "malbatross",--邪天翁
    "crabking",--帝王蟹
    "eyeofterror",--恐怖之眼
    "twinofterror1","twinofterror2",--激光眼,魔焰眼
    "shadowthrall_hands", --墨荒·躁动 
    "shadowthrall_horns", --墨荒·刮擦
    "shadowthrall_wings", --墨荒·尖叫 
    -- "wagboss_robot", -- 战争瓦器人
    "alterguardian_phase4_lunarrift", -- 天体后裔
    "sharkboi", -- 大霜鲨
    "shark", -- 岩石大白鲨
    "alterguardian_phase1_lunarrift", -- 天体仇灵
    "gingerbreadwarg", -- 姜饼座狼
    "daywalker2", -- 拾荒疯猪
    "mutateddeerclops", -- 晶体独眼巨鹿
    "daywalker", -- 梦魇疯猪
    "antlion", -- 蚁狮
    "mutatedbearger", -- 装甲熊獾
    "spat", -- 刚羊
    "mutatedwarg", -- 附身座狼
    "claywarg", -- 黏土座狼

}
-------------------------------------
local trade_list = {    --可交易列表，就是六种宝石
    "purplegem",--紫宝石
    "bluegem",--蓝宝石
    "redgem",--红宝石
    "orangegem",--橙宝石
    "yellowgem",--黄宝石
    "greengem",--绿宝石
    "opalpreciousgem", -- 彩虹宝石
}
------------------------------------影灯修改函数，参考官方猪王的操作(pigking.lua)
local function get_tradechance(prefab)
    if prefab == "redgem" or prefab == "bluegem" then
        return 0.1
    elseif prefab == "purplegem" then
        return 0.25
    elseif prefab == "orangegem" then
        return 0.35
    elseif prefab == "yellowgem" or prefab == "greengem" then
        return 0.5
    elseif prefab == "opalpreciousgem" then
        return 1
    end
end

local function is_blueprint(item)
    -- 具体蓝图也通过 SetPrefabName 把 prefab 设为 "blueprint"
    return item ~= nil and item.prefab == "blueprint"
end

local function is_gold_trade_item(item)
    if item == nil or is_blueprint(item) then
        return false
    end
    if find_elment_intable(trade_list, item.prefab) then
        return false
    end
    -- 动态读取官方 tradable.goldvalue：能换金的玩具/食物等都为 >0，不写死列表
    local tradable = item.components.tradable
    return tradable ~= nil and (tradable.goldvalue or 0) > 0
end

local function spawn_lamp_item(inst, prefab, giver)
    local item = SpawnPrefab(prefab)
    if item == nil then
        return nil
    end
    local x, y, z = inst.Transform:GetWorldPosition()
    local angle
    if giver ~= nil and giver:IsValid() then
        angle = 180 - giver:GetAngleToPoint(x, 0, z)
    else
        local down = TheCamera:GetDownVec()
        angle = math.atan2(down.z, down.x) / DEGREES
    end
    item.Transform:SetPosition(x, y + 1, z)
    RBUtil.LaunchItem(item, angle)
    return item
end

local function trade_bossspawn(inst, prefab, item_name, giver)
    local randomloot = Nl_boss[math.random(#Nl_boss)]
    local x,y,z = inst.Transform:GetWorldPosition()

    local nl_non = 0
    for k=1,8 do    --让boss在距离影灯两格地皮距离的周围8个点中随机其中一个点出现，避免boss重叠出bug
        local angle = k * 2 * PI / 8
        local x1 = 8*math.cos(angle)+x
        local z1 = 8*math.sin(angle)+z
        if TheWorld.Map:IsPassableAtPoint(x1, y, z1,false,true) then              
            local random_boss = SpawnPrefab(randomloot)
            TheNet:Announce(giver:GetDisplayName()..STRINGS.RB_ShadowLampBossSuccess:format(item_name)..random_boss.name)
            random_boss.Transform:SetPosition(x1, y, z1)
            break
        end

        nl_non = nl_non+1
    end
    if nl_non == 8 then
        TheNet:Announce(giver:GetDisplayName()..STRINGS.RB_ShadowLampBossFail)
        -- 召唤失败退还原材料到影灯地上
        local refund = SpawnPrefab(prefab)
        if refund ~= nil then
            refund.Transform:SetPosition(x + math.random() * 2 - 1, y, z + math.random() * 2 - 1)
        end
    end
end

local function trade_goodsspawn_a(inst, giver) --常规物资
    local x,y,z = inst.Transform:GetWorldPosition()
    local angle = math.random() * 2 * PI
    local x1 = 3*math.cos(angle)+x
    local z1 = 3*math.sin(angle)+z
    local trade_a_fx = SpawnPrefab("spear_gungnir_lungefx")
    trade_a_fx.Transform:SetPosition(x1, y, z1)

    local randomloot = Nl_materials_a[math.random(#Nl_materials_a)]
    inst:DoTaskInTime(0.3, function()
        local trade_a = SpawnPrefab(randomloot)
        trade_a.Transform:SetPosition(x1, y, z1)
    end)
end

local function trade_goodsspawn_b(inst, item_name, giver)   --稀有物资
    local x,y,z = inst.Transform:GetWorldPosition()
    local angle = math.random() * 2 * PI
    local x1 = 4*math.cos(angle)+x
    local z1 = 4*math.sin(angle)+z
    local trade_b_fx = SpawnPrefab("fx_book_light")
    trade_b_fx.Transform:SetPosition(x1, y, z1)

    local randomloot = Nl_materials_b[math.random(#Nl_materials_b)]
    inst:DoTaskInTime(0.8, function()
        local trade_b = SpawnPrefab(randomloot)
        SetSpellCB(trade_b,giver)
        trade_b.Transform:SetPosition(x1, y, z1)
        TheNet:Announce(giver:GetDisplayName()..STRINGS.RB_ShadowLampRareSuccess:format(item_name)..trade_b:GetDisplayName())
    end)
end

local function trade_gold(inst, item_name, goldvalue, giver) --玩具/食物等换金子：数量直接取官方 tradable.goldvalue
    if goldvalue <= 0 then
        return
    end
    local x, y, z = inst.Transform:GetWorldPosition()
    for i = 1, goldvalue do
        local nug = SpawnPrefab("goldnugget")
        if nug then
            nug.Transform:SetPosition(x + math.random() * 2 - 1, y, z + math.random() * 2 - 1)
        end
    end
    local giver_name = giver ~= nil and giver:GetDisplayName() or STRINGS.RB_UnknownPlayer
    TheNet:Announce(STRINGS.RB.ShadowLampGoldSuccess:format(giver_name, item_name, goldvalue))
end

local function ontradefor_blueprint(inst, item_name, giver)
    -- 蓝图交易：33%成功；累计33次必得未解锁蓝图
    inst.blueprint_trade_count = (inst.blueprint_trade_count or 0) + 1
    local count = inst.blueprint_trade_count
    local guaranteed = count % 33 == 0
    local new_bl
    local unlocked = false
    if guaranteed and giver ~= nil and giver.components.builder ~= nil then
        new_bl = spawn_lamp_item(inst, RBUtil.ChooseUnlockedBlueprint(giver), giver)
        unlocked = true
    elseif math.random() < 0.33 then
        new_bl = spawn_lamp_item(inst, RBUtil.ChooseRandomBlueprint(0.2), giver)
    end
    local giver_name = giver ~= nil and giver:GetDisplayName() or STRINGS.RB_UnknownPlayer
    if new_bl ~= nil then
        local bl_name = new_bl:GetDisplayName() or STRINGS.RB_UnknownItem
        if unlocked then
            TheNet:Announce(STRINGS.RB.ShadowLampGuaranteedUnlock:format(giver_name, item_name, bl_name))
        else
            TheNet:Announce(giver_name .. STRINGS.RB.ShadowLampBlueprintSuccess:format(item_name) .. bl_name
                .. STRINGS.RB.TradeCountNotice:format(count % 33))
        end
    else
        local reject = string.format(
            STRINGS.RB.ShadowLampReject[math.random(#STRINGS.RB.ShadowLampReject)],
            giver_name,
            item_name
        )
        TheNet:Announce(STRINGS.RB.ShadowLampBlueprintFail .. reject
            .. STRINGS.RB.TradeCountNotice:format(count % 33))
    end
end

local function ontradefor_bl(inst, prefab, item_name, giver, trade_chance)
    -- 彩虹宝石首次联动：启用吞噬者背包时，每名玩家第一次必出背包升级物品(数量 max-cur)
    if prefab == "opalpreciousgem" and giver ~= nil and TUNING.DEVOURER_PACK_CHECK
        and not giver.rb_devourer_claimed then
        giver.rb_devourer_claimed = true
        local pick = RBUtil.PickDevourerUpgrade(giver)
        RBUtil.SpawnGift(inst, { [pick.prefab] = pick.count })
        local give_name = STRINGS.NAMES[string.upper(pick.prefab)] or pick.prefab
        TheNet:Announce(giver:GetDisplayName()..STRINGS.RB_ShadowLampDevourerSuccess:format(item_name, give_name, pick.count))
        return
    end
    trade_chance = trade_chance or get_tradechance(prefab) or 0
    if trade_chance <= 0 then
        return
    end
    if math.random() < 0.98 or prefab == "opalpreciousgem" then    --98%抽到的是物资
        if math.random() < trade_chance then  --然后根据不同宝石返回的稀有值来决定是普通物资还是稀有物资
            trade_goodsspawn_b(inst, item_name, giver)
        else
            trade_goodsspawn_a(inst, giver)
        end
    else
        trade_bossspawn(inst, prefab, item_name, giver)
    end
end

-- 暗影灯交易按钮：消耗格子里所有可交易物品，产出全部掉在暗影灯周围地上
local function ProcessNightlightTrade(inst, doer)
    if inst == nil or not inst:IsValid() or inst.components.container == nil or doer == nil then
        return
    end
    if not doer:IsNear(inst, 12) then
        return
    end
    local container = inst.components.container
    local entries = {}
    local slots_to_remove = {}
    for i = 1, container.numslots do
        local item = container:GetItemInSlot(i)
        if item ~= nil then
            local prefab = item.prefab
            local count = (item.components.stackable ~= nil and item.components.stackable:StackSize()) or 1
            local item_name = item:GetDisplayName() or STRINGS.RB_UnknownItem
            local kind
            if is_blueprint(item) then
                kind = "blueprint"
            elseif is_gold_trade_item(item) then
                kind = "gold"
            elseif find_elment_intable(trade_list, prefab) then
                kind = "gem"
            end
            if kind ~= nil then
                table.insert(entries, {
                    kind = kind,
                    prefab = prefab,
                    name = item_name,
                    count = count,
                    tradechance = get_tradechance(prefab),
                    goldvalue = (item.components.tradable ~= nil and item.components.tradable.goldvalue) or 0,
                })
                table.insert(slots_to_remove, i)
            end
        end
    end
    if #entries == 0 then
        -- 没有可交易物品时提示玩家
        if doer.components.talker ~= nil then
            doer.components.talker:Say(STRINGS.RB.ShadowLampNoTrade)
        end
        return
    end
    for _, slot in ipairs(slots_to_remove) do
        local item = container:RemoveItemBySlot(slot)
        if item ~= nil and item:IsValid() then
            item:Remove()
        end
    end
    local delay = 2 / 3
    for _, e in ipairs(entries) do
        if e.kind == "gold" then
            trade_gold(inst, e.name, e.goldvalue * e.count, doer)
        elseif e.kind == "blueprint" then
            for k = 1, e.count do
                inst:DoTaskInTime(delay + (k - 1) * 0.1, ontradefor_blueprint, e.name, doer)
            end
        elseif e.kind == "gem" then
            for k = 1, e.count do
                inst:DoTaskInTime(delay + (k - 1) * 0.05, ontradefor_bl, e.prefab, e.name, doer, e.tradechance)
            end
        end
    end
end

-- 交易按钮的网络请求（服务端执行实际交易）
AddModRPCHandler("RandomBlueprint", "NightlightTrade", function(player, inst)
    if player ~= nil and inst ~= nil and inst:IsValid() then
        ProcessNightlightTrade(inst, player)
    end
end)

-- 持久化影灯的蓝图交易计数
local function OnSave(inst, data)
    data.rb_blueprint_trade_count = inst.blueprint_trade_count or 0
    return data
end

local function OnLoad(inst, data)
    if data ~= nil then
        inst.blueprint_trade_count = data.rb_blueprint_trade_count or 0
    end
end

-- 暗影灯的2x2垃圾箱格：递归检查唯一/不可替代物品(官方 irreplaceable 标签)
local function has_irreplaceable(item)
    if item == nil then
        return false
    end
    if item:HasTag("irreplaceable") then
        return true
    end
    local container = item.components.container
    if container ~= nil and not container:IsEmpty() then
        for i = 1, container.numslots do
            if has_irreplaceable(container:GetItemInSlot(i)) then
                return true
            end
        end
    end
    return false
end

local function ShouldIncinerateItem(inst, item)
    -- 唯一/不可替代物品不销毁；永恒水果蛋糕(winter_food4)没有该标签，仍可销毁
    return not has_irreplaceable(item)
end

local function OnIncinerateItems(inst)
    if inst.components.container == nil then
        return
    end
    inst.components.container:Close()
    inst.components.container.canbeopened = false
    inst:DoTaskInTime(0.5, function(inst)
        if inst:IsValid() and inst.components.container ~= nil then
            inst.components.container.canbeopened = true
        end
    end)
end

AddPrefabPostInit("nightlight", function(inst)
    -- 不再挂 trader 组件（避免给物品与开格子冲突），交易改走格子上的“交易”按钮
    -- 修改 ShouldRecoilFn，阻止非玩家或非锤子攻击
    if inst.components.workable then -- 做个判断，避免某些mod去掉了组件
        inst.components.workable:SetShouldRecoilFn(function(inst, worker, tool, numworks)
            -- 如果 worker 不是玩家，或者 tool 不是锤子，则阻止工作
            if not worker:HasTag("player") or (tool and not tool:HasTag("hammer")) then
                return true, 0  -- recoil = true, remainingworks = 0（阻止工作）
            end
            return false, numworks  -- 否则允许工作
        end)
    end

    if TheWorld.ismastersim then
        -- 暗影灯自带2x2垃圾箱格：左键打开，Destroy按钮销毁格内物品(唯一物品除外)
        inst:AddComponent("container")
        inst.components.container:WidgetSetup("nightlight")
        inst:AddComponent("incinerator")
        inst.components.incinerator:SetOnIncinerateFn(OnIncinerateItems)
        inst.components.incinerator:SetShouldIncinerateItemFn(ShouldIncinerateItem)
    end

    inst.blueprint_trade_count = inst.blueprint_trade_count or 0
    inst.OnSave = OnSave
    inst.OnLoad = OnLoad
end)

-- 玩家首次彩虹宝石联动记录随玩家存档持久化，换影灯或重建也无法重置
AddPlayerPostInit(function(inst)
    if not TheWorld.ismastersim then
        return
    end
    local old_OnSave = inst.OnSave
    inst.OnSave = function(inst, data)
        if old_OnSave ~= nil then
            old_OnSave(inst, data)
        end
        if inst.rb_devourer_claimed then
            data.rb_devourer_claimed = true
        end
        return data
    end
    local old_OnLoad = inst.OnLoad
    inst.OnLoad = function(inst, data)
        local ret = old_OnLoad ~= nil and old_OnLoad(inst, data) or nil
        if data ~= nil and data.rb_devourer_claimed then
            inst.rb_devourer_claimed = true
        end
        return ret
    end
end)

-------------------------------------
-- 暗影灯的2x2格子：普通箱子UI(ui_chest_2x2) + 交易/摧毁两个按钮
local containers = require("containers")
containers.params.nightlight = {
    widget = {
        slotpos = {
            Vector3(-37.5, 32 + 4, 0),
            Vector3(37.5, 32 + 4, 0),
            Vector3(-37.5, -(32 + 4), 0),
            Vector3(37.5, -(32 + 4), 0),
        },
        animbank = "ui_chest_2x2",
        animbuild = "ui_chest_2x2",
        pos = Vector3(0, 200, 0),
        side_align_tip = 160,
        -- 摧毁按钮（官方容器按钮槽）
        buttoninfo = {
            text = STRINGS.ACTIONS.INCINERATE or "Destroy",
            position = Vector3(60, -96, 0),
        },
        -- 交易按钮（ContainerWidget 补丁负责显示）
        tradebuttoninfo = {
            text = STRINGS.RB.ShadowLampTrade or "Trade",
            position = Vector3(-60, -96, 0),
            fn = function(inst, doer)
                if inst.components.container ~= nil then
                    ProcessNightlightTrade(inst, doer)
                elseif inst.replica.container ~= nil then
                    SendModRPCToServer(GetModRPC("RandomBlueprint", "NightlightTrade"), inst)
                end
            end,
            -- 交易按钮始终可点：空格子/只有不可交易物品时点击给提示
            validfn = function(inst)
                return inst.replica.container ~= nil
            end,
        },
    },
    type = "chest",
}
-- 唯一/不可替代物品不能放进格子
function containers.params.nightlight.itemtestfn(container, item, slot)
    return not item:HasTag("irreplaceable")
end
-- 摧毁按钮：服务端直接执行焚烧动作，客户端发RPC
function containers.params.nightlight.widget.buttoninfo.fn(inst, doer)
    if inst.components.container ~= nil then
        BufferedAction(doer, inst, ACTIONS.INCINERATE):Do()
    elseif inst.replica.container ~= nil and not inst.replica.container:IsBusy() then
        SendRPCToServer(RPC.DoWidgetButtonAction, ACTIONS.INCINERATE.code, inst, ACTIONS.INCINERATE.mod_name)
    end
end
function containers.params.nightlight.widget.buttoninfo.validfn(inst)
    return inst.replica.container ~= nil and not inst.replica.container:IsEmpty()
end

-- 给容器格子面板补第二个按钮（交易），并随开箱/物品变化刷新状态
local function UpdateNightlightTradeButton(self)
    if self.tradebutton == nil or self.container == nil then
        return
    end
    local rep = self.container.replica ~= nil and self.container.replica.container or nil
    if rep == nil then
        return
    end
    local widget = rep:GetWidget()
    local info = widget ~= nil and widget.tradebuttoninfo or nil
    if info == nil then
        return
    end
    if TheInput:ControllerAttached() or rep:IsReadOnlyContainer() then
        self.tradebutton:Hide()
    else
        self.tradebutton:Show()
    end
    if info.validfn ~= nil then
        if info.validfn(self.container) then
            self.tradebutton:Enable()
        else
            self.tradebutton:Disable()
        end
    end
end

AddClassPostConstruct("widgets/containerwidget", function(self)
    local ImageButton = require("widgets/imagebutton")
    local old_Open = self.Open
    self.Open = function(self, container, doer)
        old_Open(self, container, doer)
        if container == nil or container.replica == nil or container.replica.container == nil then
            return
        end
        local widget = container.replica.container:GetWidget()
        local info = widget ~= nil and widget.tradebuttoninfo or nil
        if info == nil then
            return
        end
        if doer ~= nil and doer.components.playeractionpicker ~= nil then
            doer.components.playeractionpicker:RegisterContainer(container)
        end
        local btn = self:AddChild(ImageButton("images/ui.xml", "button_small.tex", "button_small_over.tex", "button_small_disabled.tex", nil, nil, {1,1}, {0,0}))
        btn.image:SetScale(1.07)
        btn.text:SetPosition(2, -2)
        btn:SetPosition(info.position or Vector3(-60, -96, 0))
        btn:SetText(info.text)
        if info.fn ~= nil then
            btn:SetOnClick(function()
                if doer ~= nil then
                    if doer:HasTag("busy") then
                        return
                    elseif doer.components.playercontroller ~= nil then
                        local iscontrolsenabled, ishudblocking = doer.components.playercontroller:IsEnabled()
                        if not (iscontrolsenabled or ishudblocking) then
                            return
                        end
                    end
                end
                info.fn(container, doer)
            end)
        end
        btn:SetFont(BUTTONFONT)
        btn:SetDisabledFont(BUTTONFONT)
        btn:SetTextSize(33)
        btn.text:SetVAlign(ANCHOR_MIDDLE)
        btn.text:SetColour(0, 0, 0, 1)
        self.tradebutton = btn
        UpdateNightlightTradeButton(self)
    end
    local old_Close = self.Close
    self.Close = function(self)
        if self.tradebutton ~= nil then
            self.tradebutton:Kill()
            self.tradebutton = nil
        end
        return old_Close(self)
    end
    local old_OnItemGet = self.OnItemGet
    self.OnItemGet = function(self, data)
        old_OnItemGet(self, data)
        UpdateNightlightTradeButton(self)
    end
    local old_OnItemLose = self.OnItemLose
    self.OnItemLose = function(self, data)
        old_OnItemLose(self, data)
        UpdateNightlightTradeButton(self)
    end
end)
