import {
  DeviceState, EnvSnapshot, ExecRound, PersistBundle, Rule, Scene
} from './Types';
import { defaultDevices, defaultEnv, defaultRules, defaultScenes } from './DefaultData';

// 持久化数据结构版本：升级时旧数据可被识别并回退到默认数据
export const SCHEMA_VERSION: number = 2;
export const MAX_ROUNDS: number = 20;

// 首次启动或数据损坏时使用的完整默认数据
export function freshBundle(): PersistBundle {
  return {
    schemaVersion: SCHEMA_VERSION,
    devices: defaultDevices(),
    rules: defaultRules(),
    rounds: [],
    scenes: defaultScenes(),
    currentEnv: defaultEnv()
  };
}

// 序列化：只保存业务字段，避免把界面状态写入磁盘
export function encodeBundle(bundle: PersistBundle): string {
  return JSON.stringify(bundle);
}

// 校验数值区间，越界时夹紧，避免脏数据导致界面异常
function clamp(value: number, min: number, max: number, fallback: number): number {
  if (typeof value !== 'number' || Number.isNaN(value)) {
    return fallback;
  }
  if (value < min) {
    return min;
  }
  if (value > max) {
    return max;
  }
  return value;
}

// 修复环境快照：冷暖区间外的温度、超范围光照与未知时段
function sanitizeEnv(env: EnvSnapshot | undefined, fallback: EnvSnapshot): EnvSnapshot {
  const base: EnvSnapshot = fallback;
  if (!env) {
    return base;
  }
  let period: string = env.period;
  if (period !== 'morning' && period !== 'afternoon' && period !== 'night') {
    period = base.period;
  }
  const fixed: EnvSnapshot = {
    temperature: clamp(env.temperature, -10, 50, base.temperature),
    light: clamp(env.light, 0, 100, base.light),
    present: typeof env.present === 'boolean' ? env.present : base.present,
    period: period
  };
  return fixed;
}

// 反序列化：任何异常（空串、非法 JSON、缺字段、旧版本）都回退默认数据，保证应用可启动
export function decodeBundle(raw: string): PersistBundle {
  const fallback: PersistBundle = freshBundle();
  if (!raw || raw.length === 0) {
    return fallback;
  }
  let parsed: PersistBundle;
  try {
    parsed = JSON.parse(raw) as PersistBundle;
  } catch (e) {
    return fallback;
  }
  if (!isUsable(parsed)) {
    return fallback;
  }
  const devices: DeviceState[] = parsed.devices;
  const rules: Rule[] = parsed.rules;
  const scenes: Scene[] = parsed.scenes.length > 0 ? parsed.scenes : defaultScenes();
  const rounds: ExecRound[] = Array.isArray(parsed.rounds) ? parsed.rounds.slice(0, MAX_ROUNDS) : [];
  const bundle: PersistBundle = {
    schemaVersion: SCHEMA_VERSION,
    devices: devices,
    rules: rules,
    rounds: rounds,
    scenes: scenes,
    currentEnv: sanitizeEnv(parsed.currentEnv, defaultEnv())
  };
  return bundle;
}

// 结构可用性检查：设备与规则必须存在且字段基本完整
function isUsable(parsed: PersistBundle): boolean {
  if (!parsed || typeof parsed !== 'object') {
    return false;
  }
  if (!Array.isArray(parsed.devices) || parsed.devices.length === 0) {
    return false;
  }
  if (!Array.isArray(parsed.rules) || parsed.rules.length === 0) {
    return false;
  }
  if (!Array.isArray(parsed.scenes)) {
    return false;
  }
  for (const rule of parsed.rules) {
    if (typeof rule.id !== 'string' || typeof rule.priority !== 'number') {
      return false;
    }
    if (!Array.isArray(rule.conditions) || !Array.isArray(rule.actions)) {
      return false;
    }
  }
  for (const device of parsed.devices) {
    if (typeof device.id !== 'string' || typeof device.powered !== 'boolean') {
      return false;
    }
  }
  return true;
}
