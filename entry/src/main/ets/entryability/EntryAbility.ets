import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { appState } from '../state/AppState';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    appState.bindContext(this.context);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // 先完成持久化数据恢复，再加载页面，避免子页面在数据就绪前读取到空数组
    appState.restore().then(() => {
      windowStage.loadContent('pages/Index', () => {
      });
    });
  }
}
