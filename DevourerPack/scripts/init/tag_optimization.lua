-- 标签同步(摘抄自能力勋章的写法)
-- 作用：把只在服务端加上的标签改成 net_bool，让玩家的客户端也能读到(原生标签不会复制到客户端)。
-- 代价：被接管的标签会从引擎视野里消失(原生标签被摘掉)，所以 FindEntities 之类的标签过滤查不到它，
--       只能用于"仅 HasTag 类查询"的标签；每个玩家还会多出等量的 net_bool + dirty 通道。

local add_utils = require("utils/add_utils")

local DEVOURER_TAG_KEY = "devourer_tag"
local DevourerTags = {}
local HashToTags = {}

if TUNING.DevourerTagReg == nil then
    TUNING.DevourerTagReg = {}
end

local function RegDevourerTag(tag)
    tag = string.lower(tag)
    if not TUNING.DevourerTagReg[tag] then
        TUNING.DevourerTagReg[tag] = DEVOURER_TAG_KEY
        DevourerTags[tag] = true
        HashToTags[hash(tag)] = tag
    end
end

-- 只登记"客户端也要读"的标签：
--   fastbuilder -> SGwilson_client 的建造动作/超时；moonstormevent_detector -> 小地图 ShouldTrackfn(客户端可见性)
-- overlord 不登记：它只在 add_sgs.lua 的 attacked 状态机事件里读，而 attacked 只由服务端 combat.lua 推送。
local devourer_used_tags = {
    "beefalo", -- 牛牛伪装：原版只在 beefalo.lua 里 dude:HasTag 判断
    "moonstormevent_detector",
    "ghost_ally",
    "master_crewman",
    "stronggrip",
    "fastbuilder",
    "shadowdominance",
}

for _, tag in ipairs(devourer_used_tags) do
    RegDevourerTag(tag)
end

local function OverrideTagMethods(inst)
    inst[DEVOURER_TAG_KEY] = {
        AddTag = inst.AddTag,
        RemoveTag = inst.RemoveTag,
        HasTag = inst.HasTag,
        HasTags = inst.HasTags,
        HasOneOfTags = inst.HasOneOfTags,
        AddOrRemoveTag = inst.AddOrRemoveTag,
        Tags = {},
    }

    inst.AddTag = function(self, stag, ...)
        if not self or not stag then return end
        local tag = type(stag) == "number" and HashToTags[stag] or string.lower(stag)
        -- 注册晚于本玩家创建时 Tags[tag] 会是 nil，此时必须回落原生，否则标签被静默吞掉
        local net_tag = DevourerTags[tag] and self[DEVOURER_TAG_KEY].Tags[tag]
        if net_tag then
            net_tag:set_local(false)
            net_tag:set(true)
        else
            return self[DEVOURER_TAG_KEY].AddTag(self, stag, ...)
        end
    end

    inst.RemoveTag = function(self, stag, ...)
        if not self or not stag then return end
        local tag = type(stag) == "number" and HashToTags[stag] or string.lower(stag)
        local net_tag = DevourerTags[tag] and self[DEVOURER_TAG_KEY].Tags[tag]
        if net_tag then
            net_tag:set_local(true)
            net_tag:set(false)
        else
            return self[DEVOURER_TAG_KEY].RemoveTag(self, stag, ...)
        end
    end

    inst.HasTag = function(self, stag, ...)
        if not self or not stag then return false end
        local tag = type(stag) == "number" and HashToTags[stag] or string.lower(stag)
        if DevourerTags[tag] and self[DEVOURER_TAG_KEY].Tags[tag] then
            return self[DEVOURER_TAG_KEY].Tags[tag]:value()
        else
            return self[DEVOURER_TAG_KEY].HasTag(self, stag, ...)
        end
    end

    inst.HasTags = function(self, ...)
        local tags = type(...) == "table" and ... or { ... }
        for _, tag in ipairs(tags) do
            if not self:HasTag(tag) then return false end
        end
        return true
    end

    inst.HasOneOfTags = function(self, ...)
        local tags = type(...) == "table" and ... or { ... }
        for _, tag in ipairs(tags) do
            if self:HasTag(tag) then return true end
        end
        return false
    end

    inst.HasAllTags = inst.HasTags
    inst.HasAnyTag = inst.HasOneOfTags

    inst.AddOrRemoveTag = function(self, stag, condition, ...)
        if not self or not stag then return end
        local tag = type(stag) == "number" and HashToTags[stag] or string.lower(stag)
        if DevourerTags[tag] then
            if condition then self:AddTag(tag, ...)
            else self:RemoveTag(tag, ...) end
        else
            return self[DEVOURER_TAG_KEY].AddOrRemoveTag(self, stag, condition, ...)
        end
    end

    for tag, _ in pairs(DevourerTags) do
        inst[DEVOURER_TAG_KEY].Tags[tag] = net_bool(
            inst.GUID,
            DEVOURER_TAG_KEY .. "." .. tag,
            DEVOURER_TAG_KEY .. "." .. tag .. "dirty"
        )
        if inst[DEVOURER_TAG_KEY].HasTag(inst, tag) then
            inst[DEVOURER_TAG_KEY].RemoveTag(inst, tag)
            inst[DEVOURER_TAG_KEY].Tags[tag]:set(true)
        else
            inst[DEVOURER_TAG_KEY].Tags[tag]:set(false)
        end
    end
end

AddPlayerPostInit(function(inst)
    OverrideTagMethods(inst)
end)
