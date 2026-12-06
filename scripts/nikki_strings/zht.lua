-- scripts/nikki_strings/zh.lua
-- 框架內置簡體中文兜底語言包
return {
    -- =========================================================
    -- 1. 公共基礎資源兜底
    -- =========================================================
    RESOURCES = {
        health = "生命值",
        sanity = "理智值",
        hunger = "飢餓值",
    },
    -- =========================================================
    -- 2. 框架內置 UI 文案（運行時提示 + 百科渲染字典）
    -- =========================================================
    UI = {
        RANGE_TOGGLE = "切換範圍指示器",
        WHEEL = {
            LABEL = "{name}\n({info})",
            COST  = "{amount} {res}",
            CD    = "{cd}秒 冷卻",
            SEP   = " · ",
        },
        FAIL = {
            ON_COOLDOWN         = "冷卻中：{remaining}秒",
            NOT_ENOUGH_RESOURCE = "{res}不足",
            MISSING_TAG         = nil,
        },
        -- 百科與技能卡片模闆字典
        WIKI = {
            labels = {
                cost         = "消耗",
                cd           = "冷卻",
                aoe          = "範圍",
                radiusSuffix = "半徑 ",
                needPrefix   = "需",
                duration     = "持續時間",
                stack        = "最大層數",
                seconds      = "{val}秒",
                layers       = "{val}層",
                infinite     = "常駐",
            },
            badges = {
                active  = "主動",
                passive = "被動",
                toggle  = "切換",
                aoe     = "範圍",
                sub     = "派生",
            },
            aoe_types = {
                circle = "圓形",
                cone   = "扇形",
                line   = "直線",
                self   = "自身",
            },
            triggers = {
                events = {
                    onhitother    = "攻擊命中時",
                    onattackother = "髮起攻擊時",
                    attacked      = "受到攻擊時",
                    killed        = "擊殺目標時",
                    equip         = "裝備時",
                    unequip       = "卸下時",
                    death         = "死亡時",
                    locomote      = "移動時",
                },
                actions = {
                    CHOP    = "砍伐時",
                    MINE    = "開採時",
                    DIG     = "挖掘時",
                    HAMMER  = "錘擊時",
                    PICK    = "採集時",
                    HARVEST = "收獲時",
                    COOK    = "烹飪時",
                    BUILD   = "建造時",
                },
            },
            mods = {
                -- 戰鬥與防禦
                atk          = "攻擊傷害",
                dmg_taken    = "承受傷害",
                lifesteal    = "攻擊吸血",
                hit_freeze   = "受擊施加冰凍",
                hit_shield   = "受擊觸髮力場護盾",
                fire_dmg     = "火焰傷害承受",

                -- 移動與交互
                spd          = "移動速度",
                beefalo      = "皮弗婁牛馴化速度",
                craft_half   = "製作材料減半概率",

                -- 生存與環境
                sanity_regen = "理智恢複",
                heat_ins     = "夏季隔熱",
                cold_ins     = "冬季防寒",
                light        = "光照半徑",
                no_temp_rise = "體溫不會上昇",
                no_temp_drop = "體溫不會下降",

                -- 狀態免疫
                no_burn      = "免疫着火",
                no_freeze    = "免疫冰凍",
                no_sleep     = "免疫催眠",
                no_pin       = "免疫禁錮",

                -- 通用格式（保留供 regen / drain 格式化使用）
                res_regen    = "{res}恢複",
                res_drain    = "{res}消耗",
                per_sec      = "{val}/秒",
            },
            formats = {
                require_tag = "需{tag}",
            },
        },
    },

    -- =========================================================
    -- 3. 實體詞條佔位桶（由業務側 config.strings.zh 深度合並覆蓋）
    -- =========================================================
    STATES  = {},
    SKILLS  = {},
    EFFECTS = {},
    TAGS = {},
}