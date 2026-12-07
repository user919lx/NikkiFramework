local SourceModifierList = require("util/sourcemodifierlist")
local UpvalueHelper = require("utils/upvalue_helper")

return {
    -- ========================================================
    -- 基础定义文件路径
    -- ========================================================
    defs = {
        effect = "defs/default_effect_defs",
        actions = "defs/default_action_defs",
        sgs = "defs/default_sg_defs",
    },
    -- ========================================================
    -- 自定义基础属性修饰 (Modifiers)
    -- ========================================================
    custom_modifiers = {
        -- 攻击倍率增量 (正数为加攻)
        atk = {
            meta = { rule = "multiply", format = "percent", display = "multiplier" },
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
            meta = { rule = "multiply", format = "percent", display = "multiplier" },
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
            meta = { rule = "multiply", format = "percent", display = "multiplier" },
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
            meta = { rule = "multiply", format = "percent", display = "multiplier" },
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
        -- 免疫着火（原生 fireimmune 标签）
        no_burn = {
            meta = { rule = "add", format = "boolean", display = "plain" },
            apply = function(inst, val, key)
                if val ~= true then return end
                if not inst._nikki_no_burn then
                    inst._nikki_no_burn = SourceModifierList(inst, false, SourceModifierList.boolean)
                end
                if not inst._nikki_no_burn:Get() then
                    inst._nikki_had_fireimmune = inst:HasTag("fireimmune")
                end
                inst._nikki_no_burn:SetModifier(key, true, key)
                inst:AddTag("fireimmune")

                local burnable = inst.components.burnable
                if burnable and (burnable:IsBurning() or burnable:IsSmoldering()) then
                    burnable:Extinguish(true)
                end
            end,
            remove = function(inst, key)
                if not inst._nikki_no_burn then return end
                inst._nikki_no_burn:RemoveModifier(key, key)
                if not inst._nikki_no_burn:Get() then
                    if not inst._nikki_had_fireimmune then
                        inst:RemoveTag("fireimmune")
                    end
                    inst._nikki_had_fireimmune = nil
                end
            end
        },
        -- 免疫昏睡
        no_sleep = {
            meta = { rule = "add", format = "boolean", display = "plain" },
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
        -- 免疫禁锢（钢羊浓痰，原生 canbepinned 字段）
        no_pin = {
            meta = { rule = "add", format = "boolean", display = "plain" },
            apply = function(inst, val, key)
                if val ~= true then return end
                local comp = inst.components.pinnable
                if not comp then return end
                if not inst._nikki_no_pin then
                    inst._nikki_no_pin = SourceModifierList(inst, false, SourceModifierList.boolean)
                end
                if not inst._nikki_no_pin:Get() then
                    comp._nikki_orig_canbepinned = comp.canbepinned
                end
                inst._nikki_no_pin:SetModifier(key, true, key)
                comp.canbepinned = false
                if comp:IsStuck() then
                    comp:Unstick()
                end
            end,
            remove = function(inst, key)
                local comp = inst.components.pinnable
                if not comp or not inst._nikki_no_pin then return end
                inst._nikki_no_pin:RemoveModifier(key, key)
                if not inst._nikki_no_pin:Get() and comp._nikki_orig_canbepinned ~= nil then
                    comp.canbepinned = comp._nikki_orig_canbepinned
                    comp._nikki_orig_canbepinned = nil
                end
            end
        },
        -- 免疫冰冻（实例级 redirectfn 回调）
        no_freeze = {
            meta = { rule = "add", format = "boolean", display = "plain" },
            apply = function(inst, val, key)
                if val ~= true then return end
                local comp = inst.components.freezable
                if not comp then return end

                if not inst._nikki_no_freeze then
                    inst._nikki_no_freeze = SourceModifierList(inst, false, SourceModifierList.boolean)

                    local old_redirectfn = comp.redirectfn
                    comp.redirectfn = function(target, coldness, freezetime, nofreeze)
                        if inst._nikki_no_freeze:Get() and (coldness or 0) > 0 then
                            return true
                        end
                        if old_redirectfn ~= nil then
                            return old_redirectfn(target, coldness, freezetime, nofreeze)
                        end
                    end

                    local old_freeze = comp.Freeze
                    comp.Freeze = function(self, freezetime, ...)
                        if inst._nikki_no_freeze:Get() then
                            return
                        end
                        return old_freeze(self, freezetime, ...)
                    end
                end

                inst._nikki_no_freeze:SetModifier(key, true, key)

                if comp:IsFrozen() then
                    comp:Unfreeze()
                elseif comp.coldness > 0 then
                    comp:Reset()
                end
            end,
            remove = function(inst, key)
                if inst._nikki_no_freeze then
                    inst._nikki_no_freeze:RemoveModifier(key, key)
                end
            end
        },
        -- 皮弗娄牛驯化获取速度加成（底层为局部函数，仅此处保留 Upvalue Patch）
        beefalo = {
            meta = { rule = "add", format = "percent", display = "sign" },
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
            meta = { rule = "add", format = "number", display = "sign" },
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
            meta = { rule = "add", format = "number", display = "sign" },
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
        -- 体温绝不上升
        no_temp_rise = {
            meta = { rule = "add", format = "boolean", display = "plain" },
            apply = function(inst, val, key)
                if val ~= true then return end
                local comp = inst.components.temperature
                if not comp then return end

                if not inst._nikki_no_overheat then
                    inst._nikki_no_overheat = SourceModifierList(inst, false, SourceModifierList.boolean)
                end
                if not inst._nikki_temp_ratchet_listening then
                    inst._nikki_temp_ratchet_listening = true
                    inst:ListenForEvent("temperaturedelta", function(_, data)
                        if inst._nikki_no_overheat and inst._nikki_no_overheat:Get() then
                            comp.maxtemp = math.min(comp.maxtemp, comp.current)
                        end
                        if inst._nikki_no_cold and inst._nikki_no_cold:Get() then
                            comp.mintemp = math.max(comp.mintemp, comp.current)
                        end
                    end)
                end

                if not inst._nikki_no_overheat:Get() then
                    comp._nikki_orig_maxtemp = comp.maxtemp
                    comp.maxtemp = comp.current
                end
                inst._nikki_no_overheat:SetModifier(key, true, key)
            end,
            remove = function(inst, key)
                local comp = inst.components.temperature
                if not comp or not inst._nikki_no_overheat then return end
                inst._nikki_no_overheat:RemoveModifier(key, key)
                if not inst._nikki_no_overheat:Get() and comp._nikki_orig_maxtemp ~= nil then
                    comp.maxtemp = comp._nikki_orig_maxtemp
                    comp._nikki_orig_maxtemp = nil
                end
            end
        },
        -- 体温绝不下降
        no_temp_drop = {
            meta = { rule = "add", format = "boolean", display = "plain" },
            apply = function(inst, val, key)
                if val ~= true then return end
                local comp = inst.components.temperature
                if not comp then return end

                if not inst._nikki_no_cold then
                    inst._nikki_no_cold = SourceModifierList(inst, false, SourceModifierList.boolean)
                end
                if not inst._nikki_temp_ratchet_listening then
                    inst._nikki_temp_ratchet_listening = true
                    inst:ListenForEvent("temperaturedelta", function(_, data)
                        if inst._nikki_no_overheat and inst._nikki_no_overheat:Get() then
                            comp.maxtemp = math.min(comp.maxtemp, comp.current)
                        end
                        if inst._nikki_no_cold and inst._nikki_no_cold:Get() then
                            comp.mintemp = math.max(comp.mintemp, comp.current)
                        end
                    end)
                end

                if not inst._nikki_no_cold:Get() then
                    comp._nikki_orig_mintemp = comp.mintemp
                    comp.mintemp = comp.current
                end
                inst._nikki_no_cold:SetModifier(key, true, key)
            end,
            remove = function(inst, key)
                local comp = inst.components.temperature
                if not comp or not inst._nikki_no_cold then return end
                inst._nikki_no_cold:RemoveModifier(key, key)
                if not inst._nikki_no_cold:Get() and comp._nikki_orig_mintemp ~= nil then
                    comp.mintemp = comp._nikki_orig_mintemp
                    comp._nikki_orig_mintemp = nil
                end
            end
        },
        -- 攻击吸血倍率（实例级 onhitother 事件 + SourceModifierList 累加）
        lifesteal = {
            meta = { rule = "add", format = "percent", display = "sign" },
            apply = function(inst, val, key)
                if not inst._nikki_lifesteal then
                    inst._nikki_lifesteal = SourceModifierList(inst, 0, SourceModifierList.additive)
                    inst:ListenForEvent("onhitother", function(_, data)
                        local total_rate = inst._nikki_lifesteal:Get()
                        if total_rate <= 0 then return end

                        local target = data and data.target
                        if not target or not target:IsValid() or target:HasTag("wall") or target:HasTag("engineering") then
                            return
                        end
                        if not target.components.combat or not target.components.health then
                            return
                        end

                        local dmg = data.damageresolved or data.damage or 0
                        local steal = dmg * total_rate
                        local health = inst.components.health
                        if steal > 0 and health and not health:IsDead() and health:IsHurt() then
                            health:DoDelta(steal, true, "nikki_lifesteal")
                        end
                    end)
                end
                inst._nikki_lifesteal:SetModifier(key, val, key)
            end,
            remove = function(inst, key)
                if inst._nikki_lifesteal then
                    inst._nikki_lifesteal:RemoveModifier(key, key)
                end
            end
        },
        -- 受击施加冰冻层数（实例级 attacked 事件 + SourceModifierList 累加）
        hit_freeze = {
            meta = { rule = "add", format = "percent", display = "sign" },
            apply = function(inst, val, key)
                if not inst._nikki_hit_freeze then
                    inst._nikki_hit_freeze = SourceModifierList(inst, 0, SourceModifierList.additive)
                    inst:ListenForEvent("attacked", function(_, data)
                        local total_coldness = inst._nikki_hit_freeze:Get()
                        if total_coldness <= 0 then return end

                        local attacker = data and data.attacker
                        if not attacker or not attacker:IsValid() or attacker:HasTag("wall") or attacker:HasTag("engineering") then
                            return
                        end
                        if not attacker.components.freezable or (attacker.components.health and attacker.components.health:IsDead()) then
                            return
                        end

                        attacker.components.freezable:AddColdness(total_coldness)
                    end)
                end
                inst._nikki_hit_freeze:SetModifier(key, val, key)
            end,
            remove = function(inst, key)
                if inst._nikki_hit_freeze then
                    inst._nikki_hit_freeze:RemoveModifier(key, key)
                end
            end
        },
        -- 受击概率触发内置 forcefield 力场护盾（累加触发概率，如 0.07 = 7%）
        hit_shield = {
            meta = { rule = "add", format = "percent", display = "sign" },
            apply = function(inst, val, key)
                if not inst.components.combat then return end

                if not inst._nikki_hit_shield then
                    inst._nikki_hit_shield = SourceModifierList(inst, 0, SourceModifierList.additive)

                    inst._nikki_on_hit_shield = function(_, data)
                        local mgr = require("nikki_manager").GetInstance()
                        if mgr:HasEffect(inst, "forcefield") then
                            return
                        end

                        local chance = inst._nikki_hit_shield:Get()
                        if chance > 0
                            and (ShouldProcOnAttackedOrBlocked == nil or ShouldProcOnAttackedOrBlocked(nil, inst, data))
                            and math.random() <= chance then
                            mgr:ApplyEffect(inst, "forcefield")
                        end
                    end

                    inst:ListenForEvent("attacked", inst._nikki_on_hit_shield)
                end

                inst._nikki_hit_shield:SetModifier(key, val, key)
            end,
            remove = function(inst, key)
                if inst._nikki_hit_shield then
                    inst._nikki_hit_shield:RemoveModifier(key, key)
                    if inst._nikki_hit_shield:Get() <= 0 then
                        require("nikki_manager").GetInstance():RemoveEffect(inst, "forcefield", true)
                    end
                end
            end
        },
        -- 精神回复 （每秒数值，月岛/启蒙地带自动正负反转）
        sanity_regen = {
            meta = { rule = "add", format = "number", display = "sign" },
            apply = function(inst, val, key)
                local sanity = inst.components.sanity
                if not sanity or not sanity.externalmodifiers then return end

                if not inst._nikki_dapperness then
                    inst._nikki_dapperness = SourceModifierList(inst, 0, SourceModifierList.additive)

                    local function SyncDapperness()
                        local total = inst._nikki_dapperness:Get()
                        if total == 0 then
                            sanity.externalmodifiers:RemoveModifier(inst, "nikki_dapperness")
                            return
                        end
                        local rate = sanity:IsLunacyMode() and -total or total
                        sanity.externalmodifiers:SetModifier(inst, rate, "nikki_dapperness")
                    end

                    inst._nikki_sync_dapperness = SyncDapperness
                    inst:ListenForEvent("sanitymodechanged", SyncDapperness)
                end

                inst._nikki_dapperness:SetModifier(key, val, key)
                inst._nikki_sync_dapperness()
            end,
            remove = function(inst, key)
                if inst._nikki_dapperness then
                    inst._nikki_dapperness:RemoveModifier(key, key)
                    if inst._nikki_sync_dapperness then
                        inst._nikki_sync_dapperness()
                    end
                end
            end,
        },
        -- 制作时概率触发素材减半（累加触发概率，如 0.25 = 25% 概率）
        craft_half = {
            meta = { rule = "add", format = "percent", display = "sign" },
            apply = function(inst, val, key)
                local comp = inst.components.builder
                if not comp then return end

                if not inst._nikki_craft_half then
                    inst._nikki_craft_half = SourceModifierList(inst, 0, SourceModifierList.additive)

                    local old_GetIngredients = comp.GetIngredients
                    comp.GetIngredients = function(self, recname, ...)
                        local chance = inst._nikki_craft_half:Get()
                        if chance > 0 and self.ingredientmod == 1 and not self.freebuildmode and math.random() < chance then
                            self.ingredientmod = 0.5
                            local materials, discounted = old_GetIngredients(self, recname, ...)
                            self.ingredientmod = 1
                            return materials, discounted
                        end
                        return old_GetIngredients(self, recname, ...)
                    end
                end

                inst._nikki_craft_half:SetModifier(key, val, key)
            end,
            remove = function(inst, key)
                if inst._nikki_craft_half then
                    inst._nikki_craft_half:RemoveModifier(key, key)
                end
            end
        },
        -- 自身发光（参数为光照半径，单位：DST 距离单位 ，<= 0 关闭，多来源取最大值）
        light = {
            meta = { rule = "add", format = "number", display = "plain" },
            apply = function(inst, val, key)
                if not inst._nikki_lights then
                    inst._nikki_lights = {}

                    inst._nikki_sync_light = function()
                        local max_radius = 0
                        for _, r in pairs(inst._nikki_lights) do
                            if r > max_radius then
                                max_radius = r
                            end
                        end

                        if max_radius <= 0 then
                            if inst._nikki_light_ent then
                                if inst._nikki_light_ent:IsValid() then
                                    inst._nikki_light_ent:Remove()
                                end
                                inst._nikki_light_ent = nil
                            end
                            return
                        end

                        if not (inst._nikki_light_ent and inst._nikki_light_ent:IsValid()) then
                            local light_ent = SpawnPrefab("nikki_light")
                            if not light_ent then return end
                            light_ent.entity:SetParent(inst.entity)
                            inst._nikki_light_ent = light_ent
                        end

                        -- 以 0 为起点、5.0（满提灯）为满档映射光强与衰减；超出 5.0 仅扩大半径，锁定光强防过曝
                        local t = math.clamp(max_radius / 5.0, 0, 1)
                        local intensity = 0.4 + 0.2 * t -- 0.4 -> 0.6
                        local falloff = 1.0 - 0.1 * t   -- 1.0 -> 0.9

                        local light = inst._nikki_light_ent.Light
                        light:SetRadius(max_radius)
                        light:SetIntensity(intensity)
                        light:SetFalloff(falloff)
                        light:Enable(true)
                    end

                    inst:ListenForEvent("onremove", function()
                        if inst._nikki_light_ent and inst._nikki_light_ent:IsValid() then
                            inst._nikki_light_ent:Remove()
                        end
                    end)
                end

                inst._nikki_lights[key] = val
                inst._nikki_sync_light()
            end,
            remove = function(inst, key)
                if inst._nikki_lights then
                    inst._nikki_lights[key] = nil
                    inst._nikki_sync_light()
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