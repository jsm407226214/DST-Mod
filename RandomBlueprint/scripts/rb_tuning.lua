-- 禁止科技总开关：开启时下方的禁用选项与随机蓝图掉落逻辑才生效
local DISABLE_TECH = GetModConfigData("disable_tech")
if DISABLE_TECH == nil then
    DISABLE_TECH = true
end
TUNING.RB_DISABLE_TECH = DISABLE_TECH

-- 用于其他模组校验判断无科技随机蓝图是否加载（关闭总开关时视为未启用无科技随机蓝图）
TUNING.RANDOM_BLUEPRINT_CHECK = DISABLE_TECH

-- 语言
TUNING.MOD_LANGUAGE = GetModConfigData("mod_language")

-- TUNING.DEVOURER_PACK_TYPE = GetModConfigData("devourer_pack_type") -- 吞噬者背包开启风滚草概率掉落

TUNING.MODIFY_TUMBLEWEED_DROPS = GetModConfigData("modify_tumbleweed_drops") -- 开启风滚草修改掉落

TUNING.RB_PIGKING_MODIFY = GetModConfigData("rb_pigking_modify") -- 猪王配置

TUNING.RB_NIGHTLIGHT_MODIFY = GetModConfigData("rb_nightlight_modify") -- 暗夜灯配置
