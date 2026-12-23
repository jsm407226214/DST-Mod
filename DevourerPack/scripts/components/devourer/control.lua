-- 吞噬者背包 - 控制功能模块(Mixin)
-- 通过 devourer.lua 入口加载：require("components/devourer/control")(Devourer)

local add_utils = require("utils/add_utils")
local shared = require("components/devourer/shared")
local add_configs = require("configs/add_configs")

return function(Devourer)

local function WakeUp(owner)
    if not owner or not owner:IsValid() or not owner.components.health or owner.components.health:IsDead() then return end

    -- 如果 heal task 还在 owner 身上，取消它
    if owner._sleep_heal_task then
        owner._sleep_heal_task:Cancel()
        owner._sleep_heal_task = nil
    end

    if owner.sg:HasStateTag("sleeping") or owner.sg:HasStateTag("bedroll") then
        owner.sg.statemem.iswaking = true
        owner.sg:GoToState("wakeup")
    end
end

local function StartSleepHeal(self)
    local stats = self.stats
    if not stats then return end
    local inst = self.inst
    local owner = inst.components.inventoryitem and inst.components.inventoryitem.owner
    if not owner then return end

    -- 取消旧任务(可能在 owner 身上残留)
    if owner._sleep_heal_task then
        owner._sleep_heal_task:Cancel()
        owner._sleep_heal_task = nil
    end

    owner._sleep_heal_task = owner:DoPeriodicTask(1, function()
        local hunger = owner.components.hunger
        local health = owner.components.health
        local sanity = owner.components.sanity
        add_utils.debug_print("Sleep Heal Tick: Checking conditions. Hunger:", hunger and hunger.current or "nil", " Health:", health and health.current or "nil", " Sanity:", sanity and sanity.current or "nil")

        local sleep_hunger_cost = stats.sleep_hunger_cost
        local sleep_health = stats.sleep_health
        local sleep_sanity = stats.sleep_sanity

        add_utils.debug_print("Sleep Heal Tick: hunger cost =", sleep_hunger_cost, " health regen =", sleep_health, " sanity regen =", sleep_sanity)
        if not hunger or not health or not sanity then return end

        -- 饿到极限就强制醒来
        if hunger:IsStarving() then
            add_utils.debug_print("Hunger is starving, waking up")
            WakeUp(owner)
            return
        end

        if hunger.current >= sleep_hunger_cost then
            hunger:DoDelta(-sleep_hunger_cost)
        else
            add_utils.debug_print("Not enough hunger, waking up")
            WakeUp(owner)
            return
        end

        -- 回血：效率越高回得越多
        if health:GetPercentWithPenalty() < 1 then
            -- add_utils.debug_print("Healing health by", sleep_health)
            health:DoDelta(sleep_health)
        end

        -- 回精神
        if sanity:GetPercentWithPenalty() < 1 then
            -- add_utils.debug_print("Healing sanity by", sleep_sanity)
            sanity:DoDelta(sleep_sanity)
        end
        -- 如果血量和精神都满了，也醒来
        if health:GetPercentWithPenalty() >= 1 and sanity:GetPercentWithPenalty() >= 1 then
            add_utils.debug_print("Health and sanity fully healed, waking up")
            WakeUp(owner)
            return
        end
    end)
end


-- 控制睡觉
function Devourer:ChangeSleep(sleep)
    local msg = nil
    local stats = self.stats
    local owner = self.inst.components.inventoryitem.owner
    if not owner or not owner:IsValid() or not owner.components.health or owner.components.health:IsDead() then return end
    if not stats then return end

    if sleep then
        if owner.sg:HasStateTag("sleeping") or owner.sg:HasStateTag("bedroll") then
            return
        end

        add_utils.debug_print("当前时间：", TheWorld.state.isdusk and "黄昏" or TheWorld.state.isnight and "夜晚" or "白天", " 是否洞穴：", TheWorld:HasTag("cave") and "是" or "否")
        add_utils.debug_print("睡觉条件：夜晚睡觉=", stats.night_sleep, " 白天睡觉=", stats.daytime_sleep)
        -- 根据时间段和是否洞穴判断是否允许睡觉
        if TheWorld.state.isdusk or TheWorld.state.isnight or TheWorld:HasTag("cave") then -- 黄昏夜晚或洞穴
            if not stats.night_sleep then msg = STRINGS.DP_DevourerPack.SLEEP.night_error return msg end
        else
            if not stats.daytime_sleep then msg = STRINGS.DP_DevourerPack.SLEEP.daytime_error return msg end
        end

        -- 进入视觉状态
        owner.sg:GoToState("devourer_pack_bedroll")

        -- 启动恢复逻辑
        StartSleepHeal(self)
    else
        add_utils.debug_print("尝试醒来，当前状态：", owner.sg:HasStateTag("sleeping") and "睡觉中" or "非睡觉状态")
        WakeUp(owner)
    end
end

-- ============================================
-- 控制功能相关方法
-- ============================================

-- 校验客户端传来的控制开关参数(key 必须存在，value 必须是该 key 的合法选项)
local function IsValidControlValue(key, value)
    local cfg = STRINGS.DEVOURER_CONTROLS and STRINGS.DEVOURER_CONTROLS[key]
    if not cfg or type(value) ~= "number" then
        return false
    end
    for _, opt in ipairs(cfg.options or {}) do
        if opt.value == value then
            return true
        end
    end
    return false
end

-- 更改控制开关状态
function Devourer:ChangeControlSwitch(key, value)
    local result = { success = false, reason = "", key = key, value = value }
    if not IsValidControlValue(key, value) then
        result.reason = "无效参数"
        add_utils.debug_print("[Devourer:ChangeControlSwitch] 非法参数 key:", tostring(key), "value:", tostring(value))
        return result
    end
    -- 未解锁的档位直接拒绝(面板/快捷键都会拿到原因，不再"选了又弹回去")
    local lock_reason = self:GetControlLockReason(key, value)
    if lock_reason ~= nil then
        result.reason = lock_reason
        result.value = self.control_switch[key]
        add_utils.debug_print(string.format("[控制开关] %s=%s 被拒：%s", tostring(key), tostring(value), tostring(lock_reason)))
        return result
    end
    -- 根据当前功能调用对应的处理函数
    if key == "AreaAttack" then
        self.control_switch[key] = value
        result.success = true
    elseif key == "Reflect" then
        self.control_switch[key] = value
        self:ChangeSingleReflect(value == 2 or value == 4) -- 单体反伤
        result.success = true
    elseif key == "SanityChange" then
        -- 必须按客户端选中的值切换：之前不传 value，服务端自己 1→2→3 循环，
        -- 客户端标签和服务端状态一旦错位就会“按一下没反应、再按一下跳两格”。
        result.reason = self:ChangeSanityStatus(value)     -- 精神状态变更(1正常 2启迪 3暗影)
        result.success = result.reason == nil and true or false
        result.value = self.control_switch[key]  -- 返回实际应用的状态(未解锁时会被 ChangeSanityStatus 拒绝)
    elseif key == "TreadWater" then
        result.reason = self:_HandleTreadWater(value) -- 水面行走：关闭/踏水/滑行(洞穴 关闭/开启)
        result.success = result.reason == nil and true or false
        result.value = self.control_switch[key]   -- 服务端可能把踏水档降级成滑行(3)，回传实际值
    elseif key == "PigSummon" then
        result.reason = self:ChangePigSummon(value)              -- 召唤猪人
        result.success = result.reason == nil and true or false
    elseif key == "NightVision" then
        result.reason = self:ChangeLight(value)-- 夜视
        result.success = result.reason == nil and true or false
        result.value = self.control_switch[key]  -- 返回实际应用的状态
    elseif key == "KeepTemp" then
        self.control_switch[key] = value
        local owner = self.inst.components.inventoryitem.owner
        shared.monitor_temperature(self, owner)  -- 使用 shared 模块的函数
        result.success = true
    elseif key == "ExtraDamage" then
        self.control_switch[key] = value
        result.reason = self:ChangeExtraDamage()-- 额外伤害
        result.success = result.reason == nil and true or false
    elseif key == "SpecialAttack" then
        -- 攻击特效总开关：只记开关值，命中时实时读取
        self.control_switch[key] = value
        result.success = true
    elseif key == "DevourerBee" then
        self.control_switch[key] = value
        result.success = true
    elseif key == "Electric" then
        self.control_switch[key] = value
        add_utils.debug_print(string.format("[电击开关] 服务端收到设置: value=%s", tostring(value)))
        result.success = true
    elseif key == "GestaltAttack" then
        self.control_switch[key] = value
        result.success = true
    elseif key == "StopDrop" then
        self.control_switch[key] = value
        result.success = true
    elseif key == "Luck" then
        self.control_switch[key] = value
        self:ChangeLuck() -- 幸运开关
        result.success = true
    elseif key == "RainProtect" then
        self.control_switch[key] = value
        self:ApplyWaterproof(value == 2)
        result.success = true
    elseif key == "SleepAnywhere" then
        result.reason = self:ChangeSleep(value == 1) -- 睡觉开关
        if result.reason then
            result.success = false
            result.value = 0
        else
            result.success = true
            self.control_switch[key] = value -- 睡觉成功了才变化状态
        end
    elseif key == "QueenTorch" then
        self.control_switch[key] = value
        self:UpdateTorchAura() -- 立即刷新退避领域
        result.success = true
    elseif key == "WindForce" then
        self.control_switch[key] = value
        self:UpdateWindForceTag() -- 立即挂上/摘掉 notraptrigger(有时就想踩陷阱)
        result.success = true
    elseif key == "ShadowLure" then
        self.control_switch[key] = value
        self:UpdateShadowLureTag() -- 立即挂上/摘掉吸引影怪的 shadowlure 标签
        result.success = true
    elseif key == "AbyssSummon" then
        -- 只记开关值：触手是在 On_Hit 里实时读的，关掉即刻不再召唤，不用重算属性
        self.control_switch[key] = value
        result.success = true
    elseif key == "DebugLog" then
        -- 纯日志开关：不涉及等级/解锁，只改运行期标志。
        -- 所有 add_utils.debug_print 读的都是 TUNING.DEVOURER_DEBUG，
        -- 所以这一行改完，下面那句 debug_print 立刻就开始输出了。
        self.control_switch[key] = value
        TUNING.DEVOURER_DEBUG = (value == 2)
        result.success = true
    else
        result.reason = "未知的控制开关键:"..key
        result.success = false
    end
    add_utils.debug_print(string.format("[控制开关] %s 请求=%s 实际应用=%s 成功=%s 原因=%s",
        tostring(key), tostring(value), tostring(self.control_switch[key]),
        tostring(result.success), tostring(result.reason)))
    return result
end

-- 获取可控制的功能列表(从STRINGS.DEVOURER_CONTROLS获取，并按order排序)
function Devourer:GetControlFunctions()
    local functions = {}
    for key, cfg in pairs(STRINGS.DEVOURER_CONTROLS) do
        if cfg.order then
            table.insert(functions, { key = key, name = cfg.name, options = cfg.options, order = cfg.order })
        end
    end
    table.sort(functions, function(a, b) return (a.order or 999) < (b.order or 999) end)
    return functions
end

-- 切换当前绑定的功能(快捷键调用)
-- 返回值：{success = true/false, current_func = 当前功能信息}
function Devourer:SwitchControlFunction()
    local control_functions = self:GetControlFunctions()
    if #control_functions == 0 then
        add_utils.debug_print("[Devourer:SwitchControlFunction] 没有可切换的功能")
        return { success = false, reason = "没有可切换的功能" }
    end
    
    -- 找到当前绑定功能的索引
    local current_index = 1
    for i, func in ipairs(control_functions) do
        if func.key == self.current_bound_function then
            current_index = i
            break
        end
    end
    
    -- 循环切换到下一个功能
    current_index = current_index % #control_functions + 1
    local current_func = control_functions[current_index]
    
    -- 保存当前绑定的功能
    self.current_bound_function = current_func.key
    
    -- 显示切换提示
    if self.inst.components.talker then
        self.inst.components.talker:Say(string.format("已绑定：%s", current_func.name))
    end
    
    add_utils.debug_print("[Devourer:SwitchControlFunction] 切换功能: " .. current_func.key .. " (" .. current_func.name .. ")")
    return { success = true, current_func = current_func }
end

-- 控制开关的解锁门槛：返回 nil 表示这个档位能用，否则返回给玩家看的原因
-- 口径是"选了有没有意义"：没有对应来源/等级/套装可选的档位直接不给选，避免选了没效果还弹回去
function Devourer:GetControlLockReason(key, value)
    local lock = STRINGS.DP_DevourerPack.CONTROL_LOCK or {}
    local lv = (self.packlv and self.packlv.level) or 1
    local stats = self.stats or {}
    local function has(field)
        local v = stats[field]
        return v ~= nil and v ~= false and (type(v) ~= "number" or v > 0)
    end
    if key == "AreaAttack" and value >= 2 then
        if lv < 2 then return lock.NEED_LV2 end
        if (stats.shadow or 0) < 3 or not self:CheckSuit("shadow") then return lock.NEED_SHADOW3 end
    elseif key == "Reflect" then
        if value >= 2 and not (has("basereflect") or has("planarreflect") or has("aoereflect")) then
            return lock.NEED_REFLECT
        end
        if value >= 3 and lv < 3 then return lock.NEED_LV3 end
    elseif key == "SanityChange" then
        if value == 2 and not self:IsSanityStatusAvailable(2) then return lock.NEED_LUNAR end
        if value == 3 and not self:IsSanityStatusAvailable(3) then return lock.NEED_SHADOW_SANITY end
    elseif key == "TreadWater" and value >= 2 then
        if TheWorld:HasTag("cave") then
            -- 洞穴只有 关闭/开启(虚空行走)，滑行档不存在
            if value == 3 then return lock.GLIDE_NEED_SURFACE end
            if lv < 3 then return lock.NEED_LV3 end
            if not has("voidwalk") then return lock.NEED_TREADWATER end
        elseif value == 2 then
            -- 地表选踏水必须满足 3 级+踏水来源；不再放行"自动按滑行处理"的伪档位，
            -- 否则控制面板/快捷键会在 关闭(1) 与 滑行(3) 之间卡住，关不掉
            if not (lv >= 3 and has("treadwater")) then
                if lv < 3 then return lock.NEED_LV3 end
                return lock.NEED_TREADWATER
            end
        elseif value == 3 then
            if not has("glide") then return lock.NEED_GLIDE end
        end
    elseif key == "PigSummon" and value >= 2 then
        if not self:CheckSuit("pig_guard_suit") then return lock.NEED_PIG_SUIT end
    elseif key == "NightVision" then
        if (value == 2 or value == 4 or value == 5) and not has("light") then return lock.NEED_LIGHT end
        if (value == 3 or value == 4) and not self:CheckSuit("nightvision") then return lock.NEED_NIGHTVISION end
    elseif key == "ExtraDamage" and value >= 2 then
        if lv < 2 then return lock.NEED_LV2 end
    elseif key == "DevourerBee" and value >= 2 then
        if not has("devourer_bee") then return lock.NEED_BEE end
    elseif key == "Electric" and value >= 2 then
        if not has("electricattack_nigth") and not has("electricattack_day") then return lock.NEED_ELECTRIC end
    elseif key == "GestaltAttack" and value >= 2 then
        if lv < 3 or not self:CheckEnable("alterguardianhat") then return lock.NEED_LUNAR end
    elseif key == "Luck" then
        if value == 2 and not has("luck") then return lock.NEED_LUCK end
        if value == 3 and not has("badluck") then return lock.NEED_BADLUCK end
    elseif key == "RainProtect" and value >= 2 then
        if not has("waterproof") then return lock.NEED_WATERPROOF end
    elseif key == "SleepAnywhere" and value >= 1 then
        if not has("night_sleep") and not has("daytime_sleep") then return lock.NEED_TENT end
    elseif key == "QueenTorch" and value >= 2 then
        if lv < 3 or not self:CheckEnable("queen_torch") then return lock.NEED_QUEEN_TORCH end
    elseif key == "WindForce" and value >= 2 then
        local max_count = (add_configs.suits.notraptrigger or {}).max or 2
        if (stats.notraptrigger or 0) < max_count or not self:CheckSuit("notraptrigger") then
            return lock.NEED_WIND
        end
    elseif key == "ShadowLure" and value >= 2 then
        if not self:CheckEnable("thurible") then return lock.NEED_THURIBLE end
    elseif key == "AbyssSummon" and value >= 2 then
        -- 铥矿棒是深渊召唤的唯一来源，没吞过就只能关着
        if not has("abyss_summon") then return lock.NEED_ABYSS_SUMMON end
    elseif key == "KeepTemp" then
        if value == 2 and not has("kw") then return lock.NEED_KW end
        if value == 3 and not has("kc") then return lock.NEED_KC end
    end
    return nil
end

-- 某个选项当前是否可用(快捷键要跳过未解锁的选项，否则按了会被服务端拒绝、看起来没反应)
function Devourer:IsControlValueAvailable(key, value)
    return self:GetControlLockReason(key, value) == nil
end

-- 执行当前绑定的功能(快捷键调用)
-- 返回值：{success = true/false, key = 功能键, value = 新值, reason = 原因}
function Devourer:ExecuteControlFunction()
    local control_functions = self:GetControlFunctions()
    if #control_functions == 0 then
        add_utils.debug_print("[Devourer:ExecuteControlFunction] 没有可执行的功能")
        return { success = false, reason = "没有可执行的功能" }
    end
    
    local current_func_key = self.current_bound_function or control_functions[1].key
    
    -- 获取当前功能配置
    local control_config = STRINGS.DEVOURER_CONTROLS[current_func_key]
    if not control_config then
        add_utils.debug_print("[Devourer:ExecuteControlFunction] 无效的功能键: " .. current_func_key)
        return { success = false, reason = "无效的功能键" }
    end
    
    -- 获取当前值
    local current_value = self.control_switch[current_func_key] or control_config.default or 1
    
    -- 计算下一个值(循环切换)；档位按世界取(水面行走洞穴只有 关闭/开启)
    local options = add_configs.GetControlOptions(current_func_key, TheWorld:HasTag("cave"))
    if not options or #options == 0 then
        add_utils.debug_print("[Devourer:ExecuteControlFunction] 功能 " .. current_func_key .. " 没有可切换的选项")
        return { success = false, reason = "该功能没有可切换的选项" }
    end
    
    -- 找到当前值的索引
    local current_index = 1
    for i, opt in ipairs(options) do
        if opt.value == current_value then
            current_index = i
            break
        end
    end

    -- 只在「关闭 + 已解锁档位」之间循环；全部未解锁时把原因提示给玩家
    local next_index = nil
    local lock_reasons = {}
    for i = 1, #options do
        local idx = (current_index - 1 + i) % #options + 1
        local opt = options[idx]
        if opt.value ~= current_value and self:IsControlValueAvailable(current_func_key, opt.value) then
            next_index = idx
            break
        end
        local reason = self:GetControlLockReason(current_func_key, opt.value)
        if reason ~= nil and reason ~= "" then
            table.insert(lock_reasons, reason)
        end
    end
    if next_index == nil then
        local reason = #lock_reasons > 0 and table.concat(lock_reasons, "；") or "当前没有可切换的档位"
        if self.inst.components.talker ~= nil then
            self.inst.components.talker:Say(reason)
        end
        add_utils.debug_print("[Devourer:ExecuteControlFunction] " .. current_func_key .. " 无可切换档位：" .. reason)
        return { success = false, key = current_func_key, value = current_value, reason = reason }
    end
    local next_value = options[next_index].value

    -- 调用SetControl方法执行切换(is_hotkey = true)
    local result = self:SetControl(current_func_key, next_value, nil, true)

    add_utils.debug_print("[Devourer:ExecuteControlFunction] 执行功能: " .. current_func_key .. ", 值: " .. current_value .. " -> " .. next_value)
    return result or { success = true, key = current_func_key, value = next_value }
end

-- 设置控制开关(带权限验证和结果反馈)
-- @param key 控制开关的键名
-- @param value 要设置的值
-- @param callback_id 客户端回调ID(用于面板)
-- @param is_hotkey 是否是快捷键调用(布尔值)，如果是则通知玩家切换结果
function Devourer:SetControl(key, value, callback_id, is_hotkey)
    local result = self:ChangeControlSwitch(key, value)

    result.callback_id = callback_id  -- 客户端传来的唯一标识

    -- 成功则更新服务端数据并同步到Replica
    if result.success then
        add_utils.debug_print("[Devourer:SetControl] 成功更新，key:", key, " value:", value)
        self:_SyncControlsToReplica()  -- 同步到Replica(你已实现的逻辑)
    end

    -- 如果是快捷键调用，通知玩家切换结果
    if is_hotkey and result.success then
        local control_config = STRINGS.DEVOURER_CONTROLS[key]
        if control_config then
            local option_text = ""
            -- 用服务端实际应用后的值取文案(例如地表选踏水但自动降级成滑行，提示的是滑行)
            local options = add_configs.GetControlOptions(key, TheWorld:HasTag("cave"))
            for _, opt in ipairs(options) do
                if opt.value == result.value then
                    option_text = opt.text
                    break
                end
            end
            if self.inst.components.talker and option_text ~= "" and key ~= "SleepAnywhere" then
                self.inst.components.talker:Say(string.format("已切换至：%s [%s]", control_config.name, option_text))
            end
        end
    elseif is_hotkey and not result.success then
         -- 快捷键调用但失败，通知玩家原因
        self.inst.components.talker:Say(result.reason or "无法切换功能")
    end

    -- 发送完整结果到客户端(包含success和reason)
    local owner = self.inst.components.inventoryitem.owner
    shared.RefreshEquip(self.inst, owner) -- 使用 shared 模块的函数刷新装备状态
    if owner and owner:IsValid() then
        add_utils.debug_print("[Devourer:SetControl] 发送结果到客户端，key:", key, " value:", result.value, " success:", result.success, " reason:", result.reason, " callback_id:", result.callback_id)
        
        SendModRPCToClient(
            CLIENT_MOD_RPC["devourer_pack"]["OnControlUpdated"],
            owner.userid,        -- 只用于路由，回调里拿不到
            result.success and 1 or 0,   -- 布尔会被 RPC 序列化丢掉，用 1/0
            tostring(result.key or ""),
            tonumber(result.value) or 0,
            tostring(result.reason or ""),
            tonumber(result.callback_id) or 0
        )
    else
        add_utils.debug_print("[Devourer:SetControl] 无有效拥有者，无法发送结果到客户端")
    end
end

end
