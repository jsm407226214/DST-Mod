-- 语言
TUNING.DEVOURER_LANGUAGE = GetModConfigData("devourer_language")

-- 调试日志开关（运行期标志）
-- 初始值来自模组设置「调试日志」，之后可以在手杖控制面板的「控制」页临时切换；
-- 面板改的是这个变量本身，不写 control_switch、不进存档，重进世界就回到模组设置的初始值。
-- 用独立 key（不是 TUNING.DEVOURER_DEBUG），这样和吞噬者背包的调试开关互不覆盖。
TUNING.DEVOURER_HAND_DEBUG = GetModConfigData("devourer_body_debug") == true

-- TUNING.DEVOURER_BODY_WEAPON_BONUS = 
-- {
--     MEDAL_DAMAGE_MULT = 3,
--     KEY = "devourer_body_weapon",
--     VS_SHADOW = 1.1,
--     VS_LUNAR = 1.1,
-- }

-- TUNING.DEVOURER_PIG = {
--     MIN_EAT_TIME = 240,
--     KILL = 1,
--     KILL_MONSTER = 20,
--     LEVEL_EXP = 500,
--     MAX_LEVEL = 5,

--     -- 基础属性
--     ATTACK = 20,
--     HEALTH = 300,
--     RUN_SPEED = 9,
--     WALK_SPEED = 3,
--     ATTACK_RANGE = 2,           -- 初始攻击距离
--     DEFENSE = 0,                -- 初始防御(伤害吸收)
--     FREEZE = 0,                 -- 冰冻抗性
--     BLOOD_SUCKING = 0,          -- 吸血
--     AREA_ATTACK = 0,
    
--     -- 成长上限
--     MAX_ATTACK = 100,
--     MAX_HEALTH = 3000,
--     MAX_DEFENSE = 0.9,         -- 90%伤害吸收
--     MAX_PLANAR_ATTACK = 25,
--     MAX_PLANAR_DEFENSE = 20,
--     MAX_RUN_SPEED = 18,
--     MAX_WALK_SPEED = 6,
--     MAX_ATTACK_RANGE = 5,       -- 最大攻击距离
--     MAX_FREEZE = 25,
--     MAX_BLOOD_SUCKING = 0.03,
--     MAX_AREA_ATTACK = 0.5,
-- }


TUNING.DEVOURER = {
    HAND = {
        DAMAGE = 17,       -- 基础伤害
        DAMAGE_BURN = 8, -- 燃烧伤害
        USES = 500,       -- 总耐久度
        EFFICIENCY = 1.0,  -- 工具效率系数
        
        -- 各动作耐久消耗配置
        CONSUME = {
            CHOP = 1,       -- 砍树
            MINE = 3,       -- 采矿
            HAMMER = 3,     -- 锤击
            DIG = 4,        -- 挖掘
            NET = 10,       -- 捕虫
            WATERINGCAN = 5,-- 浇水
            FISHINGROD = 10,      -- 钓鱼
            LOSEROD = 30,         -- 钓鱼失败，鱼竿丢失（不丢但是增加耐久度消耗）
            TILL = 5,       -- 耕地
            TERRAFORM = 5,  -- 草叉
            ATTACK = 1,     -- 普通攻击
            ORANGESTAFF = 50,     -- 懒人魔杖的传送
            YELLOWSTAFF = 250,
            TELESTAFF = 100,      -- 传送魔杖的传送：对齐官方 telestaff（官方一根 5 次用完，手杖 500 耐久也正好 5 次）
            OPALSTAFF = 250,
            GREENSTAFF = 1, -- 拆解魔杖,这个是百分比，1就是100%，不管你增加了多少上限，都需要100%才能使用
            BRUSH = 5, -- 牛毛刷子
            OAR = {
                BASE = 1,
                FAIL = 25,
            },        -- 划船（船桨）
            
            SCYTHE = 10,    -- 镰刀
            OCEANFISHINGROD = 10,-- 海钓竿
            TRIDENT = 50,  -- 刺耳三叉戟炸鱼

            JOUSTSOURCE = 10, -- 冲锋每次打中，消耗的耐久
        },
        COOLDOWN = { -- 特殊工具需要冷却时间
            GREENSTAFF = 960, -- 拆解魔杖，960秒,即游戏里面的2天
        },
        OAR = {
            BaseForce = 0.3
        }
    },
    -- 修复材料及修复量（全部小写保持官方风格）
    REPAIR = {
        rocks = 0.05,           -- 石头
        flint = 0.05,           -- 燧石
        goldnugget = 0.10,      -- 金块
        lucky_goldnugget = 0.10,-- 幸运金块
        moonrocknugget = 0.20,  -- 月岩
        stinger = 0.05,         -- 蜂刺
        nightmarefuel = 0.20,   -- 噩梦燃料
        houndstooth = 0.05,     -- 犬牙
        silk = 0.05,            -- 蜘蛛丝
        thulecite_pieces = 0.10, -- 铥矿碎片
        thulecite = 0.80,        -- 铥矿
        nitre = 0.05,            -- 硝石
    }
}