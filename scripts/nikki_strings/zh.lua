-- scripts/nikki_strings/zh.lua
-- 框架内置简体中文兜底语言包
return {
    -- 游戏内运行时 UI 提示
    UI        = {
        RANGE_TOGGLE = "切换范围指示器",
        WHEEL = {
            LABEL = "{name}\n({info})",
            COST  = "{amount} {res}",
            CD    = "{cd}秒 冷却",
            SEP   = " · ",
        },
        FAIL = {
            ON_COOLDOWN         = "冷却中：{remaining}秒",
            NOT_ENOUGH_RESOURCE = "{res}不足",
            -- MISSING_TAG      = "缺少必要条件", -- 按需在业务侧覆盖
        },
    },
    -- 百科界面模板字典
    WIKI      = {
        labels = {
            cost         = "消耗",
            cd           = "冷却",
            aoe          = "区域",
            radiusSuffix = "半径 ",
            needPrefix   = "需",
            duration     = "持续时间",
            stack        = "最大层数",
            seconds      = "{val}秒",
            layers       = "{val}层",
            infinite     = "常驻",
        },
        badges = {
            passive = "被动", -- Passive
            toggle  = "切换", -- Toggle
            wheel   = "轮盘", -- Wheel
            action  = "动作", -- Action
            aoe     = "范围", -- AoE
        },
        aoe = {
            anchors = {
                point = "目标点",
                self  = "自身",
                dir   = "朝向",
            },
            shapes = {
                circle = "圆形",
                cone   = "扇形",
                line   = "直线",
            },
            combos = {
                point_circle = "指定位置",
                point_cone   = "目标扇形",
                self_circle  = "自身周围",
                self_cone    = "自身扇形",
                dir_line     = "前方直线",
                dir_cone     = "前方扇形",
            },
        },
        formats = {
            require_tag = "要求 {tag}",
            res_regen   = "{res}回复",
            res_drain   = "{res}消耗",
            per_sec     = "{val}/秒",
        },
        source_templates = {
            recipe           = "制作栏制作（{level}）",
            recipe_blueprint = "学习蓝图后制作",
            cook             = "烹饪锅烹饪",
            drop             = "击败 [item:{target}] 掉落",
            drop_count       = "击败 [item:{target}] 掉落 {count} 个",
            drop_chance      = "击败 [item:{target}] 有 {chance}% 概率掉落",
            drop_blueprint   = "击败 [item:{target}] 掉落蓝图",
            loot             = "开启 [item:{target}] 获得",
            loot_chance      = "开启 [item:{target}] 有 {chance}% 概率获得",
            loot_blueprint   = "开启 [item:{target}] 有 {chance}% 概率获得蓝图",
            exchange         = "在 [item:{station}] 处兑换",
        },
    },
    -- 核心实体与机制词条（业务侧同名表直接合并扩展）
    STATES    = {},
    SKILLS    = {},
    EFFECTS   = {},
    ITEMS     = {},
    TAGS      = {
        fireimmune = {
            name = "点燃免疫",
        },
        preparedfood = {
            name = "烹饪锅料理",
        },
        meat = {
            name = "肉类",
        },
        rangedweapon = {
            name = "远程武器",
        },
    },
    RESOURCES = {
        health = "生命值",
        sanity = "理智值",
        hunger = "饥饿值",
    },
    TRIGGERS  = {
        events = {
            onhitother     = "攻击命中",
            attacked       = "受到攻击",
            equip          = "装备",
            unequip        = "卸下",
            death          = "死亡",
            locomote       = "移动",
            oneat          = { name = "进食" },
            newstate       = { name = "状态切换" },
            fishingcollect = { name = "陆钓上鱼" },
            fishcaught     = { name = "海钓上鱼" },
            finishedwork   = { name = "完成工作" }, -- 全局中性兜底
        },
        actions = {
            CHOP    = "砍伐时",
            MINE    = "开采时",
            DIG     = "挖掘时",
            HAMMER  = "锤击时",
            PICK    = "采集时",
            HARVEST = "收获时",
            COOK    = "烹饪时",
            BUILD   = "建造时",
        },
    },
    MODS      = {
        -- 战斗与防御
        atk = {
            name = "攻击倍率",
        },
        dmg_taken = {
            name = "承伤倍率",
        },
        lifesteal = {
            name = "攻击吸血",
            desc = "造成伤害时按比例回复自身生命值",
        },
        hit_freeze = {
            name = "受击施加冰冻",
            desc = "受到攻击时对攻击者施加冰冻层数",
        },
        hit_shield = {
            name = "受击触发护盾",
            desc = "受到攻击时生成力场护盾的概率",
        },
        fire_dmg = {
            name = "火焰承伤倍率",
            desc = "受到的火焰伤害倍率",
        },

        -- 移动与交互
        spd = {
            name = "移速倍率",
        },
        beefalo = {
            name = "训牛效率",
            desc = "加快皮弗娄牛驯化速度",
        },
        craft_half = {
            name = "制作减半",
            desc = "制作物品时，消耗材料减半的概率",
        },

        -- 生存与环境
        sanity_regen = {
            name = "理智恢复",
            desc = "理智回复速率，在启蒙地带会自动反转",
        },
        heat_ins = {
            name = "隔热",
            desc = "延缓高温环境下的体温上升速率",
        },
        cold_ins = {
            name = "保暖",
        },
        light = {
            name = "光照",
            desc = "数值为照明半径，自动调整对应光照参数",
        },
        no_temp_rise = {
            name = "体温永不上升",
        },
        no_temp_drop = {
            name = "体温永不下降",
        },

        -- 状态免疫
        no_burn = {
            name = "免疫着火",
        },
        no_freeze = {
            name = "免疫冰冻",
        },
        no_sleep = {
            name = "免疫催眠",
        },
        no_pin = {
            name = "免疫禁锢",
        },
    },
}
