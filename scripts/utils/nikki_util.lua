-- scripts/utils/nikki_util.lua
local log = require("utils/log")

-- =============================================
-- 框架派生 ID 生成器（编译期与元数据层共用）
-- =============================================

--- 生成技能触发器派生子技能 ID
local function GenerateSubSkillId(skill_id, trigger_type, trigger_key)
    return "_skill_sub_" .. skill_id .. "_" .. trigger_type .. "_" .. tostring(trigger_key)
end

--- 生成开关技能（ToggleSkill）派生常驻效果 ID
local function GenerateToggleEffectId(skill_id)
    return "_skill_toggle_" .. skill_id
end

-- =============================================
-- 玩家动作执行（模拟鼠标点击）
-- =============================================

--- 执行一次鼠标点击动作（会走向目标，发送RPC）
local function PerformClickAction(inst, action, target, is_right)
    local pc = inst.components.playercontroller
    if not pc or not target or not target:IsValid() then
        return false
    end

    local is_right = (is_right == nil and true) or is_right -- 默认右键

    local target_pos = target:GetPosition()
    local platform, pos_x, pos_z = pc:GetPlatformRelativePosition(target_pos.x, target_pos.z)

    -- 服务端直接执行
    if TheWorld.ismastersim then
        pc:DoAction(BufferedAction(inst, target, action))
        return true
    end

    -- 客户端：有 locomotor 则预览，无则直接发 RPC
    if pc.locomotor ~= nil then
        local act = BufferedAction(inst, target, action)
        act.preview_cb = function()
            if is_right then
                SendRPCToServer(RPC.RightClick,
                    action.code, pos_x, pos_z, target,
                    nil,  -- rotation
                    true, -- isreleased
                    nil,  -- controlmods
                    nil,  -- noforce
                    action.mod_name,
                    platform, platform ~= nil
                )
            else
                SendRPCToServer(RPC.LeftClick,
                    action.code, pos_x, pos_z, target,
                    true, -- isreleased
                    nil,  -- controlmods
                    nil,  -- noforce
                    action.mod_name,
                    platform, platform ~= nil,
                    nil, -- spellbook
                    nil  -- spell_id
                )
            end
        end
        pc:DoAction(act)
    else
        if is_right then
            SendRPCToServer(RPC.RightClick,
                action.code, pos_x, pos_z, target,
                nil, true, nil, nil, action.mod_name,
                platform, platform ~= nil
            )
        else
            SendRPCToServer(RPC.LeftClick,
                action.code, pos_x, pos_z, target,
                true, nil, nil, action.mod_name,
                platform, platform ~= nil,
                nil, nil
            )
        end
    end
    return true
end

-- 便捷函数：执行右键点击
local function PerformRightClickAction(inst, action, target)
    return PerformClickAction(inst, action, target, true)
end

-- 便捷函数：执行左键点击
local function PerformLeftClickAction(inst, action, target)
    return PerformClickAction(inst, action, target, false)
end

-- =============================================
-- 导出
-- =============================================
return {
    GenerateSubSkillId = GenerateSubSkillId,
    GenerateToggleEffectId = GenerateToggleEffectId,
    PerformClickAction = PerformClickAction,
    PerformRightClickAction = PerformRightClickAction,
    PerformLeftClickAction = PerformLeftClickAction,
}