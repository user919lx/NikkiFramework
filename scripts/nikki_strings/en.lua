-- scripts/nikki_strings/en.lua
-- 框架内置英文兜底语言包（同时作为所有语种缺省键值的基准回退）
return {
    -- 游戏内运行时 UI 提示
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
            -- MISSING_TAG      = "Missing required condition", -- 按需在业务侧覆盖
        },
    },

    -- 百科界面模板字典
    WIKI      = {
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
        badges = {
            -- active  = "Active", <-- 删除这一行
            passive = "Passive",
            toggle  = "Toggle",
            wheel   = "Wheel",
            action  = "Action",
            aoe     = "AoE",
        },
        aoe_types = {
            circle = "Circle",
            cone   = "Cone",
            line   = "Line",
            self   = "Self",
        },
        formats = {
            require_tag = "Requires {tag}",
        },
    },

    -- 核心实体与机制词条（业务侧同名表直接合并扩展）
    STATES    = {},
    SKILLS    = {},
    EFFECTS   = {},
    ITEMS     = {},

    RESOURCES = {
        health = "Health",
        sanity = "Sanity",
        hunger = "Hunger",
    },
    TAGS = {
        fireimmune = {
            name = "Ignition Immune",
        },
        preparedfood = {
            name = "Crock Pot Food",
        },
        meat = {
            name = "Meat",
        },
        rangedweapon = {
            name = "Ranged Weapon",
        },
    },
    TRIGGERS  = {
        events = {
            onhitother = "On Hit",
            attacked   = "When Attacked",
            equip      = "On Equip",
            unequip    = "On Unequip",
            death      = "On Death",
            locomote   = "While Moving",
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

    MODS      = {
        -- Combat & Defense
        atk = {
            name = "Attack Multiplier",
        },
        dmg_taken = {
            name = "Damage Taken Multiplier",
        },
        lifesteal = {
            name = "Lifesteal",
            desc = "Restores health proportional to damage dealt",
        },
        hit_freeze = {
            name = "Freeze Attacker on Hit",
            desc = "Applies freeze stacks to attackers when hit",
        },
        hit_shield = {
            name = "Shield Chance on Hit",
            desc = "Chance to generate a forcefield shield when hit",
        },
        fire_dmg = {
            name = "Fire Damage Taken Multiplier",
            desc = "Multiplier for incoming fire damage",
        },

        -- Movement & Utility
        spd = {
            name = "Movement Speed Multiplier",
        },
        beefalo = {
            name = "Beefalo Taming Efficiency",
            desc = "Accelerates Beefalo domestication speed",
        },
        craft_half = {
            name = "Half-Cost Crafting",
            desc = "Chance to halve ingredient consumption when crafting",
        },

        -- Survival & Environment
        sanity_regen = {
            name = "Sanity Regen",
            desc = "Sanity regeneration rate; automatically reverses in lunar enlightenment zones",
        },
        heat_ins = {
            name = "Heat Insulation",
            desc = "Slows down temperature rise in hot environments",
        },
        cold_ins = {
            name = "Cold Insulation",
        },
        light = {
            name = "Illumination",
            desc = "Value sets light radius and automatically adjusts lighting parameters",
        },
        no_temp_rise = {
            name = "Prevent Overheating",
        },
        no_temp_drop = {
            name = "Prevent Freezing",
        },

        -- Status Immunities
        no_burn = {
            name = "Burn Immunity",
        },
        no_freeze = {
            name = "Freeze Immunity",
        },
        no_sleep = {
            name = "Sleep Immunity",
        },
        no_pin = {
            name = "Pin Immunity",
        },
    },
}