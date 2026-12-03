-- scripts/strings/nikki_framework.lua
-- 框架文本本地化配置骨架
-- Mod 作者可在此文件中填充自己的文本内容
-- 或在 modmain 中自行定义 STRINGS.NIKKI_FRAMEWORK

STRINGS.NIKKI_FRAMEWORK = {
    EFFECTS   = {},
    SKILLS    = {},
    STATES    = {},
    -- 公共资源默认兜底（业务端可追加 spark / mana 等自定义资源）
    RESOURCES = {
        health = "Health",
        sanity = "Sanity",
        hunger = "Hunger",
    },

    -- 框架内置 UI 文案兜底
    UI        = {
        RANGE_TOGGLE = "Toggle Range Indicator",
        WHEEL = {
            LABEL = "{name}\n({info})",
            COST  = "{amount} {res}",
            CD    = "{cd}s CD",
            SEP   = " · ",
        },
        FAIL = {
            ON_COOLDOWN         = "Cooldown: {remaining}s",
            NOT_ENOUGH_RESOURCE = "Not enough {res}",
            MISSING_TAG         = nil, -- 默认不弹 UI，交由技能 on_fail 或静默处理
        },
    },
}
