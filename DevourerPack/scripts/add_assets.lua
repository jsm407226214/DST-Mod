-- 物品名称
PrefabFiles = {
    "devourer_pack", -- 吞噬者背包
    "devourer_pig",
    "devourer_turret", -- 吞噬者炮塔(道具/部署体/placer)
    "devourer_black_lightning", -- 避雷拦截时的黑色落雷(纯视觉)
    "devourer_forcefield", -- 深灰半透明免伤盾(克隆官方力场并压暗)
}
-- 物品图标样式
Assets =
{
    Asset("IMAGE", "modicon.tex"),
    Asset("ATLAS", "modicon.xml"),
    Asset("IMAGE", "images/help_queen.tex"),
    Asset("ATLAS", "images/help_queen.xml"),
    -- 控制面板已吞噬角标：右下角绿色对勾
    Asset("IMAGE", "images/done_check.tex"),
    Asset("ATLAS", "images/done_check.xml"),
    -- 吞噬列表页：角色头像
    Asset("IMAGE", "images/saveslot_portraits.tex"),
    Asset("ATLAS", "images/saveslot_portraits.xml"),
    Asset("ANIM", "anim/devourer_pack.zip"),
    Asset("ANIM", "anim/queen_clap_pack.zip"),
    Asset("ANIM", "anim/queen_eat_pack.zip"),
    Asset("ANIM", "anim/elysia_lick_pack.zip"),
    Asset("ANIM", "anim/swap_krampus_sack.zip"),
    Asset("ANIM", "anim/heart_lick_pack.zip"),
    -- Asset("ANIM", "anim/swap_krampus_sack.zip"),
    Asset("IMAGE", "images/inventoryimages/queen_clap_icon_atlas.tex"),
    Asset("ATLAS", "images/inventoryimages/queen_clap_icon_atlas.xml"),
    Asset("IMAGE", "images/inventoryimages/heart_lick_icon_atlas.tex"),
    Asset("ATLAS", "images/inventoryimages/heart_lick_icon_atlas.xml"),
    -- 吞噬者炮塔道具的黑化图标(官方眼球炮塔图标压暗，区分原版)
    Asset("IMAGE", "images/inventoryimages/devourer_turret_item_atlas.tex"),
    Asset("ATLAS", "images/inventoryimages/devourer_turret_item_atlas.xml"),
    
    -- 背包格子背景资源
    Asset("IMAGE", "images/slot_bg_snow.tex"),
    Asset("ATLAS", "images/slot_bg_snow.xml"),
    Asset("IMAGE", "images/slot_bg_fire.tex"),
    Asset("ATLAS", "images/slot_bg_fire.xml"),
    Asset("IMAGE", "images/slot_bg_tool.tex"),
    Asset("ATLAS", "images/slot_bg_tool.xml"),
    Asset("IMAGE", "images/slot_bg_alchemy.tex"),
    Asset("ATLAS", "images/slot_bg_alchemy.xml"),

    -- 背包背景(每种格子尺寸一张，官方同款边框)
    Asset("IMAGE", "images/nine_bg_2x1.tex"),
    Asset("ATLAS", "images/nine_bg_2x1.xml"),
    Asset("IMAGE", "images/nine_bg_2x2.tex"),
    Asset("ATLAS", "images/nine_bg_2x2.xml"),
    Asset("IMAGE", "images/nine_bg_2x3.tex"),
    Asset("ATLAS", "images/nine_bg_2x3.xml"),
    Asset("IMAGE", "images/nine_bg_2x4.tex"),
    Asset("ATLAS", "images/nine_bg_2x4.xml"),
    Asset("IMAGE", "images/nine_bg_2x5.tex"),
    Asset("ATLAS", "images/nine_bg_2x5.xml"),
    Asset("IMAGE", "images/nine_bg_2x6.tex"),
    Asset("ATLAS", "images/nine_bg_2x6.xml"),
    Asset("IMAGE", "images/nine_bg_2x7.tex"),
    Asset("ATLAS", "images/nine_bg_2x7.xml"),
    Asset("IMAGE", "images/nine_bg_2x8.tex"),
    Asset("ATLAS", "images/nine_bg_2x8.xml"),
    Asset("IMAGE", "images/nine_bg_3x3.tex"),
    Asset("ATLAS", "images/nine_bg_3x3.xml"),
    Asset("IMAGE", "images/nine_bg_3x4.tex"),
    Asset("ATLAS", "images/nine_bg_3x4.xml"),
    Asset("IMAGE", "images/nine_bg_3x5.tex"),
    Asset("ATLAS", "images/nine_bg_3x5.xml"),
    Asset("IMAGE", "images/nine_bg_3x6.tex"),
    Asset("ATLAS", "images/nine_bg_3x6.xml"),
    Asset("IMAGE", "images/nine_bg_3x7.tex"),
    Asset("ATLAS", "images/nine_bg_3x7.xml"),
    Asset("IMAGE", "images/nine_bg_3x8.tex"),
    Asset("ATLAS", "images/nine_bg_3x8.xml"),
    Asset("IMAGE", "images/nine_bg_4x9.tex"),
    Asset("ATLAS", "images/nine_bg_4x9.xml"),
}
-- 物品小地图图标样式
AddMinimapAtlas("images/inventoryimages/queen_clap_icon_atlas.xml")