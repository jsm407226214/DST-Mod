-- 分为两种页面，一种是Screen，一种是HUD
local devourer_utils = require('devourer_utils')

-- 控制面板的快捷键配置
local control_key = GetModConfigData("devourer_control_panel_key")

-- 引入面板类
local DevourerControlPanel = require "widgets/devourercontrolpanel"

-- 快捷键触发函数：通过HUD实例调用切换方法
local function OnKeyDownControl()
    -- 确保玩家和HUD存在
    if ThePlayer and ThePlayer.HUD then
        ThePlayer.HUD:ToggleDevourerControlPanel()  -- 调用HUD的方法，此时self会正确指向HUD
    end
end

-- 绑定快捷键（回调改为无参函数，内部通过ThePlayer获取HUD）
TheInput.onkeydown:AddEventHandler(control_key, OnKeyDownControl)

AddClassPostConstruct("screens/playerhud", function(self)
    self.devourer_control_panel = nil  -- 初始化面板实例

    function self:ToggleDevourerControlPanel()
        -- 检查面板是否存在且处于显示状态
        -- devourer_utils.debug_print("切换吞噬者背包控制面板，当前状态:", self.devourer_control_panel and self.devourer_control_panel.isopen or "nil")
        if self.devourer_control_panel and self.devourer_control_panel.isopen then
            -- devourer_utils.debug_print("关闭吞噬者背包控制面板")
            -- self.devourer_control_panel:Hide()
            -- self.devourer_control_panel.isopen = false
            self.devourer_control_panel:OnClose()
        else
            devourer_utils.debug_print("打开吞噬者背包控制面板")   
            -- 确保玩家和吞噬者背包存在
            if not ThePlayer then devourer_utils.debug_print("RefreshConfigData 没有ThePlayer,返回") return end
            
            local devourer_hand, devourer_head, devourer_body = devourer_utils.GetDevourer(ThePlayer)
            if not (devourer_hand and devourer_hand.replica.devourerhand) 
                and not (devourer_head and devourer_head.replica.devourerhead) 
                and not (devourer_body and devourer_body.replica.devourerbody) then
                -- 调试信息：未找到背包时使用默认值
                devourer_utils.debug_print("未找到吞噬者装备")
                return
            end
            
            -- 如果面板不存在，创建并添加到HUD
            if not self.devourer_control_panel then
                self.devourer_control_panel = self:AddChild(DevourerControlPanel(devourer_hand, devourer_head, devourer_body))
            end
            -- 第一次初始化会自动调用OnOpen方法，后续只需调用OnOpen以刷新数据
            if self.devourer_control_panel and not self.devourer_control_panel.isopen then
                self.devourer_control_panel:OnOpen(devourer_hand, devourer_head, devourer_body)
            end
        end
    end
end)