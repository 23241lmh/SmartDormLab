import {
  ActionResult, Condition, ConditionOp, DeviceState, EnvSnapshot, ExecRound, Rule, RuleAction, RuleLog
} from '../common/model/Types';
import { actionDeviceExists, levelMaxOf, matchRule } from '../common/model/DefaultData';

// 引擎本轮输出：设备最终状态、逐条执行记录、冲突说明
export interface EngineResult {
  devices: DeviceState[];
  logs: RuleLog[];
  conflicts: string[];
}

let logSeq: number = 0;

function nextLogId(): string {
  logSeq += 1;
  return `log_${Date.now()}_${logSeq}`;
}

// 复制设备状态，避免引擎直接改写界面持有对象
export function cloneDevices(devices: DeviceState[]): DeviceState[] {
  return devices.map((d: DeviceState): DeviceState => {
    const copy: DeviceState = {
      id: d.id,
      type: d.type,
      name: d.name,
      powered: d.powered,
      level: d.level
    };
    return copy;
  });
}

// 按优先级从高到低排序；同优先级按规则 id 稳定排序
export function sortByPriority(rules: Rule[]): Rule[] {
  const cloned: Rule[] = [...rules];
  cloned.sort((a: Rule, b: Rule): number => {
    if (b.priority !== a.priority) {
      return b.priority - a.priority;
    }
    return a.id.localeCompare(b.id);
  });
  return cloned;
}

// 执行一轮规则引擎：
// 1. 按优先级降序逐条匹配环境；2. 高优先级先写入设备；
// 3. 后续规则对同一设备给出不同动作时判定为冲突，低优先级动作被覆盖；
// 4. 生成带执行顺序的触发记录与冲突说明。
export function runEngine(
  rules: Rule[],
  devices: DeviceState[],
  env: EnvSnapshot
): EngineResult {
  const nextDevices: DeviceState[] = cloneDevices(devices);
  const logs: RuleLog[] = [];
  const conflicts: string[] = [];
  // 每个设备当前被哪条规则占用，用于冲突裁决
  const winnerRuleId: Map<string, string> = new Map();
  const winnerRuleName: Map<string, string> = new Map();
  const winnerPower: Map<string, boolean> = new Map();
  const winnerLevel: Map<string, number> = new Map();

  const ordered: Rule[] = sortByPriority(rules);
  let order: number = 0;

  for (const rule of ordered) {
    order += 1;
    const triggered: boolean = matchRule(rule, env);
    const actions: ActionResult[] = [];
    let note: string = triggered ? '' : '条件未满足，规则未触发';
    const localNotes: string[] = [];

    if (triggered) {
      for (const action of rule.actions) {
        const device: DeviceState | undefined = nextDevices.find(
          (d: DeviceState) => d.id === action.deviceId
        );
        if (!device) {
          actions.push({
            deviceId: action.deviceId,
            deviceName: action.deviceId,
            power: action.power,
            level: action.level,
            beforePower: false,
            beforeLevel: 0,
            applied: false,
            overridden: true,
            sourceRuleId: rule.id,
            conflictWithRuleId: ''
          });
          localNotes.push(`动作引用的设备 ${action.deviceId} 不存在，已跳过`);
          continue;
        }

        const beforePower: boolean = device.powered;
        const beforeLevel: number = device.level;
        const prevRuleId: string = winnerRuleId.get(device.id) ?? '';
        const prevRuleName: string = winnerRuleName.get(device.id) ?? prevRuleId;
        let overridden: boolean = false;
        let conflictWithRuleId: string = '';

        if (prevRuleId !== '') {
          // 已有更高优先级规则控制了该设备
          const samePower: boolean = winnerPower.get(device.id) === action.power;
          const sameLevel: boolean = winnerLevel.get(device.id) === action.level;
          if (samePower && sameLevel) {
            localNotes.push(`与「${prevRuleName}」动作一致，重复执行不改变结果`);
          } else {
            overridden = true;
            conflictWithRuleId = prevRuleId;
            conflicts.push(
              `规则「${rule.name}」与更高优先级的「${prevRuleName}」同时控制 ${device.name}，` +
                `按优先级执行「${prevRuleName}」，「${rule.name}」的动作被覆盖`
            );
            localNotes.push(`与更高优先级规则「${prevRuleName}」冲突，本动作被覆盖`);
          }
        } else {
          device.powered = action.power;
          device.level = action.level;
          winnerRuleId.set(device.id, rule.id);
          winnerRuleName.set(device.id, rule.name);
          winnerPower.set(device.id, action.power);
          winnerLevel.set(device.id, action.level);
        }

        actions.push({
          deviceId: device.id,
          deviceName: device.name,
          power: action.power,
          level: action.level,
          beforePower: beforePower,
          beforeLevel: beforeLevel,
          applied: !overridden,
          overridden: overridden,
          sourceRuleId: rule.id,
          conflictWithRuleId: conflictWithRuleId
        });
      }
      note = localNotes.join('；');
    }

    logs.push({
      logId: nextLogId(),
      timestamp: Date.now(),
      order: order,
      ruleId: rule.id,
      ruleName: rule.name,
      priority: rule.priority,
      triggered: triggered,
      envSnapshot: {
        temperature: env.temperature,
        light: env.light,
        present: env.present,
        period: env.period
      },
      actions: actions,
      note: note
    });
  }

  return { devices: nextDevices, logs: logs, conflicts: conflicts };
}

// 用引擎结果组装一轮演练记录，供执行记录页与持久化使用
export function buildRound(
  result: EngineResult,
  env: EnvSnapshot,
  sceneName: string
): ExecRound {
  const round: ExecRound = {
    roundId: `round_${Date.now()}`,
    timestamp: Date.now(),
    sceneName: sceneName,
    env: {
      temperature: env.temperature,
      light: env.light,
      present: env.present,
      period: env.period
    },
    logs: result.logs,
    conflictMessages: result.conflicts
  };
  return round;
}

// 校验规则合法性：条件、动作、优先级、设备存在性与档位范围
export function validateRule(rule: Rule, devices: DeviceState[]): string[] {
  const errors: string[] = [];
  if (rule.name.trim().length === 0) {
    errors.push('请填写规则名称');
  }
  if (rule.conditions.length === 0) {
    errors.push('规则至少需要一条条件');
  }
  if (rule.actions.length === 0) {
    errors.push('规则至少需要一个动作');
  }
  if (rule.priority < 0 || rule.priority > 100) {
    errors.push('优先级需在 0-100 之间');
  }
  for (const action of rule.actions) {
    if (!actionDeviceExists(action, devices)) {
      errors.push(`动作设备 ${action.deviceId} 不存在`);
      continue;
    }
    const device: DeviceState = devices.find((d: DeviceState) => d.id === action.deviceId) as DeviceState;
    const maxLevel: number = levelMaxOf(device.type);
    if (action.level < 0 || action.level > maxLevel) {
      errors.push(`${device.name} 的档位需在 0-${maxLevel} 之间`);
    }
  }
  for (const cond of rule.conditions) {
    if (cond.op === ConditionOp.EQ_TRUE) {
      continue;
    }
    if (cond.op === ConditionOp.EQ && typeof cond.value === 'string') {
      continue;
    }
    if (typeof cond.value !== 'number' || Number.isNaN(cond.value)) {
      errors.push('数值条件的阈值必须是数字');
      break;
    }
  }
  return errors;
}

// 校验动作档位是否需要按设备类型夹紧（供编辑页实时反馈）
export function clampLevel(device: DeviceState, level: number): number {
  const maxLevel: number = levelMaxOf(device.type);
  if (level < 0) {
    return 0;
  }
  if (level > maxLevel) {
    return maxLevel;
  }
  return Math.round(level);
}

// 规则列表排序：按创建顺序原样返回，或按优先级降序（同级按 id）返回新数组
export function sortRulesForDisplay(rules: Rule[], byPriority: boolean): Rule[] {
  const copied: Rule[] = [...rules];
  if (!byPriority) {
    return copied;
  }
  copied.sort((a: Rule, b: Rule): number => {
    if (b.priority !== a.priority) {
      return b.priority - a.priority;
    }
    return a.id.localeCompare(b.id);
  });
  return copied;
}

// 复制一条规则：保留条件、动作与优先级，换新 id、名称追加「（副本）」并默认启用。
export function duplicateRule(rule: Rule, newId: string): Rule {
  const conditions: Condition[] = rule.conditions.map((c: Condition): Condition => {
    const copy: Condition = { key: c.key, op: c.op, value: c.value };
    return copy;
  });
  const actions: RuleAction[] = rule.actions.map((a: RuleAction): RuleAction => {
    const copy: RuleAction = { deviceId: a.deviceId, power: a.power, level: a.level };
    return copy;
  });
  const copy: Rule = {
    id: newId,
    name: `${rule.name}（副本）`,
    enabled: true,
    conditions: conditions,
    actions: actions,
    priority: rule.priority
  };
  return copy;
}

// 冲突预检结果：一条待保存规则与既有规则在同一设备上的动作分歧
export interface ConflictHint {
  deviceId: string;
  deviceName: string;
  otherRuleId: string;
  otherRuleName: string;
  otherPriority: number;
  // 谁将胜出：candidate 表示新规则优先级更高，other 表示既有规则更高
  winner: string;
}

// 冲突预检：在编辑规则时提前告知"这条规则会与谁抢同一台设备"，避免保存后才发现打架。
// 判定规则：同一设备、动作不同（开关或档位不一致）、两条规则都处于启用状态。
export function precheckConflict(
  candidate: Rule,
  rules: Rule[],
  devices: DeviceState[]
): ConflictHint[] {
  const hints: ConflictHint[] = [];
  if (!candidate.enabled) {
    return hints;
  }
  for (const action of candidate.actions) {
    const device: DeviceState | undefined = devices.find((d: DeviceState) => d.id === action.deviceId);
    const deviceName: string = device === undefined ? action.deviceId : device.name;
    for (const other of rules) {
      if (other.id === candidate.id || !other.enabled) {
        continue;
      }
      for (const otherAction of other.actions) {
        if (otherAction.deviceId !== action.deviceId) {
          continue;
        }
        const sameAction: boolean = otherAction.power === action.power && otherAction.level === action.level;
        if (sameAction) {
          continue;
        }
        const winner: string = candidate.priority > other.priority ? 'candidate' : 'other';
        hints.push({
          deviceId: action.deviceId,
          deviceName: deviceName,
          otherRuleId: other.id,
          otherRuleName: other.name,
          otherPriority: other.priority,
          winner: winner
        });
      }
    }
  }
  return hints;
}

// 一轮演练的汇总数据，供界面顶部统计卡展示
export interface RoundSummary {
  triggered: number;
  applied: number;
  overridden: number;
  conflictCount: number;
  changedDeviceNames: string[];
}

// 从执行记录中统计"触发了几条规则、真正改变了几台设备、覆盖了几次"
export function summarizeRound(round: ExecRound): RoundSummary {
  let triggered: number = 0;
  let applied: number = 0;
  let overridden: number = 0;
  const changed: string[] = [];
  for (const log of round.logs) {
    if (log.triggered) {
      triggered += 1;
    }
    for (const action of log.actions) {
      if (action.overridden) {
        overridden += 1;
        continue;
      }
      if (!action.applied) {
        continue;
      }
      applied += 1;
      const changedState: boolean =
        action.beforePower !== action.power || action.beforeLevel !== action.level;
      if (changedState && !changed.includes(action.deviceName)) {
        changed.push(action.deviceName);
      }
    }
  }
  const summary: RoundSummary = {
    triggered: triggered,
    applied: applied,
    overridden: overridden,
    conflictCount: round.conflictMessages.length,
    changedDeviceNames: changed
  };
  return summary;
}
