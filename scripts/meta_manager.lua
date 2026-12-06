-- scripts/meta_manager.lua
local log = require("utils/log")
local json = require("json")
local NikkiUtil = require("utils/nikki_util")
local GenerateToggleEffectId = NikkiUtil.GenerateToggleEffectId

-- ============================================================
-- 本地化与通用辅助函数（从 nikki_manager 迁出）
-- ============================================================

local function DeepCloneMerge(base, override)
    local result = {}
    if type(base) == "table" then
        for k, v in pairs(base) do
            result[k] = type(v) == "table" and DeepCloneMerge(v, nil) or v
        end
    end
    if type(override) == "table" then
        for k, v in pairs(override) do
            if type(v) == "table" and type(result[k]) == "table" then
                result[k] = DeepCloneMerge(result[k], v)
            elseif type(v) == "table" then
                result[k] = DeepCloneMerge(v, nil)
            else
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

--- 将列表（[{id=...}, ...]）构建为 id -> item 字典，供游戏内 O(1) 查询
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

-- ============================================================
-- 物品与配方提取辅助函数（局内服务端瞬时生成提取）
-- ============================================================

local DEFAULT_ITEM_TAGS = {
    "structure", "preparedfood", "meat", "gem", "nikki_gem",
    "rangedweapon", "nikki_gun", "nikki_suit", "nikki_suit_can_charge", "nikki_suit_miracle",
}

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

    -- 1. 内存引用直接匹配
    for tech_key, tech_table in pairs(TECH) do
        if recipe_level == tech_table then
            return tech_key
        end
    end

    -- 2. 数值深度双向比对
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

    -- 3. 自定义科技组合兜底
    local custom_parts = {}
    for k, v in pairs(recipe_level) do
        if type(v) == "number" and v > 0 then
            table.insert(custom_parts, k .. ":" .. v)
        end
    end
    table.sort(custom_parts)
    return "CUSTOM(" .. table.concat(custom_parts, ",") .. ")"
end

local function ExtractRecipesForPrefab(prefab)
    if not AllRecipes then return nil end

    local recipes = {}
    local seen = {}

    local function append_recipe(recipe)
        if not recipe or seen[recipe] then return end
        seen[recipe] = true

        local ingredients = {}
        for _, ing in ipairs(recipe.ingredients or {}) do
            ingredients[ing.type] = ing.amount
        end

        local filters_data = {}
        if recipe.filters then
            for filter_name, is_active in pairs(recipe.filters) do
                if is_active then
                    table.insert(filters_data, filter_name)
                end
            end
        end

        table.insert(recipes, {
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

    return #recipes > 0 and recipes or nil
end

local function ExtractSingleItemMeta(prefab, order, target_tags)
    local item_data = {
        id = prefab,
        order = order,
        tags = {},
        stats = {},
        category = "basic",
    }

    local ok, inst = pcall(SpawnPrefab, prefab)
    if ok and inst then
        for _, tag in ipairs(target_tags) do
            if inst:HasTag(tag) then
                table.insert(item_data.tags, tag)
            end
        end

        if inst:HasTag("structure") then
            item_data.category = "structure"
        elseif inst:HasTag("nikki_suit") then
            item_data.category = "nikki_suit"
        elseif inst.components.weapon then
            item_data.category = "weapon"
        end

        if inst.components.edible then
            local data = {
                healthvalue = inst.components.edible.healthvalue,
                hungervalue = inst.components.edible.hungervalue,
                sanityvalue = inst.components.edible.sanityvalue,
                ismeat = inst.components.edible.ismeat,
                foodtype = inst.components.edible.foodtype,
            }
            local food_values = TUNING_NIKKI and TUNING_NIKKI.FOOD_VALUES and TUNING_NIKKI.FOOD_VALUES[prefab:upper()]
            if food_values and food_values.MANA then
                data.manavalue = food_values.MANA
            end
            item_data.stats.edible = data
        end

        if inst.components.stackable then
            item_data.stats.stackable = {
                maxsize = inst.components.stackable.maxsize,
            }
        end

        if inst.components.perishable then
            item_data.stats.perishable = {
                perishtime = inst.components.perishable.perishtime,
            }
        end

        if inst.components.tradable then
            item_data.stats.tradable = {
                goldvalue = inst.components.tradable.goldvalue,
            }
        end

        if inst.components.nikki_repairer then
            item_data.stats.nikki_repairer = {
                cloth_repair_percent = inst.components.nikki_repairer.cloth_repair_percent,
            }
        end

        if inst.components.weapon then
            item_data.stats.weapon = {
                damage = inst.components.weapon.damage,
                attackrange = inst.components.weapon.attackrange,
                stimuli = inst.components.weapon.stimuli or false,
            }
        end

        if inst.components.nikki_ammo then
            item_data.stats.nikki_ammo = {
                max = inst.components.nikki_ammo.max or inst.components.nikki_ammo:GetMax(),
            }
        end

        if inst.components.fueled then
            item_data.stats.fueled = {
                accepting = inst.components.fueled.accepting,
                maxfuel = inst.components.fueled.maxfuel,
            }
        end

        if inst.components.armor then
            item_data.stats.armor = {
                maxcondition = inst.components.armor.maxcondition,
                absorb_percent = inst.components.armor.absorb_percent,
            }
        end

        if inst.components.planardefense then
            item_data.stats.planardefense = {
                basedefense = inst.components.planardefense.basedefense,
            }
        end

        -- 清理销毁回调防止副作用，随后同帧移除
        inst.OnRemoveEntity = nil
        if inst.event_listeners then
            inst.event_listeners["onremove"] = nil
        end
        inst:Remove()
    else
        log.warn("[MetaManager] Failed to spawn prefab '%s': %s", tostring(prefab), tostring(inst))
    end

    item_data.recipes = ExtractRecipesForPrefab(prefab)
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

    -- 2. 跳过配置、物品白名单 & 初始配置快照
    self._wiki_skip = {
        resources = {},
    }
    self._item_config = {
        prefabs = {},
        tags = DEFAULT_ITEM_TAGS,
    }
    self._initial_configs = {} -- 记录 apply_to 里的 initial，替代从 ThePlayer 临时读取

    -- 3. 内存注册表（游戏内 UI / 悬浮窗 / 未来 DSL 解析器直接读取）
    self._cache = {}       -- category -> array（原始有序列表）
    self._index = {}       -- category -> { [id] = item }（O(1) 索引）
    self._providers = {}   -- 业务侧自定义数据源：category -> { source = fn|table, master_only = bool }

    -- 4. 导出默认元信息
    self._export_meta = {
        version = "1.0.0",
        data_file = "nikki_meta.json",
        locales_file = "nikki_locales.json",
    }
end)

function MetaManager:Init()
    self.lang = DetectLanguage(nil)
    self.strings = self:BuildLocaleBundle(self.lang)
end

-- ============================================================
-- 配置加载（由 NikkiManager:RegisterMod 调度）
-- ============================================================
function MetaManager:LoadConfig(config)
    if type(config) ~= "table" then return end

    -- 1. 读取版本与导出文件名配置（可选）
    local wiki_cfg = config.wiki
    if type(wiki_cfg) == "table" then
        if wiki_cfg.version then self._export_meta.version = wiki_cfg.version end
        if wiki_cfg.data_file then self._export_meta.data_file = wiki_cfg.data_file end
        if wiki_cfg.locales_file then self._export_meta.locales_file = wiki_cfg.locales_file end

        -- 解析 skip 名单（必须在 _LoadDefs 之前执行）
        if type(wiki_cfg.skip) == "table" then
            local resolver_map = {
                skill = "skill", skills = "skill",
                effect = "effect", effects = "effect",
                state = "state", states = "state",
            }
            for raw_cat, list in pairs(wiki_cfg.skip) do
                if raw_cat == "resource" or raw_cat == "resources" then
                    if type(list) == "table" then
                        for k, v in pairs(list) do
                            if type(k) == "number" and type(v) == "string" then
                                self._wiki_skip.resources[v] = true
                            elseif type(k) == "string" and v == true then
                                self._wiki_skip.resources[k] = true
                            end
                        end
                    end
                elseif resolver_map[raw_cat] then
                    local resolver = self._manager:GetResolver(resolver_map[raw_cat])
                    if resolver then
                        resolver:AddWikiSkip(list)
                    end
                end
            end
        end

        -- 解析 items 导出白名单（支持直接传 prefab 数组，或 { prefabs = {...}, tags = {...} }）
        if type(wiki_cfg.items) == "table" then
            if #wiki_cfg.items > 0 then
                self._item_config.prefabs = wiki_cfg.items
            else
                if type(wiki_cfg.items.prefabs) == "table" then
                    self._item_config.prefabs = wiki_cfg.items.prefabs
                end
                if type(wiki_cfg.items.tags) == "table" then
                    self._item_config.tags = wiki_cfg.items.tags
                end
            end
        end

        -- 支持在 config.wiki.providers 里直接声明业务数据源
        if type(wiki_cfg.providers) == "table" then
            for category, provider_cfg in pairs(wiki_cfg.providers) do
                if type(provider_cfg) == "function" then
                    self:RegisterProvider(category, provider_cfg)
                elseif type(provider_cfg) == "table" and provider_cfg.collect then
                    self:RegisterProvider(category, provider_cfg.collect, provider_cfg)
                end
            end
        end
    end

    -- 2. 记录玩家层级的 initial 配置（如有），免去导出时依赖 ThePlayer
    if type(config.apply_to) == "table" and type(config.apply_to.player) == "table" then
        if type(config.apply_to.player.initial) == "table" then
            self._initial_configs.player = config.apply_to.player.initial
        end
    end
end

--- 采集配置的物品白名单（仅在服务端执行 SpawnPrefab 提取组件）
function MetaManager:CollectItems()
    local prefabs = self._item_config.prefabs
    if type(prefabs) ~= "table" or #prefabs == 0 then
        self._cache.items = {}
        self._index.items = {}
        return self._cache.items
    end

    if not TheWorld or not TheWorld.ismastersim then
        log.warn("[MetaManager] CollectItems skipped: must be run on master sim.")
        return self._cache.items or {}
    end

    local results = {}
    local tags = self._item_config.tags or DEFAULT_ITEM_TAGS
    for i, prefab in ipairs(prefabs) do
        table.insert(results, ExtractSingleItemMeta(prefab, i, tags))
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

    -- 重建 O(1) 查询索引
    self._index.effects = BuildIdIndex(self._cache.effects)
    self._index.skills = BuildIdIndex(self._cache.skills)
    self._index.states = BuildIdIndex(self._cache.states)

    -- 整理过滤后的 player initial（剔除 keys 与跳过的技能）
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
-- 业务自定义数据源注册（预留给 Minion 等扩展分类）
-- ============================================================
--- 注册业务侧的 Meta 数据源
--- @param category string 分类名，如 "minions"
--- @param source function|table 静态表，或返回数据列表的采集函数
--- @param opts table|nil 可选配置 { master_only = false }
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

    -- 若传入的是纯静态表，立即可供游戏内检索
    if type(source) == "table" then
        self._cache[category] = source
        self._index[category] = BuildIdIndex(source)
    end
end

--- 触发采集某个已注册的业务 Provider 并刷新缓存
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
--- 获取某一分类的全量列表（如 "skills", "effects", "states", "items"）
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

--- 按类型和 ID 精确查询单个实体的纯元数据（O(1)）
--- 支持单复数别名：skill/skills, effect/effects, state/states, item/items, minion/minions
local CATEGORY_ALIAS = {
    skill = "skills",
    effect = "effects",
    state = "states",
    item = "items",
    minion = "minions",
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

--- 组装完整的纯 Meta 快照（核心实体 + 物品 + 可选业务 Provider）
--- @param refresh_providers boolean|nil 是否在打包前强制重新执行动态采集（导出时传 true）
function MetaManager:BuildMetaSnapshot(refresh_providers)
    self:RefreshCoreCache()

    -- local items = refresh_providers and self:CollectItems() or self:GetAll("items")

    local snapshot = {
        metadata = {
            version = self._export_meta.version,
            export_time = os.date("%Y-%m-%d %H:%M:%S"),
        },
        resources = self._cache.resources,
        effects = self._cache.effects,
        skills = self._cache.skills,
        states = self._cache.states,
        -- items = items,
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

function MetaManager:GetAllLocales()
    local langs = { zh = true, en = true }
    for lang_code, _ in pairs(self._custom_string_sources) do
        langs[lang_code] = true
    end

    local locales = {}
    for lang_code, _ in pairs(langs) do
        locales[lang_code] = self:BuildLocaleBundle(lang_code)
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
    local target_file = filename or self._export_meta.data_file
    local snapshot = self:BuildMetaSnapshot(true)
    return WriteJsonPersistent(target_file, snapshot, on_done)
end

function MetaManager:ExportLocales(filename, on_done)
    local target_file = filename or self._export_meta.locales_file
    local locales = self:GetAllLocales()
    return WriteJsonPersistent(target_file, locales, on_done)
end

--- 一键双文件导出：纯结构数据 + 原始多语言包
function MetaManager:ExportAll(opts)
    opts = opts or {}
    local meta_file = opts.data_file or self._export_meta.data_file
    local locales_file = opts.locales_file or self._export_meta.locales_file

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