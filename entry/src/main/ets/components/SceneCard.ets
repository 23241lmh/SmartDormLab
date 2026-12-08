import { Scene } from '../common/model/Types';
import {
  COLOR_CARD, COLOR_PRIMARY, COLOR_PRIMARY_SOFT, COLOR_TEXT, COLOR_TEXT_MUTE, RADIUS_CARD,
  SIZE_MICRO
} from '../common/Theme';

// 演练场景卡片：只有「名称+描述」区域与「载入」按钮响应点击，
// 右上角 ✕ 单独响应删除，避免点删除时同时触发载入（ArkUI 点击会向父组件冒泡）。
@Component
export struct SceneCard {
  @Prop scene: Scene;
  onApply: (scene: Scene) => void = (scene: Scene) => {
  };
  onRemove: (scene: Scene) => void = (scene: Scene) => {
  };

  private isCustom(): boolean {
    return this.scene.id.indexOf('custom_') === 0;
  }

  build() {
    Column({ space: 6 }) {
      Row({ space: 4 }) {
        Text(this.scene.name)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(COLOR_TEXT)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis });

        if (this.isCustom()) {
          Text('✕')
            .fontSize(12)
            .fontColor(COLOR_TEXT_MUTE)
            .padding(4)
            .onClick(() => {
              this.onRemove(this.scene);
            });
        }
      }
      .width('100%');

      Column({ space: 6 }) {
        Text(this.scene.description)
          .fontSize(SIZE_MICRO)
          .fontColor(COLOR_TEXT_MUTE)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis });

        Text(this.isCustom() ? '自定义 · 载入' : '载入')
          .fontSize(SIZE_MICRO)
          .fontWeight(FontWeight.Medium)
          .fontColor(COLOR_PRIMARY)
          .padding({ left: 10, right: 10, top: 3, bottom: 3 })
          .backgroundColor(COLOR_PRIMARY_SOFT)
          .borderRadius(8);
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
        this.onApply(this.scene);
      });
    }
    .width(168)
    .alignItems(HorizontalAlign.Start)
    .padding(12)
    .backgroundColor(COLOR_CARD)
    .borderRadius(RADIUS_CARD);
  }
}
