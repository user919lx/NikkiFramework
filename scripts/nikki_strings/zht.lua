return {
    -- 遊戲內運行時 UI 提示
    UI        = {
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
            -- MISSING_TAG      = "缺少必要條件", -- 按需在業務側覆蓋
        },
    },
    -- 百科界麵模闆字典
    WIKI      = {
        labels = {
            cost         = "消耗",
            cd           = "冷卻",
            aoe          = "區域",
            radiusSuffix = "半徑 ",
            needPrefix   = "需",
            duration     = "持續時間",
            stack        = "最大層數",
            seconds      = "{val}秒",
            layers       = "{val}層",
            infinite     = "常駐",
        },
        badges = {
            passive = "被動", -- Passive
            toggle  = "切換", -- Toggle
            wheel   = "輪盤", -- Wheel
            action  = "動作", -- Action
            aoe     = "範圍", -- AoE
        },
        aoe = {
            anchors = {
                point = "目標點",
                self  = "自身",
                dir   = "朝向",
            },
            shapes = {
                circle = "圓形",
                cone   = "扇形",
                line   = "直線",
            },
            combos = {
                point_circle = "指定位置",
                point_cone   = "目標扇形",
                self_circle  = "自身週圍",
                self_cone    = "自身扇形",
                dir_line     = "前方直線",
                dir_cone     = "前方扇形",
            },
        },
        formats = {
            require_tag = "要求 {tag}",
            res_regen   = "{res}回複",
            res_drain   = "{res}消耗",
            per_sec     = "{val}/秒",
            range       = "{base} ~ {max}",
        },
        source_templates = {
            recipe   = "製作欄製作（{level}）",
            cook     = "烹飪鍋烹飪",
            craft    = "製作 [item:{target}] 後獲得",
            drop     = "擊敗 [item:{target}] 掉落",
            loot     = "開啟 [item:{target}] 獲得",
            exchange = "在 [item:{station}] 處兌換",
        },

        -- 2. 修飾片段（存在對應字段時自動拼接，順序固定）
        source_modifiers = {
            count     = "{count} 個",
            blueprint = "藍圖",
            chance    = "（{chance}% 概率）",
            separator = " + ",
        },
        categories = {
            structure = "建築",
            equipment = "裝備",
            weapon    = "武器",
            food      = "食物",
            basic     = "基礎材料",
            other     = "其他",
        },
        -- 組件屬性字段字典（1:1 對齊 default_wiki_config.components）
        stats = {
            -- 基礎數值與消耗
            stackable = {
                maxsize = "堆疊上限",
            },
            perishable = {
                perishtime = "保質期",
            },
            tradable = {
                goldvalue = "交易價值",
            },
            fueled = {
                _label    = "燃料",
                accepting = "可補充",
                maxfuel   = "上限",
            },
            finiteuses = {
                total = "使用次數",
            },
            container = {
                numslots = "容量",
            },

            -- 食物與治療
            edible = {
                _label      = "食用",
                healthvalue = "生命",
                hungervalue = "飢餓",
                sanityvalue = "理智",
                foodtype    = "類型",
                _foodtype   = {
                    GENERIC  = "通用",
                    MEAT     = "肉類",
                    VEGGIE   = "蔬菜",
                    HORRIBLE = "怪異食物",
                    INSECT   = "昆蟲",
                    SEEDS    = "種子",
                    BERRY    = "漿果",
                    GOODIES  = "零食甜品",
                    MONSTER  = "怪物肉",
                },
            },
            healer = {
                _label = "治療",
                health = "生命",
            },

            -- 攻防屬性
            weapon = {
                _label      = "武器",
                damage      = "攻擊力",
                attackrange = "攻擊距離",
                stimuli     = "特效",
                _stimuli    = {
                    electric = "電擊",
                    fire     = "灼燒",
                    darkness = "暗影",
                },
            },
            planardamage = {
                _label     = "位麵傷害",
                basedamage = "基礎值",
            },
            armor = {
                _label         = "護甲",
                maxcondition   = "耐久",
                absorb_percent = "減傷率",
            },
            planardefense = {
                _label      = "位麵防禦",
                basedefense = "基礎值",
            },

            -- 穿戴與環境抗性
            equippable = {
                _label        = "裝備",
                equipslot     = "部位",
                walkspeedmult = "移速加成",
                dapperness    = "理智回複",
                _equipslot    = {
                    hands = "手持",
                    head  = "頭部",
                    body  = "身體",
                    neck  = "頸部",
                    back  = "背部",
                    waist = "腰部",
                    feet  = "腳部",
                },
            },
            insulator = {
                _type = {
                    winter = "保暖",
                    summer = "隔熱",
                },
            },
            waterproofer = {
                effectiveness = "防水",
            },
        },

    },
    -- 核心實體與機製詞條（業務側同名表直接合並擴展）
    STATES    = {},
    SKILLS    = {},
    EFFECTS   = {},
    ITEMS     = {
        [CHARACTER_INGREDIENT.HEALTH]     = "生命值",
        [CHARACTER_INGREDIENT.MAX_HEALTH] = "最大生命值",
        [CHARACTER_INGREDIENT.SANITY]     = "理智值",
        [CHARACTER_INGREDIENT.MAX_SANITY] = "最大理智值",
        [CHARACTER_INGREDIENT.OLDAGE]     = "年齡",
    },
    TAGS      = {
        fireimmune = {
            name = "點燃免疫",
        },
        preparedfood = {
            name = "烹飪鍋料理",
        },
        meat = {
            name = "肉類",
        },
        rangedweapon = {
            name = "遠程武器",
        },
        structure = {
            name = "建築物",
        }
    },
    RESOURCES = {
        health = "生命值",
        sanity = "理智值",
        hunger = "飢餓值",
    },
    TRIGGERS  = {
        events = {
            onhitother     = "攻擊命中",
            attacked       = "受到攻擊",
            equip          = "裝備",
            unequip        = "卸下",
            death          = "死亡",
            locomote       = "移動",
            oneat          = { name = "進食" },
            newstate       = { name = "狀態切換" },
            fishingcollect = { name = "陸釣上魚" },
            fishcaught     = { name = "海釣上魚" },
            finishedwork   = { name = "完成工作" }, -- 全局中性兜底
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
    MODS      = {
        -- 戰鬥與防禦
        atk = {
            name = "攻擊倍率",
        },
        dmg_taken = {
            name = "承傷倍率",
        },
        lifesteal = {
            name = "攻擊吸血",
            desc = "造成傷害時按比例回複自身生命值",
        },
        hit_freeze = {
            name = "受擊施加冰凍",
            desc = "受到攻擊時對攻擊者施加冰凍層數",
        },
        hit_shield = {
            name = "受擊觸髮護盾",
            desc = "受到攻擊時生成力場護盾的概率",
        },
        fire_dmg = {
            name = "火焰承傷倍率",
            desc = "受到的火焰傷害倍率",
        },

        -- 移動與交互
        spd = {
            name = "移速倍率",
        },
        beefalo = {
            name = "訓牛效率",
            desc = "加快皮弗婁牛馴化速度",
        },
        craft_half = {
            name = "製作減半",
            desc = "製作物品時，消耗材料減半的概率",
        },

        -- 生存與環境
        sanity_regen = {
            name = "理智回複",
            desc = "理智回複速率，在啟蒙地帶會自動反轉",
        },
        heat_ins = {
            name = "隔熱",
            desc = "延緩高溫環境下的體溫上昇速率",
        },
        cold_ins = {
            name = "保暖",
        },
        light = {
            name = "光照",
            desc = "數值爲照明半徑，自動調整對應光照參數",
        },
        no_temp_rise = {
            name = "體溫永不上昇",
        },
        no_temp_drop = {
            name = "體溫永不下降",
        },

        -- 狀態免疫
        no_burn = {
            name = "免疫着火",
        },
        no_freeze = {
            name = "免疫冰凍",
        },
        no_sleep = {
            name = "免疫催眠",
        },
        no_pin = {
            name = "免疫禁錮",
        },
    },
}
