import { PersistService } from '../utils/PersistService';
import { common } from '@kit.AbilityKit';
import {
  DeviceState, EnvSnapshot, ExecRound, PersistBundle, Rule, Scene
} from '../common/model/Types';
import { buildRound, runEngine } from '../engine/RuleEngine';
import { MAX_ROUNDS } from '../common/model/BundleCodec';
import { defaultEnv } from '../common/model/DefaultData';

// 全局应用状态：设备、规则、场景、环境、演练记录。
// 所有写操作都会持久化并通知界面刷新。
export class AppState {
  devices: DeviceState[] = [];
  rules: Rule[] = [];
  scenes: Scene[] = [];
  rounds: ExecRound[] = [];
  currentEnv: EnvSnapshot = defaultEnv();
  lastSaveOk: boolean = true;
  lastMessage: string = '';

  private persist: PersistService = new PersistService();
  private listeners: Array<() => void> = [];
  private restored: boolean = false;

  bindContext(context: common.UIAbilityContext): void {
    this.persist.bindContext(context);
  }

  subscribe(fn: () => void): void {
    if (!this.listeners.includes(fn)) {
      this.listeners.push(fn);
    }
  }

  unsubscribe(fn: () => void): void {
    this.listeners = this.listeners.filter((item: () => void) => item !== fn);
  }

  private notify(): void {
    for (const fn of this.listeners) {
      fn();
    }
  }

  // 读取持久化数据；重复调用直接复用，避免页面切换时反复读盘
  async restore(): Promise<void> {
    if (this.restored) {
      return;
    }
    const bundle: PersistBundle = await this.persist.load();
    this.devices = bundle.devices;
    this.rules = bundle.rules;
    this.scenes = bundle.scenes;
    this.rounds = bundle.rounds;
    this.currentEnv = bundle.currentEnv;
    this.restored = true;
    this.notify();
  }

  private async persistNow(): Promise<void> {
    const bundle: PersistBundle = {
      schemaVersion: 2,
      devices: this.devices,
      rules: this.rules,
      rounds: this.rounds.slice(0, MAX_ROUNDS),
      scenes: this.scenes,
      currentEnv: this.currentEnv
    };
    this.lastSaveOk = await this.persist.save(bundle);
    this.lastMessage = this.persist.getLastError();
  }

  // 运行一轮模拟：规则引擎 → 设备状态 → 生成演练记录并持久化
  async runSimulation(sceneName: string): Promise<ExecRound> {
    const result = runEngine(this.rules, this.devices, this.currentEnv);
    this.devices = result.devices;
    const round: ExecRound = buildRound(result, this.currentEnv, sceneName);
    this.rounds = [round, ...this.rounds].slice(0, MAX_ROUNDS);
    await this.persistNow();
    this.notify();
    return round;
  }

  async updateEnv(env: EnvSnapshot): Promise<void> {
    this.currentEnv = {
      temperature: env.temperature,
      light: env.light,
      present: env.present,
      period: env.period
    };
    await this.persistNow();
    this.notify();
  }

  async applyScene(scene: Scene): Promise<void> {
    await this.updateEnv(scene.env);
  }

  async upsertRule(rule: Rule): Promise<void> {
    const idx: number = this.rules.findIndex((r: Rule) => r.id === rule.id);
    if (idx >= 0) {
      this.rules[idx] = rule;
    } else {
      this.rules.push(rule);
    }
    await this.persistNow();
    this.notify();
  }

  async toggleRule(ruleId: string): Promise<void> {
    const rule: Rule | undefined = this.rules.find((r: Rule) => r.id === ruleId);
    if (rule) {
      rule.enabled = !rule.enabled;
      await this.persistNow();
      this.notify();
    }
  }

  async removeRule(ruleId: string): Promise<void> {
    this.rules = this.rules.filter((r: Rule) => r.id !== ruleId);
    await this.persistNow();
    this.notify();
  }

  // 把当前环境存成一个自定义场景（id 以 custom_ 开头，内置场景以 scene_ 开头，便于区分能否删除）
  async addScene(name: string, env: EnvSnapshot): Promise<void> {
    const trimmed: string = name.trim();
    if (trimmed.length === 0) {
      return;
    }
    const scene: Scene = {
      id: `custom_${Date.now()}`,
      name: trimmed,
      description: `${env.present ? '有人' : '无人'} · ${env.temperature}℃ · 光照 ${env.light} · ` +
        `${env.period === 'night' ? '夜间' : (env.period === 'morning' ? '清晨' : '午后')}`,
      env: {
        temperature: env.temperature,
        light: env.light,
        present: env.present,
        period: env.period
      }
    };
    this.scenes = [...this.scenes, scene];
    await this.persistNow();
    this.notify();
  }

  // 只允许删除自定义场景，内置的三组场景保留
  async removeScene(sceneId: string): Promise<void> {
    if (sceneId.indexOf('custom_') !== 0) {
      return;
    }
    this.scenes = this.scenes.filter((s: Scene) => s.id !== sceneId);
    await this.persistNow();
    this.notify();
  }

  // 删除某一轮演练记录
  async removeRound(roundId: string): Promise<void> {
    this.rounds = this.rounds.filter((r: ExecRound) => r.roundId !== roundId);
    await this.persistNow();
    this.notify();
  }

  // 手动控制设备，用于验证“规则之外的直接操作”
  async setDevicePower(deviceId: string, powered: boolean): Promise<void> {
    const device: DeviceState | undefined = this.devices.find((d: DeviceState) => d.id === deviceId);
    if (device) {
      device.powered = powered;
      await this.persistNow();
      this.notify();
    }
  }

  async setDeviceLevel(deviceId: string, level: number): Promise<void> {
    this.setDeviceLevelLive(deviceId, level);
    await this.persistNow();
    this.notify();
  }

  // 拖动档位过程中的实时内存更新：不落盘，避免每一帧都写 Preferences
  setDeviceLevelLive(deviceId: string, level: number): void {
    const device: DeviceState | undefined = this.devices.find((d: DeviceState) => d.id === deviceId);
    if (device) {
      device.level = level;
      device.powered = level > 0;
    }
  }

  // 拖动结束或点击档位后统一落盘并通知界面
  async flushDeviceSettings(): Promise<void> {
    await this.persistNow();
    this.notify();
  }

  // 一键关闭全部设备（离开宿舍前的手动操作）
  async allDevicesOff(): Promise<void> {
    for (const device of this.devices) {
      device.powered = false;
      device.level = 0;
    }
    await this.persistNow();
    this.notify();
  }

  async clearRounds(): Promise<void> {
    this.rounds = [];
    await this.persistNow();
    this.notify();
  }

  findRule(ruleId: string): Rule | undefined {
    return this.rules.find((r: Rule) => r.id === ruleId);
  }

  findDevice(deviceId: string): DeviceState | undefined {
    return this.devices.find((d: DeviceState) => d.id === deviceId);
  }
}

export const appState: AppState = new AppState();
