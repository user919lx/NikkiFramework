-- scripts/strings/nikki_framework.lua
-- 框架文本本地化配置骨架
-- Mod 作者可在此文件中填充自己的文本内容
-- 或在 modmain 中自行定义 STRINGS.NIKKI_FRAMEWORK

STRINGS.NIKKI_FRAMEWORK = {
    EFFECTS   = {},
    SKILLS    = {},
    STATES    = {},
    RESOURCES = {
        health = "Health",
        sanity = "Sanity",
        hunger = "Hunger"
    },
    UI        = {
        WHEEL = {
            LABEL = "{name}\n({info})", -- 整体标签
            COST  = "{amount} {res}",   -- 消耗片段
            CD    = "{cd}s CD",            -- 冷却片段
            SEP   = " · ",              -- 片段分隔符
        },
    },
}
