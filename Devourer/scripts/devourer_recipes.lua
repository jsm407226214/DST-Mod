-- local easy = 
-- {
--     Ingredient("pigskin", 5),                   -- 猪皮
--     Ingredient("houndstooth", 5),               -- 犬牙/Hound's Tooth
--     Ingredient("silk", 5),                      -- 蜘蛛丝/Silk
--     Ingredient("nightmarefuel", 5),             -- 噩梦燃料/Nightmare Fuel
--     Ingredient("gears", 5),                     -- 齿轮/Gears
--     -- Ingredient("moonrocknugget", 10),           -- 月岩/Moon Rock
--     -- Ingredient("goldnugget", 20),               -- 金块/Gold Nugget
-- }
-- local ingredientsData = easy

-- -- 吞噬者背包
-- local devourer_body_recipe = {
--     name = "devourer_body",
--     ingredients = {
--         ingredientsData, -- 配方材料
--     },
--     -- tech = TECH.SCIENCE_TWO, -- 改为炼金引擎（二级科技）
--     tech = TECH.NONE, -- 改为炼金引擎（二级科技）
--     config = {
--         atlas = "images/inventoryimages/devourer_pack.xml",
--     },
--     filter = { "CONTAINERS" },-- 过滤器，即分类
-- }
-- AddRecipe2(devourer_body_recipe.name, devourer_body_recipe.ingredients[1], devourer_body_recipe.tech, devourer_body_recipe.config, devourer_body_recipe.filter)

--[[
{
	name,--配方名，一般情况下和需要合成的道具同名
	ingredients,--配方，这边为了区分不同难度的配方，做了嵌套{{正常难度},{简易难度}}，只填一个视为不做难度区分
	tab,--合成栏(已废弃)
	tech,--解锁科技
	--placer,--建筑类科技放置时显示的贴图、占位等/也可以配List用于添加更多额外参数，比如不可分解{no_deconstruction = true}
	min_spacing,--最小间距，不填默认为3.2
	nounlock,--不解锁配方，只能在满足科技条件的情况下制作(分类默认都算专属科技站,不需要额外添加了)
	numtogive,--一次性制作的数量，不填默认为1
	builder_tag,--制作者需要拥有的标签
	atlas,--需要用到的图集文件(.xml)，不填默认用images/name.xml
	image,--物品贴图(.tex)，不填默认用name.tex
	testfn,--尝试放下物品时的函数，可用于判断坐标点是否符合预期
	product,--实际合成道具，不填默认取name
	build_mode,--建造模式,水上还是陆地(默认为陆地BUILDMODE.LAND,水上为BUILDMODE.WATER)
	build_distance,--建造距离(玩家距离建造点的距离)
	filters,--制作栏分类列表，格式参考{"SPECIAL_EVENT","CHARACTER"}
	
	--扩展字段
	placer,--建筑类科技放置时显示的贴图、占位等
	filter,--制作栏分类
	description,--覆盖原来的配方描述
	canbuild,--判断制作物品是否满足条件的自定义方法,支持参数(recipe, self.inst, pt, rotation),return 结果,原因
	sg_state,--自定义制作物品的动作(比如吹气球就可以调用吹的动作)
	no_deconstruction,--填true则不可分解(也可以用function)
	require_special_event,--特殊活动(比如冬季盛宴限定之类的)
	dropitem,--制作后直接掉落物品
	actionstr,--把"制作"改成其他的文字
	manufactured,--填true则表示是用制作站制作的，而不是用builder组件来制作(比如万圣节的药水台就是用这个)
	hint_msg,--未解锁时的提示文字索引，例如为xx，调用的字符串即为STRINGS.UI.CRAFTING.XX
	more_data={
		station_tag=xx,
	},--recipe.lua里新增的扩展字段如果modframework的more_data_keys里没有,都可以直接往里面配,省得修改框架了
}
--]]
-----------分类------------
--FAVORITES--收藏
--CRAFTING_STATION--科技站专属
--SPECIAL_EVENT--特殊节日
--MODS--模组物品(所有非科技站解锁的mod物品会自动添加这个标签)
	
--CHARACTER--人物专属
--TOOLS--工具
--LIGHT--光源
--PROTOTYPERS--科技
--REFINE--精炼
--WEAPONS--武器
--ARMOUR--盔甲
--CLOTHING--服装
--RESTORATION--治疗
--MAGIC--魔法
--DECOR--装饰

--STRUCTURES--建筑
--CONTAINERS--容器
--COOKING--烹饪
--GARDENING--食物、种植
--FISHING--钓鱼
--SEAFARING--航海
--RIDING--骑乘
--WINTER--保暖道具
--SUMMER--避暑道具
--RAIN--雨具
--EVERYTHING--所有

local function Add_Devourer_To_Recipe(recipe_data)
    if recipe_data.NAME then    -- 制造栏里展示的名字
        GLOBAL.STRINGS.NAMES[string.upper(recipe_data.prefab)] = recipe_data.NAME
    end
    if recipe_data.RECIPE_DESC then --  制造栏里展示的说明
        STRINGS.RECIPE_DESC[string.upper(recipe_data.prefab)] = recipe_data.RECIPE_DESC
    end
    if recipe_data.INSPECT_DESC then --  制造栏里展示的说明
        STRINGS.CHARACTERS.GENERIC.DESCRIBE[string.upper(recipe_data.prefab)] = recipe_data.INSPECT_DESC  --人物检查的描述
    end
    AddRecipe2(
        recipe_data.prefab,            --  --  inst.prefab  实体名字
        recipe_data.Ingredients or {}, 
        recipe_data.tech, --- TECH.NONE
        {
            atlas = recipe_data.configs.atlas,
            image = recipe_data.configs.image,
            no_deconstruction = recipe_data.configs.no_deconstruction or false,
        },
        recipe_data.filters -- 过滤器，即分类
    )
end

-------------------------------------------------------------------------------------------------------------------------------------------------
------ 吞噬者手杖
-------------------------------------------------------------------------------------------------------------------------------------------------
local devourer_hand = STRINGS.DEVOURER_ITEM.HAND or {}
Add_Devourer_To_Recipe({
    prefab = "devourer_hand",
    NAME = devourer_hand.NAME ,
    RECIPE_DESC =  devourer_hand.RECIPE_DESC,
    INSPECT_DESC = devourer_hand.INSPECT_DESC,
    Ingredients = {
        Ingredient("ruins_bat", 1),             -- 铥矿棒
        Ingredient("redgem", 10),             -- 红宝石
        Ingredient("bluegem", 10),             -- 蓝宝石
        Ingredient("yellowgem", 5),             -- 黄宝石
        Ingredient("greengem", 5),             -- 绿宝石
        Ingredient("orangegem", 5),             -- 橙宝石
        Ingredient("purplegem", 5),             -- 紫宝石
        Ingredient("opalpreciousgem", 1),             -- 彩虹宝石

        Ingredient("goldnugget", 50),             -- 金子
        Ingredient("thulecite", 20),             -- 铥矿
        -- Ingredient("torch", 1),             -- 火把
        -- Ingredient("grass_umbrella", 1),    -- 花伞
        -- Ingredient("minifan", 1),           -- 旋转的风扇
        -- Ingredient("axe", 1),           -- 斧头
        -- Ingredient("pickaxe", 1),           -- 鹤嘴锄
    },
    tech = TECH.NONE,
    configs = {
        -- atlas = GetInventoryItemAtlas("cane.tex"),
        -- image = "cane.tex",
        atlas = "images/inventoryimages/devourer_hand.xml",
        image = "devourer_hand.tex",
        no_deconstruction = true, -- 不可分解
    },
    filters = { "TOOLS", "WEAPONS" }, -- 过滤器，即分类
})

-- -------------------------------------------------------------------------------------------------------------------------------------------------
-- ------ 吞噬者战甲
-- -------------------------------------------------------------------------------------------------------------------------------------------------
-- local devourer_body = STRINGS.DEVOURER_ITEM.BODY or {}
-- Add_Devourer_To_Recipe({
--     prefab = "devourer_body",
--     NAME = devourer_body.NAME ,
--     RECIPE_DESC =  devourer_body.RECIPE_DESC,
--     INSPECT_DESC = devourer_body.INSPECT_DESC,
--     Ingredients = {
--         Ingredient("armorgrass", 1),    -- 草甲
--         Ingredient("pigskin", 5),                   -- 猪皮
--         Ingredient("houndstooth", 5),               -- 犬牙
--         Ingredient("silk", 5),                      -- 蜘蛛丝
--     },
--     tech = TECH.NONE,
--     configs = {
--         atlas = "images/inventoryimages/devourer_pack.xml",
--         image = "devourer_pack.tex",
--         no_deconstruction = true, -- 不可分解
--     },
--     filters = { "CONTAINERS", "CLOTHING" }, -- 过滤器，即分类
-- })

-- -------------------------------------------------------------------------------------------------------------------------------------------------
-- ------ 吞噬者头盔
-- -------------------------------------------------------------------------------------------------------------------------------------------------
-- local devourer_head = STRINGS.DEVOURER_ITEM.HEAD or {}
-- Add_Devourer_To_Recipe({
--     prefab = "devourer_head",
--     NAME = devourer_head.NAME ,
--     RECIPE_DESC =  devourer_head.RECIPE_DESC,
--     INSPECT_DESC = devourer_head.INSPECT_DESC,
--     Ingredients = {
--         Ingredient("strawhat", 1),      -- 草帽
--         Ingredient("flowerhat", 1),     -- 花环
--         Ingredient("earmuffshat", 1),   -- 兔耳罩
--     },
--     tech = TECH.NONE,
--     configs = {
--         atlas = "images/inventoryimages/devourer_pack.xml",
--         image = "devourer_pack.tex",
--         no_deconstruction = true, -- 不可分解
--     },
--     filters = { "CONTAINERS", "CLOTHING" }, -- 过滤器，即分类
-- })