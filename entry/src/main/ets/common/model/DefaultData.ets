import {
  Condition, ConditionOp, DeviceState, DeviceType, EnvKey, EnvSnapshot,
  Rule, RuleAction, Scene
} from './Types';

// 默认四台设备
export function defaultDevices(): DeviceState[] {
  return [
    { id: 'ac', type: DeviceType.AIR_CONDITIONER, name: '空调', powered: false, level: 0 },
    { id: 'lamp', type: DeviceType.LAMP, name: '台灯', powered: false, level: 0 },
    { id: 'curtain', type: DeviceType.CURTAIN, name: '窗帘', powered: true, level: 100 },
    { id: 'fan', type: DeviceType.FAN, name: '风扇', powered: false, level: 0 }
  ];
}

// 三组演练场景，满足“至少 2 组”的要求
export function defaultScenes(): Scene[] {
  return [
    {
      id: 'scene_summer',
      name: '夏日午后',
      description: '有人 · 30℃ · 光照 85 · 午后',
      env: { temperature: 30, light: 85, present: true, period: 'afternoon' }
    },
    {
      id: 'scene_night',
      name: '夜间自习',
      description: '有人 · 24℃ · 光照 20 · 夜间（含熄灯冲突）',
      env: { temperature: 24, light: 20, present: true, period: 'night' }
    },
    {
      id: 'scene_empty',
      name: '清晨无人',
      description: '无人 · 21℃ · 光照 45 · 清晨',
      env: { temperature: 21, light: 45, present: false, period: 'morning' }
    }
  ];
}

// 默认规则：共 5 条，含 1 条由“有人 + 温度”两个条件共同决定的规则，
// 以及 1 组同设备反向动作的冲突（夜间熄灯 85 与 光线暗开灯 70）
export function defaultRules(): Rule[] {
  return [
    {
      id: 'rule_ac_hot',
      name: '有人且高温开空调',
      enabled: true,
      priority: 90,
      conditions: [
        { key: EnvKey.PRESENT, op: ConditionOp.EQ_TRUE, value: true },
        { key: EnvKey.TEMPERATURE, op: ConditionOp.GT, value: 28 }
      ],
      actions: [
        { deviceId: 'ac', power: true, level: 2 }
      ]
    },
    {
      id: 'rule_night_off',
      name: '夜间统一熄灯',
      enabled: true,
      priority: 85,
      conditions: [
        { key: EnvKey.PERIOD, op: ConditionOp.EQ, value: 'night' }
      ],
      actions: [
        { deviceId: 'lamp', power: false, level: 0 }
      ]
    },
    {
      id: 'rule_lamp_dark',
      name: '有人且光线暗开台灯',
      enabled: true,
      priority: 70,
      conditions: [
        { key: EnvKey.PRESENT, op: ConditionOp.EQ_TRUE, value: true },
        { key: EnvKey.LIGHT, op: ConditionOp.LT, value: 30 }
      ],
      actions: [
        { deviceId: 'lamp', power: true, level: 80 }
      ]
    },
    {
      id: 'rule_fan_hot',
      name: '高温开风扇辅助',
      enabled: true,
      priority: 50,
      conditions: [
        { key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 26 }
      ],
      actions: [
        { deviceId: 'fan', power: true, level: 2 }
      ]
    },
    {
      id: 'rule_curtain_day',
      name: '白天拉开窗帘',
      enabled: true,
      priority: 40,
      conditions: [
        { key: EnvKey.PERIOD, op: ConditionOp.EQ, value: 'afternoon' }
      ],
      actions: [
        { deviceId: 'curtain', power: true, level: 100 }
      ]
    }
  ];
}

export function defaultEnv(): EnvSnapshot {
  return { temperature: 26, light: 60, present: true, period: 'afternoon' };
}

// 读取环境数据中某个键对应的原始值
export function envValueOf(key: EnvKey, env: EnvSnapshot): number | boolean | string {
  switch (key) {
    case EnvKey.TEMPERATURE:
      return env.temperature;
    case EnvKey.LIGHT:
      return env.light;
    case EnvKey.PRESENT:
      return env.present;
    case EnvKey.PERIOD:
      return env.period;
    default:
      return 0;
  }
}

// 条件求值：单条条件是否满足（类型不匹配一律按“不满足”处理，避免抛异常）
export function evalCondition(cond: Condition, env: EnvSnapshot): boolean {
  const raw: number | boolean | string = envValueOf(cond.key, env);
  switch (cond.op) {
    case ConditionOp.GT:
      return typeof raw === 'number' && typeof cond.value === 'number' && raw > cond.value;
    case ConditionOp.GTE:
      return typeof raw === 'number' && typeof cond.value === 'number' && raw >= cond.value;
    case ConditionOp.LT:
      return typeof raw === 'number' && typeof cond.value === 'number' && raw < cond.value;
    case ConditionOp.LTE:
      return typeof raw === 'number' && typeof cond.value === 'number' && raw <= cond.value;
    case ConditionOp.EQ:
      return raw === cond.value;
    case ConditionOp.EQ_TRUE:
      return raw === true;
    default:
      return false;
  }
}

// 规则匹配：启用 + 条件非空 + 全部条件满足（且关系）
export function matchRule(rule: Rule, env: EnvSnapshot): boolean {
  if (!rule.enabled) {
    return false;
  }
  if (rule.conditions.length === 0) {
    return false;
  }
  return rule.conditions.every((c: Condition) => evalCondition(c, env));
}

// 规则动作是否引用了存在的设备
export function actionDeviceExists(action: RuleAction, devices: DeviceState[]): boolean {
  return devices.some((d: DeviceState) => d.id === action.deviceId);
}

// 设备档位取值范围与单位，用于界面提示与滑块上限
export function levelMaxOf(type: DeviceType): number {
  if (type === DeviceType.LAMP) {
    return 100;
  }
  if (type === DeviceType.CURTAIN) {
    return 100;
  }
  return 3;
}

export function levelUnitOf(type: DeviceType): string {
  if (type === DeviceType.LAMP) {
    return '亮度';
  }
  if (type === DeviceType.CURTAIN) {
    return '开合度';
  }
  return '档';
}

// 设备图标：用系统 Emoji 表示，避免额外图片资源
export function deviceIconOf(deviceId: string): string {
  if (deviceId === 'ac') {
    return '❄️';
  }
  if (deviceId === 'lamp') {
    return '💡';
  }
  if (deviceId === 'curtain') {
    return '🪟';
  }
  return '🌀';
}

// 环境字段图标
export function envIconOf(key: EnvKey): string {
  switch (key) {
    case EnvKey.TEMPERATURE:
      return '🌡️';
    case EnvKey.LIGHT:
      return '☀️';
    case EnvKey.PRESENT:
      return '🧑';
    case EnvKey.PERIOD:
      return '🕒';
    default:
      return '•';
  }
}
