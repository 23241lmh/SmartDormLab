import { promptAction, router } from '@kit.ArkUI';
import { appState } from '../state/AppState';
import {
  Condition, ConditionOp, DeviceState, DeviceType, EnvKey, Rule, RuleAction
} from '../common/model/Types';
import { deviceIconOf, levelMaxOf, levelUnitOf } from '../common/model/DefaultData';
import { describeCondition, periodLabel } from '../common/model/Formatters';
import { ConflictHint, clampLevel, precheckConflict, validateRule } from '../engine/RuleEngine';
import {
  COLOR_ACCENT, COLOR_ACCENT_SOFT, COLOR_BG, COLOR_CARD, COLOR_PRIMARY,
  COLOR_PRIMARY_SOFT, COLOR_TEXT, COLOR_TEXT_MUTE, COLOR_TEXT_SUB, COLOR_WARN, COLOR_WARN_SOFT,
  RADIUS_CARD, SIZE_HINT
} from '../common/Theme';

interface RuleEditParams {
  ruleId: string;
}

const KEY_OPTIONS: string[] = ['temperature', 'light', 'present', 'period'];
const KEY_LABELS: string[] = ['温度', '光照', '有人', '时段'];
const NUM_OPS: string[] = ['gt', 'gte', 'lt', 'lte', 'eq'];
const NUM_OP_LABELS: string[] = ['>', '≥', '<', '≤', '='];
const PERIODS: string[] = ['morning', 'afternoon', 'night'];

@Entry
@Component
struct RuleEditPage {
  @State ruleId: string = '';
  @State ruleName: string = '';
  @State priority: number = 50;
  @State devices: DeviceState[] = [];

  @State useCond1: boolean = true;
  @State cond1Key: number = 0;
  @State cond1Op: number = 0;
  @State cond1Value: string = '28';

  @State useCond2: boolean = false;
  @State cond2Key: number = 2;
  @State cond2Op: number = 0;
  @State cond2Value: string = '30';

  @State targetDeviceIndex: number = 0;
  @State actionPower: boolean = true;
  @State actionLevel: number = 2;

  aboutToAppear(): void {
    this.bootstrap();
  }

  private async bootstrap(): Promise<void> {
    await appState.restore();
    this.devices = appState.devices;
    const params: RuleEditParams = router.getParams() as RuleEditParams;
    if (params && params.ruleId && params.ruleId.length > 0) {
      this.loadRule(params.ruleId);
    }
  }

  private loadRule(ruleId: string): void {
    const rule: Rule | undefined = appState.findRule(ruleId);
    if (!rule) {
      return;
    }
    this.ruleId = rule.id;
    this.ruleName = rule.name;
    this.priority = rule.priority;
    if (rule.conditions.length > 0) {
      this.applyConditionToSlot(1, rule.conditions[0]);
    }
    if (rule.conditions.length > 1) {
      this.useCond2 = true;
      this.applyConditionToSlot(2, rule.conditions[1]);
    }
    if (rule.actions.length > 0) {
      const action: RuleAction = rule.actions[0];
      const idx: number = this.devices.findIndex((d: DeviceState) => d.id === action.deviceId);
      this.targetDeviceIndex = idx < 0 ? 0 : idx;
      this.actionPower = action.power;
      this.actionLevel = action.level;
    }
  }

  private applyConditionToSlot(slot: number, cond: Condition): void {
    const keyIdx: number = KEY_OPTIONS.indexOf(cond.key as string);
    const opIdx: number = NUM_OPS.indexOf(cond.op as string);
    const valueText: string = typeof cond.value === 'string' ? cond.value : `${cond.value}`;
    if (slot === 1) {
      this.cond1Key = keyIdx < 0 ? 0 : keyIdx;
      this.cond1Op = opIdx < 0 ? 0 : opIdx;
      this.cond1Value = valueText;
    } else {
      this.cond2Key = keyIdx < 0 ? 2 : keyIdx;
      this.cond2Op = opIdx < 0 ? 0 : opIdx;
      this.cond2Value = valueText;
    }
  }

  private buildCondition(slot: number): Condition | null {
    const keyIndex: number = slot === 1 ? this.cond1Key : this.cond2Key;
    const opIndex: number = slot === 1 ? this.cond1Op : this.cond2Op;
    const valueText: string = slot === 1 ? this.cond1Value : this.cond2Value;
    const key: EnvKey = KEY_OPTIONS[keyIndex] as EnvKey;

    if (key === EnvKey.PRESENT) {
      const c: Condition = { key: EnvKey.PRESENT, op: ConditionOp.EQ_TRUE, value: true };
      return c;
    }
    if (key === EnvKey.PERIOD) {
      const c: Condition = { key: EnvKey.PERIOD, op: ConditionOp.EQ, value: valueText };
      return c;
    }
    const num: number = Number(valueText);
    if (Number.isNaN(num)) {
      return null;
    }
    const op: ConditionOp = NUM_OPS[opIndex] as ConditionOp;
    const c: Condition = { key: key, op: op, value: num };
    return c;
  }

  private currentDevice(): DeviceState {
    if (this.devices.length === 0) {
      const empty: DeviceState = {
        id: 'ac', type: DeviceType.AIR_CONDITIONER, name: '空调', powered: false, level: 0
      };
      return empty;
    }
    const idx: number = this.targetDeviceIndex < this.devices.length ? this.targetDeviceIndex : 0;
    return this.devices[idx];
  }

  // 用当前表单内容拼一条临时规则，用于预览与冲突预检
  private buildCandidate(): Rule {
    const conditions: Condition[] = [];
    if (this.useCond1) {
      const c1: Condition | null = this.buildCondition(1);
      if (c1 !== null) {
        conditions.push(c1);
      }
    }
    if (this.useCond2) {
      const c2: Condition | null = this.buildCondition(2);
      if (c2 !== null) {
        conditions.push(c2);
      }
    }
    const device: DeviceState = this.currentDevice();
    const action: RuleAction = {
      deviceId: device.id,
      power: this.actionPower,
      level: this.actionPower ? clampLevel(device, this.actionLevel) : 0
    };
    const id: string = this.ruleId.length > 0 ? this.ruleId : 'candidate_preview';
    const rule: Rule = {
      id: id,
      name: this.ruleName.trim().length > 0 ? this.ruleName.trim() : '未命名规则',
      enabled: true,
      conditions: conditions,
      actions: [action],
      priority: this.priority
    };
    return rule;
  }

  private conflictHints(): ConflictHint[] {
    const candidate: Rule = this.buildCandidate();
    if (candidate.conditions.length === 0) {
      return [];
    }
    return precheckConflict(candidate, appState.rules, this.devices);
  }

  private async save(): Promise<void> {
    const conditions: Condition[] = [];
    if (this.useCond1) {
      const c1: Condition | null = this.buildCondition(1);
      if (c1 === null) {
        promptAction.showToast({ message: '条件 1 的阈值必须是数字' });
        return;
      }
      conditions.push(c1);
    }
    if (this.useCond2) {
      const c2: Condition | null = this.buildCondition(2);
      if (c2 === null) {
        promptAction.showToast({ message: '条件 2 的阈值必须是数字' });
        return;
      }
      conditions.push(c2);
    }

    const device: DeviceState = this.currentDevice();
    const action: RuleAction = {
      deviceId: device.id,
      power: this.actionPower,
      level: this.actionPower ? clampLevel(device, this.actionLevel) : 0
    };
    const id: string = this.ruleId.length > 0 ? this.ruleId : `rule_${Date.now()}`;
    const rule: Rule = {
      id: id,
      name: this.ruleName.trim().length > 0 ? this.ruleName.trim() : '未命名规则',
      enabled: true,
      conditions: conditions,
      actions: [action],
      priority: this.priority
    };

    const errors: string[] = validateRule(rule, this.devices);
    if (errors.length > 0) {
      promptAction.showToast({ message: errors[0] });
      return;
    }
    await appState.upsertRule(rule);
    promptAction.showToast({ message: this.ruleId.length > 0 ? '规则已更新' : '规则已创建' });
    router.back();
  }

  private previewText(): string {
    const rule: Rule = this.buildCandidate();
    if (rule.conditions.length === 0) {
      return '尚未设置条件';
    }
    return rule.conditions.map((c: Condition) => describeCondition(c)).join(' 且 ');
  }

  @Builder
  cardTitle(text: string, sub: string) {
    Row({ space: 8 }) {
      Column()
        .width(3).height(13).borderRadius(2).backgroundColor(COLOR_PRIMARY);
      Text(text).fontSize(15).fontWeight(FontWeight.Bold).fontColor(COLOR_TEXT);
      if (sub.length > 0) {
        Text(sub).fontSize(11).fontColor(COLOR_TEXT_MUTE);
      }
    }
    .width('100%');
  }

  @Builder
  conditionBlock(slot: number) {
    Column({ space: 10 }) {
      Row() {
        Text(slot === 1 ? '条件 1' : '条件 2（可选）')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(slot === 2 ? COLOR_TEXT_SUB : COLOR_TEXT)
          .layoutWeight(1);
        if (slot === 2) {
          Toggle({ type: ToggleType.Switch, isOn: this.useCond2 })
            .selectedColor(COLOR_ACCENT)
            .onChange((on: boolean) => {
              this.useCond2 = on;
            });
        }
      }
      .width('100%');

      if (slot === 1 || this.useCond2) {
        Row({ space: 8 }) {
          Text('检测').fontSize(12).fontColor(COLOR_TEXT_MUTE).width(32);
          Select([
            { value: KEY_LABELS[0] },
            { value: KEY_LABELS[1] },
            { value: KEY_LABELS[2] },
            { value: KEY_LABELS[3] }
          ])
            .selected(slot === 1 ? this.cond1Key : this.cond2Key)
            .value(KEY_LABELS[slot === 1 ? this.cond1Key : this.cond2Key])
            .font({ size: 13 })
            .onSelect((index: number, value: string) => {
              if (slot === 1) {
                this.cond1Key = index;
              } else {
                this.cond2Key = index;
              }
            });
        }
        .width('100%');

        if (this.keyOfSlot(slot) === EnvKey.PERIOD) {
          Row({ space: 8 }) {
            Text('时段').fontSize(12).fontColor(COLOR_TEXT_MUTE).width(32);
            Select([
              { value: '清晨' },
              { value: '午后' },
              { value: '夜间' }
            ])
              .selected(Math.max(0, PERIODS.indexOf(this.valueOfSlot(slot))))
              .value(periodLabel(this.valueOfSlot(slot)))
              .font({ size: 13 })
              .onSelect((index: number, value: string) => {
                this.setValueOfSlot(slot, PERIODS[index]);
              });
          }
          .width('100%');
        } else if (this.keyOfSlot(slot) === EnvKey.PRESENT) {
          Text('取值为「有人」，无需填写阈值')
            .fontSize(12)
            .fontColor(COLOR_TEXT_MUTE)
            .width('100%');
        } else {
          Row({ space: 8 }) {
            Text('判定').fontSize(12).fontColor(COLOR_TEXT_MUTE).width(32);
            Select([
              { value: NUM_OP_LABELS[0] },
              { value: NUM_OP_LABELS[1] },
              { value: NUM_OP_LABELS[2] },
              { value: NUM_OP_LABELS[3] },
              { value: NUM_OP_LABELS[4] }
            ])
              .selected(slot === 1 ? this.cond1Op : this.cond2Op)
              .value(NUM_OP_LABELS[slot === 1 ? this.cond1Op : this.cond2Op])
              .font({ size: 13 })
              .onSelect((index: number, value: string) => {
                if (slot === 1) {
                  this.cond1Op = index;
                } else {
                  this.cond2Op = index;
                }
              });

            TextInput({
              text: this.valueOfSlot(slot),
              placeholder: this.keyOfSlot(slot) === EnvKey.TEMPERATURE ? '如 28' : '如 30'
            })
              .type(InputType.Number)
              .layoutWeight(1)
              .height(38)
              .fontSize(14)
              .backgroundColor('#F5F8FC')
              .borderRadius(8)
              .onChange((value: string) => {
                this.setValueOfSlot(slot, value);
              });
          }
          .width('100%');
        }
      }
    }
    .width('100%')
    .padding(12)
    .backgroundColor('#F7FAFE')
    .borderRadius(12);
  }

  private keyOfSlot(slot: number): EnvKey {
    const index: number = slot === 1 ? this.cond1Key : this.cond2Key;
    return KEY_OPTIONS[index] as EnvKey;
  }

  private valueOfSlot(slot: number): string {
    return slot === 1 ? this.cond1Value : this.cond2Value;
  }

  private setValueOfSlot(slot: number, value: string): void {
    if (slot === 1) {
      this.cond1Value = value;
    } else {
      this.cond2Value = value;
    }
  }

  build() {
    Column() {
      Row() {
        Text('‹ 返回')
          .fontSize(15)
          .fontColor('#FFFFFF')
          .width(64)
          .onClick(() => {
            router.back();
          });
        Text(this.ruleId.length > 0 ? '编辑规则' : '新增规则')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .layoutWeight(1)
          .textAlign(TextAlign.Center);
        Text('保存')
          .fontSize(15)
          .fontColor('#FFFFFF')
          .width(64)
          .textAlign(TextAlign.End)
          .onClick(() => {
            this.save();
          });
      }
      .width('100%')
      .height(52)
      .padding({ left: 14, right: 14 })
      .linearGradient({
        direction: GradientDirection.Bottom,
        colors: [['#1B4479', 0.0], ['#2A66AD', 1.0]]
      });

      Scroll() {
        Column({ space: 12 }) {
          Column({ space: 10 }) {
            this.cardTitle('基本信息', '');
            TextInput({ text: this.ruleName, placeholder: '例如：有人且高温开空调' })
              .height(40)
              .fontSize(14)
              .backgroundColor('#F5F8FC')
              .borderRadius(8)
              .onChange((value: string) => {
                this.ruleName = value;
              });

            Row() {
              Text('优先级').fontSize(13).fontColor(COLOR_TEXT_SUB).width(52);
              Slider({ min: 0, max: 100, step: 1, value: this.priority })
                .layoutWeight(1)
                .selectedColor(COLOR_PRIMARY)
                .onChange((value: number, mode: SliderChangeMode) => {
                  this.priority = Math.round(value);
                });
              Text(`P${this.priority}`)
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(COLOR_PRIMARY)
                .width(40)
                .textAlign(TextAlign.End);
            }
            .width('100%');
            Text('优先级越大越先执行；同优先级按规则 id 排序')
              .fontSize(12)
              .fontColor(COLOR_TEXT_MUTE)
              .width('100%');
          }
          .width('100%')
          .padding(12)
          .backgroundColor(COLOR_CARD)
          .borderRadius(RADIUS_CARD);

          Column({ space: 10 }) {
            this.cardTitle('触发条件', '多条条件为「且」关系');
            this.conditionBlock(1);
            this.conditionBlock(2);
          }
          .width('100%')
          .padding(12)
          .backgroundColor(COLOR_CARD)
          .borderRadius(RADIUS_CARD);

          Column({ space: 10 }) {
            this.cardTitle('执行动作', '');
            Row({ space: 10 }) {
              Text(deviceIconOf(this.currentDevice().id))
                .fontSize(18)
                .width(36)
                .height(36)
                .textAlign(TextAlign.Center)
                .backgroundColor(COLOR_PRIMARY_SOFT)
                .borderRadius(10);
              Column({ space: 2 }) {
                Text(this.currentDevice().name)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(COLOR_TEXT);
                Text(this.actionPower ? `开启 · ${this.actionLevel}${levelUnitOf(this.currentDevice().type)}` : '关闭')
                  .fontSize(11)
                  .fontColor(COLOR_TEXT_MUTE);
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start);

              if (this.devices.length > 0) {
                Select(this.devices.map((d: DeviceState): SelectOption => {
                  const option: SelectOption = { value: d.name };
                  return option;
                }))
                  .selected(this.targetDeviceIndex)
                  .value(this.currentDevice().name)
                  .font({ size: 13 })
                  .onSelect((index: number, value: string) => {
                    this.targetDeviceIndex = index;
                    this.actionLevel = Math.min(this.actionLevel, levelMaxOf(this.currentDevice().type));
                  });
              } else {
                Text('设备加载中…')
                  .fontSize(12)
                  .fontColor(COLOR_TEXT_MUTE);
              }
            }
            .width('100%');

            Row() {
              Text('开关').fontSize(13).fontColor(COLOR_TEXT_SUB).layoutWeight(1);
              Toggle({ type: ToggleType.Switch, isOn: this.actionPower })
                .selectedColor(COLOR_ACCENT)
                .onChange((on: boolean) => {
                  this.actionPower = on;
                });
            }
            .width('100%');

            Row() {
              Text(levelUnitOf(this.currentDevice().type))
                .fontSize(13).fontColor(COLOR_TEXT_SUB).width(52);
              Slider({
                min: 0,
                max: levelMaxOf(this.currentDevice().type),
                step: 1,
                value: this.actionLevel
              })
                .layoutWeight(1)
                .selectedColor(COLOR_ACCENT)
                .enabled(this.actionPower)
                .onChange((value: number, mode: SliderChangeMode) => {
                  this.actionLevel = Math.round(value);
                });
              Text(`${this.actionLevel}`)
                .fontSize(12)
                .fontColor(COLOR_ACCENT)
                .width(28)
                .textAlign(TextAlign.End);
            }
            .width('100%');
          }
          .width('100%')
          .padding(12)
          .backgroundColor(COLOR_CARD)
          .borderRadius(RADIUS_CARD);

          // 预览
          Column({ space: 4 }) {
            Text('规则预览').fontSize(12).fontColor(COLOR_ACCENT);
            Text(`当 ${this.previewText()} 时，${this.actionPower ? '开启' : '关闭'}${this.currentDevice().name}` +
              `${this.actionPower ? ` 到 ${this.actionLevel}${levelUnitOf(this.currentDevice().type)}` : ''}`)
              .fontSize(13)
              .fontColor(COLOR_TEXT_SUB)
              .lineHeight(20);
          }
          .width('100%')
          .padding(12)
          .backgroundColor(COLOR_ACCENT_SOFT)
          .borderRadius(RADIUS_CARD)
          .alignItems(HorizontalAlign.Start);

          // 冲突预检
          if (this.conflictHints().length > 0) {
            Column({ space: 6 }) {
              Text('⚠ 潜在冲突').fontSize(12).fontWeight(FontWeight.Bold).fontColor(COLOR_WARN);
              ForEach(this.conflictHints(), (hint: ConflictHint, index: number) => {
                Text(`与 P${hint.otherPriority}「${hint.otherRuleName}」都会控制${hint.deviceName}，` +
                  `${hint.winner === 'candidate' ? '本规则优先级更高，将生效' : '对方优先级更高，本规则动作会被覆盖'}`)
                  .fontSize(12)
                  .fontColor('#7A4600')
                  .width('100%');
              }, (hint: ConflictHint, index: number) => `${index}_${hint.otherRuleId}`);
            }
            .width('100%')
            .padding(12)
            .backgroundColor(COLOR_WARN_SOFT)
            .borderRadius(RADIUS_CARD)
            .alignItems(HorizontalAlign.Start);
          }

          Button(this.ruleId.length > 0 ? '保存修改' : '创建规则')
            .width('100%')
            .height(46)
            .fontSize(15)
            .backgroundColor(COLOR_ACCENT)
            .borderRadius(14)
            .margin({ top: 2, bottom: 24 })
            .onClick(() => {
              this.save();
            });
        }
        .width('100%')
        .padding(14);
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off);
    }
    .width('100%')
    .height('100%')
    .backgroundColor(COLOR_BG);
  }
}
