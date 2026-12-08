-- scripts/configs/default_wiki_config.lua
local NON_PLAYER_FOODTYPES = {
    ELEMENTAL = true,
    WOOD      = true,
    GEARS     = true,
    ROUGHAGE  = true,
    BURNT     = true,
}

local function IsPlayerEdible(cmp)
    return cmp ~= nil and (cmp.foodtype == nil or not NON_PLAYER_FOODTYPES[cmp.foodtype])
end

return {
    output    = {
        meta    = "nikki_meta.json",
        locales = "nikki_locales.json",
    },

    skills    = { skip = {} },
    effects   = { skip = {} },
    states    = { skip = {} },
    resources = { skip = {} },
    modifiers = { skip = {} },
    tags      = {
        hidden = {},
    },
    items     = {
        list = {},
        rules = {
            tags = {
                "structure", "preparedfood", "meat", "gem", "rangedweapon",
            },
            category_rules = {
                { tag = "structure",                                                     category = "structure" },
                {
                    component = "weapon",
                    fn = function(inst) return inst.components.tool == nil end,
                    category = "weapon",
                },
                { component = "equippable",                                              category = "equipment" },
                { fn = function(inst) return IsPlayerEdible(inst.components.edible) end, category = "food" },
            },
            components = {
                -- 基础数值与消耗
                stackable     = { "maxsize" },
                perishable    = { "perishtime" },
                tradable      = { "goldvalue" },
                fueled        = { "accepting", "maxfuel" },
                finiteuses    = { "total" },
                container     = function(cmp)
                    local slots = cmp.GetNumSlots and cmp:GetNumSlots() or cmp.numslots
                    return slots and slots > 0 and { numslots = slots } or false
                end,

                -- 食物与治疗
                edible        = function(cmp)
                    if not IsPlayerEdible(cmp) then return false end
                    return {
                        healthvalue = cmp.healthvalue,
                        hungervalue = cmp.hungervalue,
                        sanityvalue = cmp.sanityvalue,
                        foodtype    = cmp.foodtype,
                    }
                end,
                healer        = { "health" },

                -- 攻防属性
                weapon        = function(cmp)
                    return {
                        damage      = cmp.damage,
                        attackrange = cmp.attackrange,
                        stimuli     = cmp.stimuli or false,
                    }
                end,
                planardamage  = { "basedamage" },
                armor         = { "maxcondition", "absorb_percent" },
                planardefense = { "basedefense" },

                -- 穿戴与环境抗性
                equippable    = function(cmp)
                    local out = { equipslot = cmp.equipslot }
                    if cmp.walkspeedmult and cmp.walkspeedmult ~= 1 then
                        out.walkspeedmult = cmp.walkspeedmult
                    end
                    if cmp.dapperness and cmp.dapperness ~= 0 then
                        out.dapperness = cmp.dapperness
                    end
                    return out
                end,
                insulator     = function(cmp)
                    if (cmp.insulation or 0) <= 0 then return false end
                    return {
                        type  = cmp.type or "winter",
                        value = cmp.insulation,
                    }
                end,
                waterproofer  = function(cmp)
                    if (cmp.effectiveness or 0) <= 0 then return false end
                    return { effectiveness = cmp.effectiveness }
                end,
            },
            sources = {
                recipe = true,
                cook   = true,
            },
        },
    },
}
