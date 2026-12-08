import { describe, it, expect } from '@ohos/hypium';
import {
  ConflictHint, RoundSummary, buildRound, clampLevel, duplicateRule, precheckConflict, runEngine,
  sortRulesForDisplay, summarizeRound, validateRule
} from '../main/ets/engine/RuleEngine';
import {
  Condition, ConditionOp, DeviceState, DeviceType, EnvKey, EnvSnapshot, Rule, RuleLog
} from '../main/ets/common/model/Types';
import { decodeBundle, encodeBundle, freshBundle } from '../main/ets/common/model/BundleCodec';
import { describeAction, describeCondition, formatRoundAsText, periodLabel } from '../main/ets/common/model/Formatters';
import { defaultDevices } from '../main/ets/common/model/DefaultData';

function fixtureDevices(): DeviceState[] {
  return [
    { id: 'ac', type: DeviceType.AIR_CONDITIONER, name: '空调', powered: false, level: 0 },
    { id: 'lamp', type: DeviceType.LAMP, name: '台灯', powered: false, level: 0 },
    { id: 'fan', type: DeviceType.FAN, name: '风扇', powered: false, level: 0 }
  ];
}

function makeEnv(temperature: number, light: number, present: boolean, period: string): EnvSnapshot {
  const env: EnvSnapshot = { temperature: temperature, light: light, present: present, period: period };
  return env;
}

function findDevice(devices: DeviceState[], id: string): DeviceState {
  const found: DeviceState | undefined = devices.find((d: DeviceState) => d.id === id);
  if (found === undefined) {
    return { id: id, type: DeviceType.FAN, name: id, powered: false, level: -1 };
  }
  return found;
}

function singleRule(id: string, priority: number, conditions: Condition[], deviceId: string,
  power: boolean, level: number): Rule {
  const rule: Rule = {
    id: id,
    name: id,
    enabled: true,
    priority: priority,
    conditions: conditions,
    actions: [{ deviceId: deviceId, power: power, level: level }]
  };
  return rule;
}

export default function ruleEngineTest() {
  describe('RuleEngine_UnitTest', () => {

    // ---------------- 正常用例 ----------------
    it('normal_single_condition_triggers_device', 0, () => {
      const rule: Rule = singleRule('r_fan', 50,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 26 }], 'fan', true, 2);
      const result = runEngine([rule], fixtureDevices(), makeEnv(30, 60, true, 'afternoon'));
      const fan: DeviceState = findDevice(result.devices, 'fan');
      expect(fan.powered).assertTrue();
      expect(fan.level).assertEqual(2);
      expect(result.logs[0].triggered).assertTrue();
      expect(result.logs[0].order).assertEqual(1);
    });

    it('normal_dual_condition_triggers_ac', 0, () => {
      const rule: Rule = singleRule('r_ac', 90, [
        { key: EnvKey.PRESENT, op: ConditionOp.EQ_TRUE, value: true },
        { key: EnvKey.TEMPERATURE, op: ConditionOp.GT, value: 28 }
      ], 'ac', true, 2);
      const result = runEngine([rule], fixtureDevices(), makeEnv(30, 60, true, 'afternoon'));
      expect(findDevice(result.devices, 'ac').powered).assertTrue();
      expect(result.logs[0].triggered).assertTrue();
    });

    it('normal_conflict_high_priority_wins', 0, () => {
      const low: Rule = singleRule('r_low', 30,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 26 }], 'fan', true, 1);
      const high: Rule = singleRule('r_high', 80,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 26 }], 'fan', false, 0);
      const result = runEngine([low, high], fixtureDevices(), makeEnv(30, 60, true, 'afternoon'));
      const fan: DeviceState = findDevice(result.devices, 'fan');
      expect(fan.powered).assertFalse();
      expect(result.conflicts.length).assertEqual(1);
      const lowLog: RuleLog | undefined = result.logs.find((l: RuleLog) => l.ruleId === 'r_low');
      expect(lowLog !== undefined).assertTrue();
      if (lowLog !== undefined) {
        expect(lowLog.actions[0].overridden).assertTrue();
        expect(lowLog.actions[0].conflictWithRuleId).assertEqual('r_high');
      }
    });

    it('normal_execution_order_follows_priority', 0, () => {
      const a: Rule = singleRule('r_a', 10,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 0 }], 'fan', true, 1);
      const b: Rule = singleRule('r_b', 90,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 0 }], 'lamp', true, 50);
      const c: Rule = singleRule('r_c', 50,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 0 }], 'ac', true, 1);
      const result = runEngine([a, b, c], fixtureDevices(), makeEnv(30, 60, true, 'afternoon'));
      expect(result.logs.length).assertEqual(3);
      expect(result.logs[0].ruleId).assertEqual('r_b');
      expect(result.logs[0].order).assertEqual(1);
      expect(result.logs[2].ruleId).assertEqual('r_a');
      expect(result.logs[2].order).assertEqual(3);
    });

    // ---------------- 边界用例 ----------------
    it('boundary_gt_vs_gte_at_threshold', 0, () => {
      const gt: Rule = singleRule('r_gt', 50,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GT, value: 28 }], 'fan', true, 1);
      const gte: Rule = singleRule('r_gte', 50,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 28 }], 'fan', true, 1);
      const env28: EnvSnapshot = makeEnv(28, 60, true, 'afternoon');
      expect(runEngine([gt], fixtureDevices(), env28).logs[0].triggered).assertFalse();
      expect(runEngine([gte], fixtureDevices(), env28).logs[0].triggered).assertTrue();
    });

    it('boundary_not_present_blocks_dual_condition', 0, () => {
      const rule: Rule = singleRule('r_ac', 90, [
        { key: EnvKey.PRESENT, op: ConditionOp.EQ_TRUE, value: true },
        { key: EnvKey.TEMPERATURE, op: ConditionOp.GT, value: 28 }
      ], 'ac', true, 2);
      const result = runEngine([rule], fixtureDevices(), makeEnv(30, 60, false, 'afternoon'));
      expect(result.logs[0].triggered).assertFalse();
      expect(findDevice(result.devices, 'ac').powered).assertFalse();
    });

    it('boundary_level_clamped_by_device_type', 0, () => {
      const lamp: DeviceState = findDevice(defaultDevices(), 'lamp');
      expect(clampLevel(lamp, 150)).assertEqual(100);
      expect(clampLevel(lamp, -5)).assertEqual(0);
      const ac: DeviceState = findDevice(defaultDevices(), 'ac');
      expect(clampLevel(ac, 9)).assertEqual(3);
    });

    it('boundary_disabled_rule_never_triggers', 0, () => {
      const rule: Rule = singleRule('r_off', 50,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 0 }], 'fan', true, 2);
      rule.enabled = false;
      const result = runEngine([rule], fixtureDevices(), makeEnv(30, 60, true, 'afternoon'));
      expect(result.logs[0].triggered).assertFalse();
      expect(findDevice(result.devices, 'fan').powered).assertFalse();
    });

    // ---------------- 异常用例 ----------------
    it('error_missing_device_action_skipped', 0, () => {
      const rule: Rule = singleRule('r_bad', 50,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 26 }], 'heater', true, 1);
      const result = runEngine([rule], fixtureDevices(), makeEnv(26, 60, true, 'afternoon'));
      expect(result.logs[0].actions[0].applied).assertFalse();
      expect(result.logs[0].note).assertContain('不存在');
    });

    it('error_empty_condition_rejected_by_validator', 0, () => {
      const bad: Rule = {
        id: 'r_empty', name: '空条件', enabled: true, priority: 50,
        conditions: [], actions: [{ deviceId: 'fan', power: true, level: 1 }]
      };
      const errors: string[] = validateRule(bad, fixtureDevices());
      expect(errors.length > 0).assertTrue();
      expect(errors[0]).assertContain('条件');
    });

    it('error_type_mismatch_condition_returns_false', 0, () => {
      // 阈值被写成字符串，求值必须安全返回 false 而不是抛异常
      const weird: Condition = { key: EnvKey.TEMPERATURE, op: ConditionOp.GT, value: 'abc' };
      const rule: Rule = singleRule('r_weird', 50, [weird], 'fan', true, 1);
      const result = runEngine([rule], fixtureDevices(), makeEnv(30, 60, true, 'afternoon'));
      expect(result.logs[0].triggered).assertFalse();
    });

    it('error_corrupt_store_falls_back_to_default', 0, () => {
      const broken: string = '{"devices":[],"rules":"oops"}';
      const bundle = decodeBundle(broken);
      expect(bundle.rules.length > 0).assertTrue();
      expect(bundle.devices.length).assertEqual(4);
      const empty = decodeBundle('');
      expect(empty.rules.length).assertEqual(5);
    });

    // ---------------- 数据编解码与展示 ----------------
    it('roundtrip_encode_decode_keeps_data', 0, () => {
      const bundle = freshBundle();
      const decoded = decodeBundle(encodeBundle(bundle));
      expect(decoded.rules.length).assertEqual(bundle.rules.length);
      expect(decoded.currentEnv.temperature).assertEqual(bundle.currentEnv.temperature);
      expect(decoded.schemaVersion).assertEqual(bundle.schemaVersion);
    });

    it('formatter_builds_readable_text', 0, () => {
      const cond: Condition = { key: EnvKey.TEMPERATURE, op: ConditionOp.GT, value: 28 };
      expect(describeCondition(cond)).assertEqual('温度 > 28 ℃');
      expect(periodLabel('night')).assertEqual('夜间');
      const devices: DeviceState[] = fixtureDevices();
      expect(describeAction({ deviceId: 'fan', power: true, level: 2 }, devices)).assertContain('风扇');
    });

    it('round_builder_collects_conflicts', 0, () => {
      const low: Rule = singleRule('r_low', 20,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 0 }], 'lamp', true, 10);
      const high: Rule = singleRule('r_high', 90,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 0 }], 'lamp', true, 90);
      const env: EnvSnapshot = makeEnv(30, 60, true, 'afternoon');
      const result = runEngine([low, high], fixtureDevices(), env);
      const round = buildRound(result, env, '测试场景');
      expect(round.conflictMessages.length).assertEqual(1);
      expect(round.sceneName).assertEqual('测试场景');
      expect(round.logs.length).assertEqual(2);
    });

    // ---------------- 编辑期冲突预检 ----------------
    it('precheck_detects_conflict_same_device', 0, () => {
      const existing: Rule = singleRule('r_old', 85,
        [{ key: EnvKey.PERIOD, op: ConditionOp.EQ, value: 'night' }], 'lamp', false, 0);
      const candidate: Rule = singleRule('r_new', 70,
        [{ key: EnvKey.PRESENT, op: ConditionOp.EQ_TRUE, value: true }], 'lamp', true, 80);
      const hints: ConflictHint[] = precheckConflict(candidate, [existing], fixtureDevices());
      expect(hints.length).assertEqual(1);
      expect(hints[0].otherRuleId).assertEqual('r_old');
      expect(hints[0].winner).assertEqual('other');
    });

    it('precheck_ignores_same_action_and_disabled_rule', 0, () => {
      const sameAction: Rule = singleRule('r_same', 30,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 26 }], 'lamp', true, 80);
      const disabled: Rule = singleRule('r_off', 90,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 26 }], 'lamp', false, 0);
      disabled.enabled = false;
      const candidate: Rule = singleRule('r_new', 70,
        [{ key: EnvKey.PRESENT, op: ConditionOp.EQ_TRUE, value: true }], 'lamp', true, 80);
      const hints: ConflictHint[] = precheckConflict(candidate, [sameAction, disabled], fixtureDevices());
      expect(hints.length).assertEqual(0);
    });

    it('summary_counts_triggered_applied_and_changed', 0, () => {
      const rule: Rule = singleRule('r_ac', 90,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GT, value: 28 }], 'ac', true, 2);
      const env: EnvSnapshot = makeEnv(30, 60, true, 'afternoon');
      const round = buildRound(runEngine([rule], fixtureDevices(), env), env, '汇总测试');
      const summary: RoundSummary = summarizeRound(round);
      expect(summary.triggered).assertEqual(1);
      expect(summary.applied).assertEqual(1);
      expect(summary.overridden).assertEqual(0);
      expect(summary.changedDeviceNames.length).assertEqual(1);
      expect(summary.changedDeviceNames[0]).assertEqual('空调');
    });

    // ---------------- 规则复制与空轮次 ----------------
    it('duplicate_rule_deep_copies', 0, () => {
      const origin: Rule = singleRule('r_origin', 60,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GT, value: 26 }], 'fan', true, 2);
      origin.name = '高温开风扇';
      const copy: Rule = duplicateRule(origin, 'r_copy');
      expect(copy.id).assertEqual('r_copy');
      expect(copy.name).assertContain('副本');
      expect(copy.conditions.length).assertEqual(1);
      expect(copy.actions.length).assertEqual(1);
      // 深拷贝：改副本不应影响原件
      copy.conditions[0].value = 99;
      copy.actions[0].level = 3;
      expect(origin.conditions[0].value).assertEqual(26);
      expect(origin.actions[0].level).assertEqual(2);
    });

    it('summary_handles_empty_round', 0, () => {
      const env: EnvSnapshot = makeEnv(26, 60, true, 'afternoon');
      const round = buildRound(runEngine([], fixtureDevices(), env), env, '空轮次');
      const summary: RoundSummary = summarizeRound(round);
      expect(round.logs.length).assertEqual(0);
      expect(summary.triggered).assertEqual(0);
      expect(summary.applied).assertEqual(0);
      expect(summary.changedDeviceNames.length).assertEqual(0);
    });

    // ---------------- 列表排序与记录导出 ----------------
    it('sort_rules_by_priority', 0, () => {
      const a: Rule = singleRule('r_a', 10,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 0 }], 'fan', true, 1);
      const b: Rule = singleRule('r_b', 90,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 0 }], 'lamp', true, 1);
      const c: Rule = singleRule('r_c', 50,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 0 }], 'ac', true, 1);
      const sorted: Rule[] = sortRulesForDisplay([a, b, c], true);
      expect(sorted[0].id).assertEqual('r_b');
      expect(sorted[1].id).assertEqual('r_c');
      expect(sorted[2].id).assertEqual('r_a');
    });

    it('sort_rules_keep_created_order', 0, () => {
      const a: Rule = singleRule('r_a', 10,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 0 }], 'fan', true, 1);
      const b: Rule = singleRule('r_b', 90,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 0 }], 'lamp', true, 1);
      const kept: Rule[] = sortRulesForDisplay([a, b], false);
      expect(kept[0].id).assertEqual('r_a');
      expect(kept[1].id).assertEqual('r_b');
    });

    it('format_round_text_contains_key_lines', 0, () => {
      const low: Rule = singleRule('r_low', 20,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 0 }], 'lamp', true, 10);
      const high: Rule = singleRule('r_high', 90,
        [{ key: EnvKey.TEMPERATURE, op: ConditionOp.GTE, value: 0 }], 'lamp', true, 90);
      const env: EnvSnapshot = makeEnv(30, 60, true, 'afternoon');
      const round = buildRound(runEngine([low, high], fixtureDevices(), env), env, '导出测试');
      const text: string = formatRoundAsText(round, 1);
      expect(text).assertContain('第 1 轮');
      expect(text).assertContain('导出测试');
      expect(text).assertContain('环境：30℃');
      expect(text).assertContain('冲突 1 处');
      expect(text).assertContain('被覆盖');
    });
  });
}
