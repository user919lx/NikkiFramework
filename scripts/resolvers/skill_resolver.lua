-- scripts/resolvers/skill_resolver.lua
local BaseResolver = require("resolvers/base_resolver")
local log = require("utils/log")

local SkillResolver = Class(BaseResolver, function(self, defs)
    self._resolver_type = "skill"
    self.compiled_wheels = {}
    BaseResolver._ctor(self, defs)
end)

local function FilterTargets(ents, filter_fn, inst, origin)
    if not filter_fn or #ents == 0 then
        return ents
    end
    local filtered = {}
    for _, target in ipairs(ents) do
        if filter_fn(target, inst, origin) then
            table.insert(filtered, target)
        end
    end
    return filtered
end

--- AOE 搜索函数工厂
local function CreateAOESearchFn(anchor, radius, selector)
    if selector == nil or anchor == "dir" then
        return nil
    end
    local must_have        = selector.must_have
    local must_have_one_of = selector.must_have_one_of
    local cant_have        = selector.cant_have
    local filter_fn        = selector.filter_fn
    if anchor == "point" then
        local search_radius = radius or 1
        return function(inst, pos)
            if not pos then
                return {}
            end
            local ents = TheSim:FindEntities(pos.x, 0, pos.z, search_radius, must_have, cant_have, must_have_one_of)
            return FilterTargets(ents, filter_fn, inst, pos)
        end
    elseif anchor == "self" then
        local search_radius = radius or 1
        return function(inst, pos)
            if not inst or not inst:IsValid() then
                return {}
            end
            local x, y, z = inst.Transform:GetWorldPosition()
            local ents = TheSim:FindEntities(x, 0, z, search_radius, must_have, cant_have, must_have_one_of)
            if not filter_fn then
                return ents
            end
            return FilterTargets(ents, filter_fn, inst, Vector3(x, 0, z))
        end
    end
    return nil
end

-- ==========================================================================
-- 占位回调函数（遵循 reticule.lua 的回调签名）
-- ==========================================================================
local function SelfMouseTargetFn(inst, mousepos)
    if mousepos == nil then
        return nil
    end
    local owner = ThePlayer
    if owner then
        local pos = Vector3(owner.Transform:GetWorldPosition())
        return pos
    end
end

local function SelfUpdatePositionFn(inst, pos, reticule, ease, smoothing, dt)
    local owner = ThePlayer
    if owner then
        reticule.Transform:SetPosition(Vector3(owner.Transform:GetWorldPosition()):Get())
        reticule.Transform:SetRotation(0)
    end
end

local function LineMouseTargetFn(inst, mousepos)
    if mousepos ~= nil then
        local x, y, z = inst.Transform:GetWorldPosition()
        local dx = mousepos.x - x
        local dz = mousepos.z - z
        local l = dx * dx + dz * dz
        if l <= 0 then
            return inst.components.reticule.targetpos
        end
        l = 6.5 / math.sqrt(l)
        return Vector3(x + dx * l, 0, z + dz * l)
    end
end

local function LineUpdatePositionFn(inst, pos, reticule, ease, smoothing, dt)
    reticule.Transform:SetPosition(ThePlayer.Transform:GetWorldPosition())
    local rot1 = reticule:GetAngleToPoint(inst.components.reticule.targetpos)
    if ease and dt then
        local rot = reticule.Transform:GetRotation()
        local drot = ReduceAngle(rot1 - rot)
        rot1 = Lerp(rot, rot + drot, dt * smoothing)
    end
    reticule.Transform:SetRotation(rot1)
end

-- ==========================================================================
-- 预编译
-- ==========================================================================
local DEFAULT_RETICULE = {
    reticuleprefab = "reticule",
    validcolour = { 1, .75, 0, 1 },
    invalidcolour = { .5, 0, 0, 1 },
    ease = true,
    smoothing = 6.66,
    mouseenabled = true,
}

function SkillResolver:OnDefAdded(id, def)
    def.is_sub = def.is_sub or false
    def.targeting = def.targeting or {}
    def.excutor = {}
    def.priority = def.priority or 0
    def.range = def.range or 0
    local aoe_def = def.aoe
    local is_aoe = aoe_def ~= nil
    def.is_aoe = is_aoe

    -- 瞄准器相关配置流程
    local reticule = {}
    for k, v in pairs(DEFAULT_RETICULE) do
        reticule[k] = v
    end
    if is_aoe then
        local anchor = aoe_def.anchor or "point"
        local radius = aoe_def.radius or (anchor ~= "point" and def.range) or 1
        if aoe_def.selector then
            local search_fn = CreateAOESearchFn(anchor, radius, aoe_def.selector)
            def.excutor.search_fn = search_fn
            reticule.search_fn = search_fn
        end
        reticule.radius = radius
        reticule.reticuleprefab = "nikki_reticule"
        reticule.pingprefab = "nikki_reticule_ping"
        if anchor == "point" then
            reticule.shape = "CIRCLE"
        elseif anchor == "self" then
            reticule.shape = "CIRCLE"
            reticule.mousetargetfn = SelfMouseTargetFn
            reticule.updatepositionfn = SelfUpdatePositionFn
        elseif anchor == "dir" then
            reticule.shape = "LINE"
            reticule.mousetargetfn = LineMouseTargetFn
            reticule.updatepositionfn = LineUpdatePositionFn
        end
    end
    local user_reticule = def.targeting.reticule
    if user_reticule then
        for k, v in pairs(user_reticule) do
            reticule[k] = v
        end
    end
    def.targeting.reticule = reticule

    -- 轮盘相关配置
    def.is_wheel = false
    if def.wheel then
        def.is_wheel = true
        def.wheel.widget_scale = def.wheel.widget_scale or 0.6
        local user_checkenabled = def.wheel.checkenabled
        if def.wheel.image then
            for k, v in pairs(def.wheel.image) do
                def.wheel[k] = v
            end
            def.wheel.image = nil
            def.wheel.checkcooldown = nil
            def.wheel.checkenabled = function(owner)
                local skill_replica = owner and (owner.replica.nikki_skill or owner.components.nikki_skill)
                if skill_replica and skill_replica:IsOnCooldown(id) then
                    return false
                end
                return user_checkenabled == nil or user_checkenabled(owner)
            end
        elseif def.wheel.anim then
            for k, v in pairs(def.wheel.anim) do
                def.wheel[k] = v
            end
            def.wheel.anim = nil
            def.wheel.checkcooldown = function(owner)
                local skill_replica = owner and (owner.replica.nikki_skill or owner.components.nikki_skill)
                if skill_replica then
                    return skill_replica:GetCooldownPercent(id)
                end
                return nil
            end
            def.wheel.checkenabled = function(owner)
                if user_checkenabled then
                    return user_checkenabled(owner)
                end
                return true
            end
            def.wheel.postinit = function(w)
                w.animstate:SetMultColour(0.8, 0.8, 0.8, 1)
                local old_ongainfocus = w.ongainfocus
                w.ongainfocus = function(...)
                    if old_ongainfocus ~= nil then
                        old_ongainfocus(...)
                    end
                    if w:IsEnabled() and not (w:IsSelected() or w:IsDisabledState()) then
                        w.animstate:SetMultColour(1, 1, 1, 1)
                    end
                end
                local old_onlosefocus = w.onlosefocus
                w.onlosefocus = function(...)
                    if old_onlosefocus ~= nil then
                        old_onlosefocus(...)
                    end
                    w.animstate:SetMultColour(0.8, 0.8, 0.8, 1)
                end
            end
        end
    end
end

--- 根据技能正交属性推导展示徽章（供游戏内内置百科与 Vue 前端共用，支持 def.wiki.badges 追加业务自定义徽章）
local function ResolveSkillBadges(def, is_passive, effective_is_aoe)
    local wiki_cfg = type(def.wiki) == "table" and def.wiki or {}
    local badges = {}
    local seen = {}

    local function push_badge(b)
        if type(b) == "string" and b ~= "" and not seen[b] then
            seen[b] = true
            table.insert(badges, b)
        end
    end

    -- 1. 核心机制类型（互斥优先级：切换 > 被动 > 主动）
    if def.is_toggle then
        push_badge("toggle")
    elseif is_passive and not def.is_sub then
        push_badge("passive")
    elseif not def.is_sub then
        push_badge("active")
    end

    -- 2. 附加形态标签（严格依据框架声明字段）
    if def.is_sub then
        push_badge("sub")
    end
    if effective_is_aoe then
        push_badge("aoe")
    end

    -- 3. 追加业务侧自定义徽章（自动去重）
    if type(wiki_cfg.badges) == "table" then
        for _, b in ipairs(wiki_cfg.badges) do
            push_badge(b)
        end
    end

    return badges
end

--- 根据技能正交属性推导展示徽章（供游戏内内置百科与 Vue 前端共用，支持 def.wiki.badges 追加业务自定义徽章）
local function ResolveSkillBadges(def, is_passive, effective_is_aoe)
    local is_sub = rawget(def, "is_sub") or false
    -- 子技能仅读取自身显式声明的展示与身份字段，不穿透元表继承父级字段
    local read_own = is_sub and function(k) return rawget(def, k) end or function(k) return def[k] end

    local raw_wiki = read_own("wiki")
    local wiki_cfg = type(raw_wiki) == "table" and raw_wiki or {}
    local is_toggle = read_own("is_toggle") or false

    local badges = {}
    local seen = {}

    local function push_badge(b)
        if type(b) == "string" and b ~= "" and not seen[b] then
            seen[b] = true
            table.insert(badges, b)
        end
    end

    -- 1. 核心机制类型（互斥优先级：切换 > 被动 > 主动）
    if is_toggle then
        push_badge("toggle")
    elseif is_passive and not is_sub then
        push_badge("passive")
    elseif not is_sub then
        push_badge("active")
    end

    -- 2. 附加形态标签（严格依据框架声明字段）
    if is_sub then
        push_badge("sub")
    end
    if effective_is_aoe then
        push_badge("aoe")
    end

    -- 3. 追加业务侧自定义徽章（自动去重）
    if type(wiki_cfg.badges) == "table" then
        for _, b in ipairs(wiki_cfg.badges) do
            push_badge(b)
        end
    end

    return badges
end

function SkillResolver:CompileWikiItem(id, def)
    local is_sub = rawget(def, "is_sub") or false
    -- 子技能隔离父级身份与展示字段（rawget），执行与数值参数（params/cost/cd/range）保留元表继承
    local read_own = is_sub and function(k) return rawget(def, k) end or function(k) return def[k] end

    local raw_wiki = read_own("wiki")
    local wiki_cfg = type(raw_wiki) == "table" and raw_wiki or {}

    local raw_passive = read_own("is_passive")
    local is_passive = raw_passive ~= nil and raw_passive or (rawget(def, "fn") == nil)
    local effective_is_aoe = (def.is_aoe or false) and (wiki_cfg.aoe ~= false)

    local item = {
        id = id,
        -- 正交原子属性（供逻辑判断与高阶筛选）
        is_passive = is_passive,
        is_toggle = read_own("is_toggle") or false,
        toggle_effect_id = read_own("toggle_effect_id"),
        is_aoe = effective_is_aoe,
        is_wheel = read_own("is_wheel") or false,
        is_sub = is_sub,
        parent_skill = rawget(def, "parent_skill"),
        client_only = def.client_only or false,
        -- 派生展示编排（供游戏内百科与 Vue 卡片直接渲染）
        badges = ResolveSkillBadges(def, is_passive, effective_is_aoe),
        -- 挂载与数值
        sub_skills = rawget(def, "_sub_skills"),
        effects = read_own("effects"),
        params = def.params,
        tags = read_own("tags"),
        -- 执行
        range = def.range,
        cost = def.cost,
        cd = def.cd,
        required_tags = def.required_tags,
    }
    if def.aoe and wiki_cfg.aoe ~= false then
        local anchor = def.aoe.anchor or "point"
        local radius = def.aoe.radius or (anchor ~= "point" and def.range) or 1
        local reticule_shape = def.targeting and def.targeting.reticule and def.targeting.reticule.shape
        local shape = reticule_shape and string.lower(reticule_shape)
            or (anchor == "dir" and "line" or "circle")
        item.aoe = {
            anchor = anchor, -- 必有值："point" | "self" | "dir"
            shape  = shape,  -- 必有值："circle" | "line"（或自定义）
            radius = radius, -- 必有值：已完成 def.range 回退的有效半径
        }
    end
    return item
end

function SkillResolver:_SortWikiItems(items)
    table.sort(items, function(a, b)
        local pa = self:GetPriority(a.id)
        local pb = self:GetPriority(b.id)
        if pa == pb then
            return a.id < b.id
        end
        return pa > pb
    end)
    return items
end

function SkillResolver:GetAllWikiItems()
    local items = BaseResolver.GetAllWikiItems(self)
    return self:_SortWikiItems(items)
end

function SkillResolver:BuildWikiItemsByIds(ids)
    local items = BaseResolver.BuildWikiItemsByIds(self, ids)
    return self:_SortWikiItems(items)
end

function SkillResolver:ShouldSkipWiki(id, def)
    if BaseResolver.ShouldSkipWiki(self, id, def) then
        return true
    end
    if type(def) == "table" and def.parent_skill and self.wiki_skip[def.parent_skill] then
        return true
    end
    return false
end

-- ============================================================
-- 属性查询
-- ============================================================
function SkillResolver:GetPriority(skill_id)
    local def = self:GetDef(skill_id)
    return def and def.priority or 0
end

function SkillResolver:GetRange(skill_id)
    local def = self:GetDef(skill_id)
    return def and def.range or nil
end

function SkillResolver:GetCooldown(skill_id)
    local def = self:GetDef(skill_id)
    return def and def.cd or 0
end

function SkillResolver:GetActionDef(skill_id)
    local def = self:GetDef(skill_id)
    return def and def.action or nil
end

function SkillResolver:GetTargetingDef(skill_id)
    local def = self:GetDef(skill_id)
    return def and def.targeting or nil
end

function SkillResolver:IsSpellItem(skill_id)
    local def = self:GetDef(skill_id)
    return def and def.is_aoe == true or false
end

-- ============================================================
-- 施法装配
-- ============================================================
function SkillResolver:_BuildSpellItem(skill_id)
    local def = self:GetDef(skill_id)
    local item = {
        skill_id = skill_id,
        priority = def.priority or 0
    }
    if def then
        local name = self:GetDisplayName(skill_id)
        local targeting_def = def.targeting or {}
        local exutor = def.excutor or {}
        local action_def = def.action or {}
        item.onselect = function(spell_caster)
            if not spell_caster.components.spellbook or not spell_caster.components.aoetargeting then
                log.error("[SkillResolver] Spell caster entity does not have required components for skill '%s'",
                    tostring(skill_id))
                return
            end
            spell_caster.components.spellbook:SetSpellName(name)
            if def.is_aoe then
                spell_caster._nikki_aoe_state = action_def.state
                spell_caster.components.aoetargeting:SetAllowWater(targeting_def.allow_water or false)
                spell_caster.components.aoetargeting:SetDeployRadius(targeting_def.deploy_radius)
                spell_caster.components.aoetargeting:SetShouldRepeatCastFn(targeting_def.should_repeat_cast_fn)
                spell_caster.components.aoetargeting:SetReticule(targeting_def.reticule)
                if TheWorld.ismastersim then
                    spell_caster.components.aoetargeting:SetTargetFX(targeting_def.target_fx)
                    spell_caster.components.spellbook:SetSpellFn(nil)
                    spell_caster.components.aoespell:SetSpellFn(function(caster, doer, pt)
                        local params = {
                            pos = pt
                        }
                        if exutor.search_fn then
                            local targets = exutor.search_fn(doer, pt)
                            params.targets = targets
                        end
                        local caster_comp = doer.components.nikki_skill_caster
                        if caster_comp then
                            local ok, reason, _, handled = caster_comp:Execute(skill_id, params)
                            if not ok then
                                if handled then
                                    return true
                                end
                                return false, reason
                            end
                            return true
                        end
                        caster._nikki_aoe_state = nil
                        return false, "NO_CASTER_COMP"
                    end)
                end
            end
        end
    end
    return item
end

function SkillResolver:BuildSpellItemsByIds(skill_ids)
    if not skill_ids or #skill_ids == 0 then
        return {}, {}
    end
    local valid_ids = {}
    for _, skill_id in ipairs(skill_ids) do
        if self:IsSpellItem(skill_id) then
            table.insert(valid_ids, skill_id)
        end
    end
    table.sort(valid_ids, function(a, b)
        local pa = self:GetPriority(a)
        local pb = self:GetPriority(b)
        if pa == pb then
            return a < b
        end
        return pa > pb
    end)
    local items = {}
    local index_map = {}
    for _, skill_id in ipairs(valid_ids) do
        local item = self:_BuildSpellItem(skill_id)
        if item then
            table.insert(items, item)
            index_map[skill_id] = #items
        end
    end
    return items, index_map
end

function SkillResolver:BuildWheelItemsByIds(skill_ids)
    local NikkiManager = require("nikki_manager")
    local mgr = NikkiManager.GetInstance()

    local items = {}
    for _, skill_id in ipairs(skill_ids) do
        local def = self:GetDef(skill_id)
        if def and def.wheel then
            local item = {
                skill_id = skill_id,
            }
            for k, v in pairs(def.wheel) do
                item[k] = v
            end
            item.priority = def.priority or 0
            item.required_tags = def.required_tags or {}
            item.execute = function(cmp_caster)
                if cmp_caster then
                    return cmp_caster:TryExecute(skill_id)
                end
            end
            if not item.label then
                local base_name = self:GetDisplayName(skill_id)
                local parts     = {}

                if def.cost and def.cost.amount and def.cost.amount > 0 then
                    local res_key  = def.cost.res or ""
                    local res_name = mgr:GetEntityName("RESOURCES", res_key, res_key)
                    local cost_fmt = mgr:GetStringByPath("UI.WHEEL.COST", "{amount} {res}")
                    table.insert(parts, mgr:FormatText(cost_fmt, {
                        amount = def.cost.amount,
                        res    = res_name,
                    }))
                end

                if def.cd and def.cd > 0 then
                    local cd_fmt = mgr:GetStringByPath("UI.WHEEL.CD", "{cd}s CD")
                    table.insert(parts, mgr:FormatText(cd_fmt, {
                        cd = def.cd,
                    }))
                end

                if #parts > 0 then
                    local label_fmt = mgr:GetStringByPath("UI.WHEEL.LABEL", "{name}\n({info})")
                    local sep       = mgr:GetStringByPath("UI.WHEEL.SEP", " · ")
                    item.label      = mgr:FormatText(label_fmt, {
                        name = base_name,
                        info = table.concat(parts, sep),
                    })
                else
                    item.label = base_name
                end
            end
            table.insert(items, item)
        end
    end
    table.sort(items, function(a, b)
        local pa = a.priority or 0
        local pb = b.priority or 0
        if pa == pb then
            return a.skill_id < b.skill_id
        end
        return pa > pb
    end)
    return items
end

return SkillResolver
