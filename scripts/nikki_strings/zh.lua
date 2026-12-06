-- scripts/nikki_strings/zh.lua
-- 框架内置简体中文兜底语言包
return {
    -- =========================================================
    -- 1. 公共基础资源兜底
    -- =========================================================
    RESOURCES = {
        health = "生命值",
        sanity = "理智值",
        hunger = "饥饿值",
    },
    -- =========================================================
    -- 2. 框架内置 UI 文案（运行时提示 + 百科渲染字典）
    -- =========================================================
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
            MISSING_TAG         = nil,
        },
        -- 百科与技能卡片模板字典
        WIKI = {
            labels = {
                cost         = "消耗",
                cd           = "冷却",
                aoe          = "范围",
                radiusSuffix = "半径 ",
                needPrefix   = "需",
                duration     = "持续时间",
                stack        = "最大层数",
                seconds      = "{val}秒",
                layers       = "{val}层",
                infinite     = "常驻",
            },
            badges = {
                active  = "主动",
                passive = "被动",
                toggle  = "切换",
                aoe     = "范围",
                sub     = "派生",
            },
            aoe_types = {
                circle = "圆形",
                cone   = "扇形",
                line   = "直线",
                self   = "自身",
            },
            triggers = {
                events = {
                    onhitother    = "攻击命中时",
                    onattackother = "发起攻击时",
                    attacked      = "受到攻击时",
                    killed        = "击杀目标时",
                    equip         = "装备时",
                    unequip       = "卸下时",
                    death         = "死亡时",
                    locomote      = "移动时",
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
            mods = {
                -- 战斗与防御
                atk          = "攻击倍率",
                dmg_taken    = "承受倍率",
                lifesteal    = "攻击吸血",
                hit_freeze   = "受击施加冰冻",
                hit_shield   = "受击触发力场护盾",
                fire_dmg     = "火焰伤害承受",

                -- 移动与交互
                spd          = "移动速度",
                beefalo      = "皮弗娄牛驯化速度",
                craft_half   = "制作材料减半概率",

                -- 生存与环境
                sanity_regen = "理智恢复",
                heat_ins     = "夏季隔热",
                cold_ins     = "冬季防寒",
                light        = "光照半径",
                no_temp_rise = "体温不会上升",
                no_temp_drop = "体温不会下降",

                -- 状态免疫
                no_burn      = "免疫着火",
                no_freeze    = "免疫冰冻",
                no_sleep     = "免疫催眠",
                no_pin       = "免疫禁锢",

                -- 通用格式（保留供 regen / drain 格式化使用）
                res_regen    = "{res}恢复",
                res_drain    = "{res}消耗",
                per_sec      = "{val}/秒",
            },
            formats = {
                require_tag = "需{tag}",
            },
        },
    },

    -- =========================================================
    -- 3. 实体词条占位桶（由业务侧 config.strings.zh 深度合并覆盖）
    -- =========================================================
    STATES    = {},
    SKILLS    = {},
    EFFECTS   = {},
    TAGS      = {},
}
