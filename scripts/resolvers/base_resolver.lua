-- scripts/resolvers/base_resolver.lua
local log = require("utils/log")

--- 递归剥离 function / userdata / thread，确保编译出的 Wiki 数据 100% 可序列化
local function SanitizeWikiValue(val)
    local t = type(val)
    if t == "function" or t == "userdata" or t == "thread" then
        return nil
    elseif t == "table" then
        local out = {}
        for k, v in pairs(val) do
            if type(k) == "string" or type(k) == "number" then
                local clean_v = SanitizeWikiValue(v)
                if clean_v ~= nil then
                    out[k] = clean_v
                end
            end
        end
        return out
    end
    return val
end

local BaseResolver = Class(function(self, defs)
    self.defs = {}
    self.wiki_defs = {} -- 编译期预生成的纯数据百科字典
    self.wiki_skip = {} -- 编译期跳过名单 { [id] = true }
    self:AddDefs(defs)
end)

--- 注册需要从百科体系中完全隐藏的 ID（支持单个字符串、数组或集合表）
function BaseResolver:AddWikiSkip(ids)
    if type(ids) == "string" then
        self.wiki_skip[ids] = true
    elseif type(ids) == "table" then
        for k, v in pairs(ids) do
            if type(k) == "number" and type(v) == "string" then
                self.wiki_skip[v] = true
            elseif type(k) == "string" and v == true then
                self.wiki_skip[k] = true
            end
        end
    end
end

--- 判断某实体是否应跳过百科编译（子类可重写以支持级联跳过）
function BaseResolver:ShouldSkipWiki(id, def)
    if self.wiki_skip[id] then
        return true
    end
    if type(def) == "table" and type(def.wiki) == "table" and def.wiki.hidden then
        return true
    end
    return false
end

-- 增量合并接口：多 Mod 调用此接口将自己的定义汇入全局池
function BaseResolver:AddDefs(new_defs)
    if not new_defs or type(new_defs) ~= "table" then return end
    local def_copy = deepcopy(new_defs)
    for id, def in pairs(def_copy) do
        if self.defs[id] ~= nil then
            log.warn("[NikkiFramework] Conflict: ID '%s' already registered! Skipping later definition.", tostring(id))
        else
            self.defs[id] = def
            self:OnDefAdded(id, def)
            -- 编译期统一过滤 hidden 与 config.wiki.skip
            if not self:ShouldSkipWiki(id, def) then
                local compiled = self:CompileWikiItem(id, def)
                if compiled ~= nil then
                    if type(def.wiki) == "table" then
                        compiled.wiki = def.wiki
                    end
                    self.wiki_defs[id] = SanitizeWikiValue(compiled)
                end
            end
        end
    end
end

-- 子类重写此钩子，在局部挂载时执行各自的解析逻辑
function BaseResolver:OnDefAdded(id, def)
end

-- 子类重写此钩子，在编译期生成该实体的纯数据百科条目
function BaseResolver:CompileWikiItem(id, def)
    return { id = id }
end

-- 基础查表接口 O(1)
function BaseResolver:GetDef(id)
    return self.defs[id]
end

function BaseResolver:GetDefCopy(id)
    local def = self.defs[id]
    if not def then
        return nil
    else
        return deepcopy(def)
    end
end

-- 获取所有数据字典
function BaseResolver:GetAllDefs()
    return self.defs
end

-- 获取所有 ID 列表
function BaseResolver:GetAllIds()
    local ids = {}
    for id, _ in pairs(self.defs) do
        table.insert(ids, id)
    end
    return ids
end

-- ============================================================
-- 预编译 Wiki 数据查询接口（供游戏内 UI 与 JSON 导出共用）
-- ============================================================

--- 获取单个预编译 Wiki 条目（O(1)）
function BaseResolver:GetWikiItem(id)
    return self.wiki_defs[id]
end

--- 获取所有预编译 Wiki 条目列表
function BaseResolver:GetAllWikiItems()
    local items = {}
    for _, item in pairs(self.wiki_defs) do
        table.insert(items, item)
    end
    return items
end

--- 按指定 ID 列表提取预编译 Wiki 条目
function BaseResolver:BuildWikiItemsByIds(ids)
    local items = {}
    if type(ids) ~= "table" then return items end
    for _, id in ipairs(ids) do
        local item = self.wiki_defs[id]
        if item then
            table.insert(items, item)
        end
    end
    return items
end

-- ============================================================
-- 文本显示接口
-- ============================================================

--- 获取本地化显示名称
--- 优先级：NikkiManager.strings > def.name > 默认值
--- @param id string 资源 ID
--- @return string 显示名称
function BaseResolver:GetDisplayName(id)
    local def = self:GetDef(id)
    if not def then
        return self:_GetDefaultName(id)
    end

    local resolver_type = self._resolver_type or "unknown"
    local type_key = resolver_type:upper() .. "S"
    local fallback = (def.name and def.name ~= "") and def.name or self:_GetDefaultName(id)

    -- 延迟 require 避免与 nikki_manager 产生循环依赖
    local NikkiManager = require("nikki_manager")
    return NikkiManager.GetInstance():GetEntityName(type_key, id, fallback)
end

--- 获取本地化描述模板（供游戏内 UI 或百科预览使用）
--- 优先级：NikkiManager.strings > def.desc > ""
--- @param id string 资源 ID
--- @return string 描述文本
function BaseResolver:GetDisplayDesc(id)
    local def = self:GetDef(id)
    local fallback = (def and type(def.desc) == "string") and def.desc or ""

    local resolver_type = self._resolver_type or "unknown"
    local type_key = resolver_type:upper() .. "S"

    local NikkiManager = require("nikki_manager")
    local entry = NikkiManager.GetInstance():GetEntityEntry(type_key, id)
    if entry and type(entry.desc) == "string" then
        return entry.desc
    end
    return fallback
end

--- 获取默认名称（子类可重写）
--- @param id string 资源 ID
--- @return string 默认名称
function BaseResolver:_GetDefaultName(id)
    return string.format("Unnamed %s", id)
end

return BaseResolver
