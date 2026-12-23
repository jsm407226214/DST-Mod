name = "无科技随机蓝图-Mod专属解锁"
description = "禁用大部分科技机器，大部分科技配方只能通过学习蓝图制作，增加了Mod人物专属物品的解锁。新增「禁止科技」总开关：开启后下方所有禁用选项生效；关闭后不影响原有科技，蓝图掉落相关逻辑也一并关闭"

author = "江湖书生敏而好学"
version = "1.3.0"

forumthread = ""

api_version = 10

icon_atlas = "modicon.xml"
icon = "modicon.tex"

dst_compatible = true

client_only_mod = false
all_clients_require_mod = true

server_filter_tags = {"蓝图","blueprint","随机","random","Mod专属解锁","ModUnlock"}

priority = -99999

-- 中文配置选项
local configuration_options_cn = {
    {
        name = "mod_language",
        label = "语言",
        hover = "改变显示语言",
        options = {
            { description = "自动", data = "auto" },
            { description = "English", data = "_en" },
            { description = "简体中文", data = "_cn" },
        },
        default = "auto",
    },
    {
        name = "disable_tech",
        label = "禁止科技",
        hover = "总开关。开启：禁用科技机器与科技配方，下方所有禁用选项与随机蓝图掉落全部生效；关闭：不影响原有科技，蓝图掉落相关逻辑也一并关闭",
        options = {
            { description = "关闭", data = false },
            { description = "开启", data = true },
        },
        default = true,
    },
    {
        name = "daygift",
        label = "每日惊喜",
        options = {
            {description = "关闭", data=1},
            {description = "开启", data=2},
        },
        default = 2,
    },
    -- {
    --     name = "devourer_pack_type",
    --     label = "每日惊喜-吞噬者背包",
    --     hover = "启用后，每日惊喜可能会生成吞噬者背包或其升级物品，需要吞噬者背包模组",
    --     options = {
    --         {description = "关闭", data=false},
    --         {description = "开启", data=true},
    --     },
    --     default = false,
    -- },
    {
        name = "lantudiaolv",
        label = "蓝图掉落倍率",
        hover = "调整蓝图掉落倍率",
        options = {
            {description = "极低(0.1)", data=0.1},
            {description = "很低(0.25)", data=0.25},
            {description = "低(0.5)", data=0.5},
            {description = "较低(0.75)", data=0.75},
            {description = "默认(1.0)", data=1},
            {description = "较高(1.25)", data=1.25},
            {description = "高(1.5)", data=1.5},
            {description = "很高(2)", data=2},
            {description = "极高(3)", data=3},
        },
        default = 1
    },
    {
        name = "jichulantu",
        label = "禁用基础科技",
        hover = "禁用基础科技蓝图",
        options = {
            {description = "否", data=false},
            {description = "是", data=true},
        },
        default = false
    },
    {
        name = "yuangulantu",
        label = "禁用远古科技",
        hover = "禁用远古科技蓝图",
        options = {
            {description = "否", data=false},
            {description = "是", data=true},
        },
        default = true
    },
    {
        name = "modlantu",
        label = "Mod人物专属解锁",
        hover = "解锁Mod人物专属物品，关闭该选项会导致Mod人物专属物品中，需要科技的物品无法制作",
        options = {
            {description = "否", data=false},
            {description = "是", data=true},
        },
        default = true
    },
    {
        name = "rb_pigking_modify",
        label = "猪王交易蓝图",
        hover = "用蓝图与猪王交易获取新蓝图(50%概率)",
        options = {
            {description = "否", data=false},
            {description = "是", data=true},
        },
        default = true
    },
    {
        name = "rb_nightlight_modify",
        label = "暗夜灯交易与垃圾箱",
        hover = "暗影灯自带2×2格子：放入宝石/蓝图/玩具/食物后点「交易」(产出掉在影灯地上；蓝图33%成功、33次保底未解锁；稀有物资含女王火炬/国王魔杖)；点「摧毁」销毁格内物品(唯一物品除外)",
        options = {
            {description = "否", data=false},
            {description = "是", data=true},
        },
        default = true
    },
    {
        name = "modify_tumbleweed_drops",
        label = "修改风滚草掉落",
        hover = "启用后，风滚草的掉落物将被调整",
        options = {
            {description = "关闭", data = false},
            {description = "开启", data = true},
        },
        default = true,
    },
    -- {
    --     name = "devourer_pack_type",
    --     label = "概率吞噬者背包",
    --     hover = "风滚草开出吞噬者背包的概率，需要吞噬者背包模组和开启修改风滚草掉落",
    --     options = {
    --         {description = "关闭", data=0},
    --         {description = "低≈0.001", data=0.1},
    --         {description = "中≈0.01", data=1},
    --         {description = "高≈0.05", data=5},
    --     },
    --     default = 0
    -- },
}

-- 英文配置选项
local configuration_options_en = {
    {
        name = "mod_language",
        label = "Language",
        hover = "Change display language",
        options = {
            { description = "Auto", data = "auto" },
            { description = "English", data = "_en" },
            { description = "简体中文", data = "_cn" },
        },
        default = "auto",
    },
    {
        name = "disable_tech",
        label = "Disable Technology",
        hover = "Master switch. On: disables tech stations and tech recipes, all options below and random blueprint drops take effect. Off: vanilla technology is untouched, and blueprint drop logic is disabled as well",
        options = {
            { description = "Off", data = false },
            { description = "On", data = true },
        },
        default = true,
    },
    {
        name = "daygift",
        label = "Daily Surprise",
        options = {
            {description = "Off", data=1},
            {description = "On", data=2},
        },
        default = 1,
    },
    -- {
    --     name = "devourer_pack_type",
    --     label = "Daily Surprise - Devourer Pack",
    --     hover = "If enabled, Daily Surprise may generate Devourer Pack or its upgrade items. Requires Devourer Pack mod",
    --     options = {
    --         {description = "Off", data=false},
    --         {description = "On", data=true},
    --     },
    --     default = false,
    -- },
    {
        name = "lantudiaolv",
        label = "Blueprint Drop Rate",
        hover = "Adjust blueprint drop rate",
        options = {
            {description = "Very Low(0.1)", data=0.1},
            {description = "Low(0.25)", data=0.25},
            {description = "Medium Low(0.5)", data=0.5},
            {description = "Slightly Low(0.75)", data=0.75},
            {description = "Default(1.0)", data=1},
            {description = "Slightly High(1.25)", data=1.25},
            {description = "High(1.5)", data=1.5},
            {description = "Very High(2)", data=2},
            {description = "Extremely High(3)", data=3},
        },
        default = 1
    },
    {
        name = "jichulantu",
        label = "Disable Basic Tech",
        hover = "Disable basic technology blueprints",
        options = {
            {description = "No", data=false},
            {description = "Yes", data=true},
        },
        default = false
    },
    {
        name = "yuangulantu",
        label = "Disable Ancient Tech",
        hover = "Disable ancient technology blueprints",
        options = {
            {description = "No", data=false},
            {description = "Yes", data=true},
        },
        default = true
    },
    {
        name = "modlantu",
        label = "Mod Character Blueprints",
        hover = "Unlock mod character exclusive items. Disabling this will make tech-dependent items from mod characters unavailable to craft",
        options = {
            {description = "No", data=false},
            {description = "Yes", data=true},
        },
        default = true
    },
    {
        name = "rb_pigking_modify",
        label = "Pig King Blueprint Trade",
        hover = "Trade blueprints with Pig King for new ones(50% chance)",
        options = {
            {description = "No", data=false},
            {description = "Yes", data=true},
        },
        default = true
    },
    {
        name = "rb_nightlight_modify",
        label = "Night Light Trade & Trash Bin",
        hover = "Night Light has a 2x2 grid: put gems/blueprints/toys/food in and click Trade (rewards drop around the lamp; blueprints have 33% success and guarantee an unlocked one every 33 trades; rare loot includes Queen's Torch/King's Staff); click Destroy to destroy contents except irreplaceable items",
        options = {
            {description = "No", data=false},
            {description = "Yes", data=true},
        },
        default = true
    },
    {
        name = "modify_tumbleweed_drops",
        label = "Modify Tumbleweed Drops",
        hover = "If enabled, Tumbleweed drops will be modified",
        options = {
            {description = "Off", data = false},
            {description = "On", data = true},
        },
        default = true,
    },
    -- {
    --     name = "devourer_pack_type",
    --     label = "Devourer Pack Chance",
    --     hover = "Chance to get Devourer Pack from tumbleweed. Requires Devourer Pack mod and enabled Modify Tumbleweed Drops",
    --     options = {
    --         {description = "Disabled", data=0},
    --         {description = "Low≈0.001", data=0.1},
    --         {description = "Medium≈0.01", data=1},
    --         {description = "High≈0.05", data=5},
    --     },
    --     default = 0
    -- },
}

-- 根据语言返回配置
local function GetConfigurationOptions()
    return (locale == "zh" or locale == "zhr") and configuration_options_cn or configuration_options_en
end

configuration_options = GetConfigurationOptions()