local effects = {
    -- 内置效果：力场护盾（4 秒 100% 物理免伤 + 5% 吸收伤害转理智消耗 + forcefield 判定 + 护盾发光特效）
    forcefield = {
        duration = TUNING.ARMOR_RUINSHAT_DURATION or 4,
        stack = { mode = "refresh" },
        on_apply = function(inst)
            inst._nikki_ff_active = true

            if inst.components.inventory and not inst._nikki_ff_inv_hooked then
                inst._nikki_ff_inv_hooked = true

                -- 1. 仅吸收 100% 物理伤害（不耗其他护甲耐久），保留位面伤害 spdamage
                local old_ApplyDamage = inst.components.inventory.ApplyDamage
                inst.components.inventory.ApplyDamage = function(self, damage, attacker, weapon, spdamage, ...)
                    if inst._nikki_ff_active then
                        if damage > 0 then
                            if inst._nikki_ff_fx and inst._nikki_ff_fx:IsValid() then
                                inst._nikki_ff_fx.AnimState:PlayAnimation("hit")
                                inst._nikki_ff_fx.AnimState:PushAnimation("idle_loop")
                            end
                            if inst.components.sanity then
                                inst.components.sanity:DoDelta(-damage * (TUNING.ARMOR_RUINSHAT_DMG_AS_SANITY or 0.05), false)
                            end
                        end
                        return 0, spdamage
                    end
                    return old_ApplyDamage(self, damage, attacker, weapon, spdamage, ...)
                end

                -- 2. 提供与原版皇冠相同的 "forcefield" 装备标签判定
                local old_EquipHasTag = inst.components.inventory.EquipHasTag
                inst.components.inventory.EquipHasTag = function(self, tag, ...)
                    if inst._nikki_ff_active and tag == "forcefield" then
                        return true
                    end
                    return old_EquipHasTag(self, tag, ...)
                end
            end

            -- 3. 生成原版力场特效（自带暖黄光照）
            if inst._nikki_ff_fx and inst._nikki_ff_fx:IsValid() then
                inst._nikki_ff_fx:kill_fx()
            end
            local fx = SpawnPrefab("forcefieldfx")
            if fx then
                fx.entity:SetParent(inst.entity)
                fx.Transform:SetPosition(0, 0.2, 0)
                inst._nikki_ff_fx = fx
            end
        end,
        on_remove = function(inst)
            inst._nikki_ff_active = false

            if inst._nikki_ff_fx then
                if inst._nikki_ff_fx:IsValid() then
                    inst._nikki_ff_fx:kill_fx()
                end
                inst._nikki_ff_fx = nil
            end
        end,
    },
}
return effects
