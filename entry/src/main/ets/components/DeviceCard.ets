import { DeviceState } from '../common/model/Types';
import { deviceIconOf, levelMaxOf, levelUnitOf } from '../common/model/DefaultData';
import {
  CARD_SHADOW, COLOR_TEXT, COLOR_TEXT_MUTE, RADIUS_CARD, SIZE_CARD_TITLE, SIZE_MICRO,
  deviceAccentColor, deviceSoftColor
} from '../common/Theme';

// 设备卡片：图标底色加深、字号上调，状态与归属规则一眼可见
@Component
export struct DeviceCard {
  @Prop device: DeviceState;
  @Prop ownerRule: string = '';
  onPowerChange: (device: DeviceState, on: boolean) => void = (device: DeviceState, on: boolean) => {
  };
  onLevelChange: (device: DeviceState, value: number, mode: SliderChangeMode) => void =
    (device: DeviceState, value: number, mode: SliderChangeMode) => {
    };

  build() {
    Column({ space: 10 }) {
      Row({ space: 12 }) {
        Column() {
          Text(deviceIconOf(this.device.id)).fontSize(22)
        }
        .width(46)
        .height(46)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(deviceSoftColor(this.device.id))
        .borderRadius(15)
        .border({ width: 1.5, color: deviceAccentColor(this.device.id) });

        Column({ space: 4 }) {
          Text(this.device.name)
            .fontSize(SIZE_CARD_TITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor(COLOR_TEXT);

          Row({ space: 6 }) {
            Text(this.device.powered ? `运行中 · ${this.device.level}${levelUnitOf(this.device.type)}` : '已关闭')
              .fontSize(SIZE_MICRO)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.device.powered ? '#FFFFFF' : COLOR_TEXT_MUTE)
              .backgroundColor(this.device.powered ? deviceAccentColor(this.device.id) : '#EDF1F6')
              .borderRadius(6)
              .padding({ left: 7, right: 7, top: 2, bottom: 2 });

            if (this.ownerRule.length > 0) {
              Text(`由「${this.ownerRule}」控制`)
                .fontSize(SIZE_MICRO)
                .fontColor(COLOR_TEXT_MUTE)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1);
            }
          }
          .width('100%');
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start);

        Toggle({ type: ToggleType.Switch, isOn: this.device.powered })
          .selectedColor(deviceAccentColor(this.device.id))
          .onChange((on: boolean) => {
            this.onPowerChange(this.device, on);
          });
      }
      .width('100%');

      Row({ space: 10 }) {
        Text(levelUnitOf(this.device.type))
          .fontSize(SIZE_MICRO)
          .fontColor(COLOR_TEXT_MUTE)
          .width(34);

        Slider({
          min: 0,
          max: levelMaxOf(this.device.type),
          step: 1,
          value: this.device.level
        })
          .layoutWeight(1)
          .selectedColor(deviceAccentColor(this.device.id))
          .trackColor('#DCE4EF')
          // 关着也能拖：拖动即自动通电，拖到 0 自动断电（见 AppState.setDeviceLevelLive）
          .onChange((value: number, mode: SliderChangeMode) => {
            this.onLevelChange(this.device, value, mode);
          });

        Text(`${this.device.level}`)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(deviceAccentColor(this.device.id))
          .width(26)
          .textAlign(TextAlign.End);
      }
      .width('100%');
    }
    .width('100%')
    .padding(13)
    .backgroundColor('#FFFFFF')
    .borderRadius(RADIUS_CARD)
    .shadow(CARD_SHADOW)
    .opacity(this.device.powered ? 1 : 0.94);
  }
}
