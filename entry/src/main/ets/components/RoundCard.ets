import { ExecRound, RuleLog } from '../common/model/Types';
import { formatDateTime, periodLabel } from '../common/model/Formatters';
import { TimelineLog } from './TimelineLog';
import {
  COLOR_CARD, COLOR_DANGER, COLOR_PRIMARY, COLOR_PRIMARY_SOFT, COLOR_TEXT, COLOR_TEXT_MUTE,
  COLOR_WARN_SOFT, RADIUS_CARD, SIZE_MICRO
} from '../common/Theme';

// 一条演练记录卡：轮次头 + 统计 + 执行时间轴（默认只展开前 3 条）
@Component
export struct RoundCard {
  @Prop round: ExecRound;
  @Prop roundIndex: number = 1;
  @Prop expanded: boolean = false;
  @Prop triggered: number = 0;
  @Prop overridden: number = 0;
  @Prop conflictCount: number = 0;
  @Prop changedCount: number = 0;
  onCopy: (round: ExecRound) => void = (round: ExecRound) => {
  };
  onDelete: (round: ExecRound) => void = (round: ExecRound) => {
  };
  onToggleExpand: (round: ExecRound) => void = (round: ExecRound) => {
  };

  private visibleLogs(): RuleLog[] {
    if (this.expanded) {
      return this.round.logs;
    }
    return this.round.logs.slice(0, 3);
  }

  @Builder
  miniStat(value: string, label: string, tint: string) {
    Row({ space: 4 }) {
      Text(value).fontSize(14).fontWeight(FontWeight.Bold).fontColor(tint);
      Text(label).fontSize(SIZE_MICRO).fontColor(COLOR_TEXT_MUTE);
    }
    .padding({ left: 8, right: 8, top: 3, bottom: 3 })
    .backgroundColor('#EFF3F9')
    .borderRadius(6);
  }

  build() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text(`第 ${this.roundIndex} 轮`)
          .fontSize(SIZE_MICRO)
          .fontWeight(FontWeight.Medium)
          .fontColor(COLOR_PRIMARY)
          .backgroundColor(COLOR_PRIMARY_SOFT)
          .borderRadius(6)
          .padding({ left: 6, right: 6, top: 2, bottom: 2 });
        Text(this.round.sceneName)
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(COLOR_TEXT)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis });
        Text('复制')
          .fontSize(SIZE_MICRO)
          .fontColor(COLOR_PRIMARY)
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .backgroundColor(COLOR_PRIMARY_SOFT)
          .borderRadius(6)
          .onClick(() => {
            this.onCopy(this.round);
          });
        Text('✕')
          .fontSize(13)
          .fontColor(COLOR_TEXT_MUTE)
          .padding(4)
          .onClick(() => {
            this.onDelete(this.round);
          });
      }
      .width('100%');

      // 时间与环境放到第二行，避免标题行在窄屏上被挤成一条缝
      Text(`${formatDateTime(this.round.timestamp)} ｜ ${this.round.env.temperature}℃ · 光照 ` +
        `${this.round.env.light} · ${this.round.env.present ? '有人' : '无人'} · ` +
        `${periodLabel(this.round.env.period)}`)
        .fontSize(SIZE_MICRO)
        .fontColor(COLOR_TEXT_MUTE)
        .width('100%')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis });

      Row({ space: 8 }) {
        this.miniStat(`${this.triggered}`, '触发', '#0E6B58');
        this.miniStat(`${this.overridden}`, '覆盖', '#8A5300');
        this.miniStat(`${this.conflictCount}`, '冲突', COLOR_DANGER);
        this.miniStat(`${this.changedCount}`, '设备变化', COLOR_PRIMARY);
      }
      .width('100%');

      Column() {
        ForEach(this.visibleLogs(), (log: RuleLog, logIndex: number) => {
          TimelineLog({
            log: log,
            isLast: logIndex === this.visibleLogs().length - 1 && !(this.round.logs.length > 3 && !this.expanded)
          });
        }, (log: RuleLog) => log.logId);
      }
      .width('100%');

      if (this.round.logs.length > 3) {
        Text(this.expanded ? '收起' : `展开其余 ${this.round.logs.length - 3} 条`)
          .fontSize(12)
          .fontColor(this.expanded ? COLOR_TEXT_MUTE : COLOR_PRIMARY)
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: 4, bottom: 2 })
          .onClick(() => {
            this.onToggleExpand(this.round);
          });
      }

      if (this.round.conflictMessages.length > 0) {
        Text(`冲突 ${this.round.conflictMessages.length} 处：` + this.round.conflictMessages.join('；'))
          .fontSize(SIZE_MICRO)
          .fontColor('#7A4600')
          .width('100%')
          .padding(8)
          .backgroundColor(COLOR_WARN_SOFT)
          .borderRadius(8);
      }
    }
    .width('100%')
    .padding(12)
    .backgroundColor(COLOR_CARD)
    .borderRadius(RADIUS_CARD)
    .alignItems(HorizontalAlign.Start);
  }
}
