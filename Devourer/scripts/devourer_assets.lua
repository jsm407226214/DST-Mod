-- 物品名称
PrefabFiles = {
    "devourer_body", -- 吞噬者背包
    "devourer_pig",
    "devourer_head", -- 吞噬者头盔
    "devourer_hand", -- 吞噬者手杖
}
-- 物品图标样式
Assets =
{
    -- Asset("ANIM", "anim/devourer_pack.zip"),
    -- -- Asset("ANIM", "anim/swap_krampus_sack.zip"),
    -- Asset("IMAGE", "images/inventoryimages/devourer_pack.tex"),
    -- Asset("ATLAS", "images/inventoryimages/devourer_pack.xml"),

    
    Asset("IMAGE", "images/inventoryimages/devourer_hand.tex"),
    Asset("ATLAS", "images/inventoryimages/devourer_hand.xml"),

    Asset("IMAGE", "images/devourer_hand_spell.tex"),
    Asset("ATLAS", "images/devourer_hand_spell.xml"),
    
    -- Asset("ANIM", "anim/devourer_spell_bg.zip"),
}
-- -- 物品小地图图标样式
-- AddMinimapAtlas("images/inventoryimages/devourer_pack.xml")
-- 物品小地图图标样式
AddMinimapAtlas("images/inventoryimages/devourer_hand.xml")