STRINGS = GLOBAL.STRINGS

STRINGS.NAMES.DEVOURER_PACK = "吞噬者背包" -- 物体在游戏中显示的名字
-- 四阶段进化名：Lv.4 需要背包达到满级(3级+4×9格+特殊格全解锁)才启用
STRINGS.NAMES.DEVOURER_PACK_NAMES = {
    [1] = "贪食袋",
    [2] = "同化囊",
    [3] = "噬物胃",
    [4] = "吞噬者",
}

STRINGS.CHARACTERS.GENERIC.DESCRIBE.DEVOURER_PACK = "春雨、夏暑、秋凉、冬寒、月亮、暗影" -- 物体的检查描述
STRINGS.RECIPE_DESC.DEVOURER_PACK = "吞噬、吸收、进化。我即是世界" -- 物体的制作栏描述
STRINGS.DP_DEVOUR_ACTION = "吞噬"

STRINGS.DEVOURER_CONTROLS = {
    -- 范围攻击：开关
    AreaAttack = {
        name = "范围攻击",
        hover = "获取：背包2级，且暗影套装凑满3件(暗夜剑/暗夜甲/骨头盔甲/骨头头盔/暗影香炉/梦魇护符)\n" ..
                "功能：命中后以目标为圆心3米追加一次暗影范围伤害\n" ..
                "倍率：3件=武器伤害25%，6件=50%\n" ..
                "消耗：范围伤害命中额外目标时扣1点精神(只打单一目标不扣)\n" ..
                "过滤：不打墙、建筑、跟随宠物与能量静电",
        options = {
            { text = "关闭", value = 1 },
            { text = "开启", value = 2 }
        },
        order = 1,
        default = 2  -- 默认开启
    },

    -- 反伤：关闭/单体/群体/全开
    Reflect = {
        name = "反伤模式",
        hover = "单体：吞噬饼干切割机帽/荆棘外壳/WX78电气化电路/荆棘茄甲，各+10物理反伤，背包1级即可\n" ..
                "群体：荆棘光环自动反弹周围敌人，来源饼干切割机帽/荆棘外壳各1点，需背包3级\n" ..
                "数值：位面反伤来自荆棘茄甲(+10)；另可叠加按攻击者最大生命1%的反射(最低1点，5秒冷却)\n" ..
                "群体反伤冷却=4-点数 秒，点数越高反弹越频繁",
        options = {
            { text = "关闭", value = 1 },
            { text = "单体反伤", value = 2 },
            { text = "群体反伤", value = 3 },
            { text = "全开", value = 4 }
        },
        order = 2,
        default = 4  -- 默认全开
    },

    -- 精神状态变化：关闭/暗影/启迪
    SanityChange = {
        name = "精神状态变化",
        hover = "启迪模式：需背包3级，吞噬启迪之冠并集齐5颗天体珠宝 → 强制保持启迪(灵智)状态\n" ..
                "暗影模式：吞噬梦魇护符，背包1级即可 → 精神锁0，随时可打影怪\n" ..
                "关闭：恢复正常精神运作",
        options = {
            { text = "关闭", value = 1 },
            { text = "启迪模式", value = 2 },
            { text = "暗影模式", value = 3 }
        },
        order = 3,
        default = 1  -- 默认关闭
    },

    -- 水面行走(踏水/虚空行走/滑行)：单个开关，档位随世界变化
    TreadWater = {
        name = "水面行走",
        hover = "获取：踏水需背包3级，吞噬刺耳三叉戟/羽毛帆布/珍珠的珍珠(或开裂珍珠)各+1点；滑行只需吞噬霜鳍帽(大霜鲨交易)或小精灵帽(冬季盛宴蜡烛礼物)各+1点，背包1级即可\n" ..
                "地表档位：关闭 / 踏水 / 滑行；只提供已解锁的档位，在关闭与已解锁档位之间来回切换；全部未解锁时提示解锁条件\n" ..
                "踏水：水面行走不再判定溺水；仅在水面/海冰上时饥饿速度变为(7-点数)倍，最低×1；陆地恢复×1\n" ..
                "滑行：在水面滑行(官方冰面/水花特效)，停下、做动作、被击退会落水；滑行时饥饿速度变为(7-点数)倍，最低×1\n" ..
                "洞穴档位：关闭 / 开启(虚空行走)；饥饿速度变为(12-点数)倍，最低×1；洞穴内无法滑行\n" ..
                "鲨鱼伪装：吞噬任意一顶滑行帽即生效(海鱼/鲨鱼不追)",
        options = {
            { text = "关闭", value = 1 },
            { text = "踏水", value = 2 },
            { text = "滑行", value = 3 }
        },
        cave_options = {
            { text = "关闭", value = 1 },
            { text = "开启", value = 2 }
        },
        order = 4,
        default = 1  -- 默认关闭
    },

    -- 召唤猪人：关闭/被动/主动
    PigSummon = {
        name = "召唤猪人",
        hover = "猪人升级：击杀、吃食、工作、每2分钟存活都攒经验\n" ..
                "经验满了还要通过考核才能升下一级\n" ..
                "5级：击杀20只、吃10次、生存5天\n" ..
                "10级：精英5只、工作30次、生存10天\n" ..
                "15级：精英15只、最爱料理5种、生存15天\n" ..
                "20级：Boss1种、大型8只、击杀150只、生存20天\n" ..
                "25级：最爱料理10种、Boss3种、击杀300只、生存25天\n" ..
                "30级：生存30天、突变三王1次、Boss5种、击杀500只\n" ..
                "升级效果：每级+80血+2.5攻，减伤与体型随级成长\n" ..
                "3级：吸血　8级：位面攻防　10级：可攻击影怪\n" ..
                "等级上限：猪人守护2件=15级，3件=30级\n" ..
                "集齐更多猪人守护套装解锁上限",
        options = {
            { text = "取消召唤", value = 1 },
            { text = "防守反击", value = 2 },
            { text = "主动出击", value = 3 }
        },
        order = 5,
        default = 1  -- 默认关闭
    },

    -- 视觉显示：关闭/发光/夜视/全开/自动
    NightVision = {
        name = "夜视",
        hover = "发光：背包1级即可，光半径=累计发光点数，颜色固定为矿工帽色\n" ..
                "发光来源：矿工帽0.5、发光浆果慕斯0.3、鼹鼠帽/晨星锤/魔光护符/启迪之冠/彩虹宝石/薇洛打火机/WX78照明与光电电路各1\n" ..
                "夜视：需夜视套装4件(背包2级)，黑暗中直接看清、不占光源\n" ..
                "全开：发光+夜视同时生效；条件不满足时自动退回发光/关闭\n" ..
                "自动：只在夜晚或洞穴里亮，天亮/出洞自动熄灭，等效手动开关但不用管",
        options = {
            { text = "关闭", value = 1 },
            { text = "发光", value = 2 },
            { text = "夜视", value = 3 },
            { text = "全开", value = 4 },
            { text = "自动", value = 5 }
        },
        order = 6,
        default = 2  -- 默认发光
    },

    -- 保持温度：自动/保暖/隔热
    KeepTemp = {
        name = "温度调节",
        hover = "获取：背包1级；保温值(kw)与隔热值(kc)由吞噬来源累计\n" ..
                "来源：暖石/鳞甲/熊皮背心/牛角帽/眼球伞/冰帽/贝雷帽/炽热太阳鱼/冰鲷鱼/WX78冷热电路各+30，兔耳罩/猫帽/冬帽+5，西瓜帽隔热15，花衬衫隔热30\n" ..
                "自动适应：每秒检测体温，低于35℃切保暖、高于35℃切隔热\n" ..
                "保暖优先/隔热优先：手动固定在某一侧\n" ..
                "四季套装4件时，保温与隔热全部翻倍",
        options = {
            { text = "自动适应", value = 1 },
            { text = "保暖优先", value = 2 },
            { text = "隔热优先", value = 3 }
        },
        order = 7,
        default = 1  -- 默认自动适应
    },

    -- 额外伤害：开关
    ExtraDamage = {
        name = "额外伤害",
        hover = "获取：需背包2级\n" ..
                "攻击倍率：W.A.R.B.I.S.头戴齿轮/天气风向标/刺耳三叉戟各+5%，伏特羊肉冻+1%\n" ..
                "附带伤害：每件武器+1固定伤害(0.3秒冷却)、目标最大生命0.5%的伤害(5秒冷却)、位面伤害\n" ..
                "限制：装备者必须有战斗组件，幽灵或无战斗组件的目标场景下不可用",
        options = {
            { text = "关闭", value = 1 },
            { text = "开启", value = 2 },
            -- { text = "月灵助攻", value = 3 },
            -- { text = "全开", value = 4 }
        },
        order = 8,
        default = 2,  -- 默认开启
        reason = {
            owner_no_combat = "没有战斗组件，无法使用额外伤害功能",
        }
    },

    -- 攻击特效：总开关(电击/月灵助攻/深渊召唤/精神吸取)
    SpecialAttack = {
        name = "攻击特效",
        hover = "命中特效总开关，管这些：电击、月灵助攻、深渊召唤、精神吸取\n" ..
                "关闭后这些都不触发；范围攻击、额外伤害照常\n" ..
                "各特效自己的开关仍然有效(需两边都开)",
        options = {
            { text = "关闭", value = 1 },
            { text = "开启", value = 2 }
        },
        order = 8.5,
        default = 2  -- 默认开启
    },

    -- 杀人蜂开关：开关
    DevourerBee = {
        name = "杀人蜂友好",
        hover = "获取：背包2级 + 吞噬蜂王冠\n" ..
                "功能：靠近杀人蜂巢不会放出蜂群，采蜜或摘蜂箱也不会引来反击\n" ..
                "附带：普通蜜蜂同样不攻击你",
        options = {
            { text = "关闭", value = 1 },
            { text = "开启", value = 2 }
        },
        order = 9,
        default = 2  -- 默认开启
    },

    -- 电击：开关
    Electric = {
        name = "电击能力",
        hover = "获取：背包2级 + 电击来源：晨星锤(仅夜间)、雷电吹箭/伏特羊肉冻(昼夜都行)、充能奔雷矛(女武神，仅白天)\n" ..
                "数值：主目标与每个连锁目标都吃武器攻击力50%的伤害，默认连锁3个、半径8米\n" ..
                "奔雷之契：每多凑1件 +1个连锁目标、+2米半径(羊肉冻无论吞几次都只算1件)\n" ..
                "效果：走官方触电僵直但不着火，特效仍是背包自己的黑色小电弧\n" ..
                "过滤：不打墙、建筑、跟随宠物与能量静电",
        options = {
            { text = "关闭", value = 1 },
            { text = "开启", value = 2 }
        },
        order = 10,
        default = 2  -- 默认开启
    },

    GestaltAttack = {
        name = "月灵助攻",
        hover = "获取：需背包3级 + 吞噬启迪之冠\n" ..
                "条件：精神高于85%才会出手，掉到85%以下自动停用\n" ..
                "数值：每次命中召唤一只虚灵助攻，1秒冷却，扣1点精神\n" ..
                "天体珠宝会按官方公式把助攻伤害的一部分转成位面伤害",
        options = {
            { text = "关闭", value = 1 },
            { text = "开启", value = 2 }
        },
        order = 11,
        default = 2  -- 默认开启
    },

    StopDrop = {
        name = "装备击落保护",
        hover = "背包本体：开关打开即不会被击落\n" ..
                "手上武器：需强握套装6件(背包2级)；头上帽子：需不朽头冠25件(背包2级)\n" ..
                "不保护：投掷物与火把、活体装备(啜食者这类会顶替帽子槽的怪)、Shift主动丢弃、换角色与死亡掉落",
        options = {
            { text = "关闭", value = 1, desc = "背包掉了，你确定自己能活吗？" },
            { text = "开启", value = 2, desc = "头盔/武器保护需解锁对应功能" }
        },
        order = 12,
        default = 2  -- 默认开启
    },

    Luck = {
        name = "幸运值",
        hover = "获取：背包1级\n" ..
                "幸运：幸运马蹄铁每个+0.05、最多15个(需马年活动掉落)\n" ..
                "霉运：黑鲶鱼每条+0.1、最多30条\n" ..
                "功能：影响开箱、掉落等幸运判定，通过背包的幸运组件生效\n" ..
                "套装：骑士套装或公主与骑士套装可让幸运翻倍",
        options = {
            { text = "关闭", value = 1 },
            { text = "幸运", value = 2 },
            { text = "霉运", value = 3 }
        },
        order = 13,
        default = 2  -- 默认幸运
    },

    RainProtect = {
        name = "防雨保护",
        hover = "获取：背包1级 + 防水来源：雨衣/眼球伞/花朵金枪鱼/珍珠的珍珠(或开裂珍珠)各50%\n" ..
                "功能：开启时按累计防水值给背包防水层，淋雨不再掉精神；关闭直接归零\n" ..
                "注意：防水挂在背包上，脱下背包就没有",
        options = {
            { text = "关闭", value = 1 },
            { text = "开启", value = 2 }
        },
        order = 14,
        default = 2  -- 默认开启
    },

    SleepAnywhere = {
        name = "随地大小睡",
        hover = "获取：背包1级；黄昏/夜晚/洞穴要睡需吞噬帐篷(或沃特的帐篷卷)，白天睡需遮阳篷\n" ..
                "数值：帐篷/遮阳篷/毛皮铺盖每秒 -0.5饥饿、+0.5血、+0.25精神；草席卷三项都是0.25\n" ..
                "排箫与睡袋反过来：睡觉每秒+0.5饥饿，还给睡眠抗性+5/+10\n" ..
                "自动醒来：饿到极限、饥饿不够、或血量精神都回满\n" ..
                "限制：必须背着背包才能睡",
        options = {
            { text = "关闭", value = 0 },
            { text = "开启", value = 1 }
        },
        order = 15,
        default = 0  -- 默认关闭
    },

    QueenTorch = {
        name = "女王火炬退避",
        hover = "获取：需背包3级 + 吞噬女王火炬(吞下后永久保留)\n" ..
                "功能：以背包为圆心16米内的暗影生物、方尖碑与查理竞技场会回避\n" ..
                "附带：女王火炬同时提供1点发光\n" ..
                "生效：背包穿在身上或掉在地上都算，收进箱子或卸下即失效",
        options = {
            { text = "关闭", value = 1 },
            { text = "开启", value = 2 }
        },
        order = 16,
        default = 2  -- 默认开启
    },

    WindForce = {
        name = "风之力",
        hover = "获取：集齐风之力套装(吞噬羽毛扇 + 天气风向标，2/2)\n" ..
                "功能：悬空避坑——犬牙陷阱/海星陷阱/蜜蜂地雷/荆棘陷阱不会触发，暗影陷阱与暗影柱也不会锁定你\n" ..
                "关闭：恢复成正常踩陷阱(有时就是想踩)\n" ..
                "注意：不影响地面速度(道路加速照常)；跑动时会进入官方扫帚的悬浮滑行姿态(腿不摆动)，纯视觉",
        options = {
            { text = "关闭", value = 1 },
            { text = "开启", value = 2 }
        },
        order = 17,
        default = 2  -- 默认开启
    },

    ShadowLure = {
        name = "吸引影怪",
        hover = "获取：吞噬暗影香炉\n" ..
                "开启：按官方吸引规则，复活的骨架/远古织影者会靠近并跟随你(20 格内)，同时保护 6 格内的玩家不被化石笼子锁定、不被主动攻击\n" ..
                "默认关闭(想主动打它们时别开)",
        options = {
            { text = "关闭", value = 1 },
            { text = "开启", value = 2 }
        },
        order = 18,
        default = 1  -- 默认关闭
    },

    AbyssSummon = {
        name = "深渊召唤",
        hover = "获取：吞噬铥矿棒，背包1级即可\n" ..
                "功能：每次命中按10%概率在目标处召唤暗影触手，概率吃幸运加成(幸运值开关会放大它)\n" ..
                "数量：铥矿之力2件套(深渊强化)让每次多召1条\n" ..
                "关闭：不再召唤触手，其他铥矿效果照常生效\n" ..
                "提示：后期触手出现太频繁会拖累服务器，觉得卡就关掉",
        options = {
            { text = "关闭", value = 1 },
            { text = "开启", value = 2 }
        },
        order = 19,
        default = 2  -- 默认开启(保持原有行为)
    },

    -- 排查用，不是能力开关：打开后把内部判断过程打进日志。
    -- 放在最后一项(order 最大)，面板上排在设置页末尾。
    DebugLog = {
        name = "调试日志",
        hover = "用途：把背包的内部判断过程打进日志，出问题时给作者看\n" ..
                "服务端 → master_server_log(地上) / caves_server_log(洞穴)，客户端 → client_log\n" ..
                "记录：吞了什么、解锁了什么、命中时的门控判断、面板请求与回执\n" ..
                "这里的修改只对本次游戏有效；进游戏时的默认值在模组设置里\n" ..
                "      （「调试设置 → 调试日志（初始值）」，有些日志发生在这面板打开之前）\n" ..
                "平时别开——打一次怪就会写几十行，日志很快就满\n" ..
                "打开后立刻生效，不用重进世界",
        options = {
            { text = "关闭", value = 1 },
            { text = "开启", value = 2 }
        },
        order = 20,
        -- 实际初值由 Devourer 初始化时按 modinfo「调试日志」覆盖，这里只是占位
        default = 1  -- 默认关闭
    }
}

STRINGS.DEVOURER_PIG_ELITE_SUMMONED = "吞噬者！好人！保护！"
-- 猪人风格提示
STRINGS.DEVOURER_PIG_MESSAGES = {
    PREFIX = "保护！更强！",
    EAT_PREFIX = "好吃！更强！",
    LV = "LV%d",
    EXP = "%d/%d",
    ATTACK = "攻击+%.1f",
    PLANAR_ATK = "位面攻击+%.1f",
    PLANAR_DEF = "位面防御+%.1f",
    DEFENSE = "防御+%.1f%%",
    RUN_SPEED = "跑速%.1f",
    WALK_SPEED = "走速%.1f",
    RANGE = "攻击距离+%.1f",
    FREEZE_RESIST = "冰冻抗性+%.1f",
    BLOOD_SUCKING = "吸血+%.1f%%",
    SHADOW_ATTACK = "可攻击影怪",
    HEALTH = "血量+%d",
    SIZE = "体型x%.2f",
    COMBO = "连击x%d",
    ATK_SPD = "间隔%d帧",
    DEATH = "猪人守护者死亡，经验值减少20%",
    WORK_EXP = "工作+%d经验",
    SURVIVAL_EXP = "生存+%d经验",
    LEVEL_CAP = "集齐更多猪人守护套装解锁上限",
    -- 突破条件描述(%s = 进度/目标，如 "15/20")
    BREAKTHROUGH_TOTAL_KILLS = "累计击杀%s只生物",
    BREAKTHROUGH_EAT_COUNT = "累计吃%s次食物",
    BREAKTHROUGH_SURVIVAL_DAYS = "连续生存%s天",
    BREAKTHROUGH_KILL_ELITE = "累计击杀%s只精英生物",
    BREAKTHROUGH_WORK_COUNT = "累计完成%s次工作",
    BREAKTHROUGH_EAT_FAVORITE = "累计吃%s种最爱料理",
    BREAKTHROUGH_BOSS_KILL = "累计击杀%s种Boss",
    BREAKTHROUGH_KILL_LARGE = "累计击杀%s只大型生物",
    BREAKTHROUGH_PLANAR_BOSS = "击杀突变三王 %s",
}
STRINGS.DEVOURER_PIG_TALK_HELP_CHOP_WOOD = {
    "砍死这逼树！",
    "草！给老子倒！",
    "妈的，看俺的拳头！",
    "这树真他妈的欠揍！",
    "操，这树比俺脑袋还硬！",
    "狗日的树不服管教！",
    "俺今天就跟这树杠上了！",
    "砍了你当柴烧！",
    "破树！吃俺一拳！",
    "树也要挨揍，没商量！",
}

STRINGS.DEVOURER_PIG_TALK_ATTACK = {
    "老子弄死你丫的！",
    "吃俺一蹄子！",
    "砸爆你狗头！",
    "操！往死里打！",
    "嗷嗷嗷嗷！干他！",
    "你完蛋了傻逼！",
    "再过来俺揍死你！",
    "小样的，弄你！",
    "我今天干死你！",
    "跟你拼了！！",
}

-- 吞噬者背包升级效果描述
STRINGS.DP_DevourerPack = {
    CONTAINER_DRAG_TIP = "按住右键可拖拽",
    PANEL = {
        TAB_LIST = "吞噬列表",
        TAB_SETTINGS = "设置",
        TAB_HELP = "帮助",
        PREV_PAGE = "上一页",
        NEXT_PAGE = "下一页",
        SEARCH_PROMPT = "搜索物品",
        SEARCH_APPLY = "搜索",
        COUNT = "共 %d 项",
        FILTER_ALL = "全部",
        FILTER_UPGRADE = "升级",
        FILTER_DEVOURED = "已吞噬",
        FILTER_NOT_DEVOURED = "未吞噬",
        FILTER_ROLE = "角色",
        FILTER_FOOD = "食物",
        MAP_TELEPORT = "吞噬者传送",
        MAP_TELEPORT_TIP = "点一下进入传送模式并自动打开地图：右键已解锁的可站立点即可传送，关闭地图即取消。消耗背包内1紫宝石+90%精神/饥饿(魔法无边6件后60%；宝石格放着紫宝石就不扣紫宝石并再减15%，吃了国王魔杖的宝石增幅减30%，最低30%)",
        FILTER_UPGRADE_TIP = "绿框=升2，蓝框=升3，紫框=4×9特殊解锁",
        -- 宝石格(附魔格)hover：数值口径见 components/devourer.lua 的 ENCHANT_GEM_EFFECTS 与 MORPH_POOL
        SLOT_ENCHANT_TIP = "附魔格(背包满级、4×9 布局解锁)：放一颗宝石，整个背包获得该宝石效果\n" ..
                "红宝石·血沸：消耗自己1%最大生命，对目标造成其5%最大生命的真实伤害；自己生命低于30%时伤害翻倍\n" ..
                "蓝宝石·霜噬：每击叠1层，8层冻结；带层数时减速50%，冻结一击为1.5倍总攻击力；层数和减速都固定5秒\n" ..
                "黄宝石·暴击：25%概率打出2倍伤害\n" ..
                "绿宝石·虹吸毒：按目标最大生命持续掉血，并回同量生命\n" ..
                "橙宝石·位面：造成 max(15, 攻击力25%) 的位面伤害，无冷却\n" ..
                "紫宝石·传送：地图传送不扣紫宝石，并额外减15%消耗\n" ..
                "彩宝石·万象：命中后随机切换以上五种效果(不会随机成紫宝石)，每隔一段时间自动换一种\n" ..
                "国王魔杖(宝石增幅)：以上宝石效果翻倍 —— 传送减30%；魔法无边6件另减30%，传送最低30%",
        NO_ACTIVE_EFFECTS = "当前无生效效果",
        NO_EXTRA_EFFECTS = "无附加效果",
        CURRENT = "当前：%d / %d",
        DEVOURED = "已吞噬",
        NOT_DEVOURED = "未吞噬",
        EXCEPT_BLOCKED = "互斥：已吞噬 %s",
        PRE_DEVOUR_BLOCKED = "需先吞噬：%s",
        NIGHTMARE_BLOCKED = "需要3级+月岩或零精神",
        PIGSKIN_BLOCKED = "需要先吞噬猪鼻铸币",
        UPGRADE_MATERIAL = "升级材料：升至%d级所需",
        SPECIAL_UNLOCK = "特殊解锁：4×9 背包格子",
        MOD_PREFIX = "模组：%s",
        PANEL_TITLE = "吞噬者背包控制面板",
        PLAYER_FALLBACK = "玩家",
        PACK_LEVEL_FMT = "%d级背包",
        HELP_TITLE = "吞噬者背包",
        HELP_QQ = "QQ群：607297352",
        HELP_F7 = "F7：打开 / 关闭控制面板",
        HELP_F8 = "F8：切换当前绑定的功能",
        HELP_F9 = "F9：执行当前绑定的功能",
        HELP_HOTKEY_TIP = "快捷键可在 Mod 配置页面修改",
        FLOAT_BUTTON_HOVER = "打开吞噬者背包面板",
    },
    NOT_IN_RECIPE = "这东西不在我的食谱里面",
    ALREADY_MAX = "这东西我已经吃腻了",
    SWAP_SKIN_SAY = "当前外观：%s",
    DELICIOUS_BASE = "还不错~",
    POWER_UP = "我变得更强了，",
    TREADWATER_ON = "踏水模式开启！饥饿消耗增加%d%%",
    TREADWATER_OFF = "踏水模式已关闭",
    NOT_TREADWATER = "尚未解锁踏水能力",
    TREADWATER_ON_CAVE = "虚空行走模式开启！饥饿消耗增加%d%%",
    TREADWATER_OFF_CAVE = "虚空行走模式已关闭",
    NOT_TREADWATER_CAVE = "尚未解锁虚空行走能力",
    NOT_GLIDE = "尚未解锁滑行能力(需吞噬霜鳍帽或小精灵帽)",
    NOT_GLIDE_CAVE = "洞穴内无法滑行",
    STEAL_RES = "你偷你妈呢？",
    WAIT_UNLOCK = "装备功能升级后解锁",
    SUIT_TYPE_STACK = "叠加型",
    SUIT_TYPE_MAX = "取最高型",
    SUIT_TIER_FMT = "%d件：%s",
    SUIT_TIER_LOCKED = "(未达成)",
    MAP_TP = {
        ACTION = "吞噬者传送",
        ACTION_COST = "吞噬者传送(背包%d紫宝石·精神%d%%·饥饿%d%%)",
        ACTION_COST_NO_GEM = "吞噬者传送(不消耗紫宝石·精神%d%%·饥饿%d%%)",
        BLOCKED = "那里放不下我",
        NO_GEM = "吞噬者背包格子里还需要%d颗紫宝石",
        NO_SANITY = "精神不足，无法传送",
        NO_HUNGER = "太饿，无法传送",
    },
    SANITY_CHANGE = {
        NOT = "尚未开启对应精神状态模式",
        TO_ZERO = "要么拥抱暗影，要么死于黑暗",
        TO_NORMAL = "已恢复正常",
        TO_LUNAR = "一轮新月正在冉冉升起",
    },
    KeepTemp = {
        disabled = "尚未解锁保持温度能力",
        auto = "自动根据体温变化保温/隔热",
        warm = "保温模式开启",
        cool = "隔热模式开启",
    },
    ExtraDamage = {
        disabled = "尚未解锁额外伤害能力",
        open = "额外伤害/攻击倍率/虚灵攻击开启",
        electric = "额外伤害/攻击倍率/虚灵攻击/电击模式开启",
        close = "额外伤害关闭",
    },
    DevourerBee = {
        disabled = "尚未解锁蜜蜂之友能力",
        open = "蜜蜂之友开启",
        close = "蜜蜂之友关闭",
    },
    MOD = {
        MEDAL = "能力勋章",
        bwb = "深埋之下",
        legion = "棱镜",
        um = "永不妥协",
    },
    EVENT = {
        YOTP = "猪王之年",
        YOTR = "兔人之年",
        CARNIVAL = "盛夏鸦年华",
        HALLOWED_NIGHTS = "万圣节",
        WINTERS_FEAST = "冬季盛宴",
        YOTH = "发条骑士之年",
    },
    ChangeKeyBindFun = {
        [1] = "切换至范围伤害开关",
        [2] = "切换至范围反伤开关",
        [3] = "切换至精神状态开关",
        [4] = "切换至踏水/虚空行走开关",
        [5] = "切换至猪人召唤",
        [6] = "切换至发光开关",
        [7] = "切换至温度控制",
        [8] = "切换至额外伤害控制",
        [9] = "切换至蜜蜂之友控制",
    },
    LEVEL_UP_MSG = {
        [2] = "，已解锁部分效果",
        [3] = "，已解锁全部效果",
        UP = "升级至 -> ",
        SUIT_UNLOCK = "(未完成)",
        LV1_ACTIVE = "1级效果：",
        LV2_ACTIVE = "2级效果：",
        LV3_ACTIVE = "3级效果：",
        LV2_LOCKED = "2级效果(未解锁)：", 
        LV3_LOCKED = "3级效果(未解锁)：",
        NO_ACTIVE_EFFECTS = "当前无生效效果",
        UP_LV2_UNLOCK = "(Lv2解锁)",
        UP_LV3_UNLOCK = "(Lv3解锁)",
    },
    UI = {
        UPGRADE_MATERIALS = "【进化材料】",
        OTHER_MATERIALS = "【随机推荐】",
        MORE_TIMES = "(%d次)",
        FULLY_UPGRADED = "已无可用进化材料",
        OTHER_ITEMS = "【其他推荐】",
        UPGRADE_SAY = "我的胃说它想要个【%s】当点心",
    },

    OTHERS = {
        REBIRTH = "别再死了，我可不是重生护符",
    },
    DROP = {
        PACK = "战斗，爽！",
        HAND = "战斗，武器！",
        HEAD = "战斗，头盔！",
        REPEAT = "有我还不够吗？",
        ToPack = "你觉得自己很聪明?",
    },
    SLEEP = {
        daytime_error = "白天睡觉未开启！",
        night_error = "夜晚睡觉未开启！",
        sleep_msg = "早睡早起身体好!",
        wakeup_msg = "苏醒了，猎杀时刻!",
    },
    
    -- 效果描述
    EFFECTS = {
        speed = "移动速度+%d%%",               
        waterproof = "防水效果+%d%%",
        hunger_rate = "饥饿速度-%d%%",
        preserver = "食物腐烂-%g%%",
        defense = "防御力+%d%%",
        externaldamage = "攻击倍率+%d%%",
        saresistance = "理智下降抗性+%d%%",
        bloodsucking = "攻击吸血+%d%%",
        bloodsucking_suit = "吸血套 ",
        skin_unlock = "解锁背包外观(清洁扫把切换)",
        shadow_aoe = "范围伤害+%d%%",
        bloodsucking_mult = "吸血倍率x%g",
        fixed_bloodsucking = "固定吸血+%d",
        sanitysucking = "精神吸取+%g/击",
        batdisguise = "蝙蝠伪装",
        rocky_block_sound = "格挡音效",
        health_absor = "额外减伤+%d%%",
        shield_cd_reduce = "骸骨之盾冷却-%g秒",
        gem_boost = "宝石增幅(增益翻倍，负面减半)",
        queen_torch = "女王火炬(暗影退避)",
        firedreduction = "火焰伤害减免+%d%%",
        minework = "挖矿效率+%d%%",
        chopwork = "砍树效率+%d%%",
        hammerwork = "锤子效率+%d%%",
        mightiness = "力量流失-%g%%",
        ingredientmod = "建造消耗-%g%%",
        food_add = "进食恢复+%g%%",

        -- 非百分比属性
        kw = "保暖+%d",                       
        kc = "隔热+%d",                       
        light = "发光+%g格",                    
        insulated = "绝缘",                    
        dapperness = "每分钟理智+%g",               
        resistance = "骨甲免伤",              
        shadowdominance = "影怪之友",       
        planardefense = "位面防御+%g",           
        heavyarmor = "免疫击退",              
        bramble_resistant = "荆棘抗性",           
        goggles = "防风沙",                    
        gestaltprotection = "月灵之友",        
        gestaltattack = "月灵助攻",            
        acidrainimmune = "酸雨免疫",
        stacksize = "无限堆叠",
        forcefield = "力场护盾(受击消耗伤害10%精神)",
        forcefield_free = "力场强化(力场护盾受击不消耗精神)",
        junk = "垃圾堆伤害免疫",
        health = "每分钟生命恢复+%g",
        penalty_regen = "每分钟恢复生命上限+%g%%",
        extraview = "视野距离+%d",
        beefalo = "牛牛伪装",
        moonstormevent_detector = "显示瓦格斯塔夫",
        creep = "蜘蛛巢不减速",
        rebirth = "复活",
        sleep_res = "昏睡抗性+%g",
        manrabbitscarer = "兔人恐惧",
        spiderdisguise = "蜘蛛之友",
        electricattack_nigth = "以雷霆击碎黑暗(夜间)",
        electricattack_day = "雷霆万钧(白昼)",
        freeze_res = "冰冻抗性+%g",
        rabbitdisguise = "兔子之友",
        treadwater = "踏水",
        voidwalk = "虚空行走",
        glide = "滑行",
        scarytooceanprey = "鲨鱼伪装",
        wintersfeast_scare = "受击恐慌周围生物",
        add_slot_cols = "背包格子行数+%g",
        basereflect = "物理反射伤害+%g",
        planarreflect = "位面反射伤害+%g",
        specialreflect = "攻击者生命反射伤害+%g%%(5s)",
        aoereflect = "AOE反射伤害(%gs)",
        damage = "伤害+%g",
        spdamage = "位面伤害+%g",
        predamage = "百分比伤害+%g%%(5s)",
        souljar = "灵魂罐",
        ghost_ally = "幽灵朋友",
        walksinkhole = "如履平地",
        walkice = "踏雪无痕",
        notraptrigger = "风之力(漂浮，不触发地面陷阱)",
        lunar = "启迪效果增强",
        zerosanity = "暗影模式",
        shadowlevel = "暗影等级+%g",
        abyss_summon = "深渊召唤",
        two_way = "双向吞噬(可拿着物品对背包吞噬，也可拿着背包对物品吞噬)",
        tentacle_bonus = "深渊强化(触手+1)",
        master_crewman = "海盗水手",
        boat_health_buffer = "海盗船长",
        tend = "自动照料农作物(10s)",
        hidesmeats = "肉类隐藏",
        bravery_buff = "勇气Buff",
        houndfriend = "猎犬之友",
        devourer_bee = "蜜蜂之友",
        except = "互斥物品",
        -- devourer_pig_friend = "猪人之友",
        -- mermdisguise = "鱼人伪装",
        fire_slot = "加热格",
        snow_slot = "制冷格",
        repair_slot = "修复格+%d%%(60s)",
        luck = "幸运值+%s",
        badluck = "霉运值+%s",
        dp_spore_immunity = "孢子腐烂免疫",
        bwb_fungus_immune = "毒蕈免疫(深埋之下)",
        devourer_pack_willow_ember = "余烬背包", 

        
        hp = "血量上限+%g",
        sanity = "精神值上限+%g",
        hunger = "饱食度上限+%g",


        miasmaimmune = "瘴气免疫",
        monkey_token = "诅咒免疫",
        ruins = "铥矿之力",
        season = "四季之灵(保温/隔热翻倍)",
        overlord = "霸者神威",
        season_fish = "四季轮转(腐烂-40%)",
        terraria = "泰拉瑞亚(饥饿-20%)",
        shadow = "影流(命中扣1精神)",
        stronghead = "不朽头冠(帽子耐久不减少)",
        stronggrip = "强握",
        snail = "蜗牛之盾(免伤+5%)",
        warbis = "科技之力(移速+5%攻击倍率+5%)",
        nightvision = "夜视",
        fastbuilder = "快速建造",
        runepower = "符文之力",
        magic_suit = "魔法无边",
        electric_suit = "奔雷之契",
        chain_range_add = "电击距离+%d米",
        chain_count_add = "电击目标+%d",
        pig_guard_suit = "猪人守护",
        pig_level_cap = "猪人等级上限%d",
        chess_suit = "棋圣",
        chess_noaggro = "发条之友",
        chess_bonus = "发条跟随额度+%d(三类共享)",
        chess_damage_bonus = "对发条伤害+%d%%",
        chess_noresist = "可连续电倒发条",
        suit_once = "套装一件封顶",
        mapteleport = "解锁地图传送",
        teleport_discount = "传送消耗-%d%%",
        repair_suit = "修理专家",
        princess_suit = "公主的庇护(发条生物远距离不攻击)",
        knight_suit = "骑士的守护",
        princessandknight = "公主和骑士",
        mightiness_mighty = "强壮",
        vegetarian = "素食者",
        carnivore = "肉食者",
        appetizer = "开胃菜",

        lunarplant = "暗影敌对",
        lunarplant_tool = "亮茄寄生免疫",   -- 亮茄粉碎者 + 亮茄锄铲 两件套：炮塔领域内亮茄不再寄生
        husk_guard = "领域内亮茄不再寄生",
        dreadstone = "月亮敌对",
        skeleton = "骸骨之伤",

        -- 勋章兼容
        chaos_damage = "混沌伤害(能力勋章)",
        chaos_defense = "混沌防御(能力勋章)",
        chaos_bonus = "混沌倍率+%g(能力勋章)",

        -- 棱镜兼容
        siv_blood_l_reducer = "窃血抵抗+%g%%(棱镜)",

        -- 橄榄球套装 / 猪屋
        football_suit = "新手上路",
        pighouse_regen = "猪人回血翻倍",


        recipe1 = "科学机器",
        recipe1_boat = "智囊团",
        recipe1_magic = "灵子分解器",
        recipe2 = "炼金引擎",
        recipe2_magic = "暗影操控器",
        recipe1_moon = "天体宝珠",
        recipe_ancient = "远古伪科学站",
        recipe_lunar = "辉煌铁匠铺",
        recipe_shadow = "暗影术基座",
        recipe2_moon = "天体2级",


        night_sleep = "夜晚睡觉",
        daytime_sleep = "白天睡觉",
        sleep_health = "睡觉回血+%g",
        sleep_sanity = "睡觉恢复精神+%g",
        sleep_hunger_cost = "睡觉饥饿消耗 %g",
    }
}

STRINGS.DP_DevourerPack.MOONROCK_CHECK = "月岩映照出吞噬者的力量："
STRINGS.DP_DevourerPack.MAX_LEVEL_REACHED = "%s的背包进化至 -> %s！"
STRINGS.DP_DevourerPack.COOLDOWN = {
    moonrock = "月岩的能量尚未恢复...",
    gold = "等会儿...",
}
STRINGS.DP_DevourerPack.AOE_REFLECT = {
    one = "单体反射伤害开启",
    aoe = "单体/AOE反射伤害开启",
    off = "反射伤害关闭",
    disabled = "尚未解锁AOE反射伤害",
}
STRINGS.DP_DevourerPack.AOE_ATTACK = {
    on = "范围攻击开启",
    off = "范围攻击关闭",
    disabled = "尚未解锁范围攻击",
}
STRINGS.NAMES.DEVOURER_TURRET_ITEM = "吞噬者炮塔"
STRINGS.NAMES.DEVOURER_TURRET = "吞噬者炮塔"
STRINGS.CHARACTERS.GENERIC.DESCRIBE.DEVOURER_TURRET_ITEM = "被吞噬者驯服的眼球炮塔，黑得像深渊。\n部署成固定炮塔，锤子敲 5 下拆回；拆下战损 1 天，被打爆战损 3 天。所有范围共用同一个领域半径，地上有边界圈。\n喂独眼巨鹿眼球(+20)/龙鳞(+10)/熊皮(+10)/麋鹿鹅羽毛与邪天翁羽毛(+2)升火力，喂守护者之角/铥矿升装甲(每级 +800 生命与 15% 减伤，封顶 75%)，喂纯粹辉煌/亮茄外壳/火花柜加位面攻击，喂恐惧燃料/绝望石/暗影心房加位面防御。\n喂避雷针/避雷导线中和领域内的落雷并回血，喂石支柱或绝望石支柱(二选一)让领域内不被碎石砸，喂暗影伞挡酸雨。\n喂雪球机/水球缩短灭火冷却，喂浇水壶/独奏乐器/肥料提升自动农活，喂治疗药膏/绷带/蚊子血囊(每个每秒回血+0.1)、重生护符(+0.2)让领域给玩家回血，喂懒人护符/魔光护符(每秒回精神+0.05)、启迪之冠(+0.1)让领域给玩家回精神，喂冰眼结晶器/龙鳞火炉让领域比周围冷/暖10度(冰眼额外让植物不自燃，火炉额外防结冰，两者都有=冷暖抵消)。喂食人花种子让领域内不生成食人花与眼球草。"
STRINGS.CHARACTERS.GENERIC.DESCRIBE.DEVOURER_TURRET = "它的眼睛一直盯着黑暗里的东西。"
STRINGS.DP_DevourerPack.TURRET_LIMIT = "这个背包已经有一台炮塔了"
STRINGS.DP_DevourerPack.TURRET_NEED_RESTART = "炮塔还没注册进游戏，请完全重启游戏后再试"
STRINGS.DP_DevourerPack.TURRET_NO_ROOM = "背包里没有空位放炮塔"
STRINGS.DP_DevourerPack.LURE_PLANT_BLOCKED = "炮塔领域内不会生成食人花" -- 在炮塔领域内种食人花种子被拒时的气泡
STRINGS.DP_DevourerPack.TURRET_CREATED = "吞噬者炮塔已纳入背包"
STRINGS.DP_DevourerPack.TURRET_BROKEN_DEPLOY_TIME = "战损修复中，还需要 %s 才能部署"
STRINGS.DP_DevourerPack.TURRET_TIME_FMT = "%d分%d秒"
STRINGS.DP_DevourerPack.TURRET_TIME_FMT_SEC = "%d秒"
STRINGS.DP_DevourerPack.TURRET_FULL = "炮塔这项强化已经到上限了"
STRINGS.DP_DevourerPack.TURRET_NEED_TURRET = "（需先吞噬炮塔）" -- 没绑炮塔时接在炮塔效果词条后面的短提示
STRINGS.DP_DevourerPack.TURRET_HINT_SEP = "，" -- 普通背包效果与"炮塔词条（需先吞噬炮塔）"之间的分隔
STRINGS.DP_DevourerPack.TURRET_UPGRADE = "炮塔强化：%s"
STRINGS.DP_DevourerPack.TURRET_CRYSTALEYE = "炮塔获得降温领域：范围内的温度被压低"
STRINGS.DP_DevourerPack.TURRET_HEAT = "炮塔获得升温领域：范围内的温度被抬高"
STRINGS.DP_DevourerPack.TURRET_RANGE = "炮塔领域范围扩大"
STRINGS.DP_DevourerPack.TURRET_ORIGINTREE = "炮塔获得时空护持：领域内免疫时空塌陷(来自本源之树)"
STRINGS.DP_DevourerPack.TURRET_FEED_SEP = "；" -- 一件材料同时给多种炮塔效果时，公告里用它拼接
-- 吞噬公告里的炮塔“本次增量”(键名见 components/devourer_turret_data.lua 的 GetFeedDeltaText)
-- 含 %s 的模板用增量数字替换；不含的布尔/能力项直接原样输出
STRINGS.DP_DevourerPack.TURRET_DELTA = {
    dmg_bonus = "攻击+%s",
    hp_bonus = "生命+%s",
    absorb_bonus = "减伤+%s%%",
    planar_atk = "位面攻击+%s",
    planar_def = "位面防御+%s",
    rod_lv = "避雷+%s级",
    firefight_lv = "灭火+%s级",
    farm_lv = "农活+%s级",
    hp_regen = "每秒回血+%s",
    san_regen = "每秒回精神+%s",
    has_heat = "升温领域",
    lure_guard = "防食人花",
    ice_lv = "防结冰",
    acid_lv = "防雨罩",
    smog_guard = "防烟(永不妥协)",
    quake_lv = "防陷坑",
    cavequake_lv = "防震",
    bigquake_lv = "抗震",
    meteor_lv = "防流星",
}
-- 面板详情用的"炮塔用途"说明(键名见 configs/add_configs.lua 的 turret_panel_effects)
STRINGS.DP_DevourerPack.TURRET_EFFECT_SELF = "炮塔：可部署"
STRINGS.DP_DevourerPack.TURRET_EFFECT_EYEBALL = "炮塔：攻击力+20"
STRINGS.DP_DevourerPack.TURRET_EFFECT_SCALE = "炮塔：攻击力+10"
STRINGS.DP_DevourerPack.TURRET_EFFECT_FEATHER = "炮塔：攻击力+2"
STRINGS.DP_DevourerPack.TURRET_EFFECT_HORN = "炮塔：生命值+800"
STRINGS.DP_DevourerPack.TURRET_EFFECT_THULE = "炮塔：减伤+0.5%"
STRINGS.DP_DevourerPack.TURRET_EFFECT_CRYSTALEYE = "炮塔：领域比周围冷10度，植物不自燃"
STRINGS.DP_DevourerPack.TURRET_EFFECT_HEAT = "炮塔：领域比周围暖10度/防结冰"
STRINGS.DP_DevourerPack.TURRET_EFFECT_RANGE = "炮塔：领域半径扩大"
STRINGS.DP_DevourerPack.TURRET_EFFECT_PATK = "炮塔：位面攻击+1"
STRINGS.DP_DevourerPack.TURRET_EFFECT_PATK_BIG = "炮塔：位面攻击+5"
STRINGS.DP_DevourerPack.TURRET_EFFECT_PDEF = "炮塔：位面防御+1"
STRINGS.DP_DevourerPack.TURRET_EFFECT_PDEF_BIG = "炮塔：位面防御+5"
STRINGS.DP_DevourerPack.TURRET_EFFECT_ROD = "炮塔：避雷等级+1"
STRINGS.DP_DevourerPack.TURRET_EFFECT_FIREFIGHT = "炮塔：灭火等级+1"
STRINGS.DP_DevourerPack.TURRET_EFFECT_QUAKE = "炮塔：地表蚁狮陷坑不生成"
STRINGS.DP_DevourerPack.TURRET_EFFECT_CAVEQUAKE = "炮塔：地下小地震碎石不落入领域"
STRINGS.DP_DevourerPack.TURRET_EFFECT_BIGQUAKE = "炮塔：地下大地震落石不落入领域(含小地震)"
STRINGS.DP_DevourerPack.TURRET_EFFECT_METEOR = "炮塔：可防流星雨"
STRINGS.DP_DevourerPack.TURRET_EFFECT_LURE = "炮塔：领域内不生成食人花与眼球草"
STRINGS.DP_DevourerPack.TURRET_EFFECT_ORIGINTREE = "炮塔：领域内免疫时空塌陷(能力勋章)"
STRINGS.DP_DevourerPack.TURRET_EFFECT_ACID = "炮塔：防雨、防酸雨，青蛙雨不落入领域"
STRINGS.DP_DevourerPack.TURRET_EFFECT_FARM = "炮塔：农活等级+1"
STRINGS.DP_DevourerPack.TURRET_EFFECT_FARM_2 = "炮塔：农活等级+2"
STRINGS.DP_DevourerPack.TURRET_EFFECT_HPREGEN = "炮塔：每秒回血+0.1"
STRINGS.DP_DevourerPack.TURRET_EFFECT_HPREGEN_BIG = "炮塔：每秒回血+0.2"
STRINGS.DP_DevourerPack.TURRET_EFFECT_SANREGEN = "炮塔：每秒回精神+0.05"
STRINGS.DP_DevourerPack.TURRET_EFFECT_SANREGEN_BIG = "炮塔：每秒回精神+0.1"
STRINGS.DP_DevourerPack.TURRET_EFFECT_PEARL = "炮塔：每秒回血+0.05、回精神+0.05；治疗光环同时每秒恢复生命上限(黑血)0.1%"

-- 只有装了「永不妥协」才显示的炮塔附加说明(沙尘暴那条是官方天气，始终显示)
STRINGS.DP_DevourerPack.TURRET_EFFECT_ROD_UM = "炮塔：避雷 2 级时，领域内不生成雷暴闪电团(永不妥协)"
-- 基础那条(TURRET_EFFECT_HEAT/ROD)已经写了官方效果，这里只补永不妥协独有的部分，避免面板两行重复
STRINGS.DP_DevourerPack.TURRET_EFFECT_HEAT_UM = "炮塔：不生成雪堆并免疫暴风雪(永不妥协)"
STRINGS.DP_DevourerPack.TURRET_EFFECT_QUAKE_UM = "炮塔：领域内无视沙尘暴(永不妥协)"
STRINGS.DP_DevourerPack.TURRET_EFFECT_SMOG_UM = "炮塔：防烟(永不妥协)，领域内不允许烟雾存在(烟雾会压低生命上限)"
-- 吞噬后气泡里的那行数值(键名见 components/devourer_turret_data.lua 的 GetLevelsText)
STRINGS.DP_DevourerPack.TURRET_L_DMG = "攻击 %d"
STRINGS.DP_DevourerPack.TURRET_L_HP = "生命 %d"
STRINGS.DP_DevourerPack.TURRET_L_ABSORB = "减伤 %d%%"
STRINGS.DP_DevourerPack.TURRET_L_PATK = "位面攻 %d"
STRINGS.DP_DevourerPack.TURRET_L_PDEF = "位面防 %d"
STRINGS.DP_DevourerPack.TURRET_L_RADIUS = "半径 %d"
STRINGS.DP_DevourerPack.TURRET_L_ROD = "避雷"
STRINGS.DP_DevourerPack.TURRET_L_FIRE = "灭火"
STRINGS.DP_DevourerPack.TURRET_L_FIELD_STEADY = "恒温领域"
STRINGS.DP_DevourerPack.TURRET_L_FIELD_HEAT = "升温领域"
STRINGS.DP_DevourerPack.TURRET_L_FIELD_COLD = "降温领域"
STRINGS.DP_DevourerPack.TURRET_L_QUAKE = "防陷坑"
STRINGS.DP_DevourerPack.TURRET_L_CAVEQUAKE = "防震"
STRINGS.DP_DevourerPack.TURRET_L_BIGQUAKE = "抗震"
STRINGS.DP_DevourerPack.TURRET_L_METEOR = "防流星"
STRINGS.DP_DevourerPack.TURRET_L_ICE = "防结冰"
STRINGS.DP_DevourerPack.TURRET_L_ACID = "防雨罩"
STRINGS.DP_DevourerPack.TURRET_L_FARM = "农活"
STRINGS.DP_DevourerPack.TURRET_L_SMOG = "防烟(永不妥协)"
STRINGS.DP_DevourerPack.TURRET_L_LURE = "防食人花"
STRINGS.DP_DevourerPack.TURRET_L_HPREGEN = "生命光环"
STRINGS.DP_DevourerPack.TURRET_L_SANREGEN = "精神光环"
STRINGS.DP_DevourerPack.TURRET_BROKEN_NAME = "吞噬者炮塔·战损恢复中"
STRINGS.DP_DevourerPack.PIG_SUMMON = {
    disabled = "猪人守护套装未集齐，需要2件猪皮制品",
    death = "猪猪已经阵亡，请使用猪鼻铸币复活他",
    cooldown = "猪猪需要休息，%d秒后再尝试吧"
}
STRINGS.DP_DevourerPack.Light = {
    disabled = "尚未解锁发光能力",
    disabled_nightvision = "尚未解锁夜视能力",
    close = "发光关闭",
    light = "发光打开",
    nightvision = "夜视",
}


-- 吞噬者背包说话
STRINGS.DP_DEVOURERPACK_SAYS = {
    "面如霜下雪，吻如雪上霜",
    "谁知我知你，我知你知深",
    "何以与君识，无言泪千行",
    "谎言不会伤人，真相才是快刀",
    "如果真相带来痛苦，谎言只会雪上加霜",
    "天下万般兵刃，唯有过往伤人最深",
    "有些人的路是选择，有些人的路却是刑罚",
    "你总以为我的世界很大，但你不在的时候我都是一个人",
    "执迷于梦想的人丢弃了现实，也就迷失了自己",
    "想休息，不想睡觉",
    "人生得意须尽欢，莫使金樽空对月",
    "此恨经年深，此情度日久",
    "你若三冬来，换我一城雪白，想吃广东菜",
    "有这么一个游戏，里面的人都喜欢搞饥，猜猜是哪个游戏",
    "我是会说话的背包！",
    "我会吞噬一切！",
    "背上我感觉如何？",
    "我里面装了好多东西呢",
    "饥荒两界十三地都在我的肩上扛着，我才是饥荒举重冠军",
    "装得下，世界就是你的。",
    "别看我方，我肚子里有墨水。",
    "轻点放，我可是文化背包。",
    "知识就是重量，你感受到了吗？",
    "装得下你的梦想，装不下你的零食",
    "知识太重？那是因为你装得太少",
    "我可不是普通的背包，我是有内涵的背包",
    "轻拿轻放，里面装着你的诗和远方",
    "胃袋空转中...需要补给",
    "营养饱和...进入休眠优化",
    "当前吞噬等级：美食家",
    "我，即是饕餮的化身",
    "吞噬与被吞噬...永恒的命题",
    "每个装备都藏着一段故事",
    "所谓进化，不过是精心设计的暴食",
    "我的胃袋里装着整个文明史",
    "刚才那个护甲...辣椒味的",
    "建议下次撒点孜然",
    "正在将敌人转化为朋友...通过消化",
    "根据《吞噬者礼仪》第3条：要细嚼慢咽",
    "杀戮是为了更好的进食",
    -- 古代名言
    "天行健，君子以自强不息；地势坤，君子以厚德载物。",
    "不积跬步，无以至千里；不积小流，无以成江海。",
    "己所不欲，勿施于人。",
    "知之为知之，不知为不知，是知也。",
    
    "人生自古谁无死，留取丹心照汗青。",
    "海内存知己，天涯若比邻。",
    "会当凌绝顶，一览众山小。",
    "采菊东篱下，悠然见南山。",
    "长风破浪会有时，直挂云帆济沧海。",

    "世上无难事，只要肯登攀。",
    "为中华之崛起而读书。",
    "时间就像海绵里的水，只要愿挤，总还是有的。",
    "生活就像海洋，只有意志坚强的人，才能到达彼岸。",

    "物极必反，否极泰来。",
    "塞翁失马，焉知非福。",
    "大道至简，大巧若拙。",
    "静水流深，智者无言。",

    "装得下，世界就是你的。",
    "别看我方，我肚子里有墨水。",
    "轻点放，我可是文化背包。",
    "知识就是重量，你感受到了吗？",

    "等闲识得东风面，万紫千红总是春。",
    "接天莲叶无穷碧，映日荷花别样红。",
    "落霞与孤鹜齐飞，秋水共长天一色。",
    "忽如一夜春风来，千树万树梨花开。",

    "一日之计在于晨",
    "正午阳光正好",
    "夜来风雨声，花落知多少",

    "民以食为天",
    "知足常乐",
    "千磨万击还坚劲，任尔东西南北风",
    "滴水穿石，非一日之功",

    "君子藏器于身，待时而动",
    "水至清则无鱼，人至察则无徒",
    "临渊羡鱼，不如退而结网",
    "欲速则不达，见小利则大事不成",

    "溪云初起日沉阁，山雨欲来风满楼",
    "醉后不知天在水，满船清梦压星河",
    "疏影横斜水清浅，暗香浮动月黄昏",
    "我见青山多妩媚，料青山见我应如是",

    "生命不是要超越别人，而是要超越自己",
    "最困难之时，就是离成功不远之日",
    "真正的平静，不是避开车马喧嚣，而是在心中修篱种菊",
    "世界以痛吻我，要我报之以歌",

    "大智若愚，大巧若拙",
    "与其临渊羡鱼，不如退而结网",
    "不鸣则已，一鸣惊人",
    "桃李不言，下自成蹊",

    "装得下你的梦想，装不下你的零食",
    "知识太重？那是因为你装得太少",
    "我可不是普通的背包，我是有内涵的背包",
    "轻拿轻放，里面装着你的诗和远方",
    
    -- 新季节物语
    "春风又绿江南岸",
    "小荷才露尖尖角，早有蜻蜓立上头",
    "空山新雨后，天气晚来秋",
    "千山鸟飞绝，万径人踪灭",

    -- 新时间感悟
    "晨兴理荒秽，带月荷锄归",
    "夕阳无限好，只是近黄昏",
    "夜深知雪重，时闻折竹声",

    -- 新状态反应
    "腹有诗书气自华，可惜现在是空的",
    "欲戴王冠，必承其重",
    "野火烧不尽，春风吹又生",
    "黑夜给了我黑色的眼睛，我却用它寻找光明",

    -- 新哲理短句
    "无用之用，方为大用",
    "得之坦然，失之淡然",
    "不忘初心，方得始终",
    "淡泊明志，宁静致远",

    -- 冷门但惊艳的诗词
    "山中何事？松花酿酒，春水煎茶", -- 元·张可久
    "何时杖尔看南雪，我与梅花两白头", -- 清·查冬荣
    "一笑相逢蓬海路，人间风月如尘土", -- 宋·周邦彦
    "醉后不知天在水，满船清梦压星河", -- 元·唐珙

    -- 诸子百家冷门箴言
    "不慕往，不闵来，无邑怜之心", -- 荀子
    "欲刚，必以柔守之；欲强，必以弱保之", -- 列子
    "江河合水而为大", -- 尸子
    "善游者溺，善骑者堕", -- 淮南子

    -- 当代作家金句
    "人生如逆旅，我亦是行人", -- 余光中
    "岁月不饶人，我亦未曾饶过岁月", -- 木心
    "世间好物不坚牢，彩云易散琉璃脆", -- 杨绛
    "玻璃晴朗，橘子辉煌", -- 北岛

    -- 趣味改编版
    "背包之大，一个屏幕装不下",
    "三人行，必有我装的物资",
    "知我者谓我心忧，不知我者谓我何求——求你别再塞石头了",
    "有朋自远方来，必先清空背包",

    -- 节气特供
    "春雨惊春清谷天", -- 立春
    "夏满芒夏暑相连", -- 立夏
    "秋处露秋寒霜降", -- 立秋
    "冬雪雪冬小大寒", -- 立冬

    -- 武侠风
    "乾坤一袋装",
    "十步装一物，千里不留行",
    "重剑无锋，大包不工",
    "侠之大者，为国为民；包之大者，为装为容",

    -- 禅意语录
    "一花一世界，一叶一菩提",
    "万古长空，一朝风月",
    "行到水穷处，坐看云起时",
    "若无闲事挂心头，便是人间好时节",

    -- 游戏情境版
    "九死南荒吾不恨，兹游奇绝冠平生", -- 苏轼(适合冒险时)
    "饥来吃饭倦来眠", -- 王阳明(适合生存时)
    "不经一番寒彻骨，怎得梅花扑鼻香", -- 黄蘖禅师(适合冬季)
    "千淘万漉虽辛苦，吹尽狂沙始到金", -- 刘禹锡(适合挖矿时)
    
    -- 佛法禅机
    "万般带不走，唯有业随身，而我，连业也替你装着。",
    "菩提本无树，明镜亦非台，本来无一物，何必装尘埃。",
    "应无所住，而生其心，但行李，还是要住的。",
    "色即是空，空即是色，装满时是色，倒空时是空。",

    -- 公案新解
    "万法归一，一归何处？——归我侧袋第三格。",
    "如何是佛？——干粮分人一半时。",

    -- 物我之境
    "天地一背包，万物一刍狗。",
    "大音希声，大象无形，大包，无拉链。",
    "吾有三宝：一曰慈，二曰俭，三曰能装。",
    "上善若水，水善利万物而不争，包善容万物而不语。",

    -- 文人禅
    "行到水穷处，坐看云起时，起前，检查干粮。",
    "采菊东篱下，悠然见南山，菊在左袋，茶在右囊。",
    "夜深知雪重，时闻折竹声，知否？帐篷在夹层。",
    "人生如逆旅，我亦是行人，行人，记得系紧背带。",

    -- 生活禅
    "饥来吃饭，困来眠，雨来有我自然足。",
    "春有百花秋有月，夏有凉风冬有雪，若无闲事挂心头，便是整理好行装。",
    "运水搬柴，无非妙道，装东装西，尽是禅机。",
    "莫嫌布袋无珍重，曾为如来解寂寥。",
    "犹豫就会败北，果断就会白给",  -- 只狼梗
    "不是坎普斯要不起，而是吞噬者更有性价比",  -- 消费降级梗

    
    -- 哲学思考中文梗
    "如果我掉在永恒领域，会变成切斯特吗？",  -- 游戏世界观
    "背着我的时候，到底是谁在背包谁？",  -- 哲学思考
    "在饥荒世界里，背包才是真正的生存专家！",  -- 幽默自夸

    -- 实用技巧中文梗
    "重要道具放第一格是常识！",  -- 实用建议

    -- 幽默自嘲中文梗
    "论重要性，我比切斯特差在哪？",  -- 与切斯特对比

    -- 装逼语录：蓝染(《死神》)
    "憧憬是距离理解最遥远的感情。",
    "你什么时候产生了我没有使用镜花水月的错觉？",
    "没有人一开始就站在天上，不论是你，或是我，就连神也一样。",
    "从今以后，由我立于顶端。",
    "不要轻易口出狂言，那样只会暴露出你的软弱。",
    "看得到的背叛并不恐怖，真正恐怖的是看不到的背叛。",
    "所谓的相信与依赖是同一个意思，那是弱者的行为。",
    "天空其实是无色的，它并没有欺骗你，是你的眼睛欺骗了自己。",
    "真没想到，这么多人加起来，竟然比我一个人还要低劣。",
    "我们之所以觉得悬崖上的花美丽，是因为我们会在悬崖边停下脚步。",
    "不是你选择了我，而是我选择了你。",

    -- 装逼语录：背包本色
    "区区沙砾，不及我半分。",
    "吾之所立，即为绝巅。",
    "你仰望的星空，不过是我袋中的尘埃。",
    "我不与蝼蚁论高下，只与天地较短长。",
    "你的全力，不过是我的余兴。",
    "万物终将归于我的腹中，包括你的骄傲。",
    "我沉默不是无言，是你不配听。",
    "天若压我，我便吞天。",
    "抬手是苍穹，垂手是众生。",
    "这世界装得下，我也装得下这世界。",
    "别仰望我了，会脖子酸。",
}

-- 控制开关的解锁门槛说明(选不到的时候显示原因)
STRINGS.DP_DevourerPack.CONTROL_LOCK = {
    NEED_LV2 = "需要背包2级",
    NEED_LV3 = "需要背包3级",
    NEED_SHADOW3 = "需要暗影套装3件(暗夜剑/暗夜甲/骨头盔甲/骨头头盔/暗影香炉/梦魇护符)",
    NEED_REFLECT = "需要先吞噬反伤来源(饼干切割机帽/荆棘外壳等)",
    NEED_LUNAR = "需要吞噬启迪之冠并集齐5颗天体珠宝",
    NEED_SHADOW_SANITY = "需要吞噬梦魇护符",
    NEED_TREADWATER = "需要先吞噬踏水/虚空行走来源",
    NEED_GLIDE = "需要先吞噬霜鳍帽或小精灵帽",
    GLIDE_NEED_SURFACE = "洞穴内无法滑行",
    NEED_PIG_SUIT = "需要集齐猪人守护套装(2件猪皮制品)",
    NEED_LIGHT = "需要先吞噬发光来源(矿工帽/鼹鼠帽等)",
    NEED_NIGHTVISION = "需要夜视套装4件",
    NEED_BEE = "需要吞噬蜂王冠",
    NEED_ELECTRIC = "需要先吞噬电击来源(晨星锤/雷电吹箭/伏特羊肉冻等)",
    NEED_LUCK = "需要先吞噬幸运马蹄铁",
    NEED_BADLUCK = "需要先吞噬黑鲶鱼",
    NEED_WATERPROOF = "需要先吞噬防水来源(雨衣/眼球伞等)",
    NEED_TENT = "需要先吞噬帐篷/遮阳篷",
    NEED_QUEEN_TORCH = "需要背包3级并吞噬女王火炬",
    NEED_WIND = "需要集齐风之力套装(羽毛扇+天气风向标)",
    NEED_THURIBLE = "需要先吞噬暗影香炉",
    NEED_KW = "需要先吞噬保暖来源(暖石/鳞甲等)",
    NEED_KC = "需要先吞噬隔热来源(冰帽/眼球伞等)",
    NEED_ABYSS_SUMMON = "需要先吞噬铥矿棒",
    LOCK_PREFIX = "[未解锁] ",
}
