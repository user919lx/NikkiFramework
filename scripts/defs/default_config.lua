local SourceModifierList = require("util/sourcemodifierlist")
local UpvalueHelper = require("utils/upvalue_helper")

return {
    -- ========================================================
    -- 基础定义文件路径
    -- ========================================================
    defs = {
        actions = "defs/default_action_defs",
        sgs = "defs/default_sg_defs",
    },
    -- ========================================================
    -- 自定义基础属性修饰 (Modifiers)
    -- ========================================================
    custom_modifiers = {
        -- 攻击倍率增量 (正数为加攻)
        atk = {
            apply = function(inst, val, key)
                if inst.components.combat and inst.components.combat.externaldamagemultipliers then
                    inst.components.combat.externaldamagemultipliers:SetModifier(inst, val, key)
                end
            end,
            remove = function(inst, key)
                if inst.components.combat and inst.components.combat.externaldamagemultipliers then
                    inst.components.combat.externaldamagemultipliers:RemoveModifier(inst, key)
                end
            end
        },
        -- 承受伤害倍率增量 (正数为易伤，负数为减伤，在防具结算后生效)
        dmg_taken = {
            apply = function(inst, val, key)
                if inst.components.combat and inst.components.combat.externaldamagetakenmultipliers then
                    inst.components.combat.externaldamagetakenmultipliers:SetModifier(inst, val, key)
                end
            end,
            remove = function(inst, key)
                if inst.components.combat and inst.components.combat.externaldamagetakenmultipliers then
                    inst.components.combat.externaldamagetakenmultipliers:RemoveModifier(inst, key)
                end
            end
        },
        -- 移速倍率增量 (正数为加速)
        spd = {
            apply = function(inst, val, key)
                if inst.components.locomotor then
                    inst.components.locomotor:SetExternalSpeedMultiplier(inst, key, val)
                end
            end,
            remove = function(inst, key)
                if inst.components.locomotor then
                    inst.components.locomotor:RemoveExternalSpeedMultiplier(inst, key)
                end
            end
        },
        -- 火焰伤害倍率
        fire_dmg = {
            apply = function(inst, val, key)
                if inst.components.health and inst.components.health.externalfiredamagemultipliers then
                    inst.components.health.externalfiredamagemultipliers:SetModifier(inst, val, key)
                end
            end,
            remove = function(inst, key)
                if inst.components.health and inst.components.health.externalfiredamagemultipliers then
                    inst.components.health.externalfiredamagemultipliers:RemoveModifier(inst, key)
                end
            end
        },
        -- 免疫着火（只管不被点燃与立即灭火，火焰伤害交由 fire_dmg 控制）
        no_burn = {
            apply = function(inst, val, key)
                if val ~= true then return end

                if not inst._nikki_burn_sources then
                    inst._nikki_burn_sources = {}
                    inst._nikki_had_fireimmune = inst:HasTag("fireimmune")
                end
                inst._nikki_burn_sources[key] = true
                inst:AddTag("fireimmune")

                local burnable = inst.components.burnable
                if burnable and (burnable:IsBurning() or burnable:IsSmoldering()) then
                    burnable:Extinguish(true)
                end
            end,
            remove = function(inst, key)
                if not inst._nikki_burn_sources then return end
                inst._nikki_burn_sources[key] = nil
                if not next(inst._nikki_burn_sources) then
                    if not inst._nikki_had_fireimmune then
                        inst:RemoveTag("fireimmune")
                    end
                    inst._nikki_had_fireimmune = nil
                    inst._nikki_burn_sources = nil
                end
            end
        },
        -- 免疫昏睡
        no_sleep = {
            apply = function(inst, val, key)
                if val ~= true then return end
                if inst.components.grogginess then
                    inst.components.grogginess:AddImmunitySource(key)
                end
            end,
            remove = function(inst, key)
                if inst.components.grogginess then
                    inst.components.grogginess:RemoveImmunitySource(key)
                end
            end
        },
        -- 免疫禁锢（钢羊浓痰）
        no_pin = {
            apply = function(inst, val, key)
                if val ~= true then return end
                local comp = inst.components.pinnable
                if not comp then return end
                if not comp._nikki_pin_sources then
                    comp._nikki_pin_sources = {}
                end
                comp._nikki_pin_sources[key] = true
                comp.canbepinned = false
                if comp:IsStuck() then
                    comp:Unstick()
                end
            end,
            remove = function(inst, key)
                local comp = inst.components.pinnable
                if not comp or not comp._nikki_pin_sources then return end
                comp._nikki_pin_sources[key] = nil
                if not next(comp._nikki_pin_sources) then
                    comp.canbepinned = true
                end
            end
        },
        -- 免疫冰冻
        no_freeze = {
            apply = function(inst, val, key)
                if val ~= true then return end
                local comp = inst.components.freezable
                if not comp then return end

                if not comp._nikki_freeze_sources then
                    comp._nikki_freeze_sources = {}

                    local old_redirectfn = comp.redirectfn
                    comp.redirectfn = function(target, coldness, freezetime, nofreeze)
                        if comp._nikki_freeze_sources and next(comp._nikki_freeze_sources) and coldness > 0 then
                            return true
                        end
                        if old_redirectfn ~= nil then
                            return old_redirectfn(target, coldness, freezetime, nofreeze)
                        end
                    end

                    local old_freeze = comp.Freeze
                    comp.Freeze = function(self, freezetime, ...)
                        if self._nikki_freeze_sources and next(self._nikki_freeze_sources) then
                            return
                        end
                        return old_freeze(self, freezetime, ...)
                    end
                end

                comp._nikki_freeze_sources[key] = true

                if comp:IsFrozen() then
                    comp:Unfreeze()
                elseif comp.coldness > 0 then
                    comp:Reset()
                end
            end,
            remove = function(inst, key)
                local comp = inst.components.freezable
                if not comp or not comp._nikki_freeze_sources then return end
                comp._nikki_freeze_sources[key] = nil
            end
        },
        -- 皮弗娄牛驯化获取速度加成
        beefalo = {
            -- 注册时自动完成底层 Upvalue Patch（全局单次执行）
            init = function(env)
                local Domesticatable = require("components/domesticatable")
                local DoDeltaDomestication = UpvalueHelper.GetUpvalue(Domesticatable.DeltaDomestication,
                    "DoDeltaDomestication")
                if not DoDeltaDomestication then return end
                local old_ApplyDomesticationSkillMult = UpvalueHelper.GetUpvalue(DoDeltaDomestication,
                    "ApplyDomesticationSkillMult")
                if not old_ApplyDomesticationSkillMult then return end
                local function New_ApplyDomesticationSkillMult(inst, delta, doer)
                    local trainer = doer or (inst.components.rideable ~= nil and inst.components.rideable:GetRider()) or
                        nil
                    local bonus = trainer and trainer._nikki_domestication_bonus and
                        trainer._nikki_domestication_bonus:Get() or 0
                    if bonus > 0 then
                        delta = delta * (1 + bonus)
                    end
                    return old_ApplyDomesticationSkillMult(inst, delta, doer)
                end
                UpvalueHelper.SetUpvalue(DoDeltaDomestication, "ApplyDomesticationSkillMult",
                    New_ApplyDomesticationSkillMult)
            end,
            apply = function(inst, val, key)
                if not inst._nikki_domestication_bonus then
                    inst._nikki_domestication_bonus = SourceModifierList(inst, 0, SourceModifierList.additive)
                end
                inst._nikki_domestication_bonus:SetModifier(key, val, key)
            end,
            remove = function(inst, key)
                if inst._nikki_domestication_bonus then
                    inst._nikki_domestication_bonus:RemoveModifier(key, key)
                end
            end
        },
        -- 隔热值（原生 SourceModifierList 累加）
        heat_ins = {
            apply = function(inst, val, key)
                if inst.components.temperature then
                    inst.components.temperature:SetInsulationModifier(SEASONS.SUMMER, inst, val, key)
                end
            end,
            remove = function(inst, key)
                if inst.components.temperature then
                    inst.components.temperature:RemoveInsulationModifier(SEASONS.SUMMER, inst, key)
                end
            end
        },
        -- 防寒值（原生 SourceModifierList 累加）
        cold_ins = {
            apply = function(inst, val, key)
                if inst.components.temperature then
                    inst.components.temperature:SetInsulationModifier(SEASONS.WINTER, inst, val, key)
                end
            end,
            remove = function(inst, key)
                if inst.components.temperature then
                    inst.components.temperature:RemoveInsulationModifier(SEASONS.WINTER, inst, key)
                end
            end
        },
        -- 攻击吸血倍率（累加，按实际造成伤害的比例回复生命，如 0.02 = 2%）
        lifesteal = {
            apply = function(inst, val, key)
                if not inst._nikki_lifesteal_sources then
                    inst._nikki_lifesteal_sources = {}
                    inst._nikki_on_lifesteal = function(_, data)
                        local target = data and data.target
                        if not target or not target:IsValid() or target:HasTag("wall") or target:HasTag("engineering") then
                            return
                        end
                        if not target.components.combat or not target.components.health or target.components.health:IsDead() then
                            return
                        end

                        local total_rate = 0
                        for _, rate in pairs(inst._nikki_lifesteal_sources) do
                            total_rate = total_rate + rate
                        end

                        local dmg = data.damageresolved or data.damage or 0
                        local steal = dmg * total_rate
                        local health = inst.components.health
                        if steal > 0 and health and not health:IsDead() and health:IsHurt() then
                            health:DoDelta(steal, true, "nikki_lifesteal")
                        end
                    end
                    inst:ListenForEvent("onhitother", inst._nikki_on_lifesteal)
                end
                inst._nikki_lifesteal_sources[key] = val
            end,
            remove = function(inst, key)
                if not inst._nikki_lifesteal_sources then return end
                inst._nikki_lifesteal_sources[key] = nil
                if not next(inst._nikki_lifesteal_sources) then
                    if inst._nikki_on_lifesteal then
                        inst:RemoveEventCallback("onhitother", inst._nikki_on_lifesteal)
                        inst._nikki_on_lifesteal = nil
                    end
                    inst._nikki_lifesteal_sources = nil
                end
            end
        },
    },
    -- ========================================================
    -- 自定义基础消耗资源池 (Resources)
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
                        comp.DoDec = function(self, dt, ignore_damage)
                            local extra_rate = self.nikki_regen_modifiers:Get()
                            if extra_rate ~= 0 then
                                local original_rate = self.hungerrate
                                self.hungerrate = original_rate - extra_rate
                                _OldDoDec(self, dt, ignore_damage)
                                self.hungerrate = original_rate
                            else
                                _OldDoDec(self, dt, ignore_damage)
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
