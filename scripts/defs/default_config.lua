local SourceModifierList = require("util/sourcemodifierlist")
local UpvalueHelper = require("utils/upvalue_helper")

return {
    -- ========================================================
    -- 基础定义文件
    -- ========================================================
    defs = {
        effect = "defs/default_effect_defs",
        actions = "defs/default_action_defs",
        sgs = "defs/default_sg_defs",
    },
    -- ========================================================
    -- Wiki 配置
    -- ========================================================
    wiki = require("defs/default_wiki_config"),
    -- ========================================================
    -- 自定义基础属性修饰 (Modifiers)
    -- ========================================================
    custom_modifiers = require("defs/default_custom_modifiers"),
    -- ========================================================
    -- 自定义基础资源池 (Resources)
    -- ========================================================
    custom_resources = {
        health = {
            component = {
                name = "health",
                get_current = function(comp) return comp.currenthealth or 0 end,
                do_delta = function(comp, amount) comp:DoDelta(amount, false, "nikki_skill") end,
                set_regen = function(inst, comp, rate, key)
                    if comp.AddRegenSource then
                        comp:AddRegenSource(inst, rate * FRAMES, FRAMES, key)
                    end
                end,
                remove_regen = function(inst, comp, rate, key)
                    if comp.RemoveRegenSource then
                        comp:RemoveRegenSource(inst, key)
                    end
                end
            }
        },
        sanity = {
            component = {
                name = "sanity",
                get_current = function(comp) return comp.current or 0 end,
                do_delta = function(comp, amount) comp:DoDelta(amount, false) end,
                set_regen = function(inst, comp, rate, key)
                    if comp.externalmodifiers then
                        comp.externalmodifiers:SetModifier(inst, rate, key)
                    end
                end,
                remove_regen = function(inst, comp, rate, key)
                    if comp.externalmodifiers then
                        comp.externalmodifiers:RemoveModifier(inst, key)
                    end
                end
            }
        },
        hunger = {
            component = {
                name = "hunger",
                get_current = function(comp) return comp.current or 0 end,
                do_delta = function(comp, amount) comp:DoDelta(amount, false) end,
                set_regen = function(inst, comp, rate, key)
                    if not comp.nikki_regen_modifiers then
                        comp.nikki_regen_modifiers = SourceModifierList(inst, 0, SourceModifierList.additive)
                        local _OldDoDec = comp.DoDec
                        comp.DoDec = function(self, ...)
                            local extra_rate = self.nikki_regen_modifiers:Get()
                            if extra_rate ~= 0 then
                                local original_rate = self.hungerrate
                                self.hungerrate = original_rate - extra_rate
                                _OldDoDec(self, ...)
                                self.hungerrate = original_rate
                            else
                                _OldDoDec(self, ...)
                            end
                        end
                    end
                    comp.nikki_regen_modifiers:SetModifier(inst, rate, key)
                end,
                remove_regen = function(inst, comp, rate, key)
                    if comp.nikki_regen_modifiers then
                        comp.nikki_regen_modifiers:RemoveModifier(inst, key)
                    end
                end
            }
        }
    }
}
