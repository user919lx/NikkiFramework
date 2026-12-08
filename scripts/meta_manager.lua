-- scripts/meta_manager.lua
local log = require("utils/log")
local json = require("json")
local NikkiUtil = require("utils/nikki_util")
local GenerateToggleEffectId = NikkiUtil.GenerateToggleEffectId

-- ============================================================
-- 本地化与通用辅助函数
-- ============================================================
local function IsEntryLeaf(v)
    return type(v) ~= "table" or v.name ~= nil
end

local function DeepCloneMerge(base, override)
    local result = {}
    if type(base) == "table" then
        for k, v in pairs(base) do
            result[k] = type(v) == "table" and DeepCloneMerge(v, nil) or v
        end
    end
    if type(override) == "table" then
        for k, v in pairs(override) do
            if type(v) == "table" and type(result[k]) == "table"
                and not IsEntryLeaf(v) and not IsEntryLeaf(result[k]) then
                -- 仅当双方都是“纯目录表”时继续递归合并
                result[k] = DeepCloneMerge(result[k], v)
            elseif type(v) == "table" then
                -- 词条叶子（如 { name, desc }）整块深拷贝替换，不残留旧字段
                result[k] = DeepCloneMerge(v, nil)
            else
                -- 字符串等标量词条直接覆盖
                result[k] = v
            end
        end
    end
    return result
end

local function DetectLanguage(explicit_lang)
    if type(explicit_lang) == "string" and explicit_lang ~= "" then
        return explicit_lang
    end
    if LOC and type(LOC.GetLocaleCode) == "function" then
        local code = LOC.GetLocaleCode()
        if code == "zhr" or code == "zh" then
            return "zh"
        elseif code == "zht" then
            return "zht"
        elseif type(code) == "string" and code ~= "" then
            return code
        end
    end
    return "en"
end

local function LoadFrameworkFallbackStrings(lang)
    if type(lang) ~= "string" or lang == "" then
        return {}
    end
    local ok, data = pcall(require, "nikki_strings/" .. lang)
    if ok and type(data) == "table" then
        return data
    end
    return {}
end

local function ResolveStringSource(source)
    if type(source) == "string" then
        local ok, data = pcall(require, source)
        if ok and type(data) == "table" then
            return data
        else
            log.warn("[MetaManager] Failed to require string file '%s': %s", source, tostring(data))
            return {}
        end
    elseif type(source) == "table" then
        return source
    end
    return {}
end

local function BuildIdIndex(list)
    local index = {}
    if type(list) ~= "table" then return index end
    for _, item in ipairs(list) do
        if type(item) == "table" and item.id ~= nil then
            index[item.id] = item
        end
    end
    return index
end

--- 将 strings.ITEMS 全量同步至饥荒原版全局 STRINGS（服务于游戏内显示）
local function InjectItemsToGlobalStrings(items_tbl)
    if type(items_tbl) ~= "table" or not _G.STRINGS then return end

    _G.STRINGS.NAMES = _G.STRINGS.NAMES or {}
    _G.STRINGS.RECIPE_DESC = _G.STRINGS.RECIPE_DESC or {}
    _G.STRINGS.CHARACTERS = _G.STRINGS.CHARACTERS or {}

    -- 排除官方角色属性消耗键（如 decrease_health），保留原版全局 STRINGS 显示
    local skip_keys = {}
    if type(CHARACTER_INGREDIENT) == "table" then
        for _, v in pairs(CHARACTER_INGREDIENT) do
            skip_keys[v] = true
        end
    end
    for prefab_key, entry in pairs(items_tbl) do
        if not skip_keys[prefab_key] then
            local upper_key = string.upper(prefab_key)
            if type(entry) == "string" then
                _G.STRINGS.NAMES[upper_key] = entry
            elseif type(entry) == "table" then
                if entry.name then
                    _G.STRINGS.NAMES[upper_key] = entry.name
                end
                if entry.recipe_desc then
                    _G.STRINGS.RECIPE_DESC[upper_key] = entry.recipe_desc
                end
                local quotes = entry.quotes or entry.descriptions
                if type(quotes) == "table" then
                    for char_key, line in pairs(quotes) do
                        if type(line) == "string" and line ~= "" then
                            local upper_char = string.upper(char_key)
                            _G.STRINGS.CHARACTERS[upper_char] = _G.STRINGS.CHARACTERS[upper_char] or {}
                            _G.STRINGS.CHARACTERS[upper_char].DESCRIBE = _G.STRINGS.CHARACTERS[upper_char].DESCRIBE or {}
                            _G.STRINGS.CHARACTERS[upper_char].DESCRIBE[upper_key] = line
                        end
                    end
                end
            end
        end
    end
end

-- ============================================================
-- 物品、组件与获取途径提取（由 config.wiki 驱动）
-- ============================================================

local function ResolveTechLevelName(recipe_level)
    if type(recipe_level) ~= "table" then
        return "NONE"
    end

    local requires_tech = false
    for _, v in pairs(recipe_level) do
        if type(v) == "number" and v > 0 then
            requires_tech = true
            break
        end
    end
    if not requires_tech then
        return "NONE"
    end

    for tech_key, tech_table in pairs(TECH) do
        if recipe_level == tech_table then
            return tech_key
        end
    end

    for tech_key, tech_table in pairs(TECH) do
        if type(tech_table) == "table" and tech_key ~= "NONE" then
            local is_match = true
            for k, v in pairs(recipe_level) do
                if type(v) == "number" and v > 0 and (tech_table[k] or 0) ~= v then
                    is_match = false
                    break
                end
            end
            if is_match then
                for k, v in pairs(tech_table) do
                    if type(v) == "number" and v > 0 and (recipe_level[k] or 0) ~= v then
                        is_match = false
                        break
                    end
                end
            end
            if is_match then
                return tech_key
            end
        end
    end

    local custom_parts = {}
    for k, v in pairs(recipe_level) do
        if type(v) == "number" and v > 0 then
            table.insert(custom_parts, k .. ":" .. v)
        end
    end
    table.sort(custom_parts)
    return "CUSTOM(" .. table.concat(custom_parts, ",") .. ")"
end

local BUILTIN_SOURCE_EXTRACTORS = {
    -- 1. 提取制作栏配方 (type = "recipe")
    recipe = function(prefab)
        if not AllRecipes then return nil end
        local list = {}
        local seen = {}
        local function append_recipe(recipe)
            if not recipe or seen[recipe] then return end
            seen[recipe] = true

            local ingredients = {}
            for _, ing in ipairs(recipe.ingredients or {}) do
                ingredients[ing.type] = ing.amount
            end
            for _, ing in ipairs(recipe.character_ingredients or {}) do
                ingredients[ing.type] = ing.amount
            end

            local filters_data = {}
            if recipe.filters then
                for filter_name, is_active in pairs(recipe.filters) do
                    if is_active then
                        table.insert(filters_data, filter_name)
                    end
                end
                table.sort(filters_data)
            end

            table.insert(list, {
                type = "recipe",
                level = ResolveTechLevelName(recipe.level),
                numtogive = recipe.numtogive,
                ingredients = ingredients,
                filters = filters_data,
            })
        end

        if AllRecipes[prefab] then
            append_recipe(AllRecipes[prefab])
        end
        for _, recipe in pairs(AllRecipes) do
            if recipe.product == prefab then
                append_recipe(recipe)
            end
        end
        return list
    end,

    -- 2. 提取烹饪锅食谱 (type = "cook")
    cook = function(prefab)
        local ok_cook, cooking = pcall(require, "cooking")
        if not (ok_cook and type(cooking) == "table" and type(cooking.recipes) == "table") then
            return nil
        end

        local list = {}
        local cookers = {}
        for cooker, _ in pairs(cooking.recipes) do
            table.insert(cookers, cooker)
        end
        table.sort(cookers)

        for _, cooker in ipairs(cookers) do
            local cooker_recipes = cooking.recipes[cooker]
            if type(cooker_recipes) == "table" then
                for _, rec in pairs(cooker_recipes) do
                    if type(rec) == "table" and (rec.name == prefab or rec.product == prefab) then
                        table.insert(list, {
                            type = "cook",
                            cooker = cooker,
                            cooktime = rec.cooktime,
                            priority = rec.priority,
                        })
                    end
                end
            end
        end
        return list
    end,
}

local function AppendAutoSourcesForPrefab(prefab, inst, source_extractors, sources)
    for _, fn in ipairs(source_extractors) do
        local extracted = fn(prefab, inst)
        if type(extracted) == "table" then
            for _, src in ipairs(extracted) do
                table.insert(sources, src)
            end
        end
    end
end

local function MatchPrefabRule(prefab, rule)
    if rule.prefab ~= nil and rule.prefab ~= prefab then
        return false
    end
    if type(rule.prefabs) == "table" then
        for _, id in ipairs(rule.prefabs) do
            if id == prefab then
                return true
            end
        end
        return false
    end
    return rule.prefab ~= nil
end

local function InferItemCategory(inst, prefab, category_rules)
    for _, rule in ipairs(category_rules) do
        local has_condition = false
        local matched = true

        if rule.prefab ~= nil or type(rule.prefabs) == "table" then
            has_condition = true
            if not MatchPrefabRule(prefab, rule) then
                matched = false
            end
        end

        if matched and rule.tag ~= nil then
            has_condition = true
            if not inst:HasTag(rule.tag) then
                matched = false
            end
        end

        if matched and rule.component ~= nil then
            has_condition = true
            if inst.components[rule.component] == nil then
                matched = false
            end
        end

        if matched and type(rule.fn) == "function" then
            has_condition = true
            if rule.fn(inst, prefab) ~= true then
                matched = false
            end
        end

        if has_condition and matched and rule.category then
            return rule.category
        end
    end
    return nil
end

local function ExtractSingleItemMeta(entry, default_order, merged_rules)
    local is_table = type(entry) == "table"
    local prefab = is_table and entry.id or entry
    local order = (is_table and entry.order) or default_order

    local item_data = {
        id = prefab,
        order = order,
        category = (is_table and entry.category) or "other",
    }

    local sources = {}
    local ok, inst = pcall(SpawnPrefab, prefab)
    if ok and inst then
        -- 1. 提取匹配白名单的 tags
        local tags = {}
        for _, tag in ipairs(merged_rules.tags) do
            if inst:HasTag(tag) then
                table.insert(tags, tag)
            end
        end
        if #tags > 0 then
            item_data.tags = tags
        end

        -- 2. 推断 category（若单条配置未强制指定）
        if not (is_table and entry.category) then
            item_data.category = InferItemCategory(inst, prefab, merged_rules.category_rules) or item_data.category
        end

        -- 3. 提取组件 stats
        local stats = {}
        for comp_name, extractors in pairs(merged_rules.components) do
            local cmp = inst.components[comp_name]
            if cmp then
                local data = {}
                local aborted = false
                for _, extractor in ipairs(extractors) do
                    if type(extractor) == "function" then
                        local extracted = extractor(cmp, inst, prefab, data)
                        if extracted == false then
                            aborted = true
                            break
                        elseif type(extracted) == "table" then
                            for k, v in pairs(extracted) do
                                data[k] = v
                            end
                        end
                    elseif type(extractor) == "table" then
                        for _, field in ipairs(extractor) do
                            if cmp[field] ~= nil then
                                data[field] = cmp[field]
                            end
                        end
                    end
                end
                if not aborted and next(data) ~= nil then
                    stats[comp_name] = data
                end
            end
        end

        if next(stats) ~= nil then
            item_data.stats = stats
        end

        -- 4. 自动采集配方/烹饪等 sources
        AppendAutoSourcesForPrefab(prefab, inst, merged_rules.sources, sources)

        -- 清理销毁回调防止副作用，随后同帧移除
        inst.OnRemoveEntity = nil
        if inst.event_listeners then
            inst.event_listeners["onremove"] = nil
        end
        inst:Remove()
    else
        log.warn("[MetaManager] Failed to spawn prefab '%s': %s", tostring(prefab), tostring(inst))
        AppendAutoSourcesForPrefab(prefab, nil, merged_rules.sources, sources)
    end

    -- 5. 追加配置补充的 sources
    if is_table and type(entry.sources) == "table" then
        for _, src in ipairs(entry.sources) do
            table.insert(sources, DeepCloneMerge(src, nil))
        end
    end
    if #sources > 0 then
        item_data.sources = sources
    end

    return item_data
end

-- ============================================================
-- MetaManager（静态元数据、本地化与导出中心）
-- ============================================================
local MetaManager = Class(function(self, manager)
    self._manager = manager

    -- 1. 本地化状态
    self.lang = "zh"
    self.strings = {}
    self._custom_string_sources = {}

    -- 2. 跳过配置、物品 list + rules、修饰器元数据 & 初始配置快照
    self._wiki_skip = {
        resources = {},
        modifiers = {},
    }
    self._item_config = {
        list = {},
        rules = {
            tags = {},
            category_rules = {},
            components = {},
            sources = {},
        },
    }
    self._modifier_meta = {}
    self._tag_meta = {}
    self._initial_configs = {}

    -- 3. 内存注册表（游戏内 UI / 悬浮窗 / 未来 DSL 解析器直接读取）
    self._cache = {}     -- category -> array（原始有序列表）
    self._index = {}     -- category -> { [id] = item }（O(1) 索引）
    self._providers = {} -- 业务侧自定义数据源：category -> { source = fn|table, master_only = bool }

    -- 4. 导出默认元信息
    self._export_meta = {
        version = "1.0.0",
        meta = "nikki_meta.json",
        locales = "nikki_locales.json",
    }
end)

function MetaManager:Init()
    self.lang = DetectLanguage(nil)
    self.strings = self:BuildLocaleBundle(self.lang)
end

-- ============================================================
-- 配置加载（由 NikkiManager:RegisterMod 调度，支持默认配置 + 业务配置增量合并）
-- ============================================================
function MetaManager:LoadConfig(config, mod_version)
    if type(config) ~= "table" then return end

    if type(mod_version) == "string" and mod_version ~= "" then
        self._export_meta.version = mod_version
    end

    local wiki_cfg = config.wiki
    if type(wiki_cfg) == "table" then
        if type(wiki_cfg.output) == "table" then
            if wiki_cfg.output.meta then self._export_meta.meta = wiki_cfg.output.meta end
            if wiki_cfg.output.locales then self._export_meta.locales = wiki_cfg.output.locales end
        end

        -- 解析框架托管 Entity 的 skip 名单（必须在 _LoadDefs 之前执行）
        local resolver_map = {
            skills = "skill",
            effects = "effect",
            states = "state",
        }
        for cat_key, resolver_name in pairs(resolver_map) do
            local skip_list = type(wiki_cfg[cat_key]) == "table" and wiki_cfg[cat_key].skip
            if type(skip_list) == "table" and next(skip_list) ~= nil then
                local resolver = self._manager:GetResolver(resolver_name)
                if resolver then
                    resolver:AddWikiSkip(skip_list)
                end
            end
        end

        for _, cat_key in ipairs({ "resources", "modifiers" }) do
            local skip_list = type(wiki_cfg[cat_key]) == "table" and wiki_cfg[cat_key].skip
            if type(skip_list) == "table" then
                for k, v in pairs(skip_list) do
                    if type(k) == "number" and type(v) == "string" then
                        self._wiki_skip[cat_key][v] = true
                    elseif type(k) == "string" and v == true then
                        self._wiki_skip[cat_key][k] = true
                    end
                end
            end
        end

        -- 解析标签展示元数据（hidden ID 数组 + 单条属性覆盖）
        if type(wiki_cfg.tags) == "table" then
            if type(wiki_cfg.tags.hidden) == "table" then
                for _, tag_id in ipairs(wiki_cfg.tags.hidden) do
                    if type(tag_id) == "string" and tag_id ~= "" then
                        self._tag_meta[tag_id] = self._tag_meta[tag_id] or {}
                        self._tag_meta[tag_id].hidden = true
                    end
                end
            end
            for tag_id, meta in pairs(wiki_cfg.tags) do
                if tag_id ~= "hidden" and type(tag_id) == "string" and type(meta) == "table" then
                    self._tag_meta[tag_id] = DeepCloneMerge(self._tag_meta[tag_id], meta)
                end
            end
        end

        -- 解析 items 配置（list + rules 双顶层结构）
        if type(wiki_cfg.items) == "table" then
            if type(wiki_cfg.items.list) == "table" then
                self._item_config.list = wiki_cfg.items.list
            end

            if type(wiki_cfg.items.rules) == "table" then
                local r = wiki_cfg.items.rules
                local dst = self._item_config.rules

                if type(r.tags) == "table" then
                    dst.tags = r.tags
                end

                if type(r.category_rules) == "table" then
                    local merged_cats = {}
                    for _, rule in ipairs(r.category_rules) do
                        table.insert(merged_cats, rule)
                    end
                    for _, rule in ipairs(dst.category_rules) do
                        table.insert(merged_cats, rule)
                    end
                    dst.category_rules = merged_cats
                end

                if type(r.components) == "table" then
                    for comp_name, extractor in pairs(r.components) do
                        if extractor == false then
                            dst.components[comp_name] = nil
                        else
                            dst.components[comp_name] = dst.components[comp_name] or {}
                            table.insert(dst.components[comp_name], extractor)
                        end
                    end
                end

                if type(r.sources) == "table" then
                    for src_key, spec in pairs(r.sources) do
                        dst.sources[src_key] = spec
                    end
                end
            end
        end
    end

    if type(config.apply_to) == "table" and type(config.apply_to.player) == "table" then
        if type(config.apply_to.player.initial) == "table" then
            self._initial_configs.player = config.apply_to.player.initial
        end
    end

    -- 提取修饰器规则元数据（框架默认 + 业务扩展，业务优先覆盖）
    if type(config.custom_modifiers) == "table" then
        for mod_key, strategy in pairs(config.custom_modifiers) do
            if type(strategy) == "table" then
                local m = type(strategy.meta) == "table" and strategy.meta or {}
                local existing = self._modifier_meta[mod_key] or {}
                self._modifier_meta[mod_key] = {
                    rule    = m.rule or existing.rule or "add",
                    format  = m.format or existing.format or "number",
                    display = m.display or existing.display or "sign",
                }
            end
        end
    end
end

function MetaManager:_BuildMergedItemRules()
    local r = self._item_config.rules

    local src_map = DeepCloneMerge(r.sources, nil)
    local sources = {}
    for _, key in ipairs({ "recipe", "cook" }) do
        local v = src_map[key]
        if v == true and BUILTIN_SOURCE_EXTRACTORS[key] then
            table.insert(sources, BUILTIN_SOURCE_EXTRACTORS[key])
        elseif type(v) == "function" then
            table.insert(sources, v)
        end
        src_map[key] = nil
    end
    for _, v in pairs(src_map) do
        if type(v) == "function" then
            table.insert(sources, v)
        end
    end

    return {
        tags = r.tags or {},
        category_rules = r.category_rules or {},
        components = r.components or {},
        sources = sources,
    }
end

--- 采集配置的物品白名单（仅在服务端执行 SpawnPrefab 提取组件）
function MetaManager:CollectItems()
    local list = self._item_config.list
    if type(list) ~= "table" or #list == 0 then
        self._cache.items = {}
        self._index.items = {}
        return self._cache.items
    end

    if not TheWorld or not TheWorld.ismastersim then
        log.warn("[MetaManager] CollectItems skipped: must be run on master sim.")
        return self._cache.items or {}
    end

    local results = {}
    local merged_rules = self:_BuildMergedItemRules()
    for i, entry in ipairs(list) do
        table.insert(results, ExtractSingleItemMeta(entry, i, merged_rules))
    end

    self._cache.items = results
    self._index.items = BuildIdIndex(results)
    log.info("[MetaManager] Collected %d items.", #results)
    return results
end

--- 在 _LoadDefs 完成后由 NikkiManager 调用，刷新框架核心层的内存缓存与索引
function MetaManager:RefreshCoreCache()
    local effect_resolver = self._manager:GetResolver("effect")
    local skill_resolver = self._manager:GetResolver("skill")
    local state_resolver = self._manager:GetResolver("state")

    self._cache.resources = self:GetWikiResources()
    self._cache.effects = effect_resolver and effect_resolver:GetAllWikiItems() or {}
    self._cache.skills = skill_resolver and skill_resolver:GetAllWikiItems() or {}
    self._cache.states = state_resolver and state_resolver:GetAllWikiItems() or {}

    local skip_mods = self._wiki_skip.modifiers
    local modifiers = {}
    for _, mod_key in ipairs(self._manager:GetModifierKeys() or {}) do
        if not skip_mods[mod_key] then
            local m = self._modifier_meta[mod_key]
            modifiers[mod_key] = {
                rule    = (m and m.rule) or "add",
                format  = (m and m.format) or "number",
                display = (m and m.display) or "sign",
            }
        end
    end
    for mod_key, m in pairs(self._modifier_meta) do
        if not skip_mods[mod_key] and modifiers[mod_key] == nil then
            modifiers[mod_key] = DeepCloneMerge(m, nil)
        end
    end
    self._cache.modifiers = modifiers
    self._cache.tags = DeepCloneMerge(self._tag_meta, nil)

    self._index.effects = BuildIdIndex(self._cache.effects)
    self._index.skills = BuildIdIndex(self._cache.skills)
    self._index.states = BuildIdIndex(self._cache.states)

    if self._initial_configs.player then
        local skip_skills = (skill_resolver and skill_resolver.wiki_skip) or {}
        local cleaned = {}
        for k, v in pairs(self._initial_configs.player) do
            if k ~= "keys" then
                if k == "skills" and type(v) == "table" then
                    local filtered = {}
                    for _, sid in ipairs(v) do
                        if not skip_skills[sid] then
                            table.insert(filtered, sid)
                        end
                    end
                    cleaned.skills = filtered
                else
                    cleaned[k] = v
                end
            end
        end
        self._cache.initial = cleaned
    end
end

-- ============================================================
-- 业务自定义数据源注册（编程式扩展分类）
-- ============================================================
function MetaManager:RegisterProvider(category, source, opts)
    if type(category) ~= "string" or category == "" then
        log.error("[MetaManager] RegisterProvider: invalid category.")
        return
    end
    if type(source) ~= "function" and type(source) ~= "table" then
        log.error("[MetaManager] RegisterProvider('%s'): source must be function or table.", category)
        return
    end

    opts = opts or {}
    self._providers[category] = {
        source = source,
        master_only = opts.master_only == true,
    }

    if type(source) == "table" then
        self._cache[category] = source
        self._index[category] = BuildIdIndex(source)
    end
end

function MetaManager:CollectProvider(category)
    local entry = self._providers[category]
    if not entry then return nil end

    if type(entry.source) == "table" then
        return entry.source
    end

    if entry.master_only and (not TheWorld or not TheWorld.ismastersim) then
        log.warn("[MetaManager] Skip provider '%s': requires master sim.", category)
        return self._cache[category]
    end

    local ok, data = pcall(entry.source)
    if not ok then
        log.error("[MetaManager] Provider '%s' failed: %s", category, tostring(data))
        return nil
    end

    if type(data) == "table" then
        self._cache[category] = data
        self._index[category] = BuildIdIndex(data)
    end
    return data
end

-- ============================================================
-- 统一内存查询 API（供游戏内 Wiki / HUD 悬浮窗 / 未来 DSL 解析使用）
-- ============================================================
function MetaManager:GetAll(category)
    if self._cache[category] ~= nil then
        return self._cache[category]
    end
    if category == "items" then
        return self:CollectItems()
    end
    if self._providers[category] then
        return self:CollectProvider(category) or {}
    end
    return {}
end

local CATEGORY_ALIAS = {
    skill = "skills",
    effect = "effects",
    state = "states",
    item = "items",
}

function MetaManager:GetMeta(category, id)
    if not category or id == nil then return nil end
    local bucket_key = CATEGORY_ALIAS[category] or category
    if not self._index[bucket_key] then
        if bucket_key == "items" then
            self:CollectItems()
        elseif self._providers[bucket_key] then
            self:CollectProvider(bucket_key)
        end
    end
    local bucket = self._index[bucket_key]
    return bucket and bucket[id] or nil
end

function MetaManager:GetWikiResources()
    local skip_res = self._wiki_skip.resources
    local resource_set = { health = true, sanity = true, hunger = true }
    for _, res_id in ipairs(self._manager:GetResourceKeys() or {}) do
        resource_set[res_id] = true
    end
    local resource_ids = {}
    for res_id in pairs(resource_set) do
        if not skip_res[res_id] then
            table.insert(resource_ids, res_id)
        end
    end
    table.sort(resource_ids)
    return resource_ids
end

--- 扫描已采集物品的 sources 与导出文案中的 [item:xxx]，收集外部依赖 ID
function MetaManager:_HarvestItemDependencies(items_list)
    local exported_set = {}
    local dep_set = {}

    local function mark_dep(id)
        if type(id) == "string" and id ~= "" and not exported_set[id] then
            dep_set[id] = true
        end
    end

    for _, item in ipairs(items_list or {}) do
        if item.id then
            exported_set[item.id] = true
        end
    end

    -- 1. 扫描结构化 sources 中的外部引用
    for _, item in ipairs(items_list or {}) do
        for _, src in ipairs(item.sources or {}) do
            if src.type == "recipe" and type(src.ingredients) == "table" then
                for ing_id, _ in pairs(src.ingredients) do
                    mark_dep(ing_id)
                end
            elseif (src.type == "drop" or src.type == "loot" or src.type == "craft") and src.target then
                mark_dep(src.target)
            elseif src.type == "exchange" then
                if src.station then mark_dep(src.station) end
                if type(src.cost) == "table" then
                    for cost_id, _ in pairs(src.cost) do
                        mark_dep(cost_id)
                    end
                end
            end
        end
    end

    -- 2. 扫描导出物品文案中的 [item:xxx] 引用（防止遗漏内嵌引用的盲盒/衍生品）
    local function scan_dsl_items(text)
        if type(text) ~= "string" then return end
        for ref_id in text:gmatch("%[item:([%w_]+)%]") do
            mark_dep(ref_id)
        end
    end

    for _, lang_tbl in pairs(self._custom_string_sources) do
        if type(lang_tbl.ITEMS) == "table" then
            for item_id, _ in pairs(exported_set) do
                local entry = lang_tbl.ITEMS[item_id]
                if type(entry) == "table" then
                    scan_dsl_items(entry.desc)
                    if type(entry.sources) == "table" then
                        for _, src_text in pairs(entry.sources) do
                            scan_dsl_items(src_text)
                        end
                    end
                end
            end
        end
    end

    local external_assets = {}
    for dep_id, _ in pairs(dep_set) do
        table.insert(external_assets, dep_id)
    end
    table.sort(external_assets)
    return exported_set, dep_set, external_assets
end

--- 组装完整的纯 Meta 快照（核心实体 + 物品 + 可选业务 Provider）
function MetaManager:BuildMetaSnapshot(refresh_providers)
    self:RefreshCoreCache()

    local items = refresh_providers and self:CollectItems() or self:GetAll("items")
    local _, _, external_assets = self:_HarvestItemDependencies(items)

    local snapshot = {
        metadata = {
            version = self._export_meta.version,
            export_time = os.date("%Y-%m-%d %H:%M:%S"),
            external_assets = external_assets,
        },
        resources = self._cache.resources,
        modifiers = self._cache.modifiers,
        tags = self._cache.tags,
        effects = self._cache.effects,
        skills = self._cache.skills,
        states = self._cache.states,
        items = items,
    }

    if self._cache.initial then
        snapshot.initial = self._cache.initial
    end

    for category, _ in pairs(self._providers) do
        local data = refresh_providers and self:CollectProvider(category) or self:GetAll(category)
        if data ~= nil then
            snapshot[category] = data
        end
    end

    return snapshot
end

-- ============================================================
-- 本地化托管与查询 API（纯原始文案，保留 DSL 标记）
-- ============================================================
function MetaManager:LoadStrings(config)
    self.lang = DetectLanguage(config.lang)

    local raw_strings = config.strings or (config.defs and config.defs.strings)
    self._custom_string_sources = {}

    if type(raw_strings) == "table" then
        local is_lang_map = false
        for k, _ in pairs(raw_strings) do
            if k == "zh" or k == "en" or k == "zht" or k == "ja" or k == "ko" or k == "ru" then
                is_lang_map = true
                break
            end
        end

        if is_lang_map then
            for lang_code, src in pairs(raw_strings) do
                self._custom_string_sources[lang_code] = ResolveStringSource(src)
            end
        else
            self._custom_string_sources[self.lang] = raw_strings
        end
    elseif type(raw_strings) == "string" then
        local loaded = ResolveStringSource(raw_strings)
        if loaded.zh or loaded.en or loaded.zht then
            for lang_code, tbl in pairs(loaded) do
                if type(tbl) == "table" then
                    self._custom_string_sources[lang_code] = tbl
                end
            end
        else
            self._custom_string_sources[self.lang] = loaded
        end
    end

    self.strings = self:BuildLocaleBundle(self.lang)
    -- 将当前语言的全部 ITEMS（含未导出生物/道具）自动同步到原版全局 STRINGS
    InjectItemsToGlobalStrings(self.strings.ITEMS)
    log.debug("[MetaManager] Loaded strings for language '%s'.", tostring(self.lang))
end

function MetaManager:BuildLocaleBundle(lang)
    local target_lang = lang or self.lang or "en"

    local base_fallback = LoadFrameworkFallbackStrings("en")
    local lang_fallback = {}
    if target_lang ~= "en" then
        lang_fallback = LoadFrameworkFallbackStrings(target_lang)
        if next(lang_fallback) == nil and target_lang == "zht" then
            lang_fallback = LoadFrameworkFallbackStrings("zh")
        end
    end

    local user_layer = self._custom_string_sources[target_lang]
        or (target_lang == "zht" and self._custom_string_sources["zh"])
        or {}

    local merged = DeepCloneMerge(base_fallback, lang_fallback)
    merged = DeepCloneMerge(merged, user_layer)

    -- 自动将 SKILLS[skill_id].toggle 展开注册到 EFFECTS["_skill_toggle_" .. skill_id]
    merged.EFFECTS = merged.EFFECTS or {}
    if type(merged.SKILLS) == "table" then
        for skill_id, skill_entry in pairs(merged.SKILLS) do
            if type(skill_entry) == "table" and type(skill_entry.toggle) == "table" then
                local toggle_eff_id = GenerateToggleEffectId(skill_id)
                if merged.EFFECTS[toggle_eff_id] == nil then
                    merged.EFFECTS[toggle_eff_id] = DeepCloneMerge(skill_entry.toggle, nil)
                end
            end
        end
    end

    return merged
end

function MetaManager:GetStrings()
    return self.strings
end

function MetaManager:GetStringByPath(path, fallback)
    if type(path) ~= "string" then return fallback end
    local cur = self.strings
    for seg in path:gmatch("[^%.]+") do
        if type(cur) ~= "table" then
            return fallback
        end
        cur = cur[seg]
    end
    return cur ~= nil and cur or fallback
end

function MetaManager:GetEntityName(category, id, fallback)
    if not category or not id then return fallback end
    local bucket = self.strings and self.strings[category]
    local entry = bucket and bucket[id]
    if type(entry) == "table" then
        return entry.name or fallback or tostring(id)
    elseif type(entry) == "string" then
        return entry
    end
    return fallback or tostring(id)
end

function MetaManager:GetEntityEntry(category, id)
    if not category or not id then return nil end
    local bucket = self.strings and self.strings[category]
    local entry = bucket and bucket[id]
    if type(entry) == "table" then
        return entry
    elseif type(entry) == "string" then
        return { name = entry }
    end
    return nil
end

function MetaManager:FormatText(template, vars)
    if type(template) ~= "string" then return "" end
    if type(vars) ~= "table" then return template end
    return (template:gsub("{([%w_]+)}", function(key)
        local val = vars[key]
        return val ~= nil and tostring(val) or ("{" .. key .. "}")
    end))
end

local function NormalizeLocaleItemEntry(raw_entry)
    if type(raw_entry) == "string" then
        return raw_entry
    elseif type(raw_entry) == "table" then
        local out = {}
        if raw_entry.name then out.name = raw_entry.name end
        if raw_entry.recipe_desc then out.recipe_desc = raw_entry.recipe_desc end
        if raw_entry.desc then out.desc = raw_entry.desc end
        local quotes = raw_entry.quotes or raw_entry.descriptions
        if type(quotes) == "table" and next(quotes) ~= nil then
            out.quotes = DeepCloneMerge(quotes, nil)
        end
        if type(raw_entry.sources) == "table" and next(raw_entry.sources) ~= nil then
            out.sources = DeepCloneMerge(raw_entry.sources, nil)
        end
        return out
    end
    return nil
end

function MetaManager:GetAllLocales()
    local langs = { zh = true, en = true }
    for lang_code, _ in pairs(self._custom_string_sources) do
        langs[lang_code] = true
    end

    -- 确保已采集 items 以便收集外部引用依赖
    local items_list = self._cache.items or self:CollectItems()
    local exported_set, dep_set = self:_HarvestItemDependencies(items_list)

    local locales = {}
    for lang_code, _ in pairs(langs) do
        local bundle = self:BuildLocaleBundle(lang_code)
        local raw_items = bundle.ITEMS or {}
        local filtered_items = {}

        -- 1. 仅输出白名单内的导出物品（归一化 descriptions -> quotes）
        for item_id, _ in pairs(exported_set) do
            if raw_items[item_id] ~= nil then
                filtered_items[item_id] = NormalizeLocaleItemEntry(raw_items[item_id])
            end
        end

        -- 2. 补充被引用到的外部/原版依赖轻量名称（优先自定义译名 -> 当前游戏全局 STRINGS.NAMES）
        for dep_id, _ in pairs(dep_set) do
            if raw_items[dep_id] ~= nil then
                local entry = raw_items[dep_id]
                filtered_items[dep_id] = type(entry) == "table" and (entry.name or dep_id) or entry
            elseif lang_code == self.lang and _G.STRINGS and _G.STRINGS.NAMES then
                local native_name = _G.STRINGS.NAMES[string.upper(dep_id)]
                if type(native_name) == "string" and native_name ~= "" then
                    filtered_items[dep_id] = native_name
                end
            end
        end

        bundle.ITEMS = filtered_items
        bundle.UI = nil -- 外部 Wiki 无需游戏内运行时 UI 提示
        locales[lang_code] = bundle
    end
    return locales
end

-- ============================================================
-- 文件导出 API（纯数据与原始文案分离，不渲染 DSL）
-- ============================================================
local function WriteJsonPersistent(filename, payload, on_done)
    local ok, encoded = pcall(json.encode, payload)
    if not ok then
        log.error("[MetaManager] JSON encode failed for '%s': %s", filename, tostring(encoded))
        if on_done then on_done(false) end
        return false
    end

    -- 修复饥荒内置 json.encode 将单引号 ' 非法转义为 \' 的标准兼容性问题
    encoded = encoded:gsub("(\\+)'", function(bs)
        return (#bs % 2 == 1) and (bs:sub(1, -2) .. "'") or (bs .. "'")
    end)

    TheSim:SetPersistentString(filename, encoded, false, function(io_success)
        if io_success then
            log.info("[MetaManager] Exported '%s' successfully (client_save/%s).", filename, filename)
        else
            log.error("[MetaManager] File I/O failed for '%s'.", filename)
        end
        if on_done then on_done(io_success) end
    end)
    return true
end

function MetaManager:ExportMeta(filename, on_done)
    local target_file = filename or self._export_meta.meta
    local snapshot = self:BuildMetaSnapshot(true)
    return WriteJsonPersistent(target_file, snapshot, on_done)
end

function MetaManager:ExportLocales(filename, on_done)
    local target_file = filename or self._export_meta.locales
    local locales = self:GetAllLocales()
    return WriteJsonPersistent(target_file, locales, on_done)
end

--- 一键双文件导出：纯结构数据 + 原始多语言包
function MetaManager:ExportAll(opts)
    opts = opts or {}
    local meta_file = opts.meta or opts.data_file or self._export_meta.meta
    local locales_file = opts.locales or opts.locales_file or self._export_meta.locales

    local meta_ok = self:ExportMeta(meta_file)
    local locales_ok = self:ExportLocales(locales_file, function(io_success)
        if meta_ok and io_success and opts.notify_player ~= false then
            if ThePlayer and ThePlayer.components.talker then
                ThePlayer.components.talker:Say(
                    string.format("Wiki数据导出成功！\n已输出 %s 与 %s", meta_file, locales_file)
                )
            end
        end
    end)

    return meta_ok and locales_ok
end

-- ============================================================
-- [预留扩展位] 第 4 层：DSL 解析器（下一阶段实现）
-- function MetaManager:ParseDSL(raw_text, self_entity) ... end
-- ============================================================

return MetaManager
