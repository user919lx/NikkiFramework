local LANG_ALIASES = {
    chs = "zh",
    cht = "zht",
}

--- 解析语言代码：优先采用显式传入的配置，否则回退至游戏引擎当前语言
local function ResolveLanguage(explicit_lang)
    local raw = explicit_lang
    if not raw or raw == "" or raw == "auto" then
        raw = LanguageTranslator and LanguageTranslator.defaultlang or "en"
    end
    raw = string.lower(tostring(raw))
    return LANG_ALIASES[raw] or raw
end

--- 递归深合并：将 source 的键值合并进 target（保留 target 中未被覆盖的默认值）
local function DeepMerge(target, source)
    if type(target) ~= "table" or type(source) ~= "table" then
        return target
    end
    for k, v in pairs(source) do
        if type(v) == "table" and type(target[k]) == "table" then
            DeepMerge(target[k], v)
        else
            target[k] = v
        end
    end
    return target
end

--- 加载并按语言合并框架本地化配置表
local function LoadFrameworkStrings(strings_def, explicit_lang)
    if not strings_def then
        return false
    end
    local all_strings = type(strings_def) == "string" and require(strings_def) or strings_def
    if type(all_strings) ~= "table" then
        return false
    end

    local lang = ResolveLanguage(explicit_lang)
    local lang_table = all_strings[lang]
    if type(lang_table) == "table" then
        STRINGS.NIKKI_FRAMEWORK = STRINGS.NIKKI_FRAMEWORK or {}
        DeepMerge(STRINGS.NIKKI_FRAMEWORK, lang_table)
        return true, lang
    end
    return false, lang
end

--- 三级名称兜底读取：1. STRINGS.NIKKI_FRAMEWORK[category][id] -> 2. def.name -> 3. id
local function GetLocalizedName(category, id, fallback_name)
    local cat_tbl = STRINGS.NIKKI_FRAMEWORK and STRINGS.NIKKI_FRAMEWORK[category]
    local entry = cat_tbl and cat_tbl[id]
    if type(entry) == "table" and entry.name then
        return entry.name
    elseif type(entry) == "string" then
        return entry
    end
    return fallback_name or id
end

return {
    ResolveLanguage      = ResolveLanguage,
    DeepMerge            = DeepMerge,
    LoadFrameworkStrings = LoadFrameworkStrings,
    GetLocalizedName     = GetLocalizedName,
}