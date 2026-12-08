import { promptAction, router } from '@kit.ArkUI';
import { pasteboard } from '@kit.BasicServicesKit';
import { appState } from '../state/AppState';
import {
  DeviceState, EnvSnapshot, ExecRound, Rule, RuleLog, Scene
} from '../common/model/Types';
import {
  describeActions, describeConditions, formatDateTime, formatRoundAsText, periodLabel
} from '../common/model/Formatters';
import {
  ConflictHint, RoundSummary, duplicateRule, precheckConflict, sortRulesForDisplay, summarizeRound
} from '../engine/RuleEngine';
import { DeviceCard } from '../components/DeviceCard';
import { RuleCard } from '../components/RuleCard';
import { TimelineLog } from '../components/TimelineLog';
import { SceneCard } from '../components/SceneCard';
import { RoundCard } from '../components/RoundCard';
import { EmptyState, SectionHeader, StatBand, StatChip } from '../components/UiKit';
import {
  COLOR_ACCENT, COLOR_ACCENT_SOFT, COLOR_BG, COLOR_CARD, COLOR_DANGER, COLOR_DANGER_SOFT,
  COLOR_PRIMARY, COLOR_PRIMARY_SOFT, COLOR_TEXT, COLOR_TEXT_MUTE, COLOR_TEXT_SUB, COLOR_WARN,
  COLOR_WARN_SOFT, RADIUS_CARD, SIZE_HINT, SIZE_MICRO
} from '../common/Theme';

const PERIODS: string[] = ['morning', 'afternoon', 'night'];

@Entry
@Component
struct Index {
  @State devices: DeviceState[] = [];
  @State rules: Rule[] = [];
  @State scenes: Scene[] = [];
  @State rounds: ExecRound[] = [];
  @State env: EnvSnapshot = { temperature: 26, light: 60, present: true, period: 'afternoon' };
  @State activeTab: number = 0;
  @State lastRound: ExecRound | null = null;
  @State ready: boolean = false;
  @State showSceneDialog: boolean = false;
  @State sceneNameDraft: string = '';
  @State expandedRoundId: string = '';
  @State sortByPriority: boolean = false;
  private overviewScroller: Scroller = new Scroller();
  private rulesScroller: Scroller = new Scroller();
  private applyScroller: Scroller = new Scroller();
  private recordsScroller: Scroller = new Scroller();
  // 每轮统计结果只算一次，避免列表里重复调用 summarizeRound
  private summaryCache: Map<string, RoundSummary> = new Map();

  aboutToAppear(): void {
    this.bootstrap();
  }

  private async bootstrap(): Promise<void> {
    await appState.restore();
    this.sync();
    this.ready = true;
  }

  onPageShow(): void {
    if (this.ready) {
      this.sync();
    }
  }

  // 把 AppState 中的数据拉成页面快照；页面只读快照，写操作统一交给 AppState
  private sync(): void {
    this.devices = appState.devices.map((d: DeviceState): DeviceState => {
      const copy: DeviceState = {
        id: d.id, type: d.type, name: d.name, powered: d.powered, level: d.level
      };
      return copy;
    });
    this.rules = appState.rules.map((r: Rule): Rule => {
      const copy: Rule = {
        id: r.id, name: r.name, enabled: r.enabled,
        conditions: r.conditions, actions: r.actions, priority: r.priority
      };
      return copy;
    });
    this.scenes = appState.scenes;
    this.rounds = appState.rounds;
    this.env = {
      temperature: appState.currentEnv.temperature,
      light: appState.currentEnv.light,
      present: appState.currentEnv.present,
      period: appState.currentEnv.period
    };
  }

  // ---------- 派生数据 ----------

  poweredCount(): number {
    return this.devices.filter((d: DeviceState) => d.powered).length;
  }

  // 最近一轮里真正改写了某台设备的规则名
  ownerRuleOf(deviceId: string): string {
    if (this.rounds.length === 0) {
      return '';
    }
    const latest: ExecRound = this.rounds[0];
    for (const log of latest.logs) {
      for (const action of log.actions) {
        if (action.deviceId === deviceId && action.applied && !action.overridden) {
          return log.ruleName;
        }
      }
    }
    return '';
  }

  // 规则之间的潜在冲突提示（同一设备、动作不同）
  conflictTextOf(rule: Rule): string {
    const hints: ConflictHint[] = precheckConflict(rule, this.rules, this.devices);
    if (hints.length === 0) {
      return '';
    }
    const first: ConflictHint = hints[0];
    const suffix: string = hints.length > 1 ? `（共 ${hints.length} 处）` : '';
    return `与 P${first.otherPriority}「${first.otherRuleName}」争用${first.deviceName}${suffix}`;
  }

  summaryOf(round: ExecRound): RoundSummary {
    const cached: RoundSummary | undefined = this.summaryCache.get(round.roundId);
    if (cached !== undefined) {
      return cached;
    }
    const computed: RoundSummary = summarizeRound(round);
    this.summaryCache.set(round.roundId, computed);
    return computed;
  }

  // ---------- 操作 ----------

  async onToggleRule(rule: Rule): Promise<void> {
    await appState.toggleRule(rule.id);
    this.sync();
    promptAction.showToast({ message: rule.enabled ? `已停用「${rule.name}」` : `已启用「${rule.name}」` });
  }

  onRemoveRule(rule: Rule): void {
    AlertDialog.show({
      title: '删除规则',
      message: `确定删除「${rule.name}」吗？删除后不会恢复。`,
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        fontColor: COLOR_DANGER,
        action: () => {
          this.doRemoveRule(rule);
        }
      }
    });
  }

  private async doRemoveRule(rule: Rule): Promise<void> {
    await appState.removeRule(rule.id);
    this.sync();
    promptAction.showToast({ message: '规则已删除' });
  }

  async onCopyRule(rule: Rule): Promise<void> {
    const copy: Rule = duplicateRule(rule, `rule_${Date.now()}`);
    await appState.upsertRule(copy);
    this.sync();
    promptAction.showToast({ message: `已复制为「${copy.name}」` });
  }

  async saveAsScene(): Promise<void> {
    const name: string = this.sceneNameDraft.trim();
    if (name.length === 0) {
      promptAction.showToast({ message: '请先填写场景名称' });
      return;
    }
    await appState.addScene(name, this.env);
    this.sceneNameDraft = '';
    this.showSceneDialog = false;
    this.sync();
    promptAction.showToast({ message: `已保存场景「${name}」` });
  }

  async removeScene(scene: Scene): Promise<void> {
    await appState.removeScene(scene.id);
    this.sync();
    promptAction.showToast({ message: `已删除场景「${scene.name}」` });
  }

  async removeRound(round: ExecRound): Promise<void> {
    await appState.removeRound(round.roundId);
    if (this.lastRound !== null && (this.lastRound as ExecRound).roundId === round.roundId) {
      this.lastRound = null;
    }
    this.sync();
    promptAction.showToast({ message: '该轮记录已删除' });
  }

  sortedRules(): Rule[] {
    return sortRulesForDisplay(this.rules, this.sortByPriority);
  }

  async allOff(): Promise<void> {
    await appState.allDevicesOff();
    this.sync();
    promptAction.showToast({ message: '已关闭全部设备' });
  }

  // 把某一轮记录复制成纯文本，方便写报告或答辩
  async copyRound(round: ExecRound): Promise<void> {
    const index: number = this.rounds.indexOf(round) + 1;
    const text: string = formatRoundAsText(round, index);
    try {
      const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      await pasteboard.getSystemPasteboard().setData(data);
      promptAction.showToast({ message: '本轮记录已复制到剪贴板' });
    } catch (e) {
      promptAction.showToast({ message: '复制失败，请重试' });
    }
  }

  openEditor(ruleId: string): void {
    router.pushUrl({ url: 'pages/RuleEditPage', params: { ruleId: ruleId } });
  }

  async applyScene(scene: Scene): Promise<void> {
    await appState.applyScene(scene);
    this.sync();
    this.lastRound = null;
    promptAction.showToast({ message: `已加载场景「${scene.name}」` });
  }

  // 运行模拟：先把当前环境写回状态层，再执行引擎，避免"改了没保存"导致结果与界面不一致
  async runSimulation(sceneName: string): Promise<void> {
    await appState.updateEnv(this.env);
    const round: ExecRound = await appState.runSimulation(sceneName);
    this.lastRound = round;
    this.sync();
    const summary: RoundSummary = summarizeRound(round);
    let msg: string = `触发 ${summary.triggered} 条规则，改变 ${summary.changedDeviceNames.length} 台设备`;
    if (summary.conflictCount > 0) {
      msg = `${msg}，${summary.conflictCount} 处冲突已按优先级裁决`;
    }
    promptAction.showToast({ message: msg });
  }

  async clearRounds(): Promise<void> {
    await appState.clearRounds();
    this.lastRound = null;
    this.sync();
    promptAction.showToast({ message: '演练记录已清空' });
  }

  async onPowerChange(device: DeviceState, on: boolean): Promise<void> {
    await appState.setDevicePower(device.id, on);
    this.sync();
  }

  async onLevelChange(device: DeviceState, value: number, mode: SliderChangeMode): Promise<void> {
    appState.setDeviceLevelLive(device.id, Math.round(value));
    this.sync();
    if (mode === SliderChangeMode.End) {
      await appState.flushDeviceSettings();
      this.sync();
    }
  }

  // ---------- 顶部与底部导航 ----------

  @Builder
  header() {
    Column({ space: 8 }) {
      Row() {
        Column({ space: 2 }) {
          Text('智宿联动实验室')
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF');
          Text('智能宿舍 · 自动化规则编排与演练')
            .fontSize(SIZE_HINT)
            .fontColor('#C9DCF3');
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start);

        Text(`${this.poweredCount()}/${this.devices.length}`)
          .fontSize(13)
          .fontColor('#FFFFFF')
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .backgroundColor('#33FFFFFF')
          .borderRadius(10);
      }
      .width('100%');

      Row({ space: 8 }) {
        this.headerChip(`🌡 ${this.env.temperature}℃`);
        this.headerChip(`☀ ${this.env.light}`);
        this.headerChip(this.env.present ? '🧑 有人' : '🧑 无人');
        this.headerChip(`🕒 ${periodLabel(this.env.period)}`);
      }
      .width('100%');
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 12, bottom: 12 })
    .linearGradient({
      direction: GradientDirection.Bottom,
      colors: [['#1B4479', 0.0], ['#2A66AD', 1.0]]
    })
    .borderRadius({ bottomLeft: 22, bottomRight: 22 });
  }

  @Builder
  headerChip(text: string) {
    Text(text)
      .fontSize(12)
      .fontColor('#EAF2FC')
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
      .backgroundColor('#26FFFFFF')
      .borderRadius(8);
  }

  @Builder
  tabItem(index: number, icon: string, label: string) {
    Column({ space: 2 }) {
      Text(icon)
        .fontSize(19)
        .opacity(this.activeTab === index ? 1 : 0.5);
      Text(label)
        .fontSize(11)
        .fontWeight(this.activeTab === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.activeTab === index ? COLOR_PRIMARY : COLOR_TEXT_MUTE);
    }
    .width('100%')
    .height(46)
    .justifyContent(FlexAlign.Center);
  }

  // ---------- 总览 ----------

  @Builder
  overviewView() {
    Scroll(this.overviewScroller) {
      Column({ space: 8 }) {
        SectionHeader({ title: '环境概览', subtitle: 'Mock 数据' });
        Column({ space: 8 }) {
          Row({ space: 8 }) {
            StatChip({
              icon: '🌡️', value: `${this.env.temperature} ℃`, label: '室内温度',
              tint: COLOR_DANGER, tintSoft: COLOR_DANGER_SOFT
            });
            StatChip({
              icon: '☀️', value: `${this.env.light}`, label: '光照强度',
              tint: COLOR_WARN, tintSoft: COLOR_WARN_SOFT
            });
          }
          .width('100%');

          Row({ space: 8 }) {
            StatChip({
              icon: '🧑', value: this.env.present ? '有人' : '无人', label: '在寝状态',
              tint: COLOR_ACCENT, tintSoft: COLOR_ACCENT_SOFT
            });
            StatChip({
              icon: '🕒', value: periodLabel(this.env.period), label: '当前时段',
              tint: COLOR_PRIMARY, tintSoft: COLOR_PRIMARY_SOFT
            });
          }
          .width('100%');
        }
        .width('100%');

        // 最近一轮摘要：让总览页一眼看到"上次模拟发生了什么"，点击直达记录页
        if (this.rounds.length > 0) {
          Row({ space: 10 }) {
            Text('📌')
              .fontSize(16)
              .width(34)
              .height(34)
              .textAlign(TextAlign.Center)
              .backgroundColor(COLOR_PRIMARY_SOFT)
              .borderRadius(10);

            Column({ space: 2 }) {
              Text(`最近一轮：${(this.rounds[0]).sceneName}`)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(COLOR_TEXT);
              Text(`触发 ${this.summaryOf(this.rounds[0]).triggered} 条 · ` +
                `覆盖 ${this.summaryOf(this.rounds[0]).overridden} 次 · ` +
                `冲突 ${this.summaryOf(this.rounds[0]).conflictCount} 处 · ` +
                `${formatDateTime((this.rounds[0]).timestamp)}`)
                .fontSize(SIZE_MICRO)
                .fontColor(COLOR_TEXT_MUTE)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis });
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start);

            Text('查看')
              .fontSize(12)
              .fontColor(COLOR_PRIMARY)
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
              .backgroundColor(COLOR_PRIMARY_SOFT)
              .borderRadius(7)
              .onClick(() => {
                this.activeTab = 3;
              });
          }
          .width('100%')
          .padding(10)
          .backgroundColor(COLOR_CARD)
          .borderRadius(RADIUS_CARD);
        }

        SectionHeader({
          title: '设备', subtitle: `${this.poweredCount()} 台运行中`,
          actionText: '全部关闭', onAction: () => {
            this.allOff();
          }
        });

        Column({ space: 10 }) {
          ForEach(this.devices, (device: DeviceState) => {
            DeviceCard({
              device: device,
              ownerRule: this.ownerRuleOf(device.id),
              onPowerChange: (d: DeviceState, on: boolean) => {
                this.onPowerChange(d, on);
              },
              onLevelChange: (d: DeviceState, value: number, mode: SliderChangeMode) => {
                this.onLevelChange(d, value, mode);
              }
            });
          }, (device: DeviceState) => `${device.id}_${device.powered}_${device.level}`);
        }
        .width('100%');

        Button() {
          Row({ space: 8 }) {
            Text('▶').fontSize(13).fontColor('#FFFFFF');
            Text('运行一轮模拟').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#FFFFFF');
          }
        }
        .width('100%')
        .height(48)
        .margin({ top: 10, bottom: 24 })
        .backgroundColor(COLOR_ACCENT)
        .borderRadius(14)
        .onClick(() => {
          this.runSimulation('手动场景');
        });
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 4 });
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off);
  }

  // ---------- 规则 ----------

  @Builder
  rulesView() {
    Column() {
      Column() {
        // 单行工具条：标题 + 条数 + 排序切换 + 新增，省掉一整行高度
        Row({ space: 8 }) {
          Column()
            .width(4)
            .height(16)
            .borderRadius(2)
            .backgroundColor(COLOR_PRIMARY);

          Text('自动化规则')
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(COLOR_TEXT);

          Text(`共 ${this.rules.length} 条`)
            .fontSize(SIZE_MICRO)
            .fontColor(COLOR_TEXT_MUTE);

          Blank();

          Text(this.sortByPriority ? 'P 排序' : '默认序')
            .fontSize(SIZE_MICRO)
            .fontColor(this.sortByPriority ? '#FFFFFF' : COLOR_PRIMARY)
            .backgroundColor(this.sortByPriority ? COLOR_PRIMARY : COLOR_PRIMARY_SOFT)
            .borderRadius(7)
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .onClick(() => {
              this.sortByPriority = !this.sortByPriority;
            });

          Text('+ 新增')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .backgroundColor(COLOR_PRIMARY)
            .borderRadius(7)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .onClick(() => {
              this.openEditor('');
            });
        }
        .width('100%');
      }
      .padding({ left: 14, right: 14, top: 8, bottom: 4 });

      Scroll(this.rulesScroller) {
        Column({ space: 7 }) {
          ForEach(this.sortedRules(), (rule: Rule) => {
            RuleCard({
              rule: rule,
              conditionsText: describeConditions(rule),
              actionsText: describeActions(rule, this.devices),
              conflictText: this.conflictTextOf(rule),
              onToggleChange: (r: Rule) => {
                this.onToggleRule(r);
              },
              onEditTap: (r: Rule) => {
                this.openEditor(r.id);
              },
              onCopyTap: (r: Rule) => {
                this.onCopyRule(r);
              },
              onDeleteTap: (r: Rule) => {
                this.onRemoveRule(r);
              }
            });
          }, (rule: Rule) => `${rule.id}_${rule.enabled}_${rule.priority}_${rule.name}`);

          if (this.rules.length === 0) {
            EmptyState({ icon: '📋', title: '还没有规则', hint: '点击右上角「+ 新增」创建第一条自动化规则' });
          }
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 6, bottom: 24 });
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off);
    }
    .width('100%')
    .height('100%');
  }

  // ---------- 演练 ----------

  @Builder
  applyView() {
    Scroll(this.applyScroller) {
      Column({ space: 8 }) {
        SectionHeader({
          title: '演练场景', subtitle: '一键载入 Mock 数据',
          actionText: '+ 存为场景', onAction: () => {
            this.showSceneDialog = true;
            this.sceneNameDraft = '';
          }
        });

        Scroll() {
          Row({ space: 10 }) {
            ForEach(this.scenes, (scene: Scene) => {
              SceneCard({
                scene: scene,
                onApply: (item: Scene) => {
                  this.applyScene(item);
                },
                onRemove: (item: Scene) => {
                  this.removeScene(item);
                }
              });
            }, (scene: Scene) => scene.id);
          }
          .padding({ right: 14 });
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%');

        SectionHeader({ title: '环境调节', subtitle: '拖动即时预览，运行前自动保存' });

        Column({ space: 14 }) {
          Row() {
            Text('🌡️').fontSize(15).width(22);
            Text('温度').fontSize(13).fontColor(COLOR_TEXT_SUB).width(38);
            Slider({ min: 10, max: 40, step: 1, value: this.env.temperature })
              .layoutWeight(1)
              .selectedColor(COLOR_DANGER)
              .onChange((value: number, mode: SliderChangeMode) => {
                this.env.temperature = Math.round(value);
              });
            Text(`${this.env.temperature}℃`)
              .fontSize(12)
              .fontColor(COLOR_TEXT)
              .width(46)
              .textAlign(TextAlign.End);
          }
          .width('100%');

          Row() {
            Text('☀️').fontSize(15).width(22);
            Text('光照').fontSize(13).fontColor(COLOR_TEXT_SUB).width(38);
            Slider({ min: 0, max: 100, step: 1, value: this.env.light })
              .layoutWeight(1)
              .selectedColor(COLOR_WARN)
              .onChange((value: number, mode: SliderChangeMode) => {
                this.env.light = Math.round(value);
              });
            Text(`${this.env.light}`)
              .fontSize(12)
              .fontColor(COLOR_TEXT)
              .width(46)
              .textAlign(TextAlign.End);
          }
          .width('100%');

          Row() {
            Text('🧑').fontSize(15).width(22);
            Text('有人').fontSize(13).fontColor(COLOR_TEXT_SUB).layoutWeight(1);
            Toggle({ type: ToggleType.Switch, isOn: this.env.present })
              .selectedColor(COLOR_ACCENT)
              .onChange((on: boolean) => {
                this.env.present = on;
              });
          }
          .width('100%');

          Row() {
            Text('🕒').fontSize(15).width(22);
            Text('时段').fontSize(13).fontColor(COLOR_TEXT_SUB).layoutWeight(1);
            Select([
              { value: '清晨' },
              { value: '午后' },
              { value: '夜间' }
            ])
              .selected(this.periodIndex())
              .value(periodLabel(this.env.period))
              .font({ size: 13 })
              .onSelect((index: number, value: string) => {
                this.env.period = PERIODS[index];
              });
          }
          .width('100%');
        }
        .width('100%')
        .padding(14)
        .backgroundColor(COLOR_CARD)
        .borderRadius(RADIUS_CARD);

        Button() {
          Row({ space: 8 }) {
            Text('▶').fontSize(13).fontColor('#FFFFFF');
            Text('运行一轮模拟').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#FFFFFF');
          }
        }
        .width('100%')
        .height(48)
        .margin({ top: 6 })
        .backgroundColor(COLOR_ACCENT)
        .borderRadius(14)
        .onClick(() => {
          this.runSimulation('当前环境');
        });

        if (this.lastRound !== null) {
          Column({ space: 8 }) {
            SectionHeader({ title: '本轮执行结果', subtitle: formatDateTime((this.lastRound as ExecRound).timestamp) });
            StatBand({
              items: [
                `${this.summaryOf(this.lastRound as ExecRound).triggered}|触发规则`,
                `${this.summaryOf(this.lastRound as ExecRound).applied}|生效动作`,
                `${this.summaryOf(this.lastRound as ExecRound).overridden}|被覆盖`,
                `${this.summaryOf(this.lastRound as ExecRound).conflictCount}|冲突`
              ],
              tints: [COLOR_ACCENT, COLOR_PRIMARY, COLOR_WARN, COLOR_DANGER]
            });
            Column() {
              ForEach((this.lastRound as ExecRound).logs, (log: RuleLog, index: number) => {
                TimelineLog({
                  log: log,
                  isLast: index === (this.lastRound as ExecRound).logs.length - 1
                });
              }, (log: RuleLog) => log.logId);
            }
            .width('100%')
            .padding(14)
            .backgroundColor(COLOR_CARD)
            .borderRadius(RADIUS_CARD);

            if ((this.lastRound as ExecRound).conflictMessages.length > 0) {
              Column({ space: 6 }) {
                Text('冲突裁决')
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(COLOR_WARN);
                ForEach((this.lastRound as ExecRound).conflictMessages, (msg: string, index: number) => {
                  Text(`· ${msg}`)
                    .fontSize(11)
                    .fontColor('#8A5A12')
                    .width('100%');
                }, (msg: string, index: number) => `${index}_${msg}`);
              }
              .width('100%')
              .padding(12)
              .backgroundColor(COLOR_WARN_SOFT)
              .borderRadius(RADIUS_CARD)
              .alignItems(HorizontalAlign.Start);
            }
          }
          .width('100%')
          .margin({ top: 6 });
        }
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 4, bottom: 24 });
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off);
  }

  periodIndex(): number {
    const idx: number = PERIODS.indexOf(this.env.period);
    return idx < 0 ? 1 : idx;
  }

  // ---------- 记录 ----------

  @Builder
  recordsView() {
    Column() {
      Column() {
        SectionHeader({
          title: '演练记录', subtitle: `最近 ${this.rounds.length} 轮`,
          actionText: this.rounds.length > 0 ? '清空' : '', onAction: () => {
            this.clearRounds();
          }
        });
      }
      .padding({ left: 14, right: 14, top: 4 });

      Scroll(this.recordsScroller) {
        Column({ space: 10 }) {
          if (this.rounds.length === 0) {
            EmptyState({
              icon: '🕘', title: '还没有演练记录',
              hint: '到「演练」页点一次「运行一轮模拟」，这里会保留最近 20 轮的完整执行过程'
            });
          }

          ForEach(this.rounds, (round: ExecRound, index: number) => {
            RoundCard({
              round: round,
              roundIndex: index + 1,
              expanded: this.expandedRoundId === round.roundId,
              triggered: this.summaryOf(round).triggered,
              overridden: this.summaryOf(round).overridden,
              conflictCount: this.summaryOf(round).conflictCount,
              changedCount: this.summaryOf(round).changedDeviceNames.length,
              onCopy: (item: ExecRound) => {
                this.copyRound(item);
              },
              onDelete: (item: ExecRound) => {
                this.removeRound(item);
              },
              onToggleExpand: (item: ExecRound) => {
                this.expandedRoundId = this.expandedRoundId === item.roundId ? '' : item.roundId;
              }
            });
          }, (round: ExecRound) => `${round.roundId}_${this.expandedRoundId === round.roundId}`);
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 6, bottom: 24 });
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off);
    }
    .width('100%')
    .height('100%');
  }


  // 保存当前环境为自定义场景的弹层
  @Builder
  sceneDialog() {
    Column() {
      Column({ space: 12 }) {
        Text('保存为场景')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(COLOR_TEXT)
          .width('100%');

        Text(`${this.env.temperature}℃ · 光照 ${this.env.light} · ` +
          `${this.env.present ? '有人' : '无人'} · ${periodLabel(this.env.period)}`)
          .fontSize(11)
          .fontColor(COLOR_TEXT_MUTE)
          .width('100%');

        TextInput({ text: this.sceneNameDraft, placeholder: '给这组环境起个名字' })
          .height(40)
          .fontSize(14)
          .backgroundColor('#F5F8FC')
          .borderRadius(8)
          .onChange((value: string) => {
            this.sceneNameDraft = value;
          });

        Row({ space: 10 }) {
          Button('取消')
            .layoutWeight(1)
            .height(40)
            .backgroundColor('#EEF2F8')
            .fontColor(COLOR_TEXT_SUB)
            .onClick(() => {
              this.showSceneDialog = false;
            });
          Button('保存')
            .layoutWeight(1)
            .height(40)
            .backgroundColor(COLOR_ACCENT)
            .onClick(() => {
              this.saveAsScene();
            });
        }
        .width('100%');
      }
      .width('82%')
      .padding(18)
      .backgroundColor(COLOR_CARD)
      .borderRadius(18)
      .alignItems(HorizontalAlign.Start);
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#66000000');
  }

  build() {
    Stack() {
      Column() {
        this.header();

        Tabs({ barPosition: BarPosition.End, index: this.activeTab }) {
          TabContent() {
            this.overviewView();
          }
          .tabBar(this.tabItem(0, '🏠', '总览'))

          TabContent() {
            this.rulesView();
          }
          .tabBar(this.tabItem(1, '📋', '规则'))

          TabContent() {
            this.applyView();
          }
          .tabBar(this.tabItem(2, '🎛️', '演练'))

          TabContent() {
            this.recordsView();
          }
          .tabBar(this.tabItem(3, '🕘', '记录'))
        }
        .layoutWeight(1)
        .barHeight(54)
        .onChange((index: number) => {
          this.activeTab = index;
          if (index === 0 || index === 1) {
            this.sync();
          }
        });
      }
      .width('100%')
      .height('100%');

      if (this.showSceneDialog) {
        this.sceneDialog();
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(COLOR_BG);
  }
}
