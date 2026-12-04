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
--- @param anchor string "point" | "self" | "dir"
--- @param radius number 圆形搜索半径（已由外部完成缺省回退处理）
--- @param selector table|nil 标签筛选器表 { must_have, must_have_one_of, cant_have, filter_fn }
--- @return function|nil search_fn (inst, pos) -> targets
local function CreateAOESearchFn(anchor, radius, selector)
    -- 1. 无 selector 或为 dir 模式时，不生成搜索函数
    if selector == nil or anchor == "dir" then
        return nil
    end
    -- 2. 闭包外预解析好 Tag 数组与二次过滤回调
    local must_have        = selector.must_have
    local must_have_one_of = selector.must_have_one_of
    local cant_have        = selector.cant_have
    local filter_fn        = selector.filter_fn
    -- 3. 根据 anchor 生成对应的搜索闭包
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
-- preset == "self"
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

-- 3. 朝向锁定 (dir) 占位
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
-- 预编译添加信息
-- reticule 的全局基础默认值（参考 aoetargeting 与 reticule 源码）
local DEFAULT_RETICULE = {
    reticuleprefab = "reticule",
    validcolour = { 1, .75, 0, 1 },
    invalidcolour = { .5, 0, 0, 1 },
    ease = true,
    smoothing = 6.66,
    mouseenabled = true,
}
-- 编译生命周期钩子
function SkillResolver:OnDefAdded(id, def)
    def.is_sub = def.is_sub or false
    def.targeting = def.targeting or {}
    def.excutor = {} -- 执行时的相关函数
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
        -- 补全瞄准器配置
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
            -- reticule.shape_param = 2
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
            -- 动画图标对齐图片图标的表现
            def.wheel.postinit = function(w)
                -- 常态压暗，对齐 ImageButton 的 (0.8, 0.8, 0.8, 1)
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

-- ============================================================
-- 属性查询
-- ============================================================
function SkillResolver:GetPriority(skill_id)
    local def = self:GetDef(skill_id)
    return def and def.priority or 0
end

--- 获取射程范围
function SkillResolver:GetRange(skill_id)
    local def = self:GetDef(skill_id)
    return def and def.range or nil
end

--- 获取基础冷却时间
function SkillResolver:GetCooldown(skill_id)
    local def = self:GetDef(skill_id)
    return def and def.cd or 0
end

--- 获取动作定义
function SkillResolver:GetActionDef(skill_id)
    local def = self:GetDef(skill_id)
    return def and def.action or nil
end

--- 获取瞄准配置定义
function SkillResolver:GetTargetingDef(skill_id)
    local def = self:GetDef(skill_id)
    return def and def.targeting or nil
end

--- 查询指定技能是否已编译轮盘配置
function SkillResolver:IsSpellItem(skill_id)
    local def = self:GetDef(skill_id)
    return def and def.is_aoe == true or false
end

-- ============================================================
-- 3. 施法装配
-- ============================================================
--- 构建供 Spell 使用的数据条目
--- @param skill_id string 技能 ID
--- @return table item 供 spellbook组件 使用的条目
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

--- 批量过滤、排序并构建供 spellbook 组件使用的 Items 数组及对应 Index Map
---@param skill_ids string[] 当前所有活跃技能 ID 列表
---@return table[] items 用于 spellbook 组件 SetItems 的数组
---@return table<string, number> index_map 技能 ID 映射到 Spellbook 序号的字典
function SkillResolver:BuildSpellItemsByIds(skill_ids)
    if not skill_ids or #skill_ids == 0 then
        return {}, {}
    end
    -- 1. 过滤出合法 Spell 技能
    local valid_ids = {}
    for _, skill_id in ipairs(skill_ids) do
        if self:IsSpellItem(skill_id) then
            table.insert(valid_ids, skill_id)
        end
    end
    -- 2. 排序
    table.sort(valid_ids, function(a, b)
        local pa = self:GetPriority(a)
        local pb = self:GetPriority(b)
        if pa == pb then
            return a < b
        end
        return pa > pb
    end)
    -- 3. 构建 Items 与 Index 映射表
    local items = {}
    local index_map = {}
    for order, skill_id in ipairs(valid_ids) do
        local item = self:_BuildSpellItem(skill_id)
        if item then
            table.insert(items, item)
            index_map[skill_id] = #items -- 以实际插入的有效 item 下标为准
        end
    end
    return items, index_map
end

-- 构建轮盘Item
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

--- 自动推断技能类型徽章（支持 def.wiki.badges 手动覆盖）
local function InferSkillBadges(def)
    if type(def.wiki) == "table" and type(def.wiki.badges) == "table" then
        return def.wiki.badges
    end

    local badges = {}
    -- 1. 交互模式主标签
    if def.is_toggle then
        table.insert(badges, "toggle")
    elseif def.fn ~= nil and not def.is_sub then
        table.insert(badges, "active")
    elseif not def.is_sub then
        table.insert(badges, "passive")
    end

    -- 2. 形态补充标签
    if def.is_sub then
        table.insert(badges, "sub")
    end
    if def.is_aoe or (def.params and def.params.aoe_range) then
        table.insert(badges, "aoe")
    end

    return badges
end

function SkillResolver:BuildWikiItemsByIds(ids)
    local items = {}
    for _, id in ipairs(ids) do
        local def = self:GetDefCopy(id)
        if def and not (type(def.wiki) == "table" and def.wiki.hidden) then
            local item = {
                id = id,
                badges = InferSkillBadges(def),
                is_passive = def.fn == nil and true or false,
                is_toggle = def.is_toggle or false,
                toggle_effect_id = def.toggle_effect_id,
                is_wheel = def.is_wheel or false,
                is_sub = def.is_sub or false,
                parent_skill = def.parent_skill,
                client_only = def.client_only or false,
                -- 挂载与数值
                sub_skills = def._sub_skills,
                effects = def.effects,
                params = def.params,
                tags = def.tags,
                -- 执行
                range = def.range,
                cost = def.cost,
                cd = def.cd,
                required_tags = def.required_tags,
            }
            if def.aoe then
                item.aoe = {
                    anchor = def.aoe.anchor,
                    radius = def.aoe.radius,
                }
            end
            table.insert(items, item)
        end
    end
    table.sort(items, function(a, b)
        local pa = a.priority or 0
        local pb = b.priority or 0
        if pa == pb then
            return a.id < b.id
        end
        return pa > pb
    end)
    return items
end

return SkillResolver
