return {
	rockcircle = {
		"rock_flintless",
		"stalagmite_tall",
		"stalagmite",
		"rock_flintless",
		"rock2",
		"moonglass_rock",
		"rock_moon",
		"penguin_ice",
	},
	monstercircle = {
		"spider", 
		"squid",
		"hound", 
		"firehound", 
		"icehound", 
		"tallbird", 
		"frog", 
		"merm", 
		"bat", 
		"bee",
	},
	chest = {
		treasurechest = {
			"log",
			"cutgrass",
			"twigs",
			"goldnugget",
		},
		pandoraschest = {
            "lightbulb",
            "poop",
            "rocks",
            "ice",
            "nightmarefuel",
            "boneshard",
            "charcoal",
		},
		dragonflychest = {
            "armorwood",
            "meatballs",
            "ratatouille",
            "healingsalve",
            "spear",
            "tentaclespike",
            "gunpowder",
            "batbat",
            "nightsword",
		},
		minotaurchest = {
	        "ruins_bat",
	        "thulecite",
	        "ruinshat",
	        "armorruins",
	        "thulecite_pieces",
	        "thulecite_pieces",
	        "thulecite_pieces",
	        "opalstaff",
		},
		other = {
			"log",
			"cutgrass",
            "armorwood",
            "ratatouille",
            "healingsalve",
            "spear",
            "tentaclespike",	
            "heatrock",	
		},
	},
	getplayer = {
		"beefalohat",
		"amulet",
		"armorwood",
		"footballhat",
		"torch",
		"axe",
		"pickaxe",
		"lightbulb",
		"meat",
		"cave_banana",
		"rocks",
		"boards",
		"seeds",
		"goldnugget",
		"shovel",
		"umbrella",
		"heatrock",
		"gunpowder",
	},
	sewing_mannequin = {
		{
			"axe","pickaxe","shovel","farm_hoe","goldenaxe","goldenpickaxe","goldenshovel","golden_farm_hoe",
			"moonglassaxe","torch","golden_farm_hoe","pitchfork","bugnet","umbrella","grass_umbrella",
			"multitool_axe_pickaxe","hambat","nightstick","tentaclespike","glasscutter","malbatross_beak",
			"whip","boomerang","blowdart_sleep","blowdart_fire","blowdart_pipe","blowdart_yellow",
			"waterplant_bomb","shieldofterror","spear_wathgrithr","nightsword","batbat",
		},
		{
			"armorgrass","raincoat","sweatervest","trunkvest_summer","reflectivevest","hawaiianshirt","armorwood",
			"armormarble","armorslurper","amulet","trunkvest_winter","armorsnurtleshell","armor_bramble",
		},
		{
			"red_mushroomhat","green_mushroomhat","blue_mushroomhat","flowerhat","strawhat","earmuffshat",
			"beefalohat","winterhat","icehat","beehat","minerhat","molehat","footballhat","wathgrithrhat",
			"cookiecutterhat","goggleshat","deserthat","slurtlehat","rainhat","tophat","featherhat",
		}
	},
	-- chance 不仅是生成概率 还是不会破碎概率 1为百分百不会破碎
	debrisitems = {
		{chance = 0.3, item = "ice"},--冰
	    {chance = 0.25, item = "nitre"},--硝石
	    {chance = 0.4, item = "rocks"},--石头
    	{chance = 0.3, item = "flint"},--燧石
    	{chance = 0.2, item = "marble"},--大理石
    	{chance = 0.2, item = "goldnugget"},--黄金
    	{chance = 0.1, item = "moonrocknugget"},--月石
    	{chance = 0.1, item = "moonglass"},--月亮碎片
    	{chance = 0.001, item = "opalpreciousgem"},--彩虹宝石
	    {chance = 0.002, item = "armordreadstone"},--绝望石盔甲
	    {chance = 0.002, item = "dreadstonehat"},--绝望石头盔
	    {chance = 0.002, item = "lunarplanthat"}, --亮茄头盔
	    {chance = 0.002, item = "armor_lunarplant"}, --亮茄盔甲
	    {chance = 0.002, item = "voidclothhat"}, --虚空风帽
	    {chance = 0.002, item = "armor_voidcloth"}, --虚空长袍
    	{chance = 0.001, item = "lunarrift_crystal_big"}, --裂隙晶体 大
	    {chance = 0.1, item = "pigguard"},--猪人守卫
		{chance = 0.02, item = "merm"},--鱼人
	    {chance = 0.05, item = "rocky"},--石虾
	    {chance = 0.12, item = "catcoon"},--猫
	    {chance = 0.25, item = "frog"},--青蛙
	    {chance = 0.3, item = "rabbit"},--兔子
	    {chance = 0.15, item = "mole"},--鼹鼠
	    {chance = 0.15, item = "carrat"},--胡萝卜鼠
	    {chance = 0.01, item = "gunpowder"},--炸药
	},
	------------------------------------------	edit by 陶笛	
	chest_weapen={
		weapen={
			-- "bullkelp_root",
			"whip",
			"tentaclespike",
			"hambat",
			"nightsword",
			"glasscutter",
			"boomerang",
			"nightstick",
			"staff_tornado",
			"rabbitkingspear",
			"trident",
		}
	},
	chest_armor={
		armor={
			"cookiecutterhat",
			"footballhat",
			"wathgrithrhat",
			"slurtlehat",
			"armorwood",
			"armorsnurtleshell",
			"armorskeleton",
			"skeletonhat",
			"lunarplanthat",
			"armor_lunarplant",
			"armormarble",
			"dreadstonehat",
			"armordreadstone",
			"armor_sanity",
			"armorruins",
			"ruinshat",
			"armordragonfly",
			"voidclothhat",
			"armor_voidcloth",
			"hivehat",
			"wagpunkhat",
			"armorwagpunk",
			"shieldofterror",
			"eyemaskhat",
			"armor_bramble",
			"scraphat",
		}
	},
	chest_goods={
		goods={
			"goldnugget",
			"boards",
			"silk",
			"papyrus",
			"gears",
			"cutstone",
			"transistor",
			"livinglog",
			"walrus_tusk",
		}
	},

	chest_trap={
		"goldnugget","goldnugget","goldnugget",
		"boards","boards","boards",
		"papyrus","papyrus",
		"cutstone","cutstone","cutstone",
		"transistor","walrus_tusk",
		"livinglog","livinglog",
		"cookiecutterhat","footballhat","wathgrithrhat","slurtlehat","armor_bramble","armorwood","armor_sanity","armormarble","armorsnurtleshell",
		"bullkelp_root","whip","tentaclespike","hambat","nightsword","glasscutter","boomerang","nightstick","staff_tornado",
		"sword_lunarplant","staff_lunarplant","voidcloth_scythe","voidcloth_umbrella","armordreadstone","dreadstonehat",
		"lunarplanthat","armor_lunarplant","voidclothhat","armor_voidcloth","greenamulet","orangeamulet","yellowamulet",
		"lifeinjector","lifeinjector","amulet","amulet","blueamulet","blueamulet","purpleamulet","purpleamulet","eyemaskhat","shieldofterror","scraphat",
		"armorwagpunk","hivehat","armordragonfly","ruinshat","armorruins","skeletonhat","armorskeleton"
	},

	multimushtree={
		"mushtree_tall",
		"mushtree_tall_webbed",
		"mushtree_medium",
		"mushtree_small",
		"mushroomsprout",
		"mushroomsprout_dark",
	},
	mymulti_spider={
	"spider",
	"spider_warrior",
	"spider_hider",
	"spider_spitter",
	"spider_dropper",
	"spider_moon",
	},
	alltrap= {
		"mosquito",
		"tornado",
		"shadowmeteor",
		"gunpowder",
		"waterballoon",
		"sandspike",
		"fossilspike2",
		"fossilspike",
		"deciduous_root",
		"wave_med",
		"moonspider_spike",
		"sporecloud",
		"spore_moon",
		"mushroombomb",
		"mushroombomb_dark",
		"stalker_shield",
	},
	-- devourer_pack_upgrade = {
	-- 	"opalpreciousgem", -- 彩虹宝石/Iridescent Gem
	-- 	"heatrock",       -- 暖石/Thermal Stone
	-- 	"blueamulet",     -- 寒冰护符/Chilled Amulet
	-- 	"featherfan",     -- 羽毛扇/Luxury Fan
	-- 	"eyebrellahat",   -- 眼球伞/Eyebrella
	-- 	"raincoat",      -- 雨衣/Rain Coat
	-- 	"walrushat",     -- 贝雷帽/Tam o' Shanter
	-- 	"yellowstaff",   -- 唤星者魔杖/Star Caller's Staff
	-- 	"opalstaff",     -- 唤月者魔杖/Moon Caller's Staff
	-- 	"molehat",       -- 鼹鼠帽/Moggles
	-- 	"beargervest",   -- 熊皮背心/Hibearnation Vest
	-- 	"armorslurper",  -- 饥饿腰带/Belt of Hunger
	-- 	"beargerfur_sack", -- 极地熊獾桶/Polar Bearger Bin
	-- 	"gears",         -- 齿轮/Gears
	-- 	"saltrock",     -- 盐晶/Salt Crystals
	-- 	"cane",          -- 步行手杖/Walking Cane
	-- 	"orangestaff",   -- 懒人魔杖/The Lazy Explorer
	-- 	"armorskeleton", -- 骨头盔甲/Bone Armor
	-- 	"skeletonhat",   -- 骨头头盔/Bone Helm
	-- 	"lunarplanthat", -- 亮茄头盔/Brightshade Helm
	-- 	"armor_lunarplant", -- 亮茄盔甲/Brightshade Armor
	-- 	"armormarble",   -- 大理石甲/Marble Suit
	-- 	"dreadstonehat", -- 绝望石头盔/Dreadstone Helm
	-- 	"armordreadstone", -- 绝望石盔甲/Dreadstone Armor
	-- 	"armor_sanity",  -- 暗夜甲/Night Armor
	-- 	"armorruins",    -- 铥矿甲/Thulecite Suit
	-- 	"ruinshat",      -- 铥矿皇冠/Thulecite Crown
	-- 	"armordragonfly", -- 鳞甲/Scalemail
	-- 	"voidclothhat",  -- 虚空风帽/Void Cowl
	-- 	"armor_voidcloth", -- 虚空长袍/Void Robe
	-- 	"hivehat",       -- 蜂王冠/Bee Queen Crown
	-- 	"wagpunkhat",    -- W.A.R.B.I.S.头戴齿轮/W.A.R.B.I.S. Head Gear
	-- 	"armorwagpunk",  -- W.A.R.B.I.S.盔甲/W.A.R.B.I.S. Armor
	-- 	"shieldofterror", -- 恐怖盾牌/Shield of Terror
	-- 	"eyemaskhat",    -- 眼面具/Eye Mask
	-- 	"armor_bramble", -- 荆棘外壳/Bramble Husk
	-- 	"scraphat",      -- 拾荒尖帽/Scrappy Chapauldron
	-- 	"rabbitkingspear", -- 兔王棍/Rabbit King Cudgel
	-- 	"trident",       -- 刺耳三叉戟/Strident Trident
	-- 	"staff_tornado", -- 天气风向标/Weather Pain
	-- 	"deserthat",     -- 沙漠护目镜/Desert Goggles
	-- 	"moonstorm_goggleshat", -- 星象护目镜/Astroggles
	-- 	"alterguardianhat", -- 启迪之冠/Enlightened Crown
	-- 	"yellowamulet",  -- 魔光护符/Magiluminescence
	-- 	"chestupgrade_stacksize", -- 弹性空间制造器/Elastispacer
	-- 	"voidcloth_umbrella", -- 暗影伞/Umbralla
	-- 	"amulet",        -- 重生护符/Life Giving Amulet
	-- 	"orangeamulet",  -- 懒人护符/The Lazy Forager
	-- 	"greenamulet",   -- 建造护符/Construction Amulet
	-- 	"purpleamulet",  -- 梦魇护符/Nightmare Amulet
	-- 	"scrap_monoclehat", -- 视界扩展器/Horizon Expandinator
	-- 	"minotaurhorn"   -- 守护者之角/Guardian's Horn
	-- },
	--------------------------------------edit end
}