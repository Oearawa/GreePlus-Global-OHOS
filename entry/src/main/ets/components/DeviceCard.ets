import {
  GreeAcMode,
  GreePowerState
} from '../common/constants/GreeConstants';
import {
  AcModeThemePalette,
  formatShortChannelText,
  getAcModeTheme,
  getChannelDotColor,
  getChannelPillBg
} from '../common/theme/AcThemeHelper';
import { AppSurfacePalette, AppThemeManager } from '../common/theme/AppThemeManager';
import { LiquidGlassHelper } from '../common/theme/LiquidGlassHelper';
import { HapticUtil } from '../common/utils/HapticUtil';
import {
  formatEffectiveFanLabel,
  formatModeLabel,
  GreeDeviceModel
} from '../model/GreeDeviceModel';

/**
 * Liquid Glass home device card (Light & Dark adaptive) displaying live telemetry,
 * mode-tinted ambient glass highlights, and an interactive power toggle.
 */
@ComponentV2
export struct DeviceCard {
  @Param @Require device: GreeDeviceModel;
  @Param onOpenControl: () => void = (): void => {};
  @Param onTogglePower: () => void = (): void => {};

  private readonly themeMgr: AppThemeManager = AppThemeManager.getInstance();
  private readonly tempTransition: ContentTransition = new NumericTextTransition({
    flipDirection: FlipDirection.DOWN,
    enableBlur: false
  });

  private getSurface(): AppSurfacePalette {
    return this.themeMgr.getSurface();
  }

  private buildTelemetrySubtitle(): string {
    const indoorText: string = `室温 ${this.device.getDisplayIndoorTemp()}${this.device.getTempUnitSymbol()}`;
    if (this.device.pow !== GreePowerState.ON) {
      return indoorText;
    }
    return `${formatModeLabel(this.device.mod)} · ${formatEffectiveFanLabel(this.device)} · ${indoorText}`;
  }

  private getTheme(): AcModeThemePalette {
    return getAcModeTheme(this.device.pow, this.device.mod, this.themeMgr.isDark);
  }

  build() {
    Column({ space: 16 }) {
      // Top Row: Glass Mode Badge + Name + Minimalist Connection Pill
      Row({ space: 10 }) {
        Stack() {
          SymbolGlyph(this.getTheme().modeSymbol)
            .fontSize(20)
            .fontColor([this.getTheme().primaryColor])
        }
        .width(42)
        .height(42)
        .backgroundColor(this.getTheme().softBgColor)
        .border({ width: 0.8, color: this.getSurface().pillBorder, radius: 14 })
        .borderRadius(14)
        .alignContent(Alignment.Center)

        Text(this.device.name)
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.getSurface().textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)

        Row({ space: 5 }) {
          Circle({ width: 6, height: 6 })
            .fill(getChannelDotColor(this.device.onlineChannel, this.themeMgr.isDark))
          Text(formatShortChannelText(this.device.onlineChannel))
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.getSurface().channelPillText)
        }
        .padding({ left: 9, right: 9, top: 4, bottom: 4 })
        .borderRadius(999)
        .backgroundColor(getChannelPillBg(this.device.onlineChannel, this.themeMgr.isDark))
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      // Bottom Row: Temperature/State + Interactive Liquid Glass Power Toggle
      Row() {
        Column({ space: 4 }) {
          if (this.device.pow === GreePowerState.ON) {
            if (this.device.mod === GreeAcMode.FAN) {
              Text('送风中')
                .fontSize(26)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.getTheme().primaryColor)
            } else {
              Row({ space: 2 }) {
                Text(`${this.device.getDisplayTargetTemp()}`)
                  .fontSize(36)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.getTheme().primaryColor)
                  .contentTransition(this.tempTransition)
                Text(this.device.getTempUnitSymbol())
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.getTheme().primaryColor)
                  .margin({ top: 7 })
              }
              .alignItems(VerticalAlign.Top)
            }
          } else {
            Text('已关机')
              .fontSize(22)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.getSurface().textOffTitle)
          }

          Text(this.buildTelemetrySubtitle())
            .fontSize(12)
            .fontColor(this.getSurface().textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button({ type: ButtonType.Circle, stateEffect: true }) {
          SymbolGlyph($r('sys.symbol.power'))
            .fontSize(20)
            .fontColor([this.device.pow === GreePowerState.ON ? '#FFFFFF' : this.getSurface().textSecondary])
        }
        .width(46)
        .height(46)
        .backgroundColor(this.device.pow === GreePowerState.ON
          ? this.getTheme().primaryColor : this.getSurface().powerOffCardBtnBg)
        .border({
          width: 1,
          color: this.device.pow === GreePowerState.ON
            ? '#59FFFFFF' : this.getSurface().powerOffCardBtnBorder,
          radius: 23
        })
        .shadow(this.device.pow === GreePowerState.ON
          ? { radius: 14, color: '#330A6CFF', offsetX: 0, offsetY: 5 }
          : { radius: 8, color: this.getSurface().navButtonShadow, offsetX: 0, offsetY: 3 })
        .onClick(() => {
          HapticUtil.tick();
          this.onTogglePower();
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding(18)
    .backgroundEffect(LiquidGlassHelper.cardBackdropEffect(this.getTheme().glassTintColor, this.themeMgr.isDark))
    .border({
      width: 1,
      color: this.device.pow === GreePowerState.ON
        ? this.getSurface().cardBorderActive : this.getSurface().cardBorder,
      radius: 26
    })
    .borderRadius(26)
    .shadow({
      radius: 22,
      color: this.getSurface().cardShadow,
      offsetX: 0,
      offsetY: 8
    })
    .onClick(() => {
      this.onOpenControl();
    })
  }
}
