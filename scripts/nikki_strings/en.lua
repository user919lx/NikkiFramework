-- scripts/nikki_strings/en.lua
-- 框架内置英文兜底语言包（同时作为所有语种缺省键值的基准回退）
return {
    -- =========================================================
    -- 1. 公共基础资源兜底（业务自定义资源在 config.strings 中追加）
    -- =========================================================
    RESOURCES = {
        health = "Health",
        sanity = "Sanity",
        hunger = "Hunger",
    },

    -- =========================================================
    -- 2. 框架内置 UI 文案（运行时提示 + 百科渲染字典）
    -- =========================================================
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
            MISSING_TAG         = nil, -- 默认静默，交由技能 on_fail 自定义处理
        },

        -- 百科与技能卡片模板字典（供 Vue 与未来游戏内百科共用）
        WIKI = {
            -- 对应 SkillCard.vue 的 labels.xxx 以及通用属性标签
            labels = {
                cost         = "Cost",
                cd           = "Cooldown",
                aoe          = "AoE",
                radiusSuffix = "Radius ",
                needPrefix   = "Req. ",
                duration     = "Duration",
                stack        = "Max Stacks",
                seconds      = "{val}s",
                layers       = "{val} stacks",
                infinite     = "Permanent",
            },

            -- 框架自动推断的技能类型徽章
            badges = {
                active  = "Active",
                passive = "Passive",
                toggle  = "Toggle",
                aoe     = "AoE",
                sub     = "Sub-skill",
            },

            -- 范围形状标签
            aoe_types = {
                circle = "Circle",
                cone   = "Cone",
                line   = "Line",
                self   = "Self",
            },

            -- 触发器时机前缀（模板自动拼装为【xxx】）
            triggers = {
                events = {
                    onhitother    = "On Hit",
                    onattackother = "On Attack",
                    attacked      = "When Attacked",
                    killed        = "On Kill",
                    equip         = "On Equip",
                    unequip       = "On Unequip",
                    death         = "On Death",
                    locomote      = "While Moving",
                },
                actions = {
                    CHOP    = "On Chop",
                    MINE    = "On Mine",
                    DIG     = "On Dig",
                    HAMMER  = "On Hammer",
                    PICK    = "On Pick",
                    HARVEST = "On Harvest",
                    COOK    = "On Cook",
                    BUILD   = "On Build",
                },
            },

            -- Effect 属性修饰器字典（供卡片底部 TraitsPanel 自动生成词条）
            mods = {
                -- Combat & Defense
                atk          = "Attack Damage",
                dmg_taken    = "Damage Taken",
                lifesteal    = "Lifesteal",
                hit_freeze   = "Freeze Attacker on Hit",
                hit_shield   = "Forcefield Chance on Hit",
                fire_dmg     = "Fire Damage Taken",

                -- Movement & Utility
                spd          = "Movement Speed",
                beefalo      = "Beefalo Domestication Rate",
                craft_half   = "Half Crafting Cost Chance",

                -- Survival & Environment
                sanity_regen = "Sanity Regen",
                heat_ins     = "Summer Insulation",
                cold_ins     = "Winter Insulation",
                light        = "Light Radius",
                no_temp_rise = "Prevent Overheating",
                no_temp_drop = "Prevent Freezing",

                -- Status Immunities
                no_burn      = "Burn Immunity",
                no_freeze    = "Freeze Immunity",
                no_sleep     = "Sleep Immunity",
                no_pin       = "Pin Immunity",

                -- Common formats
                res_regen    = "{res} Regen",
                res_drain    = "{res} Drain",
                per_sec      = "{val}/s",
            },
            formats = {
                require_tag = "Requires {tag}",
            },
        },
    },

    -- =========================================================
    -- 3. 实体词条占位桶（由业务侧 config.strings.en 深度合并覆盖）
    -- =========================================================
    STATES    = {},
    SKILLS    = {},
    EFFECTS   = {},
    TAGS      = {},
}
