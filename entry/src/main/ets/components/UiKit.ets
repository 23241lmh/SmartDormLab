import {
  COLOR_CARD, COLOR_TEXT, COLOR_TEXT_MUTE, COLOR_TEXT_SUB, RADIUS_CARD, SIZE_BODY, SIZE_HINT,
  SIZE_MICRO
} from '../common/Theme';

// 数据小卡片：用于环境概览与演练统计
@Component
export struct StatChip {
  @Prop icon: string = '';
  @Prop value: string = '';
  @Prop label: string = '';
  @Prop tint: string = COLOR_TEXT;
  @Prop tintSoft: string = '#F1F4F8';

  build() {
    Row({ space: 10 }) {
      Text(this.icon)
        .fontSize(20)
        .width(40)
        .height(40)
        .textAlign(TextAlign.Center)
        .backgroundColor(this.tintSoft)
        .borderRadius(12);

      Column({ space: 1 }) {
        Text(this.value)
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.tint);
        Text(this.label)
          .fontSize(SIZE_MICRO)
          .fontColor(COLOR_TEXT_MUTE);
      }
      .alignItems(HorizontalAlign.Start);
    }
    .layoutWeight(1)
    .padding({ left: 11, right: 11, top: 11, bottom: 11 })
    .backgroundColor(COLOR_CARD)
    .borderRadius(12);
  }
}

// 区块标题：左侧竖条 + 标题 + 可选右侧操作
@Component
export struct SectionHeader {
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop actionText: string = '';
  onAction: () => void = () => {
  };

  build() {
    Row({ space: 8 }) {
      Column()
        .width(4)
        .height(16)
        .borderRadius(2)
        .backgroundColor('#123F76');

      Text(this.title)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(COLOR_TEXT);

      if (this.subtitle.length > 0) {
        Text(this.subtitle)
          .fontSize(SIZE_MICRO)
          .fontColor(COLOR_TEXT_MUTE);
      }

      Blank();

      if (this.actionText.length > 0) {
        Text(this.actionText)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#123F76')
          .padding({ left: 11, right: 11, top: 5, bottom: 5 })
          .backgroundColor('#D6E4F8')
          .borderRadius(8)
          .onClick(() => {
            this.onAction();
          });
      }
    }
    .width('100%')
    .padding({ left: 2, right: 2, top: 4, bottom: 1 });
  }
}

// 空状态占位
@Component
export struct EmptyState {
  @Prop icon: string = '🗂️';
  @Prop title: string = '暂无数据';
  @Prop hint: string = '';

  build() {
    Column({ space: 8 }) {
      Text(this.icon).fontSize(44).opacity(0.9);
      Text(this.title).fontSize(SIZE_BODY).fontColor(COLOR_TEXT_SUB);
      if (this.hint.length > 0) {
        Text(this.hint)
          .fontSize(SIZE_HINT)
          .fontColor(COLOR_TEXT_MUTE)
          .textAlign(TextAlign.Center)
          .padding({ left: 30, right: 30 });
      }
    }
    .width('100%')
    .padding({ top: 70, bottom: 40 })
    .alignItems(HorizontalAlign.Center);
  }
}

// 通用统计横幅：显示本轮触发/冲突数量
@Component
export struct StatBand {
  @Prop items: string[] = [];
  @Prop tints: string[] = [];

  build() {
    Row({ space: 8 }) {
      ForEach(this.items, (item: string, index: number) => {
        Column({ space: 2 }) {
          Text(item.split('|')[0])
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(index < this.tints.length ? this.tints[index] : COLOR_TEXT);
          Text(item.split('|')[1])
            .fontSize(SIZE_MICRO)
            .fontColor(COLOR_TEXT_MUTE);
        }
        .layoutWeight(1)
        .padding({ top: 10, bottom: 10 })
        .backgroundColor('#FFFFFF')
        .borderRadius(RADIUS_CARD);
      }, (item: string, index: number) => `${index}_${item}`);
    }
    .width('100%');
  }
}
