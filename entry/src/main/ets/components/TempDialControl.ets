import {
  GreeAcMode,
  GreeFanSpeed,
  GreePowerState,
  GreeTempUnit,
  MAX_TEMP_C,
  MAX_TEMP_F,
  MIN_TEMP_C,
  MIN_TEMP_F
} from '../common/constants/GreeConstants';
import { AcModeThemePalette, getAcModeTheme, getModeSymbol } from '../common/theme/AcThemeHelper';
import { AppSurfacePalette, AppThemeManager } from '../common/theme/AppThemeManager';
import { LiquidGlassHelper } from '../common/theme/LiquidGlassHelper';
import { HapticUtil } from '../common/utils/HapticUtil';
import { formatEffectiveFanLabel, GreeDeviceModel } from '../model/GreeDeviceModel';
import { AirflowParticleCanvas } from './AirflowParticleCanvas';

interface ModeOption {
  mode: GreeAcMode;
  label: string;
  symbol: Resource;
}

interface ManualFanStep {
  speed: GreeFanSpeed;
  levelLabel: string;
  shortLabel: string;
  barHeight: number;
}

interface QuickWindOption {
  kind: string;
  label: string;
  symbol: Resource;
}

const QUICK_WIND_OPTIONS: QuickWindOption[] = [
  { kind: 'quiet', label: '静音', symbol: $r('sys.symbol.speaker_slash') },
  { kind: 'auto', label: '自动', symbol: $r('sys.symbol.wand_and_stars') },
  { kind: 'turbo', label: '强劲', symbol: $r('sys.symbol.bolt_1') }
];

const MODE_OPTIONS: ModeOption[] = [
  { mode: GreeAcMode.AUTO, label: '自动', symbol: getModeSymbol(GreeAcMode.AUTO) },
  { mode: GreeAcMode.COOL, label: '制冷', symbol: getModeSymbol(GreeAcMode.COOL) },
  { mode: GreeAcMode.DRY, label: '除湿', symbol: getModeSymbol(GreeAcMode.DRY) },
  { mode: GreeAcMode.FAN, label: '送风', symbol: getModeSymbol(GreeAcMode.FAN) },
  { mode: GreeAcMode.HEAT, label: '制热', symbol: getModeSymbol(GreeAcMode.HEAT) }
];

const MANUAL_FAN_STEPS: ManualFanStep[] = [
  { speed: GreeFanSpeed.LOW, levelLabel: '1', shortLabel: '低', barHeight: 7 },
  { speed: GreeFanSpeed.MEDIUM_LOW, levelLabel: '2', shortLabel: '中低', barHeight: 10 },
  { speed: GreeFanSpeed.MEDIUM, levelLabel: '3', shortLabel: '中', barHeight: 13 },
  { speed: GreeFanSpeed.MEDIUM_HIGH, levelLabel: '4', shortLabel: '中高', barHeight: 16 },
  { speed: GreeFanSpeed.HIGH, levelLabel: '5', shortLabel: '高', barHeight: 19 }
];

/**
 * Liquid Glass primary AC control module (Light & Dark adaptive):
 * - Floating Hero Thermostat Card with continuous volumetric air-curtain animation
 * - Unified Mode Selector Tray with smooth rounded corners
 * - Conflict-free 2-Tier Wind Speed Card (Quick: Quiet / Auto / Turbo + 5-step precision bar)
 */
@ComponentV2
export struct TempDialControl {
  @Require @Param device: GreeDeviceModel;
  @Param isPageVisible: boolean = true;
  @Param onStepTemp: (delta: number) => void = (_delta: number): void => {};
  @Param onSetTemp: (targetDisplayTemp: number) => void = (_temp: number): void => {};
  @Param onToggleUnit: () => void = (): void => {};
  @Param onSelectMode: (mode: GreeAcMode) => void = (_mode: GreeAcMode): void => {};
  @Param onSelectFanSpeed: (speed: GreeFanSpeed) => void = (_speed: GreeFanSpeed): void => {};
  @Param onSelectQuietWind: () => void = (): void => {};
  @Param onSelectTurboWind: () => void = (): void => {};
  @Param onTogglePower: () => void = (): void => {};

  private readonly themeMgr: AppThemeManager = AppThemeManager.getInstance();
  @Local private heroCardHeight: number = 340;
  private lastSliderStep: number = -1;
  private readonly tempTransition: NumericTextTransition = new NumericTextTransition({
    flipDirection: FlipDirection.DOWN,
    enableBlur: false
  });

  private getSurface(): AppSurfacePalette {
    return this.themeMgr.getSurface();
  }

  private isDeviceOn(): boolean {
    return this.device.pow === GreePowerState.ON;
  }

  private isFanOnlyMode(): boolean {
    return this.device.mod === GreeAcMode.FAN;
  }

  private isDryMode(): boolean {
    return this.device.mod === GreeAcMode.DRY;
  }

  private isTurboAllowed(): boolean {
    return this.isDeviceOn() && !this.isDryMode() && !this.isFanOnlyMode();
  }

  private isQuietSelected(): boolean {
    return this.isDeviceOn() && !this.isDryMode() && this.device.quiet > 0;
  }

  private isTurboSelected(): boolean {
    return this.isTurboAllowed() && this.device.quiet === 0 && this.device.tur === 1;
  }

  private isAutoWindSelected(): boolean {
    return this.isDeviceOn() &&
      !this.isDryMode() &&
      this.device.quiet === 0 &&
      this.device.tur !== 1 &&
      this.device.wdSpd === GreeFanSpeed.AUTO;
  }

  private isManualStepSelected(speed: GreeFanSpeed): boolean {
    return this.isDeviceOn() &&
      !this.isDryMode() &&
      this.device.quiet === 0 &&
      this.device.tur !== 1 &&
      this.device.wdSpd === speed;
  }

  private isFahrenheitUnit(): boolean {
    return this.device.temUn === GreeTempUnit.FAHRENHEIT;
  }

  private getMinTemp(): number {
    return this.isFahrenheitUnit() ? MIN_TEMP_F : MIN_TEMP_C;
  }

  private getMaxTemp(): number {
    return this.isFahrenheitUnit() ? MAX_TEMP_F : MAX_TEMP_C;
  }

  private getTheme(): AcModeThemePalette {
    return getAcModeTheme(this.device.pow, this.device.mod, this.themeMgr.isDark);
  }

  private getCurrentModeLabel(): string {
    for (let i: number = 0; i < MODE_OPTIONS.length; i++) {
      if (MODE_OPTIONS[i].mode === this.device.mod) {
        return MODE_OPTIONS[i].label;
      }
    }
    return '制冷';
  }

  private getCurrentWindDisplayText(): string {
    if (!this.isDeviceOn()) {
      return '未开启';
    }
    return formatEffectiveFanLabel(this.device);
  }

  private isQuickWindSelected(kind: string): boolean {
    if (kind === 'quiet') {
      return this.isQuietSelected();
    }
    if (kind === 'turbo') {
      return this.isTurboSelected();
    }
    return this.isAutoWindSelected();
  }

  private isQuickWindEnabled(kind: string): boolean {
    if (kind === 'turbo') {
      return this.isTurboAllowed();
    }
    return this.isDeviceOn() && !this.isDryMode();
  }

  private handleQuickWindTap(kind: string): void {
    HapticUtil.tick();
    if (kind === 'quiet') {
      this.onSelectQuietWind();
    } else if (kind === 'turbo') {
      this.onSelectTurboWind();
    } else {
      this.onSelectFanSpeed(GreeFanSpeed.AUTO);
    }
  }

  private handleSliderChange(val: number, mode: SliderChangeMode): void {
    const rounded: number = Math.round(val);
    const currentTarget: number = this.device.getDisplayTargetTemp();
    if ((this.lastSliderStep >= 0 && rounded !== this.lastSliderStep) ||
      (mode === SliderChangeMode.Click && rounded !== currentTarget)) {
      HapticUtil.tick();
    }
    this.lastSliderStep = rounded;
    this.onSetTemp(rounded);
    if (mode === SliderChangeMode.End) {
      this.lastSliderStep = -1;
    }
  }

  build() {
    Column({ space: 14 }) {
      // 1. Hero Liquid Glass Thermostat Card with Continuous Volumetric Air-Curtain Animation
      Stack({ alignContent: Alignment.Top }) {
        AirflowParticleCanvas({ device: this.device, isActive: this.isPageVisible })
          .width('100%')
          .height(this.heroCardHeight)
          .hitTestBehavior(HitTestMode.None)

        Column({ space: 0 }) {
          // Top ambient telemetry strip
          Row() {
            Row({ space: 6 }) {
              SymbolGlyph($r('sys.symbol.thermometer'))
                .fontSize(14)
                .fontColor([this.isDeviceOn() ? this.getTheme().primaryColor : this.getSurface().textMuted])
              Text(`室内 ${this.device.getDisplayIndoorTemp()}${this.device.getTempUnitSymbol()}`)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.getSurface().textSecondary)
            }
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .backgroundColor(this.getSurface().pillSoftBg)
            .border({ width: 0.8, color: this.getSurface().pillBorder, radius: 999 })
            .borderRadius(999)

            Blank()

            Button({ type: ButtonType.Capsule, stateEffect: true }) {
              Text(this.isFahrenheitUnit() ? '°F' : '°C')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.getSurface().textSecondary)
                .padding({ left: 12, right: 12 })
            }
            .height(30)
            .backgroundColor(this.getSurface().pillBg)
            .border({ width: 0.8, color: this.getSurface().pillBorder, radius: 15 })
            .onClick(() => {
              HapticUtil.tick();
              this.onToggleUnit();
            })
          }
          .width('100%')

          // Centerpiece Dial
          if (this.isDeviceOn() && this.isFanOnlyMode()) {
            Column({ space: 10 }) {
              Stack() {
                Circle({ width: 92, height: 92 })
                  .fill(this.getSurface().pillSoftBg)
                  .stroke(this.getSurface().pillBorder)
                  .strokeWidth(1)
                SymbolGlyph($r('sys.symbol.wind'))
                  .fontSize(40)
                  .fontColor([this.getTheme().primaryColor])
              }
              .width(92)
              .height(92)
              .alignContent(Alignment.Center)

              Text('送风模式')
                .fontSize(22)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.getSurface().textPrimary)

              Text(`自然送风 · ${this.getCurrentWindDisplayText()}`)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.getTheme().primaryColor)
                .padding({ left: 12, right: 12, top: 4, bottom: 4 })
                .backgroundColor(this.getSurface().pillBg)
                .border({ width: 0.8, color: this.getSurface().pillBorder, radius: 999 })
                .borderRadius(999)
            }
            .width('100%')
            .padding({ top: 24, bottom: 26 })
            .alignItems(HorizontalAlign.Center)
          } else {
            Row() {
              // Minus Liquid Glass Circle
              Button({ type: ButtonType.Circle, stateEffect: true }) {
                SymbolGlyph($r('sys.symbol.minus'))
                  .fontSize(22)
                  .fontColor([this.isDeviceOn() && this.device.getDisplayTargetTemp() > this.getMinTemp()
                    ? this.getSurface().textPrimary : this.getSurface().textDisabled])
              }
              .width(54)
              .height(54)
              .backgroundColor(this.getSurface().dialControlBg)
              .border({ width: 1, color: this.getSurface().dialControlBorder, radius: 27 })
              .shadow({ radius: 14, color: this.getSurface().navButtonShadow, offsetX: 0, offsetY: 5 })
              .enabled(this.isDeviceOn() && this.device.getDisplayTargetTemp() > this.getMinTemp())
              .onClick(() => {
                HapticUtil.tick();
                this.onStepTemp(-1);
              })

              // Crisp Center Temperature Readout
              Column({ space: 8 }) {
                Row({ space: 2 }) {
                  Text(`${this.device.getDisplayTargetTemp()}`)
                    .fontSize(78)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.isDeviceOn() ? this.getSurface().textPrimary : this.getSurface().textOffTitle)
                    .lineHeight(82)
                    .contentTransition(this.tempTransition)

                  Text(this.device.getTempUnitSymbol())
                    .fontSize(22)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.isDeviceOn() ? this.getSurface().textSecondary : this.getSurface().textMuted)
                    .margin({ top: 10 })
                }
                .alignItems(VerticalAlign.Top)

                Row({ space: 5 }) {
                  SymbolGlyph(this.getTheme().modeSymbol)
                    .fontSize(13)
                    .fontColor([this.isDeviceOn() ? this.getTheme().primaryColor : this.getSurface().textMuted])
                  Text(this.isDeviceOn()
                    ? `${this.getCurrentModeLabel()} · ${this.getCurrentWindDisplayText()}`
                    : '设备已关机')
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.isDeviceOn() ? this.getTheme().primaryColor : this.getSurface().textMuted)
                }
                .padding({ left: 11, right: 11, top: 4, bottom: 4 })
                .backgroundColor(this.isDeviceOn() ? this.getSurface().pillBg : this.getSurface().pillSoftBg)
                .border({ width: 0.8, color: this.getSurface().pillBorder, radius: 999 })
                .borderRadius(999)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Center)

              // Plus Liquid Glass Circle
              Button({ type: ButtonType.Circle, stateEffect: true }) {
                SymbolGlyph($r('sys.symbol.plus'))
                  .fontSize(22)
                  .fontColor([this.isDeviceOn() && this.device.getDisplayTargetTemp() < this.getMaxTemp()
                    ? this.getSurface().textPrimary : this.getSurface().textDisabled])
              }
              .width(54)
              .height(54)
              .backgroundColor(this.getSurface().dialControlBg)
              .border({ width: 1, color: this.getSurface().dialControlBorder, radius: 27 })
              .shadow({ radius: 14, color: this.getSurface().navButtonShadow, offsetX: 0, offsetY: 5 })
              .enabled(this.isDeviceOn() && this.device.getDisplayTargetTemp() < this.getMaxTemp())
              .onClick(() => {
                HapticUtil.tick();
                this.onStepTemp(1);
              })
            }
            .width('100%')
            .margin({ top: 22, bottom: 18 })
            .alignItems(VerticalAlign.Center)

            // Tactile Temperature Track
            Slider({
              value: this.device.getDisplayTargetTemp(),
              min: this.getMinTemp(),
              max: this.getMaxTemp(),
              step: 1,
              style: SliderStyle.OutSet
            })
              .width('100%')
              .trackThickness(8)
              .trackColor(this.getSurface().sliderTrackBg)
              .selectedColor(this.isDeviceOn() ? this.getTheme().primaryColor : this.getSurface().textMuted)
              .blockColor(this.getSurface().sliderThumbColor)
              .enabled(this.isDeviceOn())
              .opacity(this.isDeviceOn() ? 1 : 0.45)
              .onChange((val: number, mode: SliderChangeMode) => {
                this.handleSliderChange(val, mode);
              })

            Row() {
              Text(`${this.getMinTemp()}${this.device.getTempUnitSymbol()}`)
                .fontSize(11)
                .fontColor(this.getSurface().textMuted)
              Blank()
              Text(`${this.getMaxTemp()}${this.device.getTempUnitSymbol()}`)
                .fontSize(11)
                .fontColor(this.getSurface().textMuted)
            }
            .width('100%')
            .padding({ left: 4, right: 4 })
            .margin({ bottom: 18 })
          }

          // Compact Centered Liquid Glass Power Capsule
          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Row({ space: 8 }) {
              SymbolGlyph($r('sys.symbol.power'))
                .fontSize(18)
                .fontColor([this.isDeviceOn() ? this.getSurface().dangerRed : '#FFFFFF'])
              Text(this.isDeviceOn() ? '关闭空调' : '开启空调')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.isDeviceOn() ? this.getSurface().textPrimary : '#FFFFFF')
            }
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .padding({ left: 26, right: 26 })
          }
          .width('64%')
          .constraintSize({ minWidth: 168, maxWidth: 248 })
          .height(46)
          .backgroundColor(this.isDeviceOn() ? this.getSurface().powerOnBg : this.getTheme().primaryColor)
          .border({
            width: 1,
            color: this.isDeviceOn() ? this.getSurface().powerOnBorder : '#59FFFFFF',
            radius: 23
          })
          .shadow(this.isDeviceOn()
            ? { radius: 14, color: this.getSurface().navButtonShadow, offsetX: 0, offsetY: 5 }
            : { radius: 18, color: '#380A6CFF', offsetX: 0, offsetY: 7 })
          .onClick(() => {
            HapticUtil.tick();
            this.onTogglePower();
          })
        }
        .width('100%')
        .padding({ top: 18, bottom: 20, left: 20, right: 20 })
        .alignItems(HorizontalAlign.Center)
        .onAreaChange((_oldVal: Area, newVal: Area) => {
          const h: number = Number(newVal.height);
          if (!Number.isNaN(h) && h > 40 && Math.abs(h - this.heroCardHeight) > 1) {
            this.heroCardHeight = h;
          }
        })
      }
      .width('100%')
      .backgroundEffect(LiquidGlassHelper.cardBackdropEffect(this.getTheme().glassTintColor, this.themeMgr.isDark))
      .border({ width: 1.1, color: this.getSurface().cardBorder, radius: 30 })
      .borderRadius(30)
      .clip(true)
      .shadow({ radius: 28, color: this.getSurface().heroShadow, offsetX: 0, offsetY: 10 })

      // 2. Running Mode Liquid Glass Card
      Column({ space: 12 }) {
        Row() {
          Text('运行模式')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.getSurface().textPrimary)
          Blank()
          Text(this.isDeviceOn() ? this.getCurrentModeLabel() : '未开启')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.isDeviceOn() ? this.getTheme().primaryColor : this.getSurface().textMuted)
        }
        .width('100%')

        Row({ space: 8 }) {
          ForEach(MODE_OPTIONS, (item: ModeOption) => {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Column({ space: 6 }) {
                SymbolGlyph(item.symbol)
                  .fontSize(20)
                  .fontColor([this.isDeviceOn() && this.device.mod === item.mode
                    ? '#FFFFFF' : this.getSurface().textSecondary])
                Text(item.label)
                  .fontSize(12)
                  .fontWeight(this.isDeviceOn() && this.device.mod === item.mode
                    ? FontWeight.Medium : FontWeight.Regular)
                  .fontColor(this.isDeviceOn() && this.device.mod === item.mode
                    ? '#FFFFFF' : this.getSurface().textSecondary)
              }
              .width('100%')
              .padding({ top: 12, bottom: 12 })
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
            }
            .layoutWeight(1)
            .padding(0)
            .backgroundColor(Color.Transparent)
            .linearGradient(this.isDeviceOn() && this.device.mod === item.mode
              ? {
                  angle: 145,
                  colors: [[this.getTheme().primaryColor, 0.0], [this.getTheme().secondaryColor, 1.0]]
                }
              : {
                  angle: 180,
                  colors: [[this.getSurface().tileBgGradStart, 0.0], [this.getSurface().tileBgGradEnd, 1.0]]
                })
            .border({
              width: 1,
              color: this.isDeviceOn() && this.device.mod === item.mode
                ? '#66FFFFFF' : this.getSurface().tileBorder,
              radius: 16
            })
            .borderRadius(16)
            .clip(true)
            .shadow(this.isDeviceOn() && this.device.mod === item.mode
              ? { radius: 14, color: '#2B0A6CFF', offsetX: 0, offsetY: 5 }
              : { radius: 0, color: '#00000000', offsetX: 0, offsetY: 0 })
            .enabled(this.isDeviceOn())
            .opacity(this.isDeviceOn() ? 1 : 0.45)
            .onClick(() => {
              HapticUtil.tick();
              this.onSelectMode(item.mode);
            })
          }, (item: ModeOption) => `${item.mode}`)
        }
        .width('100%')
      }
      .width('100%')
      .padding(18)
      .backgroundEffect(LiquidGlassHelper.cardBackdropEffect(this.getTheme().glassTintColor, this.themeMgr.isDark))
      .border({ width: 1, color: this.getSurface().cardBorder, radius: 26 })
      .borderRadius(26)
      .shadow({ radius: 22, color: this.getSurface().cardShadow, offsetX: 0, offsetY: 8 })

      // 3. Unified Conflict-Free Wind Speed Liquid Glass Card (Quiet / Auto / Turbo + 1~5 Steps)
      Column({ space: 12 }) {
        Row() {
          Text('风速调节')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.getSurface().textPrimary)
          Blank()
          Text(this.getCurrentWindDisplayText())
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.isDeviceOn() ? this.getTheme().primaryColor : this.getSurface().textMuted)
        }
        .width('100%')

        if (this.isDeviceOn() && this.isDryMode()) {
          Row({ space: 8 }) {
            SymbolGlyph($r('sys.symbol.drop_fill'))
              .fontSize(15)
              .fontColor([this.getTheme().primaryColor])
            Text('除湿模式下由空调自动维持低风运行')
              .fontSize(13)
              .fontColor(this.getSurface().textSecondary)
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 12, bottom: 12 })
          .backgroundColor(this.getSurface().dryHintBg)
          .border({ width: 0.8, color: this.getSurface().dryHintBorder, radius: 16 })
          .borderRadius(16)
        } else {
          // Tier 1: Quick Wind Presets (Quiet / Auto / Turbo)
          Row({ space: 8 }) {
            ForEach(QUICK_WIND_OPTIONS, (opt: QuickWindOption) => {
              Button({ type: ButtonType.Normal, stateEffect: true }) {
                Row({ space: 6 }) {
                  SymbolGlyph(opt.symbol)
                    .fontSize(15)
                    .fontColor([this.isQuickWindSelected(opt.kind)
                      ? this.getTheme().primaryColor : this.getSurface().textSecondary])
                  Text(opt.label)
                    .fontSize(13)
                    .fontWeight(this.isQuickWindSelected(opt.kind) ? FontWeight.Medium : FontWeight.Regular)
                    .fontColor(this.isQuickWindSelected(opt.kind)
                      ? this.getTheme().primaryColor : this.getSurface().textSecondary)
                    .maxLines(1)
                }
                .justifyContent(FlexAlign.Center)
                .alignItems(VerticalAlign.Center)
              }
              .layoutWeight(1)
              .height(40)
              .padding(0)
              .backgroundColor(this.isQuickWindSelected(opt.kind)
                ? this.getSurface().tileSelectedBg : this.getSurface().tileBg)
              .border({
                width: 1,
                color: this.isQuickWindSelected(opt.kind)
                  ? this.getSurface().tileSelectedBorder : this.getSurface().tileBorder,
                radius: 14
              })
              .borderRadius(14)
              .shadow(this.isQuickWindSelected(opt.kind)
                ? { radius: 12, color: this.getSurface().tileSelectedShadow, offsetX: 0, offsetY: 4 }
                : { radius: 0, color: '#00000000', offsetX: 0, offsetY: 0 })
              .enabled(this.isQuickWindEnabled(opt.kind))
              .opacity(this.isQuickWindEnabled(opt.kind) ? 1 : 0.42)
              .onClick(() => {
                this.handleQuickWindTap(opt.kind);
              })
            }, (opt: QuickWindOption) => `qwind_${opt.kind}`)
          }
          .width('100%')

          // Tier 2: 5-Level Precision Manual Wind Track (1 ~ 5)
          Row({ space: 5 }) {
            ForEach(MANUAL_FAN_STEPS, (step: ManualFanStep) => {
              Button({ type: ButtonType.Normal, stateEffect: true }) {
                Column({ space: 5 }) {
                  Column() {
                    Row()
                      .width(6)
                      .height(step.barHeight)
                      .borderRadius(999)
                      .backgroundColor(this.isManualStepSelected(step.speed)
                        ? this.getTheme().primaryColor
                        : this.getSurface().fanBarInactive)
                  }
                  .height(20)
                  .justifyContent(FlexAlign.End)

                  Text(step.shortLabel)
                    .fontSize(11)
                    .fontWeight(this.isManualStepSelected(step.speed)
                      ? FontWeight.Medium : FontWeight.Regular)
                    .fontColor(this.isManualStepSelected(step.speed)
                      ? this.getTheme().primaryColor : this.getSurface().textSecondary)
                    .maxLines(1)
                }
                .width('100%')
                .padding({ top: 8, bottom: 8 })
                .justifyContent(FlexAlign.Center)
                .alignItems(HorizontalAlign.Center)
              }
              .layoutWeight(1)
              .padding(0)
              .backgroundColor(this.isManualStepSelected(step.speed)
                ? this.getSurface().tileSelectedBg : Color.Transparent)
              .border({
                width: this.isManualStepSelected(step.speed) ? 1 : 0,
                color: this.getSurface().tileSelectedBorder,
                radius: 14
              })
              .borderRadius(14)
              .shadow(this.isManualStepSelected(step.speed)
                ? { radius: 10, color: this.getSurface().tileSelectedShadow, offsetX: 0, offsetY: 3 }
                : { radius: 0, color: '#00000000', offsetX: 0, offsetY: 0 })
              .enabled(this.isDeviceOn())
              .onClick(() => {
                HapticUtil.tick();
                this.onSelectFanSpeed(step.speed);
              })
            }, (step: ManualFanStep) => `fan_${step.speed}`)
          }
          .width('100%')
          .padding(4)
          .borderRadius(18)
          .backgroundColor(this.getSurface().trackBg)
          .opacity(this.isDeviceOn() ? 1 : 0.45)
        }
      }
      .width('100%')
      .padding(18)
      .backgroundEffect(LiquidGlassHelper.cardBackdropEffect(this.getTheme().glassTintColor, this.themeMgr.isDark))
      .border({ width: 1, color: this.getSurface().cardBorder, radius: 26 })
      .borderRadius(26)
      .shadow({ radius: 22, color: this.getSurface().cardShadow, offsetX: 0, offsetY: 8 })
    }
    .width('100%')
  }
}
