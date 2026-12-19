-- 吞噬者炮塔的数据组件(挂在炮塔道具和部署后的炮塔上)
local add_configs = require("configs/add_configs")
local ModCompatUtil = require("utils/mod_compat") -- 防烟是永不妥协专属，没装时不显示
-- 属性只存在这里：背包丢了、换绑、拆回都不会丢数值
local TurretData = Class(function(self, inst)
    self.inst = inst
    self.dmg_bonus = 0     -- 火力：直接加的攻击力
    self.hp_bonus = 0      -- 装甲：直接加的生命上限
    self.absorb_bonus = 0  -- 装甲：直接加的物理减伤(合计封顶见 ABSORB_CAP)
    self.bound_uid = nil   -- 绑定的吞噬者背包 uid(不绑玩家)
    self.rod_lv = 0        -- 避雷 0..2(1 级回血 5%、2 级 10%，领域内落雷被中和)
    self.firefight_lv = 0  -- 灭火 0..3(冷却 2s → 1.5s → 1s)
    self.quake_lv = 0      -- 地表蚁狮陷坑 0..1(刮地皮头盔；陷坑不生成)
    self.cavequake_lv = 0  -- 地下小地震 0..1(石支柱；碎石不落入领域 + quakeimmune)
    self.bigquake_lv = 0   -- 地下大地震 0..1(绝望石支柱；cavein_boulder 重物不落入领域)
    self.meteor_lv = 0     -- 防流星雨 0..1(领域内建筑挂官方 meteor_protection 标签)
    self.ice_lv = 0        -- 防结冰 0..1(领域内不生成企鹅冰面和 rock_ice 迷你冰川)
    self.smog_guard = 0    -- 领域内不允许烟雾存在(羽毛扇；UM 的 smog 会压低生命上限)
    self.acid_lv = 0       -- 酸雨护罩 0..1(领域内实体免酸雨腐蚀)
    self.farm_lv = 0       -- 农活(每级 -2 秒间隔、每 2 级 +1 株，见 GetFarmPeriod)
    self.hp_regen = 0      -- 生命恢复光环：领域内玩家每秒回血
    self.san_regen = 0     -- 精神恢复光环：领域内玩家每秒回精神
    self.has_crystaleye = false   -- 吞噬过冰眼结晶器：领域比周围冷 10 度(植物不自燃)
    self.has_heat = false         -- 吞噬过龙鳞火炉：领域比周围暖 10 度(防结冰/UM 免暴风雪)
    self.has_origintree = false   -- 吞噬过能力勋章本源之树：领域内免疫时空塌陷
    self.lure_guard = false       -- 吞噬过食人花种子：领域内不生成食人花与眼球草
    self.range_lv = 0             -- 领域扩距层数(0..9，决定统一领域半径)
    self.range_used = nil         -- 已经算过扩距的物品(每种只算一层)
    self.planar_atk = 0           -- 位面攻击(固定点数，0..30)
    self.planar_def = 0           -- 位面防御(固定点数减法，0..30)
    self.fed = nil                -- 每种材料已喂的点数(分档上限用，见 add_configs.turret_modules)
    self.broken = false    -- 战损中(只有道具会用)
    self.repair_left = nil -- 战损剩余修复秒数(存档里存的是"剩余"，读档后按它续上)
    self.repair_deadline = nil -- 本次会话内的修复完成时刻
    self.repair_task = nil
end)

local BASE_DAMAGE = 40            -- 炮塔基础攻击力(官方眼球炮塔是 65，我们压低让强化有空间)
local BASE_HEALTH = TUNING.EYETURRET_HEALTH or 1000
local MAX_RANGE_LEVEL = 9

-- ===== 2.0.5 模块阶梯 =====
-- 统一领域半径(域宽 0..9)：攻击射程 / 温度领域 / 灭火 / 农活 / 光环 / 防震 / 酸雨 全读这一个数
local DOMAIN_RADIUS = {8, 12, 16, 19, 22, 25, 27, 29, 31, 32}
local ABSORB_CAP = 0.75         -- 物理减伤硬顶 75%(材料不再设总量上限，只夹这一个)
-- 攻击射程上限：先不限制(=999 等于不设限)，以后要收就改这一个数
local ATTACK_RANGE_CAP = 999
-- 战损修复时间：玩家用锤子拆下 1 天，炮塔被打爆 3 天
local DAY = TUNING.TOTAL_DAY_TIME or 480
local REPAIR_TIME_HAMMER = DAY * 1
local REPAIR_TIME_DEATH = DAY * 3
local REPAIR_TIME = REPAIR_TIME_HAMMER -- 默认值(旧存档/未指定时)

-- 数值字段：存档、复制、判空都按这张表走，加模块只要在这里补一个名字
local SAVE_FIELDS = {
    "dmg_bonus", "hp_bonus", "absorb_bonus", "rod_lv", "firefight_lv", "quake_lv", "cavequake_lv", "bigquake_lv", "meteor_lv", "ice_lv", "acid_lv",
    "farm_lv", "hp_regen", "san_regen", "has_crystaleye", "has_heat", "has_origintree", "lure_guard", "range_lv", "smog_guard",
    "planar_atk", "planar_def",
}

-- 常态直接用官方眼球炮塔的原色：黑化版实测太沉、不好看，
-- "这是吞噬者的炮塔"改由红电弧光 + 紫/绿领域环 + 穹顶来认(物品栏里还有黑雾格子特效)
TurretData.TINT_NORMAL = { 1, 1, 1 }
TurretData.TINT_BROKEN = { 0.55, 0.45, 0.42 } -- 战损仍然压暗发红
TurretData.REPAIR_TIME = REPAIR_TIME
TurretData.REPAIR_TIME_HAMMER = REPAIR_TIME_HAMMER
TurretData.REPAIR_TIME_DEATH = REPAIR_TIME_DEATH

-- 全部是"材料直接加数值"，没有点数表也没有总量上限，只有物理减伤保留 75% 硬顶
function TurretData:GetDamage()
    return BASE_DAMAGE + (self.dmg_bonus or 0)
end

function TurretData:GetMaxHealth()
    return BASE_HEALTH + (self.hp_bonus or 0)
end

function TurretData:GetAbsorb()
    return math.min(self.absorb_bonus or 0, ABSORB_CAP)
end

function TurretData:GetPlanarAttack()
    return self.planar_atk or 0
end

-- 攻击射程 = 统一领域半径，再压一个软上限(现在 999 = 不限制)
function TurretData:GetAttackRange()
    return math.min(self:GetDomainRadius(), ATTACK_RANGE_CAP)
end

-- 位面防御是固定减法(官方 spdamageutil.GetDefense → saddler.lua:77 dmg = dmg - defended)
function TurretData:GetPlanarDefense()
    return self.planar_def or 0
end

-- ===== 建家模块的数值(等级 → 具体参数，都集中在这几张表里) =====
local ROD_HEAL = { 0.05, 0.10 }            -- 避雷：雷击回血比例(1..2 级)
local FIREFIGHT_COOLDOWN = { 2, 1.5 }      -- 灭火：每发之间的最短间隔(1/2 级)
local FIREFIGHT_HP_COST = { 20, 15 }       -- 灭火：每发消耗炮塔生命
-- 农活是曲线不是表：满配 8 级 = 6 秒照顾 5 株(1 级 20 秒 1 株)
local FARM_BASE_PERIOD = 22                -- 间隔 = max(FARM_MIN_PERIOD, 22 - 2×级)
local FARM_PERIOD_STEP = 2
local FARM_MIN_PERIOD = 6

local function LevelValue(tbl, lv)
    if lv == nil or lv <= 0 then return nil end
    return tbl[math.min(lv, #tbl)]
end

function TurretData:GetRodHealPct()
    return LevelValue(ROD_HEAL, self.rod_lv)
end

function TurretData:GetFirefightCooldown()
    return LevelValue(FIREFIGHT_COOLDOWN, self.firefight_lv)
end

-- 灭火等级同时降每发的耗血(1 级 20、2 级 15)
function TurretData:GetFirefightCost()
    return LevelValue(FIREFIGHT_HP_COST, self.firefight_lv) or FIREFIGHT_HP_COST[1]
end

function TurretData:GetFarmPeriod()
    local lv = self.farm_lv
    if lv == nil or lv <= 0 then return nil end
    return math.max(FARM_MIN_PERIOD, FARM_BASE_PERIOD - FARM_PERIOD_STEP * lv)
end

function TurretData:GetFarmPlants()
    local lv = self.farm_lv
    if lv == nil or lv <= 0 then return nil end
    return 1 + math.floor(lv / 2)
end

-- 领域内的两个恢复光环各自独立：材料直接加"每秒回多少"
function TurretData:GetHpRegen()
    return (self.hp_regen or 0) > 0 and self.hp_regen or nil
end

function TurretData:GetSanityRegen()
    return (self.san_regen or 0) > 0 and self.san_regen or nil
end

-- 某种材料还能不能喂：只看这种自己喂过几次(feeds)，属性本身不设总上限
function TurretData:CanFeedModule(prefab)
    local mod = add_configs.turret_modules ~= nil and add_configs.turret_modules[prefab] or nil
    if mod == nil or mod.adds == nil then return false end
    self.fed = self.fed or {}
    return (self.fed[prefab] or 0) < (mod.feeds or 1)
end

-- 喂一份：按 adds 表逐字段加。数字是累加(攻击力、等级)，布尔是直接打开(升温领域这种开关型能力)。
function TurretData:FeedModule(prefab)
    if not self:CanFeedModule(prefab) then return false end
    local mod = add_configs.turret_modules[prefab]
    self.fed = self.fed or {}
    self.fed[prefab] = (self.fed[prefab] or 0) + 1
    for field, amount in pairs(mod.adds) do
        if type(amount) == "boolean" then
            self[field] = amount
        else
            self[field] = (self[field] or 0) + amount
        end
    end
    if self.inst.ApplyTurretData ~= nil then
        self.inst:ApplyTurretData()
    elseif self.inst.components.combat ~= nil then
        self:ApplyStats()
    end
    return true
end

local function LevelParts(fmt, value)
    local s = STRINGS.DP_DevourerPack
    local tpl = s[fmt]
    if tpl == nil then return tostring(value) end
    return string.format(tpl, value)
end

-- 公告用的数值格式：整数不带小数，小数最多两位并去尾零(0.5 / 0.05 / 1.5)
local function FormatDeltaNumber(n)
    n = tonumber(n) or 0
    if math.abs(n - math.floor(n + 0.5)) < 0.0001 then
        return string.format("%d", math.floor(n + 0.5))
    end
    local s = string.format("%.2f", n)
    s = string.gsub(s, "0+$", "")
    s = string.gsub(s, "%.$", "")
    return s
end

-- 炮塔材料 adds 的展示顺序(与 pairs 无关，公告串每次顺序稳定)
local FEED_DELTA_ORDER = {
    "dmg_bonus", "hp_bonus", "absorb_bonus",
    "planar_atk", "planar_def",
    "rod_lv", "firefight_lv", "farm_lv",
    "hp_regen", "san_regen",
    "has_heat", "lure_guard", "ice_lv", "acid_lv", "smog_guard",
    "quake_lv", "cavequake_lv", "bigquake_lv", "meteor_lv",
}

-- 这次喂食实际新增了什么(吞噬公告只报增量，不报炮塔全量数据)。
-- times 是本次实际生效的次数(已按 feeds 上限截过)；没有可报增量返回 nil。
function TurretData:GetFeedDeltaText(prefab, times)
    local mod = add_configs.turret_modules ~= nil and add_configs.turret_modules[prefab] or nil
    local adds = mod ~= nil and mod.adds or nil
    if adds == nil then
        return nil
    end
    local templates = (STRINGS.DP_DevourerPack or {}).TURRET_DELTA or {}
    local mult = times or 1
    local parts = {}
    local used = {}
    local function add_field(field)
        if used[field] or adds[field] == nil then
            return
        end
        used[field] = true
        local tpl = templates[field]
        if tpl == nil then
            return
        end
        local amount = adds[field]
        if type(amount) == "boolean" then
            if amount then
                table.insert(parts, tpl)
            end
        elseif string.find(tpl, "%%s") then
            local value = amount * mult
            if field == "absorb_bonus" then
                value = value * 100
            end
            table.insert(parts, string.format(tpl, FormatDeltaNumber(value)))
        else
            table.insert(parts, tpl)
        end
    end
    for _, field in ipairs(FEED_DELTA_ORDER) do
        add_field(field)
    end
    -- 以后 adds 新增了字段但没进顺序表时也照样报，不静默丢
    for field in pairs(adds) do
        add_field(field)
    end
    if #parts == 0 then
        return nil
    end
    return table.concat(parts, "、")
end

function TurretData:GetLevelsText()
    local parts = {
        LevelParts("TURRET_L_DMG", self:GetDamage()),
        LevelParts("TURRET_L_HP", self:GetMaxHealth()),
        LevelParts("TURRET_L_ABSORB", math.floor(self:GetAbsorb() * 100 + 0.5)),
        LevelParts("TURRET_L_PATK", self:GetPlanarAttack()),
        LevelParts("TURRET_L_PDEF", self:GetPlanarDefense()),
        LevelParts("TURRET_L_RADIUS", self:GetDomainRadius()),
    }
    local S = STRINGS.DP_DevourerPack
    if self.rod_lv > 0 then table.insert(parts, S.TURRET_L_ROD) end
    if self.firefight_lv > 0 then table.insert(parts, S.TURRET_L_FIRE) end
    if self.quake_lv > 0 then table.insert(parts, S.TURRET_L_QUAKE) end
    if self.cavequake_lv > 0 then table.insert(parts, S.TURRET_L_CAVEQUAKE) end
    if self.bigquake_lv > 0 then table.insert(parts, S.TURRET_L_BIGQUAKE) end
    if self.meteor_lv > 0 then table.insert(parts, S.TURRET_L_METEOR) end
    if self.ice_lv > 0 then table.insert(parts, S.TURRET_L_ICE) end
    if self.acid_lv > 0 then table.insert(parts, S.TURRET_L_ACID) end
    if self.farm_lv > 0 then table.insert(parts, S.TURRET_L_FARM) end
    if (self.smog_guard or 0) > 0 and ModCompatUtil.HasUncompromising() then table.insert(parts, S.TURRET_L_SMOG) end
    if self.lure_guard then table.insert(parts, S.TURRET_L_LURE) end
    if (self.hp_regen or 0) > 0 then table.insert(parts, S.TURRET_L_HPREGEN) end
    if (self.san_regen or 0) > 0 then table.insert(parts, S.TURRET_L_SANREGEN) end
    local mode = self:GetFieldMode()
    if mode == "steady" then
        table.insert(parts, S.TURRET_L_FIELD_STEADY)
    elseif mode == "heat" then
        table.insert(parts, S.TURRET_L_FIELD_HEAT)
    elseif mode == "cold" then
        table.insert(parts, S.TURRET_L_FIELD_COLD)
    end
    local shown = {}
    for _, v in ipairs(parts) do
        if v ~= nil and v ~= "" then table.insert(shown, v) end
    end
    return table.concat(shown, " · ")
end

function TurretData:SetBound(uid)
    self.bound_uid = uid
end

-- 位面攻防走官方那条通道：攻击方读 planardamage、受击方读 planardefense(固定减法)
-- 两个组件由 prefab 在 SetPristine 之前挂好(联网后 AddComponent 会坏掉客户端的组件复制)，
-- 这里只写数值；没解锁(=0)时不写，官方 CollectSpDamage / ApplySpDefense 只认 >0 的量
local function ApplyPlanar(inst, component_name, setter, value)
    local comp = inst.components[component_name]
    if comp == nil or value <= 0 then
        return
    end
    comp[setter](comp, value)
end

-- 把数值套到部署后的炮塔上(读档、部署、吞噬材料后都会调)
function TurretData:ApplyStats()
    local inst = self.inst
    if inst == nil then return end
    local health = inst.components.health
    if health ~= nil then
        local max = self:GetMaxHealth()
        if health.maxhealth ~= max then
            health:SetMaxHealth(max)
        end
        health:SetAbsorptionAmount(self:GetAbsorb())
    end
    local combat = inst.components.combat
    if combat ~= nil then
        combat:SetDefaultDamage(self:GetDamage())
        local range = self:GetAttackRange()
        if combat.attackrange ~= range then
            combat:SetRange(range)
        end
        local weapon = inst._turret_weapon
        if weapon ~= nil and weapon:IsValid() and weapon.components.weapon ~= nil then
            weapon.components.weapon:SetDamage(self:GetDamage())
            weapon.components.weapon:SetRange(range, range + 4)
        end
    end
    ApplyPlanar(inst, "planardamage", "SetBaseDamage", self:GetPlanarAttack())
    ApplyPlanar(inst, "planardefense", "SetBaseDefense", self:GetPlanarDefense())
end

function TurretData:CopyFrom(src)
    if src == nil then return end
    for _, k in ipairs(SAVE_FIELDS) do
        if src[k] ~= nil then
            self[k] = src[k]
        end
    end
    if src.fed ~= nil then
        self.fed = {}
        for k, v in pairs(src.fed) do
            self.fed[k] = v
        end
    end
    if src.range_used ~= nil then
        self.range_used = {}
        for k, v in pairs(src.range_used) do
            self.range_used[k] = v
        end
    end
    self.bound_uid = src.bound_uid
end

-- 道具的战损颜色/图标靠 netvar 同步到客户端，部署后的炮塔恒定黑化(在 prefab 里设)
-- 图标：常态用官方眼球炮塔原图，战损换成我们自己的闭眼版(在 mod 图集里)
-- atlasname 和 imagename 都会通过 prop accessor 同步给 replica，所以按状态切图集是安全的
local ICON_NORMAL_ATLAS = "images/inventoryimages.xml"
local ICON_NORMAL = "eyeturret_item"
local ICON_BROKEN_ATLAS = "images/inventoryimages/devourer_turret_item_atlas.xml"
local ICON_BROKEN = "devourer_turret_item_broken"

function TurretData:RefreshVisual()
    local inst = self.inst
    if inst == nil or inst._broken == nil then return end
    inst._broken:set(self.broken)
    local item = inst.components.inventoryitem
    if item ~= nil then
        if self.broken then
            item.atlasname = ICON_BROKEN_ATLAS
            item.imagename = ICON_BROKEN
        else
            item.atlasname = ICON_NORMAL_ATLAS
            item.imagename = ICON_NORMAL
        end
    end
end

-- 统一领域半径：攻击射程 / 温度领域 / 灭火 / 农活 / 光环 / 防震 / 酸雨 / 光照 都用它
function TurretData:GetDomainRadius()
    return TurretData.GetDomainRadiusForLevel(self.range_lv)
end

-- 客户端没有这个组件(部署体的数值只在服务端的组件里)，范围环/光照要按同步过来的域宽反查半径
TurretData.DOMAIN_RADIUS = DOMAIN_RADIUS
function TurretData.GetDomainRadiusForLevel(lv)
    return DOMAIN_RADIUS[(lv or 0) + 1] or DOMAIN_RADIUS[#DOMAIN_RADIUS]
end

-- 旧名字保留(prefab 和灭火那边在调)，以后统一换成 GetDomainRadius
TurretData.GetFieldRadius = TurretData.GetDomainRadius

-- 温度领域模式：火炉=升温，冰眼=降温，两者都有=恒温；都没有返回 nil
function TurretData:GetFieldMode()
    if self.has_heat and self.has_crystaleye then
        return "steady"
    elseif self.has_heat then
        return "heat"
    elseif self.has_crystaleye then
        return "cold"
    end
    return nil
end

function TurretData:CanAddRange(prefab)
    if prefab == nil then return false end
    if (self.range_lv or 0) >= MAX_RANGE_LEVEL then return false end
    return not (self.range_used ~= nil and self.range_used[prefab] == true)
end

function TurretData:AddRange(prefab)
    if not self:CanAddRange(prefab) then return false end
    self.range_used = self.range_used or {}
    self.range_used[prefab] = true
    self.range_lv = (self.range_lv or 0) + 1
    if self.inst.ApplyTurretData ~= nil then
        self.inst:ApplyTurretData()
    end
    return true
end

-- 战损剩余修复秒数(供提示用)
function TurretData:GetRepairRemaining()
    if not self.broken then
        return 0
    end
    if self.repair_deadline ~= nil then
        return math.max(0, self.repair_deadline - GetTime())
    end
    return math.max(0, self.repair_left or 0)
end

function TurretData:CancelRepairTask()
    if self.repair_task ~= nil then
        self.repair_task:Cancel()
        self.repair_task = nil
    end
    self.repair_deadline = nil
end

function TurretData:StartRepairTask()
    self:CancelRepairTask()
    if not self.broken then return end
    if self.repair_left == nil then
        self.repair_left = REPAIR_TIME
    end
    local left = math.max(0.1, self.repair_left)
    self.repair_deadline = GetTime() + left
    self.repair_task = self.inst:DoTaskInTime(left, function()
        self.repair_task = nil
        self.repair_deadline = nil
        self.repair_left = nil
        self.broken = false
        self:RefreshVisual()
    end)
end

function TurretData:SetBroken(broken, repair_time)
    self.broken = broken and true or false
    if self.broken then
        self.repair_left = repair_time or REPAIR_TIME
        self:StartRepairTask()
    else
        self:CancelRepairTask()
        self.repair_left = nil
    end
    self:RefreshVisual()
end

-- 全 0 的组件不写存档(老档没这些字段，读进来也是构造函数的默认值)
function TurretData:IsEmpty()
    if self.bound_uid ~= nil or self.broken then return false end
    for _, k in ipairs(SAVE_FIELDS) do
        local v = self[k]
        if v == true or (type(v) == "number" and v > 0) then return false end
    end
    return true
end

function TurretData:OnSave()
    if self:IsEmpty() then
        return nil
    end
    -- 存"剩余秒数"：每次存档按本次会话的完成时刻重算，重启游戏不会把进度重置
    local repair_left = self.repair_left
    if self.broken and self.repair_deadline ~= nil then
        repair_left = math.max(0, self.repair_deadline - GetTime())
    end
    local data = {
        bound_uid = self.bound_uid,
        range_used = self.range_used,
        fed = self.fed,
        broken = self.broken,
        repair_left = repair_left,
    }
    for _, k in ipairs(SAVE_FIELDS) do
        data[k] = self[k]
    end
    return data
end

function TurretData:OnLoad(data)
    if data == nil then return end
    for _, k in ipairs(SAVE_FIELDS) do
        if data[k] ~= nil then
            self[k] = data[k]
        end
    end
    self.bound_uid = data.bound_uid
    self.range_used = data.range_used
    self.fed = data.fed
    self.broken = data.broken or false
    if self.broken then
        self.repair_left = data.repair_left or REPAIR_TIME
        self:StartRepairTask()
    end
    self:RefreshVisual()
end

TurretData.REPAIR_TIME = REPAIR_TIME

-- 已部署炮塔的登记表(按绑定 uid)，避免每帧 FindEntities
local ACTIVE = {}

function TurretData.Register(inst)
    local data = inst ~= nil and inst.components.devourer_turret_data or nil
    if data == nil or data.bound_uid == nil then return end
    ACTIVE[data.bound_uid] = inst
end

function TurretData.FindActiveTurret(uid)
    if uid == nil then return end
    local inst = ACTIVE[uid]
    if inst ~= nil and inst:IsValid() then
        return inst
    end
    ACTIVE[uid] = nil
    -- 兜底：登记表丢失时(热重载/异常读档)扫一遍实体表(只认部署后的炮塔)
    for _, v in pairs(Ents) do
        local data = v.components ~= nil and v.components.devourer_turret_data or nil
        if data ~= nil and data.bound_uid == uid and v.components.combat ~= nil and v:IsValid() then
            ACTIVE[uid] = v
            return v
        end
    end
    return nil
end

-- 派生能力字段：不存盘、不喂食，判定时现算。
-- 好处是"背包换绑 / 套装件数掉了"立刻生效，既不用同步也不用做存档迁移。
local DERIVED_CACHE = {}         -- [uid] = { t = 上次计算时间, value = 0/1 }
local DERIVED_CACHE_TTL = 1      -- 秒；FindBoundPack 要扫玩家和实体表，别每次判定都算
local DERIVED_FIELDS = {
    -- 亮茄寄生免疫：绑定背包攒齐「亮茄粉碎者 + 亮茄锄铲」两件(lunarplant_tool 套装)
    husk_guard = function(data)
        local uid = data.bound_uid
        if uid == nil then
            return 0
        end
        local cache = DERIVED_CACHE[uid]
        local now = GetTime()
        if cache ~= nil and now - cache.t < DERIVED_CACHE_TTL then
            return cache.value
        end
        local pack = TurretData.FindBoundPack(uid)
        local dev = pack ~= nil and pack.components.devourer or nil
        local value = (dev ~= nil and dev.CheckSuit ~= nil and dev:CheckSuit("lunarplant_tool")) and 1 or 0
        DERIVED_CACHE[uid] = { t = now, value = value }
        return value
    end,
}

-- 统一取字段值：派生字段优先，其余按数值/布尔解释(布尔能力按 1 算)
local function GetFieldValue(data, field)
    local derived = DERIVED_FIELDS[field]
    if derived ~= nil then
        return derived(data) or 0
    end
    local value = data[field]
    if value == true then
        return 1
    elseif type(value) ~= "number" then
        return 0
    end
    return value
end

-- 领域覆盖判定：世界事件(蚁狮陷坑、结冰之类)要按坐标问"这里有没有被炮塔领域罩住"。
-- field 传能力字段名(quake_lv / meteor_lv / ice_lv…)，只认已部署、没战损、该能力 >0 的炮塔。
-- 也接受 DERIVED_FIELDS 里的派生字段(husk_guard 这类不存盘的套装能力)。
-- padding：事件自身的波及半径(如陷坑 collapse 3.5)；判定按"领域半径 + padding"，
-- 这样中心在领域外、但波及范围能吃到领域边缘的事件也会被拦。
-- min_level：可选，要求该能力至少达到这个等级(如避雷 2 级才挡闪电团)；布尔能力按 1 算。
-- 遍历登记表而不是 FindEntities：事件是一次性判定，实体表比全图 FindEntities 便宜得多。
function TurretData.IsPointInDomain(x, z, field, padding, min_level)
    if x == nil or z == nil or field == nil then
        return false
    end
    for uid, inst in pairs(ACTIVE) do
        local data = inst ~= nil and inst:IsValid() and inst.components ~= nil
            and inst.components.devourer_turret_data or nil
        if data == nil then
            ACTIVE[uid] = nil
        else
            local value = GetFieldValue(data, field)
            if not data.broken and value > 0 and (min_level == nil or value >= min_level) then
                local tx, _, tz = inst.Transform:GetWorldPosition()
                local radius = data:GetDomainRadius() + (padding or 0)
                local dx, dz = x - tx, z - tz
                if dx * dx + dz * dz <= radius * radius then
                    return true
                end
            end
        end
    end
    return false
end

-- 有没有任意一台炮塔开着这项领域能力(给"要不要接管官方事件"做快速短路用)
function TurretData.HasAnyDomain(field)
    if field == nil then
        return false
    end
    for uid, inst in pairs(ACTIVE) do
        local data = inst ~= nil and inst:IsValid() and inst.components ~= nil
            and inst.components.devourer_turret_data or nil
        if data == nil then
            ACTIVE[uid] = nil
        elseif not data.broken and GetFieldValue(data, field) > 0 then
            return true
        end
    end
    return false
end

function TurretData:OnRemoveFromEntity()
    local uid = self.bound_uid
    if uid ~= nil and ACTIVE[uid] == self.inst then
        ACTIVE[uid] = nil
    end
    self:CancelRepairTask()
end

-- 把炮塔塞进背包：背包满了就直接挤一件出来(参考诅咒猴令牌)，返回是否放进去了
function TurretData.GiveToBoundPack(item, pack, src_pos)
    local container = pack ~= nil and pack.components.container or nil
    if container == nil then
        return false
    end
    if container:GiveItem(item, nil, src_pos, false) then
        return true
    end
    -- 满了：直接弹一件出来，再放一次(只弹一件)
    local numslots = container.numslots or 0
    for i = 1, numslots do
        if container:GetItemInSlot(i) ~= nil then
            container:DropItemBySlot(i)
            break
        end
    end
    return container:GiveItem(item, nil, src_pos, false) and true or false
end

-- 按 uid 找绑定背包：扫所有玩家身上/物品栏里的吞噬者背包
function TurretData.FindBoundPack(uid)
    if uid == nil then return nil end
    local function match(pack)
        local dev = pack ~= nil and pack.components.devourer or nil
        return dev ~= nil and dev.turret_pack_uid == uid and pack or nil
    end
    for _, p in ipairs(AllPlayers) do
        local inv = p.components.inventory
        if inv ~= nil then
            local pack = match(inv:GetEquippedItem(EQUIPSLOTS.BODY))
            if pack ~= nil then return pack end
            local found = inv:FindItems(function(item) return item.prefab == "devourer_pack" end)
            for _, item in pairs(found or {}) do
                pack = match(item)
                if pack ~= nil then return pack end
            end
        end
    end
    -- 背包没被玩家带着(掉在地上、放在箱子里、玩家正在死亡)：扫实体表
    for _, v in pairs(Ents) do
        if v.prefab == "devourer_pack" and v:IsValid() then
            local pack = match(v)
            if pack ~= nil then return pack end
        end
    end
    return nil
end

return TurretData
