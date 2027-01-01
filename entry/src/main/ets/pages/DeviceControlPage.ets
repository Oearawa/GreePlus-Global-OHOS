import {
  GreeAcMode,
  GreeFanSpeed,
  GreeOnlineChannel,
  GreePowerState
} from '../common/constants/GreeConstants';
import {
  AcModeThemePalette,
  formatControlNavChannelText,
  getAcModeTheme,
  getChannelDotColor,
  getChannelPillBg
} from '../common/theme/AcThemeHelper';
import { AppSurfacePalette, AppThemeManager } from '../common/theme/AppThemeManager';
import { LiquidGlassHelper } from '../common/theme/LiquidGlassHelper';
import { HapticUtil } from '../common/utils/HapticUtil';
import { TempDialControl } from '../components/TempDialControl';
import { GreeDeviceModel } from '../model/GreeDeviceModel';
import { AcControlViewModel } from '../viewmodel/AcControlViewModel';
import { DeviceControlRouteParams } from './Index';

interface FeatureGridItem {
  col: string;
  title: string;
  symbol: Resource;
}

interface SwingOption {
  level: number;
  label: string;
}

const SWING_OPTIONS: SwingOption[] = [
  { level: 0, label: '关闭' },
  { level: 1, label: '全扫' },
  { level: 2, label: '1' },
  { level: 3, label: '2' },
  { level: 4, label: '3' },
  { level: 5, label: '4' },
  { level: 6, label: '5' }
];

const FEATURE_LIGHT: FeatureGridItem = { col: 'Lig', title: '灯光', symbol: $r('sys.symbol.lightbulb') };
const FEATURE_SLEEP: FeatureGridItem = { col: 'SwhSlp', title: '睡眠', symbol: $r('sys.symbol.moon_fill') };
const FEATURE_AUX_HEAT: FeatureGridItem = { col: 'StHt', title: '辅热', symbol: $r('sys.symbol.flame_fill') };
const FEATURE_X_FAN: FeatureGridItem = { col: 'Blo', title: '干燥', symbol: $r('sys.symbol.sun_max') };
const FEATURE_HEALTH: FeatureGridItem = { col: 'Health', title: '健康', symbol: $r('sys.symbol.leaf_fill') };
const FEATURE_AIR: FeatureGridItem = { col: 'Air', title: '换气', symbol: $r('sys.symbol.wind') };

@Entry
@ComponentV2
struct DeviceControlPage {
  private readonly vm: AcControlViewModel = AcControlViewModel.getInstance();
  private readonly themeMgr: AppThemeManager = AppThemeManager.getInstance();
  @Local private targetMac: string = '';
  @Local private showDeviceInfoModal: boolean = false;
  @Local private showRenameModal: boolean = false;
  @Local private showDeleteConfirmModal: boolean = false;
  @Local private renameInput: string = '';
  @Local private isPullRefreshing: boolean = false;
  @Local private isPageVisible: boolean = true;
  private pollTimerId: number = -1;
  private readonly pollIntervalMs: number = 12000;

  private getSurface(): AppSurfacePalette {
    return this.themeMgr.getSurface();
  }

  aboutToAppear(): void {
    const rawParams: Object = this.getUIContext().getRouter().getParams();
    if (rawParams !== undefined && rawParams !== null) {
      const typedParams: DeviceControlRouteParams = rawParams as DeviceControlRouteParams;
      if (typeof typedParams.mac === 'string' && typedParams.mac.length > 0) {
        this.targetMac = typedParams.mac;
        return;
      }
    }
    this.targetMac = this.vm.selectedMac;
  }

  onPageShow(): void {
    this.isPageVisible = true;
    this.refreshActiveDevice(false).catch(() => {});
    this.startForegroundPolling();
  }

  onPageHide(): void {
    this.isPageVisible = false;
    this.stopForegroundPolling();
  }

  aboutToDisappear(): void {
    this.stopForegroundPolling();
  }

  private startForegroundPolling(): void {
    this.stopForegroundPolling();
    this.pollTimerId = setInterval(() => {
      const dev: GreeDeviceModel | null = this.getCurrentDevice();
      if (dev !== null &&
        dev.onlineChannel === GreeOnlineChannel.LAN &&
        dev.lastLanSeenMs > 0 &&
        Date.now() - dev.lastLanSeenMs < 7000) {
        return;
      }
      this.refreshActiveDevice(false).catch(() => {});
    }, this.pollIntervalMs);
  }

  private stopForegroundPolling(): void {
    if (this.pollTimerId !== -1) {
      clearInterval(this.pollTimerId);
      this.pollTimerId = -1;
    }
  }

  private async refreshActiveDevice(isManual: boolean): Promise<boolean> {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    if (dev === null) {
      return false;
    }
    return await this.vm.refreshSingleDevice(dev.mac, isManual, isManual);
  }

  private getCurrentDevice(): GreeDeviceModel | null {
    if (this.targetMac.length > 0) {
      return this.vm.getDevice(this.targetMac);
    }
    return this.vm.getSelectedDevice();
  }

  private getTheme(): AcModeThemePalette {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    if (dev !== null) {
      return getAcModeTheme(dev.pow, dev.mod, this.themeMgr.isDark);
    }
    return getAcModeTheme(GreePowerState.OFF, GreeAcMode.COOL, this.themeMgr.isDark);
  }

  private isDeviceOn(): boolean {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    return dev !== null && dev.pow === GreePowerState.ON;
  }

  private isDeviceOffline(): boolean {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    return dev !== null && dev.onlineChannel === GreeOnlineChannel.OFFLINE;
  }

  private getDeviceName(): string {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    return dev !== null ? dev.name : '空调控制';
  }

  private getDeviceChannel(): GreeOnlineChannel {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    return dev !== null ? dev.onlineChannel : GreeOnlineChannel.OFFLINE;
  }

  private getVisibleFeatureItems(): FeatureGridItem[] {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    const mode: GreeAcMode = dev !== null ? dev.mod as GreeAcMode : GreeAcMode.COOL;
    if (mode === GreeAcMode.HEAT) {
      return [FEATURE_LIGHT, FEATURE_SLEEP, FEATURE_AUX_HEAT, FEATURE_HEALTH, FEATURE_AIR];
    }
    if (mode === GreeAcMode.COOL || mode === GreeAcMode.DRY) {
      return [FEATURE_LIGHT, FEATURE_SLEEP, FEATURE_X_FAN, FEATURE_HEALTH, FEATURE_AIR];
    }
    if (mode === GreeAcMode.FAN) {
      return [FEATURE_LIGHT, FEATURE_HEALTH, FEATURE_AIR];
    }
    return [FEATURE_LIGHT, FEATURE_SLEEP, FEATURE_HEALTH, FEATURE_AIR];
  }

  private isFeatureTileActive(device: GreeDeviceModel, col: string): boolean {
    switch (col) {
      case 'Lig':
        return device.lig === 1;
      case 'SwhSlp':
        return device.swhSlp === 1;
      case 'StHt':
        return device.stHt === 1;
      case 'Health':
        return device.health === 1;
      case 'Blo':
        return device.blo === 1;
      case 'Air':
        return device.air === 1;
      default:
        return false;
    }
  }

  private getSwUpDnLevel(): number {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    return dev !== null ? dev.swUpDn : 0;
  }

  private getSwingLfRigLevel(): number {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    return dev !== null ? dev.swingLfRig : 0;
  }

  private formatSwingStatusText(level: number): string {
    if (level === 1) {
      return '全扫';
    }
    if (level >= 2 && level <= 6) {
      return `定格 ${level - 1}档`;
    }
    return '关闭';
  }

  private handleSelectSwUpDn(level: number): void {
    HapticUtil.tick();
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    if (dev !== null) {
      this.vm.setSwingUpDown(dev, level);
    }
  }

  private handleSelectSwingLfRig(level: number): void {
    HapticUtil.tick();
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    if (dev !== null) {
      this.vm.setSwingLfRig(dev, level);
    }
  }

  private getCurrentMoreMenuItems(): MenuElement[] {
    return [
      {
        value: '重命名设备',
        action: () => {
          const dev: GreeDeviceModel | null = this.getCurrentDevice();
          if (dev !== null) {
            this.renameInput = dev.name;
            this.showRenameModal = true;
          }
        }
      },
      {
        value: '同步到桌面卡片',
        action: () => {
          const dev: GreeDeviceModel | null = this.getCurrentDevice();
          if (dev !== null) {
            this.vm.bindDeviceToCards(dev.mac).then(() => {
              try {
                this.getUIContext().getPromptAction().showToast({
                  message: `已将「${dev.name}」同步到桌面卡片`,
                  duration: 1800
                });
              } catch {
              }
            }).catch(() => {});
          }
        }
      },
      {
        value: '设备信息',
        action: () => {
          if (this.getCurrentDevice() !== null) {
            this.showDeviceInfoModal = true;
          }
        }
      },
      {
        value: '移除设备',
        action: () => {
          if (this.getCurrentDevice() !== null) {
            this.showDeleteConfirmModal = true;
          }
        }
      }
    ];
  }

  private getDeviceModelText(): string {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    if (dev === null) {
      return '格力空调';
    }
    const joined: string = `${dev.brand} ${dev.model}`.trim();
    return joined.length > 0 ? joined : '格力空调';
  }

  private getDeviceMacText(): string {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    return dev !== null ? dev.mac : '--';
  }

  private getDeviceIpText(): string {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    if (dev !== null && dev.ip.length > 0) {
      return dev.ip;
    }
    return '暂未获取';
  }

  private getDeviceVerText(): string {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    if (dev !== null && dev.ver.length > 0) {
      return dev.ver;
    }
    return '--';
  }

  private isFeatureActive(col: string): boolean {
    const dev: GreeDeviceModel | null = this.getCurrentDevice();
    if (dev === null || dev.pow !== GreePowerState.ON) {
      return false;
    }
    return this.isFeatureTileActive(dev, col);
  }

  private getDeviceInfoValue(field: string): string {
    switch (field) {
      case 'name':
        return this.getDeviceName();
      case 'channel':
        return formatControlNavChannelText(this.getDeviceChannel());
      case 'model':
        return this.getDeviceModelText();
      case 'ver':
        return this.getDeviceVerText();
      case 'ip':
        return this.getDeviceIpText();
      case 'mac':
        return this.getDeviceMacText();
      default:
        return '--';
    }
  }

  @Builder
  infoRow(label: string, field: string) {
    Row() {
      Text(label)
        .fontSize(14)
        .fontColor(this.getSurface().textSecondary)
      Blank()
      Text(this.getDeviceInfoValue(field))
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.getSurface().textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: '64%' })
    }
    .width('100%')
    .padding({ top: 10, bottom: 10 })
  }

  @Builder
  swingSegmentRow(isUpDown: boolean) {
    Column({ space: 10 }) {
      Row() {
        Text(isUpDown ? '上下风向' : '左右风向')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.getSurface().textPrimary)
        Blank()
        Text(this.isDeviceOn()
          ? this.formatSwingStatusText(isUpDown ? this.getSwUpDnLevel() : this.getSwingLfRigLevel())
          : '未开启')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.isDeviceOn() ? this.getTheme().primaryColor : this.getSurface().textMuted)
      }
      .width('100%')

      Row({ space: 4 }) {
        ForEach(SWING_OPTIONS, (item: SwingOption) => {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Text(item.label)
              .fontSize(12)
              .fontWeight(this.isDeviceOn() &&
                (isUpDown ? this.getSwUpDnLevel() : this.getSwingLfRigLevel()) === item.level
                ? FontWeight.Medium : FontWeight.Regular)
              .fontColor(this.isDeviceOn() &&
                (isUpDown ? this.getSwUpDnLevel() : this.getSwingLfRigLevel()) === item.level
                ? this.getTheme().primaryColor : this.getSurface().textSecondary)
              .maxLines(1)
          }
          .layoutWeight(1)
          .height(36)
          .padding(0)
          .backgroundColor(this.isDeviceOn() &&
            (isUpDown ? this.getSwUpDnLevel() : this.getSwingLfRigLevel()) === item.level
            ? this.getSurface().tileSelectedBg : Color.Transparent)
          .border({
            width: this.isDeviceOn() &&
              (isUpDown ? this.getSwUpDnLevel() : this.getSwingLfRigLevel()) === item.level ? 1 : 0,
            color: this.getSurface().tileSelectedBorder,
            radius: 12
          })
          .borderRadius(12)
          .shadow(this.isDeviceOn() &&
            (isUpDown ? this.getSwUpDnLevel() : this.getSwingLfRigLevel()) === item.level
            ? { radius: 10, color: this.getSurface().tileSelectedShadow, offsetX: 0, offsetY: 3 }
            : { radius: 0, color: '#00000000', offsetX: 0, offsetY: 0 })
          .enabled(this.isDeviceOn())
          .onClick(() => {
            if (isUpDown) {
              this.handleSelectSwUpDn(item.level);
            } else {
              this.handleSelectSwingLfRig(item.level);
            }
          })
        }, (item: SwingOption) => `${isUpDown ? 'ud' : 'lr'}_${item.level}`)
      }
      .width('100%')
      .padding(4)
      .borderRadius(16)
      .backgroundColor(this.getSurface().trackBg)
      .opacity(this.isDeviceOn() ? 1 : 0.45)
    }
    .width('100%')
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // Ambient Dynamic Liquid Aurora Canvas (seamless full-screen radial gradients)
      Stack() {
        Column()
          .width('100%')
          .height('100%')
          .linearGradient({
            angle: 175,
            colors: [
              [this.getTheme().glowTopColor, 0.0],
              [this.getTheme().ambientMidColor, 0.46],
              [this.getTheme().ambientBottomColor, 1.0]
            ]
          })
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
          .animation({ duration: 500, curve: Curve.EaseInOut })

        Column()
          .width('100%')
          .height('100%')
          .radialGradient({
            center: ['78%', '10%'],
            radius: '68%',
            colors: [
              [this.getTheme().orbPrimaryColor, 0.0],
              [this.getTheme().orbPrimaryZero, 1.0]
            ]
          })
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
          .animation({ duration: 550, curve: Curve.EaseInOut })

        Column()
          .width('100%')
          .height('100%')
          .radialGradient({
            center: ['14%', '48%'],
            radius: '58%',
            colors: [
              [this.getTheme().orbSecondaryColor, 0.0],
              [this.getTheme().orbSecondaryZero, 1.0]
            ]
          })
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
          .animation({ duration: 550, curve: Curve.EaseInOut })
      }
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.None)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      // Foreground Content Column
      Column({ space: 0 }) {
        // Floating Liquid Glass Header
        Row() {
          Row() {
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              SymbolGlyph($r('sys.symbol.chevron_left'))
                .fontSize(20)
                .fontColor([this.getSurface().textPrimary])
            }
            .width(42)
            .height(42)
            .backgroundColor(this.getSurface().navButtonBg)
            .border({ width: 1, color: this.getSurface().navButtonBorder, radius: 21 })
            .shadow({ radius: 12, color: this.getSurface().navButtonShadow, offsetX: 0, offsetY: 4 })
            .onClick(() => {
              this.getUIContext().getRouter().back();
            })

            Column({ space: 4 }) {
              Text(this.getDeviceName())
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.getSurface().textPrimary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              if (this.getCurrentDevice() !== null) {
                Row({ space: 5 }) {
                  Circle({ width: 6, height: 6 })
                    .fill(getChannelDotColor(this.getDeviceChannel(), this.themeMgr.isDark))
                  Text(formatControlNavChannelText(this.getDeviceChannel()))
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.getSurface().channelPillText)
                }
                .padding({ left: 9, right: 9, top: 3, bottom: 3 })
                .borderRadius(999)
                .backgroundColor(getChannelPillBg(this.getDeviceChannel(), this.themeMgr.isDark))
              }
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Center)

            if (this.getCurrentDevice() !== null) {
              Button({ type: ButtonType.Circle, stateEffect: true }) {
                SymbolGlyph($r('sys.symbol.more'))
                  .fontSize(20)
                  .fontColor([this.getSurface().textPrimary])
              }
              .width(42)
              .height(42)
              .backgroundColor(this.getSurface().navButtonBg)
              .border({ width: 1, color: this.getSurface().navButtonBorder, radius: 21 })
              .shadow({ radius: 12, color: this.getSurface().navButtonShadow, offsetX: 0, offsetY: 4 })
              .bindMenu(this.getCurrentMoreMenuItems())
            } else {
              Blank()
                .width(42)
                .height(42)
            }
          }
          .width('100%')
          .constraintSize({ maxWidth: 640 })
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ left: 16, right: 16, top: 10, bottom: 10 })

        if (this.getCurrentDevice() === null) {
          Column({ space: 14 }) {
            SymbolGlyph($r('sys.symbol.info_circle'))
              .fontSize(42)
              .fontColor([this.getSurface().textMuted])
            Text('未找到该设备或设备已被移除')
              .fontSize(15)
              .fontColor(this.getSurface().textSecondary)
            Button('返回设备列表', { type: ButtonType.Capsule })
              .height(42)
              .backgroundColor(this.getSurface().accentBlue)
              .fontColor('#FFFFFF')
              .fontSize(14)
              .padding({ left: 24, right: 24 })
              .onClick(() => {
                this.getUIContext().getRouter().back();
              })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
        } else {
          Refresh({ refreshing: $$this.isPullRefreshing }) {
            Scroll() {
              Column() {
                Column({ space: 14 }) {
                  if (this.isDeviceOffline()) {
                    Row({ space: 8 }) {
                      SymbolGlyph($r('sys.symbol.info_circle'))
                        .fontSize(16)
                        .fontColor([this.getSurface().warnColor])
                      Text('空调当前离线，请检查供电或网络连接')
                        .fontSize(12)
                        .fontColor(this.getSurface().warnText)
                        .layoutWeight(1)
                    }
                    .width('100%')
                    .padding({ left: 14, right: 14, top: 11, bottom: 11 })
                    .backgroundColor(this.getSurface().warnBg)
                    .border({ width: 0.8, color: this.getSurface().warnBorder, radius: 16 })
                    .borderRadius(16)
                  } else if (this.vm.statusBanner.length > 0) {
                    Row({ space: 8 }) {
                      SymbolGlyph($r('sys.symbol.info_circle'))
                        .fontSize(15)
                        .fontColor([this.getSurface().dangerRed])
                      Text(this.vm.statusBanner)
                        .fontSize(12)
                        .fontColor(this.getSurface().dangerText)
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1)
                    }
                    .width('100%')
                    .padding({ left: 14, right: 14, top: 11, bottom: 11 })
                    .backgroundColor(this.getSurface().dangerBg)
                    .border({ width: 0.8, color: this.getSurface().dangerBorder, radius: 16 })
                    .borderRadius(16)
                  }

                  // Core Thermostat + Mode + Unified Conflict-Free Wind Speed
                  TempDialControl({
                    device: this.getCurrentDevice() as GreeDeviceModel,
                    isPageVisible: this.isPageVisible,
                    onTogglePower: () => {
                      const dev: GreeDeviceModel | null = this.getCurrentDevice();
                      if (dev !== null) {
                        this.vm.togglePower(dev.mac);
                      }
                    },
                    onStepTemp: (delta: number) => {
                      const dev: GreeDeviceModel | null = this.getCurrentDevice();
                      if (dev !== null) {
                        this.vm.stepTargetTemperature(dev.mac, delta);
                      }
                    },
                    onSetTemp: (targetDisplayTemp: number) => {
                      const dev: GreeDeviceModel | null = this.getCurrentDevice();
                      if (dev !== null) {
                        this.vm.setTargetTemperatureDebounced(dev.mac, targetDisplayTemp);
                      }
                    },
                    onToggleUnit: () => {
                      const dev: GreeDeviceModel | null = this.getCurrentDevice();
                      if (dev !== null) {
                        this.vm.toggleTempUnit(dev.mac);
                      }
                    },
                    onSelectMode: (mode: GreeAcMode) => {
                      const dev: GreeDeviceModel | null = this.getCurrentDevice();
                      if (dev !== null) {
                        this.vm.setMode(dev.mac, mode);
                      }
                    },
                    onSelectFanSpeed: (speed: GreeFanSpeed) => {
                      const dev: GreeDeviceModel | null = this.getCurrentDevice();
                      if (dev !== null) {
                        this.vm.setFanSpeed(dev.mac, speed);
                      }
                    },
                    onSelectQuietWind: () => {
                      const dev: GreeDeviceModel | null = this.getCurrentDevice();
                      if (dev !== null) {
                        this.vm.setQuietWind(dev.mac);
                      }
                    },
                    onSelectTurboWind: () => {
                      const dev: GreeDeviceModel | null = this.getCurrentDevice();
                      if (dev !== null) {
                        this.vm.setTurboWind(dev.mac);
                      }
                    }
                  })

                  // Airflow Direction Liquid Glass Card
                  Column({ space: 16 }) {
                    this.swingSegmentRow(true)

                    Divider().color(this.getSurface().divider)

                    this.swingSegmentRow(false)
                  }
                  .width('100%')
                  .padding(18)
                  .backgroundEffect(LiquidGlassHelper.cardBackdropEffect(
                    this.getTheme().glassTintColor,
                    this.themeMgr.isDark
                  ))
                  .border({ width: 1, color: this.getSurface().cardBorder, radius: 26 })
                  .borderRadius(26)
                  .shadow({ radius: 22, color: this.getSurface().cardShadow, offsetX: 0, offsetY: 8 })

                  // Mode-Aware Comfort & Air Features Liquid Glass Card
                  Column({ space: 12 }) {
                    Row() {
                      Text('舒适与空气')
                        .fontSize(15)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.getSurface().textPrimary)
                      Blank()
                      if (!this.isDeviceOn()) {
                        Text('未开启')
                          .fontSize(12)
                          .fontColor(this.getSurface().textMuted)
                      }
                    }
                    .width('100%')

                    Row({ space: 8 }) {
                      ForEach(this.getVisibleFeatureItems(), (item: FeatureGridItem) => {
                        Button({ type: ButtonType.Normal, stateEffect: true }) {
                          Column({ space: 6 }) {
                            SymbolGlyph(item.symbol)
                              .fontSize(20)
                              .fontColor([
                                this.isFeatureActive(item.col)
                                  ? this.getTheme().primaryColor : this.getSurface().textSecondary
                              ])

                            Text(item.title)
                              .fontSize(12)
                              .fontWeight(
                                this.isFeatureActive(item.col)
                                  ? FontWeight.Medium : FontWeight.Regular
                              )
                              .fontColor(
                                this.isFeatureActive(item.col)
                                  ? this.getTheme().primaryColor : this.getSurface().textSecondary
                              )
                              .maxLines(1)

                            Circle({ width: 4, height: 4 })
                              .fill(
                                this.isFeatureActive(item.col)
                                  ? this.getTheme().primaryColor : Color.Transparent
                              )
                          }
                          .width('100%')
                          .padding({ top: 12, bottom: 10 })
                          .justifyContent(FlexAlign.Center)
                          .alignItems(HorizontalAlign.Center)
                        }
                        .layoutWeight(1)
                        .padding(0)
                        .backgroundColor(
                          this.isFeatureActive(item.col)
                            ? this.getSurface().tileSelectedBg : this.getSurface().tileBg
                        )
                        .border({
                          width: 1,
                          color: this.isFeatureActive(item.col)
                            ? this.getSurface().tileSelectedBorder : this.getSurface().tileBorder,
                          radius: 16
                        })
                        .borderRadius(16)
                        .shadow(
                          this.isFeatureActive(item.col)
                            ? { radius: 12, color: this.getSurface().tileSelectedShadow, offsetX: 0, offsetY: 4 }
                            : { radius: 0, color: '#00000000', offsetX: 0, offsetY: 0 }
                        )
                        .enabled(this.isDeviceOn())
                        .opacity(this.isDeviceOn() ? 1 : 0.45)
                        .onClick(() => {
                          HapticUtil.tick();
                          const dev: GreeDeviceModel | null = this.getCurrentDevice();
                          if (dev !== null) {
                            this.vm.toggleFeature(dev.mac, item.col);
                          }
                        })
                      }, (item: FeatureGridItem) => `${item.col}_${this.getCurrentDevice()?.mod ?? 0}`)
                    }
                    .width('100%')
                  }
                  .width('100%')
                  .padding(18)
                  .backgroundEffect(LiquidGlassHelper.cardBackdropEffect(
                    this.getTheme().glassTintColor,
                    this.themeMgr.isDark
                  ))
                  .border({ width: 1, color: this.getSurface().cardBorder, radius: 26 })
                  .borderRadius(26)
                  .shadow({ radius: 22, color: this.getSurface().cardShadow, offsetX: 0, offsetY: 8 })
                }
                .width('100%')
                .constraintSize({ maxWidth: 640 })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
              .padding({ left: 16, right: 16, top: 4, bottom: 32 })
            }
            .width('100%')
            .height('100%')
            .scrollBar(BarState.Off)
            .edgeEffect(EdgeEffect.Spring)
          }
          .layoutWeight(1)
          .onRefreshing(() => {
            this.refreshActiveDevice(true).then((ok: boolean) => {
              if (!ok && this.vm.statusBanner.length > 0) {
                try {
                  this.getUIContext().getPromptAction().showToast({
                    message: this.vm.statusBanner,
                    duration: 2000
                  });
                } catch {
                }
              }
            }).finally(() => {
              setTimeout(() => {
                this.isPullRefreshing = false;
              }, 400);
            });
          })
        }
      }
      .width('100%')
      .height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      // Modal 1: Device Info
      if (this.showDeviceInfoModal && this.getCurrentDevice() !== null) {
        Column() {
          Column({ space: 4 }) {
            Row() {
              Text('设备信息')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.getSurface().textPrimary)
              Blank()
              Button({ type: ButtonType.Circle }) {
                SymbolGlyph($r('sys.symbol.xmark'))
                  .fontSize(15)
                  .fontColor([this.getSurface().textSecondary])
              }
              .width(32)
              .height(32)
              .backgroundColor(this.getSurface().secondaryBtnBg)
              .onClick(() => {
                this.showDeviceInfoModal = false;
              })
            }
            .width('100%')
            .margin({ bottom: 8 })

            this.infoRow('设备名称', 'name')
            Divider().color(this.getSurface().divider)
            this.infoRow('连接方式', 'channel')
            Divider().color(this.getSurface().divider)
            this.infoRow('设备型号', 'model')
            Divider().color(this.getSurface().divider)
            this.infoRow('固件版本', 'ver')
            Divider().color(this.getSurface().divider)
            this.infoRow('网络地址', 'ip')
            Divider().color(this.getSurface().divider)
            this.infoRow('设备标识', 'mac')

            Button('知道了', { type: ButtonType.Capsule })
              .width('100%')
              .height(44)
              .backgroundColor(this.getTheme().primaryColor)
              .fontColor('#FFFFFF')
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .margin({ top: 14 })
              .onClick(() => {
                this.showDeviceInfoModal = false;
              })
          }
          .width('86%')
          .constraintSize({ maxWidth: 360 })
          .padding(22)
          .backgroundEffect(LiquidGlassHelper.cardBackdropEffect(
            this.getSurface().modalGlassTint,
            this.themeMgr.isDark
          ))
          .border({ width: 1, color: this.getSurface().modalBorder, radius: 28 })
          .borderRadius(28)
          .shadow({ radius: 30, color: this.getSurface().modalShadow, offsetX: 0, offsetY: 12 })
          .onClick(() => {
          })
        }
        .width('100%')
        .height('100%')
        .backgroundColor(this.getSurface().modalBackdrop)
        .justifyContent(FlexAlign.Center)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
        .onClick(() => {
          this.showDeviceInfoModal = false;
        })
      }

      // Modal 2: Rename Device
      if (this.showRenameModal && this.getCurrentDevice() !== null) {
        Column() {
          Column({ space: 14 }) {
            Text('重命名设备')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.getSurface().textPrimary)
              .width('100%')

            TextInput({ placeholder: '请输入新的设备名称', text: this.renameInput })
              .height(46)
              .backgroundColor(this.getSurface().inputBg)
              .fontColor(this.getSurface().textPrimary)
              .placeholderColor(this.getSurface().textMuted)
              .caretColor(this.getSurface().accentBlue)
              .border({ width: 0.8, color: this.getSurface().inputBorder, radius: 14 })
              .borderRadius(14)
              .fontSize(15)
              .padding({ left: 14, right: 14 })
              .onChange((val: string) => {
                this.renameInput = val;
              })

            Row({ space: 10 }) {
              Button('取消', { type: ButtonType.Capsule })
                .layoutWeight(1)
                .height(42)
                .backgroundColor(this.getSurface().secondaryBtnBg)
                .fontColor(this.getSurface().textPrimary)
                .fontSize(15)
                .onClick(() => {
                  this.showRenameModal = false;
                })

              Button('保存', { type: ButtonType.Capsule })
                .layoutWeight(1)
                .height(42)
                .backgroundColor(this.getSurface().accentBlue)
                .fontColor('#FFFFFF')
                .fontSize(15)
                .onClick(() => {
                  const dev: GreeDeviceModel | null = this.getCurrentDevice();
                  if (dev !== null) {
                    this.vm.renameDevice(dev.mac, this.renameInput);
                  }
                  this.showRenameModal = false;
                })
            }
            .width('100%')
          }
          .width('86%')
          .constraintSize({ maxWidth: 340 })
          .padding(22)
          .backgroundEffect(LiquidGlassHelper.cardBackdropEffect(
            this.getSurface().modalGlassTint,
            this.themeMgr.isDark
          ))
          .border({ width: 1, color: this.getSurface().modalBorder, radius: 28 })
          .borderRadius(28)
          .shadow({ radius: 30, color: this.getSurface().modalShadow, offsetX: 0, offsetY: 12 })
          .onClick(() => {
          })
        }
        .width('100%')
        .height('100%')
        .backgroundColor(this.getSurface().modalBackdrop)
        .justifyContent(FlexAlign.Center)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
        .onClick(() => {
          this.showRenameModal = false;
        })
      }

      // Modal 3: Confirm Device Removal
      if (this.showDeleteConfirmModal && this.getCurrentDevice() !== null) {
        Column() {
          Column({ space: 14 }) {
            Text('移除设备')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.getSurface().textPrimary)
              .width('100%')

            Text(`确定要移除「${this.getDeviceName()}」吗？移除后如需控制，可重新查找附近空调或同步账号设备。`)
              .fontSize(14)
              .fontColor(this.getSurface().textSecondary)
              .lineHeight(20)
              .width('100%')

            Row({ space: 10 }) {
              Button('取消', { type: ButtonType.Capsule })
                .layoutWeight(1)
                .height(42)
                .backgroundColor(this.getSurface().secondaryBtnBg)
                .fontColor(this.getSurface().textPrimary)
                .fontSize(15)
                .onClick(() => {
                  this.showDeleteConfirmModal = false;
                })

              Button('确认移除', { type: ButtonType.Capsule })
                .layoutWeight(1)
                .height(42)
                .backgroundColor(this.getSurface().dangerRed)
                .fontColor('#FFFFFF')
                .fontSize(15)
                .onClick(async () => {
                  const dev: GreeDeviceModel | null = this.getCurrentDevice();
                  this.showDeleteConfirmModal = false;
                  if (dev !== null) {
                    await this.vm.removeDevice(dev.mac);
                  }
                  this.getUIContext().getRouter().back();
                })
            }
            .width('100%')
            .margin({ top: 4 })
          }
          .width('86%')
          .constraintSize({ maxWidth: 340 })
          .padding(22)
          .backgroundEffect(LiquidGlassHelper.cardBackdropEffect(
            this.getSurface().modalGlassTint,
            this.themeMgr.isDark
          ))
          .border({ width: 1, color: this.getSurface().modalBorder, radius: 28 })
          .borderRadius(28)
          .shadow({ radius: 30, color: this.getSurface().modalShadow, offsetX: 0, offsetY: 12 })
          .onClick(() => {
          })
        }
        .width('100%')
        .height('100%')
        .backgroundColor(this.getSurface().modalBackdrop)
        .justifyContent(FlexAlign.Center)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
        .onClick(() => {
          this.showDeleteConfirmModal = false;
        })
      }
    }
    .width('100%')
    .height('100%')
  }
}
