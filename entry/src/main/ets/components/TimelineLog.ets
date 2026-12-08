import { ActionResult, RuleLog } from '../common/model/Types';
import {
  COLOR_ACCENT, COLOR_DANGER, COLOR_DIVIDER, COLOR_TEXT, COLOR_TEXT_MUTE, COLOR_TEXT_SUB,
  COLOR_WARN, SIZE_MICRO
} from '../common/Theme';

// 单条执行记录：左侧时间轴圆点 + 右侧规则名、动作与备注
@Component
export struct TimelineLog {
  @Prop log: RuleLog;
  @Prop isLast: boolean = false;

  private actionSummary(): string {
    if (!this.log.triggered) {
      return '条件未满足，未执行动作';
    }
    const parts: string[] = this.log.actions.map((a: ActionResult): string => {
      const state: string = a.power ? `开 ${a.level}` : '关';
      const base: string = `${a.deviceName} ${state}`;
      return a.overridden ? `${base}（被覆盖）` : base;
    });
    return parts.length === 0 ? '无动作' : parts.join('，');
  }

  build() {
    Row({ space: 10 }) {
      Column() {
        Text(`${this.log.order}`)
          .fontSize(SIZE_MICRO)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .width(22)
          .height(22)
          .textAlign(TextAlign.Center)
          .borderRadius(11)
          .backgroundColor(this.log.triggered ? COLOR_ACCENT : '#B4C1CE');

        if (!this.isLast) {
          // 连接线用固定高度：父 Column 高度由内容决定，layoutWeight 在未定高容器里不可靠
          Column()
            .width(2)
            .height(22)
            .margin({ top: 3 })
            .backgroundColor(COLOR_DIVIDER);
        }
      }
      .width(22)
      .alignItems(HorizontalAlign.Center);

      Column({ space: 3 }) {
        Row({ space: 6 }) {
          Text(this.log.ruleName)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.log.triggered ? COLOR_TEXT : COLOR_TEXT_MUTE)
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis });
          Text(`P${this.log.priority}`)
            .fontSize(SIZE_MICRO)
            .fontColor(COLOR_TEXT_MUTE);
        }
        .width('100%');

        Text(this.actionSummary())
          .fontSize(SIZE_MICRO)
          .fontColor(this.log.triggered ? COLOR_TEXT_SUB : COLOR_TEXT_MUTE)
          .width('100%');

        if (this.log.note.length > 0 && this.log.triggered) {
          Text(this.log.note)
            .fontSize(SIZE_MICRO)
            .fontColor(this.log.note.indexOf('冲突') >= 0 ? COLOR_WARN : COLOR_TEXT_MUTE)
            .width('100%');
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .padding({ bottom: 10 });
    }
    .width('100%')
    .alignItems(VerticalAlign.Top);
  }
}
