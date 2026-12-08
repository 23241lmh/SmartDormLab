import {
  ActionResult, Condition, ConditionOp, DeviceState, EnvKey, ExecRound, Rule, RuleAction
} from './Types';

// 环境键中文名
export function keyLabel(key: EnvKey): string {
  switch (key) {
    case EnvKey.TEMPERATURE:
      return '温度';
    case EnvKey.LIGHT:
      return '光照';
    case EnvKey.PRESENT:
      return '有人';
    case EnvKey.PERIOD:
      return '时段';
    default:
      return '未知';
  }
}

// 运算符中文名
export function opLabel(op: ConditionOp): string {
  switch (op) {
    case ConditionOp.GT:
      return '>';
    case ConditionOp.GTE:
      return '≥';
    case ConditionOp.LT:
      return '<';
    case ConditionOp.LTE:
      return '≤';
    case ConditionOp.EQ:
      return '=';
    case ConditionOp.EQ_TRUE:
      return '为真';
    default:
      return '?';
  }
}

// 时段取值中文名
export function periodLabel(period: string): string {
  if (period === 'morning') {
    return '清晨';
  }
  if (period === 'afternoon') {
    return '午后';
  }
  if (period === 'night') {
    return '夜间';
  }
  return period;
}

// 条件描述，例如“温度 > 28 ℃”
export function describeCondition(cond: Condition): string {
  const key: string = keyLabel(cond.key);
  const op: string = opLabel(cond.op);
  if (cond.op === ConditionOp.EQ_TRUE) {
    return `${key} = 是`;
  }
  if (cond.key === EnvKey.PERIOD) {
    return `${key} = ${periodLabel(String(cond.value))}`;
  }
  if (cond.key === EnvKey.PRESENT) {
    return `${key} = ${cond.value === true ? '是' : '否'}`;
  }
  if (cond.key === EnvKey.TEMPERATURE) {
    return `${key} ${op} ${String(cond.value)} ℃`;
  }
  return `${key} ${op} ${String(cond.value)}`;
}

// 规则全部条件描述，条件之间为“且”
export function describeConditions(rule: Rule): string {
  if (rule.conditions.length === 0) {
    return '无条件（不会触发）';
  }
  const parts: string[] = rule.conditions.map((c: Condition) => describeCondition(c));
  return parts.join(' 且 ');
}

// 动作描述，例如“空调 → 开 · 2 档”
export function describeAction(action: RuleAction, devices: DeviceState[]): string {
  let name: string = action.deviceId;
  const found: DeviceState | undefined = devices.find((d: DeviceState) => d.id === action.deviceId);
  if (found) {
    name = found.name;
  }
  if (!action.power) {
    return `${name} → 关`;
  }
  return `${name} → 开 · ${action.level}`;
}

// 规则动作整体描述
export function describeActions(rule: Rule, devices: DeviceState[]): string {
  if (rule.actions.length === 0) {
    return '无动作';
  }
  return rule.actions.map((a: RuleAction) => describeAction(a, devices)).join('；');
}

// 时间戳格式化：HH:mm:ss
export function formatTime(timestamp: number): string {
  const d: Date = new Date(timestamp);
  const hh: string = pad2(d.getHours());
  const mm: string = pad2(d.getMinutes());
  const ss: string = pad2(d.getSeconds());
  return `${hh}:${mm}:${ss}`;
}

function pad2(n: number): string {
  return n < 10 ? `0${n}` : `${n}`;
}

// 时间戳格式化为 MM-dd HH:mm:ss
export function formatDateTime(timestamp: number): string {
  const d: Date = new Date(timestamp);
  const month: string = `${pad2(d.getMonth() + 1)}`;
  const day: string = `${pad2(d.getDate())}`;
  return `${month}-${day} ${formatTime(timestamp)}`;
}

// 把一轮演练导出成可粘贴的纯文本，便于写报告、答辩或贴到 PR 描述里
export function formatRoundAsText(round: ExecRound, index: number): string {
  const lines: string[] = [];
  lines.push(`【第 ${index} 轮】${round.sceneName}  ${formatDateTime(round.timestamp)}`);
  lines.push(`环境：${round.env.temperature}℃ / 光照 ${round.env.light} / ` +
    `${round.env.present ? '有人' : '无人'} / ${periodLabel(round.env.period)}`);
  for (const log of round.logs) {
    const state: string = log.triggered ? '触发' : '未触发';
    const actions: string = log.actions.map((a: ActionResult): string => {
      const text: string = a.power ? `${a.deviceName} 开 ${a.level}` : `${a.deviceName} 关`;
      return a.overridden ? `${text}（被覆盖）` : text;
    }).join('，');
    const detail: string = actions.length > 0 ? actions : (log.note.length > 0 ? log.note : '-');
    lines.push(`  ${log.order}. [P${log.priority}] ${log.ruleName} · ${state} · ${detail}`);
  }
  if (round.conflictMessages.length > 0) {
    lines.push(`冲突 ${round.conflictMessages.length} 处：`);
    for (const msg of round.conflictMessages) {
      lines.push(`  - ${msg}`);
    }
  }
  return lines.join('\n');
}
