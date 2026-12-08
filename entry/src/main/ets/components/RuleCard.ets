import { Rule } from '../common/model/Types';
import {
  CARD_SHADOW, COLOR_DANGER, COLOR_DANGER_SOFT, COLOR_PRIMARY, COLOR_TEXT, COLOR_TEXT_MUTE,
  COLOR_TEXT_SUB, COLOR_WARN, COLOR_WARN_SOFT, RADIUS_CARD, SIZE_MICRO
} from '../common/Theme';

// 紧凑规则卡：三行布局（标题 / 条件 / 动作 + 操作），约 80vp 高，5 条规则可同屏
// 注意：左侧色条用 border-left 实现，不再用 height('100%') 的子元素——
// 父容器高度未固定时，百分比高度会让卡片被撑满整屏。
@Component
export struct RuleCard {
  @Prop rule: Rule;
  @Prop conditionsText: string = '';
  @Prop actionsText: string = '';
  @Prop conflictText: string = '';
  onToggleChange: (rule: Rule) => void = (rule: Rule) => {
  };
  onEditTap: (rule: Rule) => void = (rule: Rule) => {
  };
  onCopyTap: (rule: Rule) => void = (rule: Rule) => {
  };
  onDeleteTap: (rule: Rule) => void = (rule: Rule) => {
  };

  build() {
    Column({ space: 3 }) {
      // 第一行：优先级 + 名称 + 冲突标记 + 启停
      Row({ space: 6 }) {
        Text(`P${this.rule.priority}`)
          .fontSize(SIZE_MICRO)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .backgroundColor(this.rule.enabled ? COLOR_PRIMARY : COLOR_TEXT_MUTE)
          .borderRadius(5)
          .padding({ left: 5, right: 5, top: 0, bottom: 0 });

        Text(this.rule.name)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.rule.enabled ? COLOR_TEXT : COLOR_TEXT_MUTE)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1);

        if (this.conflictText.length > 0) {
          Text('⚠')
            .fontSize(13)
            .fontColor(COLOR_WARN);
        }

        Toggle({ type: ToggleType.Switch, isOn: this.rule.enabled })
          .selectedColor(COLOR_PRIMARY)
          .onChange((on: boolean) => {
            this.onToggleChange(this.rule);
          });
      }
      .width('100%');

      // 第二行：条件
      Row({ space: 5 }) {
        Text('条件')
          .fontSize(SIZE_MICRO)
          .fontColor(COLOR_PRIMARY)
          .backgroundColor('#D6E4F8')
          .borderRadius(4)
          .padding({ left: 4, right: 4, top: 0, bottom: 0 });
        Text(this.conditionsText)
          .fontSize(12)
          .fontColor(COLOR_TEXT_SUB)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis });
      }
      .width('100%');

      // 第三行：动作 + 三个操作
      Row({ space: 5 }) {
        Text('动作')
          .fontSize(SIZE_MICRO)
          .fontColor('#0B5E4E')
          .backgroundColor('#CFEDE3')
          .borderRadius(4)
          .padding({ left: 4, right: 4, top: 0, bottom: 0 });
        Text(this.actionsText)
          .fontSize(12)
          .fontColor('#0B5E4E')
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis });

        Text('编辑')
          .fontSize(SIZE_MICRO)
          .fontColor(COLOR_PRIMARY)
          .padding({ left: 6, right: 6, top: 1, bottom: 1 })
          .backgroundColor('#E4ECF9')
          .borderRadius(5)
          .onClick(() => {
            this.onEditTap(this.rule);
          });
        Text('复制')
          .fontSize(SIZE_MICRO)
          .fontColor('#2C4A6B')
          .padding({ left: 6, right: 6, top: 1, bottom: 1 })
          .backgroundColor('#EDF1F7')
          .borderRadius(5)
          .onClick(() => {
            this.onCopyTap(this.rule);
          });
        Text('删除')
          .fontSize(SIZE_MICRO)
          .fontColor(COLOR_DANGER)
          .padding({ left: 6, right: 6, top: 1, bottom: 1 })
          .backgroundColor(COLOR_DANGER_SOFT)
          .borderRadius(5)
          .onClick(() => {
            this.onDeleteTap(this.rule);
          });
      }
      .width('100%');

      // 冲突说明：仅冲突时出现，压成一行
      if (this.conflictText.length > 0) {
        Text(this.conflictText)
          .fontSize(10)
          .fontColor(COLOR_WARN)
          .backgroundColor(COLOR_WARN_SOFT)
          .borderRadius(5)
          .padding({ left: 6, right: 6, top: 1, bottom: 1 })
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis });
      }
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 6, bottom: 6 })
    .backgroundColor('#FFFFFF')
    .borderRadius(RADIUS_CARD)
    .border({
      width: { left: 5 },
      color: this.rule.enabled ? COLOR_PRIMARY : COLOR_TEXT_MUTE
    })
    .shadow(CARD_SHADOW)
    .opacity(this.rule.enabled ? 1 : 0.8);
  }
}
