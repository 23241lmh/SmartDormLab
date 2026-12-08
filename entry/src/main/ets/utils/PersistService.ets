import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { PersistBundle } from '../common/model/Types';
import { decodeBundle, encodeBundle, freshBundle } from '../common/model/BundleCodec';

const STORE_NAME: string = 'smart_dorm_store';
const KEY_BUNDLE: string = 'persist_bundle';

// 持久化封装：Preferences 保存设备、规则、场景、环境与演练记录
export class PersistService {
  private store: preferences.Preferences | null = null;
  private ctx: common.UIAbilityContext | null = null;
  private lastError: string = '';

  bindContext(context: common.UIAbilityContext): void {
    this.ctx = context;
  }

  // 供界面展示最后一次持久化失败的提示
  getLastError(): string {
    return this.lastError;
  }

  private async ensureStore(): Promise<preferences.Preferences> {
    if (this.store === null) {
      if (this.ctx === null) {
        throw new Error('Preferences context is not initialized');
      }
      this.store = await preferences.getPreferences(this.ctx, STORE_NAME);
    }
    return this.store;
  }

  async save(bundle: PersistBundle): Promise<boolean> {
    try {
      const store: preferences.Preferences = await this.ensureStore();
      await store.put(KEY_BUNDLE, encodeBundle(bundle));
      await store.flush();
      this.lastError = '';
      return true;
    } catch (e) {
      const err: BusinessError = e as BusinessError;
      this.lastError = `保存失败：${err.message ? err.message : String(e)}`;
      return false;
    }
  }

  async load(): Promise<PersistBundle> {
    try {
      const store: preferences.Preferences = await this.ensureStore();
      const raw: string = (await store.get(KEY_BUNDLE, '')) as string;
      // 空数据、损坏数据、旧版本数据统一在 decodeBundle 中回退默认值
      const bundle: PersistBundle = decodeBundle(raw);
      return bundle;
    } catch (e) {
      const err: BusinessError = e as BusinessError;
      this.lastError = `读取失败，已使用默认数据：${err.message ? err.message : String(e)}`;
      return freshBundle();
    }
  }
}
