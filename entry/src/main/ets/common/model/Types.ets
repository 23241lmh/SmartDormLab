// 设备类型枚举：四类可控制设备
export enum DeviceType {
  AIR_CONDITIONER = 'air_conditioner',
  LAMP = 'lamp',
  CURTAIN = 'curtain',
  FAN = 'fan'
}

// 设备状态：开关 + 档位/亮度等属性
export interface DeviceState {
  id: string;
  type: DeviceType;
  name: string;
  powered: boolean;
  // 档位：空调 0-3 制冷档；台灯亮度 0-100；窗帘 0(关)-100(开)；风扇 0-3 档
  level: number;
}

// 条件运算符
export enum ConditionOp {
  GT = 'gt',          // 大于
  GTE = 'gte',        // 大于等于
  LT = 'lt',          // 小于
  LTE = 'lte',        // 小于等于
  EQ = 'eq',          // 等于
  EQ_TRUE = 'eq_true' // 布尔等于真
}

// 环境数据键：四项可调整的模拟环境数据
export enum EnvKey {
  TEMPERATURE = 'temperature', // 室内温度 ℃
  LIGHT = 'light',             // 光照强度 0-100
  PRESENT = 'present',         // 是否有人在宿舍
  PERIOD = 'period'            // 时间段 morning/afternoon/night
}

// 单条条件
export interface Condition {
  key: EnvKey;
  op: ConditionOp;
  // 数值阈值；布尔条件忽略 value；时间段条件为字符串
  value: number | boolean | string;
}

// 规则动作：对某设备执行的操作
export interface RuleAction {
  deviceId: string;
  power: boolean;
  level: number;
}

// 规则：conditions 之间为“且”关系
export interface Rule {
  id: string;
  name: string;
  enabled: boolean;
  conditions: Condition[];
  actions: RuleAction[];
  priority: number;            // 数字越大优先级越高
}

// 执行记录中的单条动作结果
export interface ActionResult {
  deviceId: string;
  deviceName: string;
  power: boolean;
  level: number;
  beforePower: boolean;
  beforeLevel: number;
  applied: boolean;            // 是否真正写入设备状态
  overridden: boolean;         // 是否被更高优先级规则覆盖
  sourceRuleId: string;
  conflictWithRuleId: string;  // 覆盖它的规则 id，无冲突为空串
}

// 一条规则的触发记录
export interface RuleLog {
  logId: string;
  timestamp: number;
  order: number;               // 本轮执行顺序，从 1 开始
  ruleId: string;
  ruleName: string;
  priority: number;
  triggered: boolean;
  envSnapshot: EnvSnapshot;
  actions: ActionResult[];
  note: string;
}

// 一轮模拟演练的完整结果
export interface ExecRound {
  roundId: string;
  timestamp: number;
  sceneName: string;
  env: EnvSnapshot;
  logs: RuleLog[];
  conflictMessages: string[];
}

// 环境快照
export interface EnvSnapshot {
  temperature: number;
  light: number;
  present: boolean;
  period: string;
}

// 演练场景
export interface Scene {
  id: string;
  name: string;
  description: string;
  env: EnvSnapshot;
}

// 持久化的整包数据
export interface PersistBundle {
  schemaVersion: number;
  devices: DeviceState[];
  rules: Rule[];
  rounds: ExecRound[];
  scenes: Scene[];
  currentEnv: EnvSnapshot;
}
