-- scripts/resolvers/effect_resolver.lua
local BaseResolver = require("resolvers/base_resolver")
local log = require("utils/log")

local EffectResolver = Class(BaseResolver, function(self, defs)
    self._resolver_type = "effect"
    BaseResolver._ctor(self, defs)
end)

local function GenerateAuraEffectId(effect_id)
    return "_effect_aura_" .. effect_id
end

local function CompileModCurve(spec, max_layers)
    if type(spec) == "number" then
        spec = { base = spec, step = spec }
    elseif type(spec) ~= "table" then
        return nil
    end

    max_layers = math.max(1, max_layers or 1)

    -- 新增：支持逐层自定义数组写法，如 { 0.5, 0.7, 0.85, 0.9 }
    if spec[1] ~= nil then
        local table_by_layer = {}
        local last_val = spec[1]
        for layer = 1, max_layers do
            if spec[layer] ~= nil then
                last_val = spec[layer]
            end
            table_by_layer[layer] = last_val
        end
        return table_by_layer
    end

    local base = spec.base or 0
    local max_val = spec.max
    local step = spec.step

    if step == nil then
        if max_val ~= nil and max_layers > 1 then
            step = (max_val - base) / (max_layers - 1)
        else
            step = 0
        end
    end

    local table_by_layer = {}
    for layer = 1, max_layers do
        local val = base + step * (layer - 1)
        if max_val ~= nil then
            if max_val >= base then
                val = math.min(val, max_val)
            else
                val = math.max(val, max_val)
            end
        end
        table_by_layer[layer] = val
    end
    return table_by_layer
end

-- ============================================================
-- 编译
-- ============================================================
function EffectResolver:OnDefAdded(id, def)
    def.is_aura = def.aura ~= nil
    if def.aura then
        local raw_effect = def.aura.effect
        local aura_effect_id = nil
        if type(raw_effect) == "string" then
            -- 语法糖：字符串直接视为已有的 effect_id，不生成也不注册
            aura_effect_id = raw_effect
        elseif raw_effect ~= nil then
            -- 表格或其他定义：生成新子 ID 并注册
            aura_effect_id = GenerateAuraEffectId(id)
            self:AddDefs({ [aura_effect_id] = raw_effect })
        end
        local aura_cfg = {}
        for k, v in pairs(def.aura) do
            if k ~= "effect" then
                aura_cfg[k] = v
            end
        end
        local old_on_apply = def.on_apply
        def.on_apply = function(inst, context)
            local aura_inst = SpawnPrefab("nikki_aura")
            if aura_inst then
                aura_inst:Attach(inst)
                if aura_cfg.radius and aura_inst.SetRadius then
                    aura_inst:SetRadius(aura_cfg.radius)
                end
                if type(aura_cfg.postinit) == "function" then
                    aura_cfg.postinit(aura_inst)
                end
                if aura_inst.components.nikki_aura then
                    aura_inst.components.nikki_aura:Setup({
                        owner = inst,
                        radius = aura_cfg.radius,
                        pulse_interval = aura_cfg.pulse_interval,
                        exclude_owner = aura_cfg.exclude_owner,
                        selector = aura_cfg.selector,
                        effect_id = aura_effect_id,
                        params = aura_cfg.params,
                        on_enter = aura_cfg.on_enter,
                        on_pulse = aura_cfg.on_pulse,
                        on_exit = aura_cfg.on_exit,
                    })
                end
                -- 将光环实体句柄存入外层 Effect 的生命周期上下文
                context.aura_inst = aura_inst
            end
            if old_on_apply then
                old_on_apply(inst, context)
            end
        end

        local old_on_remove = def.on_remove
        def.on_remove = function(inst, context)
            if context.aura_inst and context.aura_inst:IsValid() then
                context.aura_inst:Remove()
            end
            context.aura_inst = nil
            if old_on_remove then
                old_on_remove(inst, context)
            end
        end
        def.aura = nil
    end

    if type(def.cancel_events) == "table" and next(def.cancel_events) ~= nil then
        local cancel_events = def.cancel_events
        local old_on_apply = def.on_apply
        def.on_apply = function(inst, context)
            if old_on_apply then
                old_on_apply(inst, context)
            end

            if not context._cancel_listeners then
                context._cancel_listeners = {}
                for event_name, cond in pairs(cancel_events) do
                    local listener = function(src, data)
                        local should_cancel = (cond == true)
                            or (type(cond) == "function" and cond(inst, data, context) == true)
                        if should_cancel and inst.components.nikki_effect then
                            inst.components.nikki_effect:Remove(id, true)
                        end
                    end
                    inst:ListenForEvent(event_name, listener)
                    context._cancel_listeners[event_name] = listener
                end
            end
        end

        local old_on_remove = def.on_remove
        def.on_remove = function(inst, context)
            if context._cancel_listeners then
                for event_name, listener in pairs(context._cancel_listeners) do
                    inst:RemoveEventCallback(event_name, listener)
                end
                context._cancel_listeners = nil
            end

            if old_on_remove then
                old_on_remove(inst, context)
            end
        end
        def.cancel_events = nil
    end

    if def.mods then
        local max_layers = def.stack and def.stack.max or 1
        def._compiled_mods = {}
        for mod_type, spec in pairs(def.mods) do
            local compiled = CompileModCurve(spec, max_layers)
            if compiled then
                def._compiled_mods[mod_type] = compiled
            else
                log.warn("[EffectResolver] Invalid mod spec for '%s' in effect '%s'", tostring(mod_type), tostring(id))
            end
        end
    end
end

-- ============================================================
-- 查询接口
-- ============================================================

function EffectResolver:GetEffectConfig(id)
    local def = self:GetDef(id)
    if not def then
        return nil, 1, "ignore", false
    end
    local max = def.stack and def.stack.max or 1
    local mode = def.stack and def.stack.mode or "ignore"
    return def.duration, max, mode, def.bind_to_state
end

function EffectResolver:HasFn(id)
    local def = self:GetDef(id)
    return def and type(def.fn) == "function"
end

function EffectResolver:BuildWikiItemsByIds(ids)
    local items = {}
    for _, id in ipairs(ids) do
        local def = self:GetDef(id)
        if def and not (type(def.wiki) == "table" and def.wiki.hidden) then
            table.insert(items, {
                id = id,
                duration = def.duration,
                stack = def.stack,
                mods = def.mods,
                tags = def.tags,
                drain = def.drain,
                regen = def.regen,
                cost = def.cost,
                params = def.params, -- 新增：供 {param} 与 {effect:id.xxx} 插值读取
                is_aura = def.is_aura or false,
            })
        end
    end
    return items
end

return EffectResolver
