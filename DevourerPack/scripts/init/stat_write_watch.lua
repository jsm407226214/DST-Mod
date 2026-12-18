-- 监听官方对玩家三维上限的写入。
-- 10 秒轮询只能看到"终点值"，看不出写入前的值；而 pre/post 恰恰是区分两类写法的唯一依据：
--   相对写：读的是当前 max 再 ±(WX78 升级模块 sanity:SetMax(sanity.max + 100) 这类)，
--            此时我们的 add 仍然在 max 里，只需要跟着更新记录，绝不再写一次 max；
--   绝对写：覆盖成自己的数(角色构造、别的 mod)，我们的 add 已经不在了，交给对账/延后一拍处理。
-- 不这么做的实测后果：我们对 max 的写会插进官方"deactivate 减 → activate 加"这对步骤中间，
-- 把模块刚加上的 100 直接覆盖掉，之后没人再补，表现就是"卸下背包电路加成没了"。
local Health = require("components/health")
local Sanity = require("components/sanity")
local Hunger = require("components/hunger")
local add_utils = require("utils/add_utils")

local STAT_BY_COMP = { health = "hp", sanity = "sanity", hunger = "hunger" }

local function NoteWrite(player_inst, comp_name, pre, post)
    if pre == post or player_inst == nil or not player_inst:IsValid() then
        return
    end
    if not player_inst:HasTag("player") then
        return
    end
    local pack = add_utils.GetDevourerPack(player_inst)
    if pack == nil then
        return
    end
    local devourer = pack.components ~= nil and pack.components.devourer or nil
    if devourer == nil or devourer.NoteExternalStatMax == nil then
        return
    end
    devourer:NoteExternalStatMax(player_inst, STAT_BY_COMP[comp_name], pre, post)
end

-- 包类方法而不是包实例：三维组件在世界上数量极大，逐个实例建闭包不值当
local old_SetMaxHealth = Health.SetMaxHealth
function Health.SetMaxHealth(self, amount)
    local pre = self.maxhealth
    old_SetMaxHealth(self, amount)
    NoteWrite(self.inst, "health", pre, self.maxhealth)
end

local old_SanitySetMax = Sanity.SetMax
function Sanity.SetMax(self, amount)
    local pre = self.max
    old_SanitySetMax(self, amount)
    NoteWrite(self.inst, "sanity", pre, self.max)
end

local old_HungerSetMax = Hunger.SetMax
function Hunger.SetMax(self, amount)
    local pre = self.max
    old_HungerSetMax(self, amount)
    NoteWrite(self.inst, "hunger", pre, self.max)
end
