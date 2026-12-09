-- scripts/nikki_strings/en.lua
-- Built-in English fallback language pack for the framework
return {
    -- In-game runtime UI prompts
    UI        = {
        RANGE_TOGGLE = "Toggle Range Indicator",
        WHEEL = {
            LABEL = "{name}\n({info})",
            COST  = "{amount} {res}",
            CD    = "{cd}s CD",
            SEP   = " · ",
        },
        FAIL = {
            ON_COOLDOWN         = "On Cooldown: {remaining}s",
            NOT_ENOUGH_RESOURCE = "Not enough {res}",
            -- MISSING_TAG      = "Missing required condition", -- Override on business side as needed
        },
    },
    -- Wiki interface template dictionary
    WIKI      = {
        labels = {
            cost         = "Cost",
            cd           = "Cooldown",
            aoe          = "Area",
            radiusSuffix = "Radius ",
            needPrefix   = "Req. ",
            duration     = "Duration",
            stack        = "Max Stacks",
            seconds      = "{val}s",
            layers       = "{val} stacks",
            infinite     = "Permanent",
        },
        badges = {
            passive = "Passive",
            toggle  = "Toggle",
            wheel   = "Wheel",
            action  = "Action",
            aoe     = "AoE",
        },
        aoe = {
            anchors = {
                point = "Target Point",
                self  = "Self",
                dir   = "Direction",
            },
            shapes = {
                circle = "Circle",
                cone   = "Cone",
                line   = "Line",
            },
            combos = {
                point_circle = "Target Area",
                point_cone   = "Target Cone",
                self_circle  = "Around Self",
                self_cone    = "Self Cone",
                dir_line     = "Forward Line",
                dir_cone     = "Forward Cone",
            },
        },
        formats = {
            require_tag = "Requires {tag}",
            res_regen   = "{res} Regen",
            res_drain   = "{res} Drain",
            per_sec     = "{val}/s",
            range       = "{base} ~ {max}",
        },
        source_templates = {
            recipe   = "Crafted via Crafting Menu ({level})",
            cook     = "Cooked in Crock Pot",
            craft    = "Obtained by crafting [item:{target}]",
            drop     = "Dropped by defeating [item:{target}]",
            loot     = "Obtained by opening [item:{target}]",
            exchange = "Exchanged at [item:{station}]",
        },

        -- 2. Modifiers (automatically concatenated in fixed order when corresponding fields exist)
        source_modifiers = {
            count     = "x{count}",
            blueprint = "Blueprint",
            chance    = " ({chance}% chance)",
            separator = " + ",
        },
        categories = {
            structure = "Structures",
            equipment = "Equipment",
            weapon    = "Weapons",
            food      = "Food",
            basic     = "Basic Materials",
            other     = "Other",
        },
        -- Component attribute field dictionary (1:1 aligned with default_wiki_config.components)
        stats = {
            -- Basic values & consumption
            stackable = {
                maxsize = "Max Stack",
            },
            perishable = {
                perishtime = "Spoil Time",
            },
            tradable = {
                goldvalue = "Trade Value",
            },
            fueled = {
                _label    = "Fuel",
                accepting = "Refillable",
                maxfuel   = "Max Fuel",
            },
            finiteuses = {
                total = "Uses",
            },
            container = {
                numslots = "Capacity",
            },

            -- Food & healing
            edible = {
                _label      = "Edible",
                healthvalue = "Health",
                hungervalue = "Hunger",
                sanityvalue = "Sanity",
                foodtype    = "Food Type",
                _foodtype   = {
                    GENERIC  = "Generic",
                    MEAT     = "Meat",
                    VEGGIE   = "Veggie",
                    HORRIBLE = "Horrible",
                    INSECT   = "Insect",
                    SEEDS    = "Seeds",
                    BERRY    = "Berry",
                    GOODIES  = "Goodies",
                    MONSTER  = "Monster",
                },
            },
            healer = {
                _label = "Healing",
                health = "Health",
            },

            -- Combat stats
            weapon = {
                _label      = "Weapon",
                damage      = "Damage",
                attackrange = "Attack Range",
                stimuli     = "Effect",
                _stimuli    = {
                    electric = "Electric",
                    fire     = "Fire",
                    darkness = "Shadow",
                },
            },
            planardamage = {
                _label     = "Planar Damage",
                basedamage = "Base Value",
            },
            armor = {
                _label         = "Armor",
                maxcondition   = "Durability",
                absorb_percent = "Damage Reduction",
            },
            planardefense = {
                _label      = "Planar Defense",
                basedefense = "Base Value",
            },

            -- Equipment & environmental resistance
            equippable = {
                _label        = "Equipment",
                equipslot     = "Slot",
                walkspeedmult = "Move Speed",
                dapperness    = "Sanity Gain",
                _equipslot    = {
                    hands = "Hands",
                    head  = "Head",
                    body  = "Body",
                    neck  = "Neck",
                    back  = "Back",
                    waist = "Waist",
                    feet  = "Feet",
                },
            },
            insulator = {
                _type = {
                    winter = "Cold Insulation",
                    summer = "Heat Insulation",
                },
            },
            waterproofer = {
                effectiveness = "Waterproofing",
            },
        },

    },
    -- Core entity & mechanic entries (merged and extended directly by business-side tables of the same name)
    STATES    = {},
    SKILLS    = {},
    EFFECTS   = {},
    ITEMS     = {
        [CHARACTER_INGREDIENT.HEALTH]     = "Health",
        [CHARACTER_INGREDIENT.MAX_HEALTH] = "Max Health",
        [CHARACTER_INGREDIENT.SANITY]     = "Sanity",
        [CHARACTER_INGREDIENT.MAX_SANITY] = "Max Sanity",
        [CHARACTER_INGREDIENT.OLDAGE]     = "Age",
    },
    TAGS      = {
        fireimmune = {
            name = "Fire Immune",
        },
        preparedfood = {
            name = "Crock Pot Dish",
        },
        meat = {
            name = "Meat",
        },
        rangedweapon = {
            name = "Ranged Weapon",
        },
        structure = {
            name = "Structure",
        }
    },
    RESOURCES = {
        health = "Health",
        sanity = "Sanity",
        hunger = "Hunger",
    },
    TRIGGERS  = {
        events = {
            onhitother     = "On Hit",
            attacked       = "When Attacked",
            equip          = "On Equip",
            unequip        = "On Unequip",
            death          = "On Death",
            locomote       = "On Move",
            oneat          = { name = "On Eat" },
            newstate       = { name = "On State Change" },
            fishingcollect = { name = "On Pond Catch" },
            fishcaught     = { name = "On Ocean Catch" },
            finishedwork   = { name = "On Work Finished" }, -- Global neutral fallback
        },
        actions = {
            CHOP    = "When Chopping",
            MINE    = "When Mining",
            DIG     = "When Digging",
            HAMMER  = "When Hammering",
            PICK    = "When Picking",
            HARVEST = "When Harvesting",
            COOK    = "When Cooking",
            BUILD   = "When Building",
        },
    },
    MODS      = {
        -- Combat & defense
        atk = {
            name = "Attack Multiplier",
        },
        dmg_taken = {
            name = "Damage Taken Multiplier",
        },
        lifesteal = {
            name = "Lifesteal",
            desc = "Restores Health proportional to damage dealt",
        },
        hit_freeze = {
            name = "Freeze on Hit",
            desc = "Applies freeze stacks to attackers when hit",
        },
        hit_shield = {
            name = "Shield on Hit",
            desc = "Chance to generate a forcefield shield when hit",
        },
        fire_dmg = {
            name = "Fire Damage Multiplier",
            desc = "Multiplier for incoming fire damage",
        },

        -- Movement & interaction
        spd = {
            name = "Move Speed Multiplier",
        },
        beefalo = {
            name = "Beefalo Taming Efficiency",
            desc = "Increases Beefalo domestication speed",
        },
        craft_half = {
            name = "Half-Cost Crafting",
            desc = "Chance to halve ingredient costs when crafting",
        },

        -- Survival & environment
        sanity_regen = {
            name = "Sanity Regen",
            desc = "Sanity regeneration rate; automatically inverted in Lunacy zones",
        },
        heat_ins = {
            name = "Heat Insulation",
            desc = "Slows body temperature rise in hot environments",
        },
        cold_ins = {
            name = "Cold Insulation",
        },
        light = {
            name = "Illumination",
            desc = "Value represents light radius; lighting parameters adjust automatically",
        },
        no_temp_rise = {
            name = "Overheating Immunity",
        },
        no_temp_drop = {
            name = "Freezing Immunity",
        },

        -- Status immunities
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