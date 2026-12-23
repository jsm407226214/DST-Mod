require("behaviours/chaseandattackandavoid")
require("behaviours/leashandavoid")
require("behaviours/panicandavoid")
require("behaviours/standstill")
require("behaviours/wander")
require("behaviours/doaction")  -- 需要添加这个来支持DoAction

local BrainCommon = require "brains/braincommon"

local MIN_FOLLOW_DIST = 0
local TARGET_FOLLOW_DIST = 5
local MAX_FOLLOW_DIST = 10
local SEE_FOOD_DIST = 10  -- 寻找食物的可视距离

local MAX_CHASE_TIME = 10
local MAX_CHASE_DIST = 30

local KEEP_CHOPPING_DIST = 10

local SEE_TREE_DIST = 15
--------------------------------------挖矿-------------------------------------------------
local MINE_TAGS = { "MINE_workable" }
local MINE_CANT_TAGS = { "carnivalgame_part", "event_trigger", "waxedplant" }

local function FindMineEnt(finder, finddist)
    return FindEntity(finder, finddist, function(ent)
        return not ent.components.growable or ent.components.growable.stage == #(ent.components.growable.stages or {}) --大理石树
    end, MINE_TAGS, MINE_CANT_TAGS)
end

-- 默认的会把没长大的大理石也凿了
local function FindNewMine(inst, leaderdist, finddist)
    local target = FindMineEnt(inst, finddist)

    if target == nil and inst.components.follower.leader ~= nil then
        target = FindMineEnt(inst.components.follower.leader, finddist)
    end

    if target ~= nil then
        return BufferedAction(inst, target, ACTIONS.MINE)
    end
end

local FORBIDDEN_FOODS = {
    glommerfuel = true,              -- 格罗姆粘液
    deerclops_eyeball = true,        -- 独眼巨鹿眼球
    minotaurhorn = true,             -- 守护者之角
    wereitem_goose = true,           -- 俗气鹅像
    wereitem_beaver = true,          -- 俗气海狸像
    wereitem_moose = true,           -- 俗气鹿像
    oceanfish_small_7_inv = true,           -- 四季鱼
    oceanfish_small_8_inv = true,           -- 四季鱼
    oceanfish_small_6_inv = true,           -- 四季鱼
    oceanfish_medium_8_inv = true,          -- 四季鱼
}

local DevourerPigBrain = Class(Brain, function(self, inst)
    Brain._ctor(self, inst)
end)

local function GetLeader(inst)
    return inst.components.follower.leader
end

-- 寻找并吃食物的行为
local function FindFoodAction(inst)
    -- print("FindFoodAction")
    if inst.sg:HasStateTag("busy") then
        return  -- 如果猪人正在忙(如战斗、移动等)，不执行吃食物
    end

    -- print("FindFoodAction:",inst.components.inventory ~= nil and inst.components.eater ~= nil and "true" or "false")
    if inst.components.inventory ~= nil and inst.components.eater ~= nil then
        -- 1. 先检查物品栏里是否有可吃的食物
        local target = inst.components.inventory:FindItem(function(item) 
            return inst.components.eater:CanEat(item) 
        end)
        -- print("FindFoodAction target:",target ~= nil and "true" or "false")
                    
        if target then
            -- print("Found valid food:", target.prefab)
            -- print("Food edible:", target.components.edible ~= nil)
            -- print("Can eat:", inst.components.eater:CanEat(target))
            local act = BufferedAction(inst, target, ACTIONS.EAT)
            -- act:AddSuccessAction(function() print("Eat success!") end)
            -- act:AddFailAction(function() print("Eat failed!") end)
            return act
        end
    end

    -- 3. 检查猪人上次吃东西的时间，避免频繁吃食物
    local time_since_eat = inst.components.eater:TimeSinceLastEating()
    if time_since_eat ~= nil and time_since_eat <= TUNING.DEVOURER_PIG.MIN_EAT_TIME then
        return  -- 一天只找一次食物吃
    end

    -- 4. 在附近寻找可吃的食物(地面上的食物)
    local target = FindEntity(inst,
        SEE_FOOD_DIST,  -- 搜索范围
        function(item)
            -- 检查是否在黑名单中
            if FORBIDDEN_FOODS[item.prefab] then
                return false  -- 不吃黑名单中的物品
            end
            return item:GetTimeAlive() >= 8  -- 物品存在时间足够长
                and item.components.edible ~= nil  -- 必须是可食用的
                and item:IsOnPassablePoint()  -- 物品必须在可站立的位置
                and inst.components.eater:CanEat(item)  -- 猪人能吃这个食物
        end,
        nil,
        {"outofreach"}  -- 排除不可触及的物品
    )
    if target ~= nil then
        return BufferedAction(inst, target, ACTIONS.EAT)  -- 找到食物，返回"吃掉"动作
    end
end

-- local function GetRandomTalk(talkTable)
--     -- 从给定的台词表中随机选择一条
--     if type(talkTable) == "table" and #talkTable > 0 then
--         local randomIndex = math.random(1, #talkTable)
--         return talkTable[randomIndex]
--     end
--     return nil
-- end

-- local function PlayPigTalk(inst, talkStringOrTable)
--     -- 这个函数现在可以接受单个字符串或字符串数组
--     local talkString
    
--     -- 如果传入的是数组，随机选择一条
--     if type(talkStringOrTable) == "table" then
--         talkString = GetRandomTalk(talkStringOrTable)
--     else
--         -- 否则直接使用传入的字符串
--         talkString = talkStringOrTable
--     end
    
--     -- 如果获取到了有效的台词，播放它
--     if talkString and inst.components.talker then
--         inst.components.talker:Say(talkString)
--     end
-- end

function DevourerPigBrain:OnStart()
    local root = PriorityNode(
    {
        -- 如果正在跳跃，保持静止
        WhileNode(function() return self.inst.sg:HasStateTag("jumping") end, "Standby",
            ActionNode(function() --[[do nothing]] end)),
            
        -- -- 如果被幽灵吓到，恐慌
        -- WhileNode(function() return self.inst.components.hauntable.panic end, "PanicHaunted",
        --     ChattyNode(self.inst, "PIG_TALK_PANICHAUNT",
        --         Panic(self.inst))),
                
        -- -- 如果受到火焰伤害，恐慌
        -- WhileNode(function() return self.inst.components.health.takingfiredamage end, "OnFire",
        --     ChattyNode(self.inst, "PIG_TALK_PANICFIRE",
        --         Panic(self.inst))),

        -- -- 如果被幽灵吓到，播放台词
        -- WhileNode(function() return self.inst.components.hauntable and self.inst.components.hauntable.panic end, "PanicHaunted",
        --     ActionNode(function()
        --         PlayPigTalk(self.inst, STRINGS.DEVOURER_PIG_PANIC.GHOST)  -- 只播放台词，不执行Panic
        --     end)),
                
        -- -- 如果受到火焰伤害，播放台词
        -- WhileNode(function() return self.inst.components.health and self.inst.components.health.takingfiredamage end, "OnFire",
        --     ActionNode(function()
        --         PlayPigTalk(self.inst, STRINGS.DEVOURER_PIG_PANIC.FIRE)  -- 只播放台词，不执行Panic
        --     end)),
                
        -- 如果应该消失，保持静止并触发消失事件
        WhileNode(function() return self.inst._should_despawn end, "Standby",
            ParallelNode{
                StandStill(self.inst),
                LoopNode({ ActionNode(function() self.inst:PushEvent("despawn") end) }),
            }),
        
        -- 追逐并攻击目标
        ChaseAndAttack(self.inst, MAX_CHASE_TIME, MAX_CHASE_DIST),

        --砍树挖矿，这几个封装的真好用
        BrainCommon.NodeAssistLeaderDoAction(self, {
            action = "CHOP",
            chatterstring = "COMBO_PIG_TALK_HELP_CHOP_WOOD",
            keepgoing_leaderdist = KEEP_CHOPPING_DIST, --这个距离如果大于跟随距离就会因为一直在这个距离内keep一直为true，调小方便我们通过拉开距离让单位不再砍树
            finder_finddist = SEE_TREE_DIST
        }),
        BrainCommon.NodeAssistLeaderDoAction(self, {
            action = "MINE",
            chatterstring = "COMBO_PIG_TALK_HELP_CHOP_WOOD",
            keepgoing_leaderdist = KEEP_CHOPPING_DIST,
            finder_finddist = SEE_TREE_DIST,
            finder = FindNewMine
        }),

        -- 寻找并吃食物(高优先级)
        DoAction(self.inst, FindFoodAction),
        
        -- 跟随领袖
        Follow(self.inst, GetLeader, MIN_FOLLOW_DIST, TARGET_FOLLOW_DIST, MAX_FOLLOW_DIST),
        
        -- 漫步，在附近随便走走
        Wander(self.inst)
    }, .5)  -- .5秒执行一次

    self.bt = BT(self.inst, root)
end

return DevourerPigBrain