--是否为中文
local isCh = locale == "zh" or locale == "zhr"
-- Mod的名字
name = isCh and "吞噬者" or "Devourer"
-- 作者名
author = "江湖书生敏而好学" 
-- Mod版本，可以自由设定任何值，但如果要在Steam更新自己的Mod，就必须和已经上传的Mod版本有差别。
version = "1.2.1"
-- mod描述
description = isCh and ([[
[版本: %s]
吞噬万物，天下归一
]]):format(version)
or ([[
[Version: %s]
Devour All Things
]]):format(version)


-- Mod在klei论坛的地址，没有可以留空，但不可删除
forumthread = ""
-- Mod的API版本，当前联机版固定为10
api_version = 10
-- 兼容联机版，因为我们是做联机版Mod，所以此项为true
dst_compatible = true
-- 要求所有客户端都下载此Mod。当有需要发送给客户端的自定义数据时，此项为true。所谓自定义数据有两类，一是自定义动画和图片，二是自定义的网络变量。
all_clients_require_mod = true
-- Mod的图标xml文档路径，需要有对应文件存在，否则Mod图标会显示为空白。
icon_atlas = "modicon.xml"
-- Mod图标文件名称
icon = "modicon.tex"


local function AddOpt(desc, data, hover)
	return { description = desc, data = data, hover = hover }
end
local thePanelKeys = {
	AddOpt("关闭", false),
	AddOpt("B", 98),
	AddOpt("C", 99),
	AddOpt("G", 103),
	AddOpt("H", 104),
	AddOpt("I", 105, "该项是饥荒检查自身皮肤的默认按键, 不怕冲突可以选"),
	AddOpt("J", 106),
	AddOpt("K", 107),
	AddOpt("L", 108),
	AddOpt("N", 110),
	AddOpt("O", 111),
	AddOpt("P", 112),
	AddOpt("R", 114),
	AddOpt("T", 116),
	AddOpt("V", 118),
	AddOpt("X", 120),
	AddOpt("Z", 122),
	AddOpt("减号-", 45),
	AddOpt("加号+", 61),
	AddOpt("鼠标 侧键A", 1005, "不同鼠标可能不生效"),
	AddOpt("鼠标 侧键B", 1006, "不同鼠标可能不生效"),
	AddOpt("关闭", false, " ↑↑↑ 上面不是有关闭按钮嘛 ↑↑↑ ,干嘛要在这里关"),
	AddOpt("<", 44, "小于号或者逗号"),
	AddOpt(">", 46, "大于号或者小数点"),
	AddOpt(":", 59, "冒号或者分号"),
	AddOpt("'", 39, "单引号或者双引号"),
	AddOpt("[", 91, "左括号"),
	AddOpt("]", 93, "右括号"),
	AddOpt("\\", 92, "右斜杠"),
	AddOpt("F1", 282),
	AddOpt("F2", 283),
	AddOpt("F3", 284),
	AddOpt("F4", 285),
	AddOpt("F5", 286),
	AddOpt("F6", 287),
	AddOpt("F7", 288),
	AddOpt("F8", 289),
	AddOpt("F9", 290),
	AddOpt("F10", 291),
	AddOpt("F11", 292),
	AddOpt("方向键(↑)", 273),
	AddOpt("方向键(↓)", 274),
	AddOpt("方向键(←)", 276),
	AddOpt("方向键(→)", 275),
	AddOpt("关闭", false, " ↑↑↑ 上面不是有关闭按钮嘛 ↑↑↑ ,干嘛要在这里关"),
	AddOpt("PageUp", 280, "PageUp"),
	AddOpt("PageDown", 281, "PageDown"),
	AddOpt("Home", 278, "Home"),
	AddOpt("Insert", 277, "Insert"),
	AddOpt("Delete", 127, "Delete"),
	AddOpt("End", 279, "End"),
	AddOpt("Pause", 19, "Pause"),
	AddOpt("Scroll Lock", 145, "Scroll Lock"),
	AddOpt("CAPSLOCK大写锁定", 301, "CAPSLOCK大写锁定"),
	AddOpt("左ALT", 308, "游戏默认的检查键, 请确保不冲突再使用此按键"),
	AddOpt("右ALT", 307, "游戏默认的检查键, 请确保不冲突再使用此按键"),
	AddOpt("左CTRL", 306, "左CTRL"),
	AddOpt("右CTRL", 305, "右CTRL"),
	AddOpt("右Shift", 303, "右Shift"),
	AddOpt("小键盘0", 256, "小键盘0"),
	AddOpt("小键盘1", 257, "小键盘1"),
	AddOpt("小键盘2", 258, "小键盘2"),
	AddOpt("小键盘3", 259, "小键盘3"),
	AddOpt("小键盘4", 260, "小键盘4"),
	AddOpt("小键盘5", 261, "小键盘5"),
	AddOpt("小键盘6", 262, "小键盘6"),
	AddOpt("小键盘7", 263, "小键盘7"),
	AddOpt("小键盘8", 264, "小键盘8"),
	AddOpt("小键盘9", 265, "小键盘9"),
	AddOpt("小键盘 .", 266, "小键盘 ."),
	AddOpt("小键盘 /", 267, "小键盘 /"),
	AddOpt("小键盘 *", 268, "小键盘 *"),
	AddOpt("小键盘 -", 269, "小键盘 -"),
	AddOpt("小键盘 +", 270, "小键盘 +"),
	AddOpt("关闭", false, " ↑↑↑ 上面不是有关闭按钮嘛 ↑↑↑ ,干嘛要在这里关"),
}


-- 服务器过滤标签，会在其他人使用标签筛选功能时起作用，标签可以写英文也可以写中文，可以添加多个标签。
server_filter_tags = { 
    "武器",
} 

-- 开关类配置项（configuration_options 里 options = boolKeys 用到；
-- 之前只引用了名字没定义，导致「调试日志」这一项没有可选项）
local boolKeys = {
    { description = isCh and "开启" or "Enabled", data = true },
    { description = isCh and "关闭" or "Disabled", data = false }
}

-- 越低加载越慢，如果有需要前置mod的，要比前置mod的优先级低
priority = 1

-- 配置选项
configuration_options = {
    {
        name = "devourer_language",
        label = isCh and "语言" or "Language",
        hover = isCh and "改变显示语言" or "Change display language",
        options = {
            { description = isCh and "自动" or "Auto", data = "auto" },
            { description = "English", data = "_en" },
            { description = "简体中文", data = "_cn" }
        },
        default = "auto"
    },
    {
        name = "devourer_control_panel_key",
        label = isCh and "控制面板" or "Panel Switch Key",
        hover = isCh and "功能控制面板的显示开关" or "Control Panel Toggle Key",
        options = thePanelKeys,
        default = 289 -- 默认F7
    },
    {
        name = "devourer_body_debug",
        label = isCh and "调试日志（初始值）" or "Debug Log (initial)",
        hover = isCh and "进游戏时是否输出调试日志。进游戏后可随时在手杖面板「控制」页开关，面板的修改只对本次游戏有效"
            or "Whether to log debug output when the world loads. Toggle it anytime in the staff panel's Control page; panel changes last for this session only",
        options = boolKeys,
        default = false
    },
}