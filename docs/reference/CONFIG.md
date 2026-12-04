# Config 配置手册

`config` 是框架的顶层配置文件，在 `modmain.lua` 中通过 `NikkiFrameworkManager.Init(config, env)` 传入。

## 顶层字段概览

| 字段               | 类型   | 必填 | 说明                                                                             |
| :----------------- | :----- | :--- | :------------------------------------------------------------------------------- |
| `defs`             | table  | 是   | 数据源文件路径                                                                   |
| `apply_to`         | table  | 是   | 组件装配目标                                                                     |
| `custom_resources` | table  | 否   | 自定义资源注册                                                                   |
| `custom_modifiers` | table  | 否   | 自定义属性修饰器注册                                                             |
| `lang`             | string | 否   | 目标语言代码（`"zh"` / `"zht"` / `"en"`），自动兼容 `"chs"`/`"cht"`，默认 `"zh"` |

## defs

指定 Effect、Skill、State 定义文件的位置。

**类型**：`table`

| 字段            | 类型   | 必填 | 说明                                |
| :-------------- | :----- | :--- | :---------------------------------- |
| `effect`        | string | 否   | 效果定义文件路径，不含 `.lua`       |
| `skill`         | string | 否   | 技能定义文件路径，不含 `.lua`       |
| `state`         | table  | 否   | 形态配置                            |
| `state.file`    | string | 是   | 形态定义文件路径，不含 `.lua`       |
| `state.basic`   | string | 是   | 基础形态名，所有形态继承自它        |
| `state.default` | string | 是   | 默认形态名，实体生成时的初始形态    |
| `strings`       | string | 否   | 多语言字典入口文件路径，不含 `.lua` |


**路径说明**：路径相对于 `scripts/` 目录。`"defs/effect_defs"` 对应 `scripts/defs/effect_defs.lua`。

示例：

```lua
defs = {
    effect = "defs/effect_defs",
    skill = "defs/skill_defs",
    state = {
        file = "defs/state_defs",
        basic = "basic",
        default = "default",
    }
}
```

## custom_resources

注册自定义资源，使框架能够管理该资源的读写、回复/消耗和 UI 显示。

**类型**：`table<string, ResourceConfig>`


ResourceConfig内容

| 字段                     | 类型            | 必填 | 说明                                                         |
| :----------------------- | :-------------- | :--- | :----------------------------------------------------------- |
| `component`              | table           | 是   | 服务端组件配置                                               |
| `component.name`         | string          | 是   | 组件名称，如 `"nikki_mana"`                                  |
| `component.get_current`  | string          | 否   | 获取当前值的方法名，默认 `"GetCurrent"`                      |
| `component.do_delta`     | string          | 否   | 增减值的方法名，默认 `"DoDelta"`                             |
| `component.set_regen`    | string          | 否   | 设置回复的方法名，默认 `"SetRegenMod"`                       |
| `component.remove_regen` | string          | 否   | 移除回复的方法名，默认 `"RemoveRegenMod"`                    |
| `replica`                | table           | 否   | 客户端同步配置                                               |
| `replica.get_percent`    | string          | 否   | 获取百分比的方法名，默认 `"GetPercent"`                      |
| `replica.get_max`        | string          | 否   | 获取最大值的方法名，默认 `"GetMax"`                          |
| `replica.get_rate_scale` | string          | 否   | 获取速率缩放的方法名，默认 `"GetRateScale"`                  |
| `ui`                     | boolean / table | 否   | UI 配置，`true` 表示使用默认，或传入 `{ bank, build, anim }` |

示例：
```lua
custom_resources = {
    -- 极简写法
    ["mana"] = {
        component = { name = "nikki_mana" },
        ui = true
    },
    -- 详细配置
    ["spark"] = {
        component = {
            name = "nikki_spark",
            get_current = "GetCurrent",
            do_delta = "DoDelta",
            set_regen = "SetRegenMod",
            remove_regen = "RemoveRegenMod"
        },
        replica = {
            get_percent = "GetPercent",
            get_max = "GetMax",
            get_rate_scale = "GetRateScale"
        },
        ui = { bank = "sparkbadge", build = "sparkbadge", anim = "anim" }
    }
},
```


## custom_modifiers

注册自定义属性修饰器，使 Effect 能够修改角色属性。

**类型**：`table<string, ModifierStrategy>`

### ModifierStrategy 字段

| 字段     | 类型     | 必填 | 说明                                                                                   |
| :------- | :------- | :--- | :------------------------------------------------------------------------------------- |
| `init`   | function | 否   | `function(env)` 在注册时执行一次，适合挂接 mod 级初始化，如 `env.AddComponentPostInit` |
| `apply`  | function | 是   | `function(inst, val, effect_id)` 应用修改                                              |
| `remove` | function | 是   | `function(inst, effect_id)` 移除修改                                                   |

**参数说明**：

| 参数        | 类型   | 说明                                                             |
| :---------- | :----- | :--------------------------------------------------------------- |
| `env`       | table  | mod 对应的环境对象，可调用 `env.AddComponentPostInit` 等 mod API |
| `inst`      | entity | 目标实体                                                         |
| `val`       | number | 配置表中填写的数值                                               |
| `effect_id` | string | 效果唯一标识，用于移除时匹配                                     |

示例：

```lua
custom_modifiers = {
    ["defense"] = {
        init = function(env)
            env.AddComponentPostInit("health", function(inst)
                if inst.components.health then
                    inst.components.health.externalabsorbmodifiers = inst.components.health.externalabsorbmodifiers or {}
                end
            end)
        end,
        apply = function(inst, val, effect_id)
            if inst.components.health and inst.components.health.externalabsorbmodifiers then
                inst.components.health.externalabsorbmodifiers:SetModifier(inst, val, effect_id)
            end
        end,
        remove = function(inst, effect_id)
            if inst.components.health and inst.components.health.externalabsorbmodifiers then
                inst.components.health.externalabsorbmodifiers:RemoveModifier(inst, effect_id)
            end
        end
    },
},
```

> `init` 会在自定义修饰器注册阶段执行一次，不在每次效果应用时重复触发。它主要用于在 mod 环境里注册全局监听或挂接官方 API。


### 内置修饰器

以下修饰器由框架默认配置内置，无需在 `custom_modifiers` 中注册即可直接在 Effect 的 `mods` 中使用：

| ID             | 类别      | 说明                                                                               | 叠加方式         | 取值示例                                                       |
| :------------- | :-------- | :--------------------------------------------------------------------------------- | :--------------- | :------------------------------------------------------------- |
| `atk`          | 战斗      | 攻击伤害倍率                                                                       | 叠乘             | `1.2`（造成伤害 x120%）                                        |
| `dmg_taken`    | 战斗      | 承受伤害倍率（防具结算后生效）                                                     | 叠乘             | `0.8`（承伤 x80%）、`1.3`（易伤 x130%）                        |
| `lifesteal`    | 战斗      | 攻击吸血比例（按实际结算伤害回血，对墙体/建筑无效）                                | 累加             | `0.1`（造成伤害的 10% 转化为生命）                             |
| `hit_shield`   | 战斗      | 受击概率触发内置 `forcefield` 力场护盾                                             | 累加             | `0.07`（每层 +7% 触发概率）                                    |
| `spd`          | 移动      | 移动速度倍率                                                                       | 叠乘             | `1.2`（移速 x120%）                                            |
| `heat_ins`     | 生存/环境 | 夏季隔热值                                                                         | 累加             | `120`（+120 隔热）                                             |
| `cold_ins`     | 生存/环境 | 冬季防寒值                                                                         | 累加             | `120`（+120 保暖）                                             |
| `no_temp_rise` | 生存/环境 | 锁定当前体温为上限，体温绝不上升                                                   | 布尔（任一有效） | `true`                                                         |
| `no_temp_drop` | 生存/环境 | 锁定当前体温为下限，体温绝不下降                                                   | 布尔（任一有效） | `true`                                                         |
| `sanity_regen` | 生存/环境 | 精神回复速率（每秒数值，在月岛/启蒙地带会自动正负反转）                            | 累加             | `(4 / 3) / 60`（+1.33/min，同花环）                            |
| `fire_dmg`     | 生存/环境 | 火焰伤害承受倍率                                                                   | 叠乘             | `0.5`（火焰伤害减半）、`2.0`（2 倍火伤）                       |
| `light`        | 生存/环境 | 角色自身散发光照的半径（`<= 0` 不发光，超过 `5.0` 仅继续扩大半径并锁定光强防过曝） | 取最大值         | `0`（关闭）、`0.6`（暖石）、`2.0`（魔光护符）、`5.0`（满提灯） |
| `no_burn`      | 状态免疫  | 免疫着火与引燃（生效时立即熄灭身上火焰）                                           | 布尔（任一有效） | `true`                                                         |
| `no_freeze`    | 状态免疫  | 免疫冰冻与寒冷度累积（生效时立即解冻并清零寒冷值）                                 | 布尔（任一有效） | `true`                                                         |
| `no_sleep`     | 状态免疫  | 免疫昏睡与催眠效果                                                                 | 布尔（任一有效） | `true`                                                         |
| `no_pin`       | 状态免疫  | 免疫禁锢（如钢羊浓痰，生效时立即挣脱）                                             | 布尔（任一有效） | `true`                                                         |
| `beefalo`      | 交互      | 皮弗娄牛驯化度获取速度加成                                                         | 累加             | `0.5`（驯化度获取速度 +50%）                                   |
| `craft_half`   | 资源      | 制作时概率触发素材消耗减半（向上取整，同绿宝石护符）                               | 累加             | `0.25`（25% 概率触发素材减半）                                 |

#### `light` 光照参数说明与参照

`light` 接收的数值为**光照半径**。修饰器会自动根据半径在 `0 ~ 5.0` 区间内平滑映射光强（`0.4 → 0.6`）与衰减（`1.0 → 0.9`）；超过 `5.0` 时仅继续扩大照亮半径，光强与衰减锁定在满提灯上限以防画面过曝。

**原版常见光源半径参照表：**

| 半径取值    | 原版参照物 / 实际游戏表现                                              |
| :---------- | :--------------------------------------------------------------------- |
| `<= 0`      | 关闭光照并自动销毁光源实体                                             |
| `0.5 ~ 0.6` | **高温暖石**（`0.6`），仅能照亮角色脚下极小范围，刚好避免被查理攻击    |
| `1.2 ~ 1.5` | **萤火虫 / 荧光果微光**，勉强看清贴身范围内的采集物                    |
| `2.0`       | **魔光护符**（`2.0`）、**一级篝火**，可看清周围半块地皮内的障碍与敌人  |
| `2.5 ~ 3.0` | **矿工帽 / 低燃料提灯**（`3.0`）、**二级篝火**，基础夜行与砍树挖矿视野 |
| `4.0 ~ 5.0` | **满燃料提灯**（`5.0`）、**三级火坑**，完整的安全战斗与探索视野        |
| `6.0 ~ 7.0` | **四级火坑 / 唤星者法杖（矮星）**，超大范围营地级照明                  |

**配置示例**

```lua
-- 1. 固定光照（如常驻“魔光护符”级照明）
passive_glow = {
    stack = { mode = "ignore" },
    mods = {
        light = 2.0,
    },
},

-- 2. 线性叠层递增（1~5 层由暖石 0.6 均匀递增至满提灯 5.0）
gem_yellow = {
    stack = { mode = "add", max = 5 },
    mods = {
        light = { base = 0.6, max = 5.0 },
    },
},

-- 3. 自定义阶梯数组（精确控制每一层的光照档位）
torch_aura = {
    stack = { mode = "add", max = 4 },
    mods = {
        light = { 0.6, 1.5, 3.0, 5.0 },
    },
},
```


## 完整示例

```lua
return {
    -- ========================================================
    -- 数据源
    -- ========================================================
    defs = {
        effect = "defs/test_effect_defs",
        skill = "defs/test_skill_defs",
        state = {
            file = "defs/test_state_defs",
            basic = "basic",
            default = "default",
        }
    },
    -- ========================================================
    -- 装配目标
    -- ========================================================
    apply_to = {
        player = {
            tag = "player",
            prefabs = { "samansha", "wilson" },
        },
        skill = {
            prefabs = { "deerclops" },
        },
        effect = {
            tag = "_combat",
        }
    },
    -- ========================================================
    -- 自定义扩展
    -- ========================================================
    custom_resources = {
        ["mana"] = {
            component = { name = "nikki_mana" },
            ui = true
        },
        ["spark"] = {
            component = {
                name = "nikki_spark",
                get_current = "GetCurrent",
                do_delta = "DoDelta",
                set_regen = "SetRegenMod",
                remove_regen = "RemoveRegenMod"
            },
            replica = {
                get_percent = "GetPercent",
                get_max = "GetMax",
                get_rate_scale = "GetRateScale"
            },
            ui = { bank = "sparkbadge", build = "sparkbadge", anim = "anim" }
        }
    },
    custom_modifiers = {
        ["defense"] = {
            apply = function(inst, val, effect_id)
                if inst.components.health and inst.components.health.externalabsorbmodifiers then
                    inst.components.health.externalabsorbmodifiers:SetModifier(inst, val, effect_id)
                end
            end,
            remove = function(inst, effect_id)
                if inst.components.health and inst.components.health.externalabsorbmodifiers then
                    inst.components.health.externalabsorbmodifiers:RemoveModifier(inst, effect_id)
                end
            end
        },
        ["fire_scale"] = {
            apply = function(inst, val, effect_id)
                if inst.components.health ~= nil then
                    inst.components.health.fire_damage_scale = val
                end
            end,
            remove = function(inst, effect_id)
                if inst.components.health ~= nil then
                    inst.components.health.fire_damage_scale = 1
                end
            end
        }
    },
}
```


## strings（多语言本地化）

框架支持按语言拆分的声明式本地化覆写，所有文本由 `NikkiManager` 内部托管，不污染全局 `STRINGS`。初始化时按 `en` 基准兜底 → 目标语言框架兜底（`nikki_strings/<lang>.lua`）→ 业务自定义词条的顺序自动三层合并。

**显示名称读取优先级**：`config.strings[lang]` 对应词条 > 定义表中的 `def.name` > 默认兜底 `Unnamed <id>`。

**配置方式（在 `config` 顶层传入 `strings`）**：

```lua
strings = {
    zh = "defs/strings/zh",
    en = "defs/strings/en",
},
```
单语言文件结构示例（scripts/defs/strings/zh.lua）：

```lua
return {
    RESOURCES = {
        mana = { name = "法力", desc = "释放法术消耗的能量。" },
    },
    STATES = {
        default = { name = "默认形态", desc = "基础作战形态。" },
    },
    SKILLS = {
        fireball = {
            name = "火球术",
            desc = "发射一枚火球，造成 [dmg]{damage}[/dmg] 点伤害并施加[[effect:scorched]]。",
        },
    },
    EFFECTS = {
        scorched = {
            name = "灼烧",
            desc = "持续受到火焰伤害。",
        },
    },
    UI = {
        RANGE_TOGGLE = "切换射程指示器",
        WHEEL = { CD = "{cd}秒CD" },
        FAIL = {
            ON_COOLDOWN         = "冷却中：{remaining}秒",
            NOT_ENOUGH_RESOURCE = "{res}不足",
        },
    },
}
```

## apply_to

指定框架组件挂载到哪些实体上。支持按 `prefabs` 精确匹配或按 `tag` 筛选匹配。

**类型**：`table<string, ApplyTarget>`

**层级说明**：

| 层级     | 挂载组件                                                                                       | 适用场景             |
| :------- | :--------------------------------------------------------------------------------------------- | :------------------- |
| `player` | nikki_effect + nikki_skill + nikki_skill_trigger + nikki_state + nikki_skillwheel + 自定义资源 | 玩家角色             |
| `skill`  | nikki_effect + nikki_skill + nikki_skill_trigger + nikki_state + 自定义资源                    | 拥有技能的非玩家角色 |
| `effect` | nikki_effect                                                                                   | 仅接收效果的实体     |

### ApplyTarget 字段

| 字段      | 类型     | 说明                 |
| :-------- | :------- | :------------------- |
| `prefabs` | string[] | 按 prefab 名精确匹配 |
| `tag`     | string   | 按标签匹配           |

`prefabs` 和 `tag` 可同时使用，也可只用其一。

示例：

```lua
apply_to = {
    player = {
        prefabs = { "wilson", "wendy" },
        tag = "player",
    },
    skill = {
        prefabs = { "deerclops" },
    },
    effect = {
        tag = "_combat",
    }
}
```
