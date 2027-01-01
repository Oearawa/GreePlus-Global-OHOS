import { GREE_MQTT_TLS_PORT } from '../common/constants/GreeConstants';
import {
  CountryLetterGroup,
  getCountryGroups,
  getCountryIndexLetters,
  GreeCountryItem,
  searchCountries
} from '../common/constants/GreeCountryConfig';
import { AppSurfacePalette, AppThemeManager } from '../common/theme/AppThemeManager';
import { LiquidGlassHelper } from '../common/theme/LiquidGlassHelper';
import { HapticUtil } from '../common/utils/HapticUtil';
import { UserMessageUtil } from '../common/utils/UserMessageUtil';
import { GreeCloudSyncResult } from '../model/GreeProtocolTypes';
import { AcControlViewModel } from '../viewmodel/AcControlViewModel';

@Entry
@ComponentV2
struct CloudLoginPage {
  private readonly vm: AcControlViewModel = AcControlViewModel.getInstance();
  private readonly themeMgr: AppThemeManager = AppThemeManager.getInstance();
  private readonly countryGroups: CountryLetterGroup[] = getCountryGroups();
  private readonly countryIndexLetters: string[] = getCountryIndexLetters();
  private readonly countryListScroller: Scroller = new Scroller();

  @Local private showCountrySheet: boolean = false;
  @Local private countrySearchQuery: string = '';
  @Local private selectedIndexPos: number = 0;
  @Local private isSwitchingAccount: boolean = false;
  @Local private showLogoutConfirm: boolean = false;
  @Local private accountInput: string = '';
  @Local private passwordInput: string = '';
  @Local private showPassword: boolean = false;
  @Local private resultBanner: string = '';
  @Local private resultIsError: boolean = false;

  @Local private showAdvancedServer: boolean = false;
  @Local private customOverrideEnabled: boolean = false;
  @Local private customApiUrlInput: string = '';
  @Local private customMqttHostInput: string = '';
  @Local private customMqttPortInput: string = '';
  @Local private customAppIdInput: string = '';
  @Local private customAppKeyInput: string = '';

  private getSurface(): AppSurfacePalette {
    return this.themeMgr.getSurface();
  }

  aboutToAppear(): void {
    if (this.vm.cloudSession !== null) {
      this.accountInput = this.vm.cloudSession.account;
      this.isSwitchingAccount = this.vm.needRelogin;
    } else {
      this.isSwitchingAccount = false;
    }
    if (this.vm.customOverride !== null) {
      this.customOverrideEnabled = this.vm.customOverride.enabled;
      this.customApiUrlInput = this.vm.customOverride.apiBaseUrl;
      this.customMqttHostInput = this.vm.customOverride.mqttHost;
      this.customMqttPortInput = this.vm.customOverride.mqttPort > 0
        ? String(this.vm.customOverride.mqttPort)
        : '';
      this.customAppIdInput = this.vm.customOverride.appId ?? '';
      this.customAppKeyInput = this.vm.customOverride.appKey ?? '';
    }
    if (this.vm.selectedCountryCode.length > 0) {
      this.vm.refreshCountryRoute(this.vm.selectedCountryCode).catch(() => {});
    }
  }

  private isShowingAccountCenter(): boolean {
    return this.vm.cloudSession !== null && !this.isSwitchingAccount;
  }

  private getAvatarInitial(): string {
    const account: string = this.vm.cloudSession !== null ? this.vm.cloudSession.account.trim() : '';
    if (account.length === 0) {
      return 'G';
    }
    return account.charAt(0).toUpperCase();
  }

  private getAccountDisplayHome(): string {
    if (this.vm.cloudSession !== null && this.vm.cloudSession.homeName.trim().length > 0) {
      return this.vm.cloudSession.homeName.trim();
    }
    return '我的家';
  }

  private formatLastSyncTime(): string {
    if (this.vm.cloudSession === null || this.vm.cloudSession.lastSyncMs <= 0) {
      return '未同步';
    }
    const diffMs: number = Date.now() - this.vm.cloudSession.lastSyncMs;
    if (diffMs < 60000) {
      return '刚刚';
    }
    const mins: number = Math.floor(diffMs / 60000);
    if (mins < 60) {
      return `${mins} 分钟前`;
    }
    const dt: Date = new Date(this.vm.cloudSession.lastSyncMs);
    const hh: string = String(dt.getHours()).padStart(2, '0');
    const mm: string = String(dt.getMinutes()).padStart(2, '0');
    return `${hh}:${mm}`;
  }

  private getCountryDisplayText(): string {
    const selected: GreeCountryItem | null = this.vm.getSelectedCountry();
    if (selected === null) {
      return '请选择国家/地区';
    }
    return `${selected.nameZh} (${selected.dialCode})`;
  }

  private isCountrySelected(): boolean {
    return this.vm.getSelectedCountry() !== null;
  }

  private canSubmitLogin(): boolean {
    return !this.vm.isSyncingCloud &&
      this.accountInput.trim().length > 0 &&
      this.passwordInput.length > 0;
  }

  private getFilteredCountries(): GreeCountryItem[] {
    return searchCountries(this.countrySearchQuery);
  }

  private handleHeaderBack(): void {
    if (this.isSwitchingAccount && this.vm.cloudSession !== null) {
      this.isSwitchingAccount = false;
      this.passwordInput = '';
      this.resultBanner = '';
      return;
    }
    this.getUIContext().getRouter().back();
  }

  private async handleSelectCountry(country: GreeCountryItem): Promise<void> {
    this.showCountrySheet = false;
    this.countrySearchQuery = '';
    await this.vm.selectCountry(country.code);
  }

  private async handleSyncFromCenter(): Promise<void> {
    if (this.vm.isSyncingCloud) {
      return;
    }
    HapticUtil.tick();
    this.resultBanner = '';
    const res: GreeCloudSyncResult = await this.vm.syncCloudDevicesNow();
    if (res.tokenExpired) {
      this.isSwitchingAccount = true;
      this.resultBanner = UserMessageUtil.ERR_SESSION_EXPIRED;
      this.resultIsError = true;
      return;
    }
    if (res.success) {
      try {
        this.getUIContext().getPromptAction().showToast({
          message: '设备列表已更新',
          duration: 1800
        });
      } catch {
      }
    } else {
      this.resultBanner = UserMessageUtil.toUserMessage(res.message, UserMessageUtil.ERR_NETWORK_OFFLINE);
      this.resultIsError = true;
    }
  }

  private async handleLoginAndSync(): Promise<void> {
    if (this.vm.getSelectedCountry() === null) {
      this.resultBanner = '请先选择国家/地区';
      this.resultIsError = true;
      this.showCountrySheet = true;
      return;
    }
    if (this.accountInput.trim().length === 0 || this.passwordInput.length === 0) {
      this.resultBanner = '请输入账号与密码';
      this.resultIsError = true;
      return;
    }
    HapticUtil.tick();
    this.resultBanner = '';
    const res: GreeCloudSyncResult = await this.vm.loginCloudAndSync(
      this.accountInput,
      this.passwordInput,
      this.vm.selectedCountryCode
    );
    this.resultBanner = res.success
      ? ''
      : UserMessageUtil.toUserMessage(res.message, UserMessageUtil.ERR_FALLBACK);
    this.resultIsError = !res.success;
    if (res.success) {
      this.isSwitchingAccount = false;
      this.passwordInput = '';
      try {
        this.getUIContext().getPromptAction().showToast({
          message: '登录成功',
          duration: 1800
        });
      } catch {
      }
      this.getUIContext().getRouter().back();
    }
  }

  private async handleConfirmLogout(): Promise<void> {
    this.showLogoutConfirm = false;
    await this.vm.logoutCloud();
    this.isSwitchingAccount = false;
    this.passwordInput = '';
    this.resultBanner = '';
    try {
      this.getUIContext().getPromptAction().showToast({
        message: '已退出当前账号',
        duration: 1800
      });
    } catch {
    }
  }

  private async handleSaveCustomOverride(): Promise<void> {
    const parsedPort: number = Number(this.customMqttPortInput.trim());
    const effectivePort: number = !Number.isNaN(parsedPort) && parsedPort > 0 && parsedPort <= 65535
      ? Math.floor(parsedPort)
      : GREE_MQTT_TLS_PORT;
    await this.vm.saveCustomServerOverride(
      this.customOverrideEnabled,
      this.customApiUrlInput,
      this.customMqttHostInput,
      effectivePort,
      this.customAppIdInput,
      this.customAppKeyInput
    );
    this.showAdvancedServer = false;
    try {
      this.getUIContext().getPromptAction().showToast({
        message: this.customOverrideEnabled ? '已保存自定义设置' : '已重置为默认设置',
        duration: 1800
      });
    } catch {
    }
  }

  private async handleClearCustomOverride(): Promise<void> {
    this.customOverrideEnabled = false;
    this.customApiUrlInput = '';
    this.customMqttHostInput = '';
    this.customMqttPortInput = '';
    this.customAppIdInput = '';
    this.customAppKeyInput = '';
    await this.vm.clearCustomServerOverride();
    this.showAdvancedServer = false;
    try {
      this.getUIContext().getPromptAction().showToast({
        message: '已重置为默认设置',
        duration: 1800
      });
    } catch {
    }
  }

  @Builder
  letterGroupHeader(letter: string) {
    Row() {
      Text(letter)
        .fontSize(13)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.getSurface().textSecondary)
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 6, bottom: 6 })
    .backgroundColor(this.getSurface().sheetHeaderBg)
  }

  @Builder
  countryRowItem(item: GreeCountryItem) {
    Row() {
      Column({ space: 2 }) {
        Text(item.nameZh)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.vm.selectedCountryCode === item.code
            ? this.getSurface().accentBlue : this.getSurface().textPrimary)
        Text(item.nameEn)
          .fontSize(12)
          .fontColor(this.getSurface().textMuted)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Row({ space: 8 }) {
        Text(item.dialCode)
          .fontSize(13)
          .fontColor(this.getSurface().textSecondary)
        if (this.vm.selectedCountryCode === item.code) {
          SymbolGlyph($r('sys.symbol.checkmark_circle'))
            .fontSize(18)
            .fontColor([this.getSurface().accentBlue])
        }
      }
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 11, bottom: 11 })
    .borderRadius(14)
    .backgroundColor(this.vm.selectedCountryCode === item.code
      ? this.getSurface().sheetRowSelectedBg : this.getSurface().sheetRowBg)
    .onClick(() => {
      this.handleSelectCountry(item);
    })
  }

  @Builder
  countryPickerSheet() {
    Column({ space: 12 }) {
      Row({ space: 6 }) {
        SymbolGlyph($r('sys.symbol.magnifyingglass'))
          .fontSize(16)
          .fontColor([this.getSurface().textMuted])
          .margin({ left: 12 })

        TextInput({ placeholder: '搜索国家/地区、拼音或区号', text: this.countrySearchQuery })
          .layoutWeight(1)
          .height(44)
          .backgroundColor(Color.Transparent)
          .fontColor(this.getSurface().textPrimary)
          .placeholderColor(this.getSurface().textMuted)
          .caretColor(this.getSurface().accentBlue)
          .fontSize(14)
          .padding({ left: 4, right: 4 })
          .onChange((val: string) => {
            this.countrySearchQuery = val;
          })

        if (this.countrySearchQuery.length > 0) {
          Button({ type: ButtonType.Circle }) {
            SymbolGlyph($r('sys.symbol.xmark'))
              .fontSize(13)
              .fontColor([this.getSurface().textSecondary])
          }
          .width(28)
          .height(28)
          .backgroundColor(this.getSurface().clearBtnBg)
          .margin({ right: 8 })
          .onClick(() => {
            this.countrySearchQuery = '';
          })
        }
      }
      .width('100%')
      .height(44)
      .backgroundColor(this.getSurface().inputBg)
      .border({ width: 0.8, color: this.getSurface().inputBorder, radius: 14 })
      .borderRadius(14)
      .alignItems(VerticalAlign.Center)

      if (this.countrySearchQuery.trim().length === 0) {
        Stack({ alignContent: Alignment.End }) {
          List({ space: 0, scroller: this.countryListScroller }) {
            ForEach(this.countryGroups, (group: CountryLetterGroup) => {
              ListItemGroup({ header: this.letterGroupHeader(group.initial), space: 6 }) {
                ForEach(group.items, (item: GreeCountryItem) => {
                  ListItem() {
                    this.countryRowItem(item)
                  }
                }, (item: GreeCountryItem) => item.code)
              }
              .margin({ bottom: 6 })
            }, (group: CountryLetterGroup) => group.initial)
          }
          .width('100%')
          .height('100%')
          .padding({ right: 24 })
          .sticky(StickyStyle.Header)
          .scrollBar(BarState.Off)
          .onScrollIndex((firstIndex: number) => {
            this.selectedIndexPos = firstIndex;
          })

          AlphabetIndexer({ arrayValue: this.countryIndexLetters, selected: this.selectedIndexPos })
            .color(this.getSurface().textSecondary)
            .selectedColor('#FFFFFF')
            .selectedBackgroundColor(this.getSurface().accentBlue)
            .popupColor(this.getSurface().textPrimary)
            .popupBackground(this.getSurface().sheetCardBg)
            .usingPopup(true)
            .onSelect((index: number) => {
              this.selectedIndexPos = index;
              this.countryListScroller.scrollToIndex(index);
            })
        }
        .width('100%')
        .layoutWeight(1)
      } else if (this.getFilteredCountries().length === 0) {
        Column({ space: 8 }) {
          Text('未找到匹配的国家或地区')
            .fontSize(14)
            .fontColor(this.getSurface().textMuted)
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        List({ space: 6 }) {
          ForEach(this.getFilteredCountries(), (item: GreeCountryItem) => {
            ListItem() {
              this.countryRowItem(item)
            }
          }, (item: GreeCountryItem) => item.code)
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.getSurface().sheetBg)
    .padding({ left: 16, right: 16, top: 8, bottom: 16 })
  }

  @Builder
  accountCenterContent() {
    Column({ space: 16 }) {
      // 1. Profile Hero Liquid Glass Card
      Column({ space: 18 }) {
        Row({ space: 14 }) {
          // Spatial Gradient Avatar Badge
          Stack() {
            Text(this.getAvatarInitial())
              .fontSize(24)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FFFFFF')
          }
          .width(58)
          .height(58)
          .linearGradient({
            angle: 135,
            colors: [['#22B8FF', 0.0], ['#0A6CFF', 1.0]]
          })
          .border({ width: 1, color: '#66FFFFFF', radius: 20 })
          .borderRadius(20)
          .clip(true)
          .shadow({ radius: 14, color: '#330A6CFF', offsetX: 0, offsetY: 5 })
          .alignContent(Alignment.Center)

          Column({ space: 6 }) {
            Text(this.vm.cloudSession !== null ? this.vm.cloudSession.account : '')
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.getSurface().textPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            Row({ space: 8 }) {
              Row({ space: 5 }) {
                Circle({ width: 6, height: 6 })
                  .fill(this.vm.needRelogin ? this.getSurface().dangerRed : this.getSurface().successGreen)
                Text(this.vm.needRelogin ? '需重新登录' : '已连接')
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.vm.needRelogin ? this.getSurface().dangerText : this.getSurface().successText)
              }
              .padding({ left: 9, right: 9, top: 3, bottom: 3 })
              .borderRadius(999)
              .backgroundColor(this.vm.needRelogin ? this.getSurface().dangerBg : this.getSurface().successBg)

              if (this.vm.cloudSession !== null && this.vm.cloudSession.countryNameZh.length > 0) {
                Text(this.vm.cloudSession.countryNameZh)
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.getSurface().textSecondary)
                  .padding({ left: 9, right: 9, top: 3, bottom: 3 })
                  .borderRadius(999)
                  .backgroundColor(this.getSurface().tagPillBg)
              }
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Divider().color(this.getSurface().divider)

        // 3-Column Home Telemetry Summary
        Row() {
          Column({ space: 4 }) {
            Text(this.getAccountDisplayHome())
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.getSurface().textPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text('当前家庭')
              .fontSize(11)
              .fontColor(this.getSurface().textMuted)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Center)

          Divider()
            .vertical(true)
            .height(26)
            .color(this.getSurface().divider)

          Column({ space: 4 }) {
            Text(`${this.vm.devices.length} 台`)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.getSurface().accentBlue)
            Text('空调设备')
              .fontSize(11)
              .fontColor(this.getSurface().textMuted)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Center)

          Divider()
            .vertical(true)
            .height(26)
            .color(this.getSurface().divider)

          Column({ space: 4 }) {
            Text(this.formatLastSyncTime())
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.getSurface().textPrimary)
              .maxLines(1)
            Text('上次同步')
              .fontSize(11)
              .fontColor(this.getSurface().textMuted)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Center)
        }
        .width('100%')
      }
      .width('100%')
      .padding(20)
      .backgroundEffect(LiquidGlassHelper.cardBackdropEffect(
        this.getSurface().cardGlassTint,
        this.themeMgr.isDark
      ))
      .border({ width: 1, color: this.getSurface().cardBorder, radius: 28 })
      .borderRadius(28)
      .shadow({ radius: 24, color: this.getSurface().cardShadow, offsetX: 0, offsetY: 8 })

      if (this.resultBanner.length > 0) {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.info_circle'))
            .fontSize(16)
            .fontColor([this.resultIsError ? this.getSurface().dangerRed : this.getSurface().successGreen])
          Text(this.resultBanner)
            .fontSize(13)
            .fontColor(this.resultIsError ? this.getSurface().dangerText : this.getSurface().successText)
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 11, bottom: 11 })
        .backgroundColor(this.resultIsError ? this.getSurface().dangerBg : this.getSurface().successBg)
        .border({
          width: 0.8,
          color: this.resultIsError ? this.getSurface().dangerBorder : this.getSurface().successBorder,
          radius: 16
        })
        .borderRadius(16)
      }

      // 2. Grouped Account Management Card
      Column({ space: 2 }) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 12 }) {
            Stack() {
              SymbolGlyph($r('sys.symbol.arrow_clockwise'))
                .fontSize(18)
                .fontColor([this.getSurface().accentBlue])
            }
            .width(38)
            .height(38)
            .borderRadius(12)
            .backgroundColor(this.getSurface().accentBlueSoft)
            .alignContent(Alignment.Center)

            Column({ space: 2 }) {
              Text(this.vm.isSyncingCloud ? '正在同步设备...' : '同步家庭设备')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.getSurface().textPrimary)
              Text('从账号拉取最新空调列表与授权状态')
                .fontSize(12)
                .fontColor(this.getSurface().textMuted)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(15)
              .fontColor([this.getSurface().textMuted])
          }
          .width('100%')
          .padding({ left: 16, right: 14, top: 14, bottom: 14 })
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .padding(0)
        .backgroundColor(Color.Transparent)
        .borderRadius(16)
        .enabled(!this.vm.isSyncingCloud)
        .onClick(() => {
          this.handleSyncFromCenter();
        })

        Divider()
          .color(this.getSurface().divider)
          .margin({ left: 66, right: 16 })

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 12 }) {
            Stack() {
              SymbolGlyph($r('sys.symbol.person_2'))
                .fontSize(18)
                .fontColor([this.themeMgr.isDark ? '#8B8CFF' : '#5B5CE6'])
            }
            .width(38)
            .height(38)
            .borderRadius(12)
            .backgroundColor(this.themeMgr.isDark ? '#2E8B8CFF' : '#1F5B5CE6')
            .alignContent(Alignment.Center)

            Column({ space: 2 }) {
              Text('切换其他账号')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.getSurface().textPrimary)
              Text('登录新的 Gree+ 账号或家庭共享副账号')
                .fontSize(12)
                .fontColor(this.getSurface().textMuted)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(15)
              .fontColor([this.getSurface().textMuted])
          }
          .width('100%')
          .padding({ left: 16, right: 14, top: 14, bottom: 14 })
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .padding(0)
        .backgroundColor(Color.Transparent)
        .borderRadius(16)
        .onClick(() => {
          HapticUtil.tick();
          this.resultBanner = '';
          this.passwordInput = '';
          this.isSwitchingAccount = true;
        })

        Divider()
          .color(this.getSurface().divider)
          .margin({ left: 66, right: 16 })

        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 12 }) {
            Stack() {
              SymbolGlyph($r('sys.symbol.gearshape'))
                .fontSize(18)
                .fontColor([this.getSurface().textSecondary])
            }
            .width(38)
            .height(38)
            .borderRadius(12)
            .backgroundColor(this.getSurface().tagPillBg)
            .alignContent(Alignment.Center)

            Column({ space: 2 }) {
              Text('自定义服务设置')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.getSurface().textPrimary)
              Text('按需配置专属服务连接地址')
                .fontSize(12)
                .fontColor(this.getSurface().textMuted)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Text(this.customOverrideEnabled ? '已开启' : '默认')
              .fontSize(13)
              .fontColor(this.getSurface().textMuted)

            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(15)
              .fontColor([this.getSurface().textMuted])
          }
          .width('100%')
          .padding({ left: 16, right: 14, top: 14, bottom: 14 })
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .padding(0)
        .backgroundColor(Color.Transparent)
        .borderRadius(16)
        .onClick(() => {
          HapticUtil.tick();
          this.showAdvancedServer = true;
        })
      }
      .width('100%')
      .padding({ top: 6, bottom: 6, left: 4, right: 4 })
      .backgroundEffect(LiquidGlassHelper.cardBackdropEffect(
        this.getSurface().cardGlassTint,
        this.themeMgr.isDark
      ))
      .border({ width: 1, color: this.getSurface().cardBorder, radius: 26 })
      .borderRadius(26)
      .shadow({ radius: 22, color: this.getSurface().cardShadow, offsetX: 0, offsetY: 8 })

      // 3. Multi-Device Tip Card
      Row({ space: 10 }) {
        SymbolGlyph($r('sys.symbol.info_circle'))
          .fontSize(16)
          .fontColor([this.getSurface().accentBlue])
          .margin({ top: 2 })
        Text('同一账号同时仅支持在一台设备上保持在线。若需与官方客户端同时使用，建议通过家庭共享邀请副账号登录本应用。')
          .fontSize(12)
          .fontColor(this.getSurface().textSecondary)
          .lineHeight(19)
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 14, bottom: 14 })
      .backgroundColor(this.getSurface().pillSoftBg)
      .border({ width: 0.8, color: this.getSurface().pillBorder, radius: 20 })
      .borderRadius(20)
      .alignItems(VerticalAlign.Top)

      // 4. Separate Destructive Logout Pill
      Button('退出当前账号', { type: ButtonType.Capsule, stateEffect: true })
        .width('100%')
        .height(48)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.getSurface().dangerRed)
        .backgroundColor(this.getSurface().powerOnBg)
        .border({ width: 1, color: this.getSurface().dangerBorder, radius: 24 })
        .shadow({ radius: 14, color: this.getSurface().cardShadow, offsetX: 0, offsetY: 4 })
        .margin({ top: 4 })
        .onClick(() => {
          HapticUtil.tick();
          this.showLogoutConfirm = true;
        })
    }
    .width('100%')
  }

  @Builder
  loginFormContent() {
    Column({ space: 18 }) {
      // Brand Header using the actual Gree+ Spatial Light App Icon
      Column({ space: 10 }) {
        Image($r('app.media.app_icon'))
          .width(72)
          .height(72)
          .border({ width: 1, color: this.getSurface().cardBorder, radius: 20 })
          .borderRadius(20)
          .shadow({ radius: 20, color: '#330A6CFF', offsetX: 0, offsetY: 8 })

        Text(this.isSwitchingAccount ? '切换 Gree+ 账号' : '登录 Gree+')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.getSurface().textPrimary)

        Text('同步家庭中的空调设备，随时随地便捷控制')
          .fontSize(13)
          .fontColor(this.getSurface().textSecondary)
          .textAlign(TextAlign.Center)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .margin({ top: 10, bottom: 2 })

      // Refined Liquid Glass Login Card
      Column({ space: 14 }) {
        // Country / Region Row
        Row({ space: 10 }) {
          SymbolGlyph($r('sys.symbol.globe_badge_heart'))
            .fontSize(18)
            .fontColor([this.getSurface().textSecondary])

          Text('国家/地区')
            .fontSize(14)
            .fontColor(this.getSurface().textSecondary)

          Blank()

          Row({ space: 4 }) {
            Text(this.getCountryDisplayText())
              .fontSize(14)
              .fontWeight(this.isCountrySelected() ? FontWeight.Medium : FontWeight.Regular)
              .fontColor(this.isCountrySelected() ? this.getSurface().textPrimary : this.getSurface().textMuted)
            SymbolGlyph($r('sys.symbol.chevron_right'))
              .fontSize(14)
              .fontColor([this.getSurface().textMuted])
          }
        }
        .width('100%')
        .height(50)
        .padding({ left: 14, right: 12 })
        .backgroundColor(this.getSurface().inputBg)
        .border({ width: 0.8, color: this.getSurface().inputBorder, radius: 15 })
        .borderRadius(15)
        .onClick(() => {
          HapticUtil.tick();
          this.showCountrySheet = true;
        })
        .bindSheet($$this.showCountrySheet, this.countryPickerSheet(), {
          height: SheetSize.LARGE,
          showClose: true,
          backgroundColor: this.getSurface().sheetBg,
          title: { title: '选择国家或地区' }
        })

        // Account Input
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.envelope'))
            .fontSize(18)
            .fontColor([this.getSurface().textSecondary])
            .margin({ left: 14 })

          TextInput({ placeholder: '邮箱或手机号', text: this.accountInput })
            .layoutWeight(1)
            .height(50)
            .backgroundColor(Color.Transparent)
            .fontColor(this.getSurface().textPrimary)
            .placeholderColor(this.getSurface().textMuted)
            .caretColor(this.getSurface().accentBlue)
            .fontSize(15)
            .padding({ left: 2, right: 4 })
            .onChange((val: string) => {
              this.accountInput = val;
            })

          if (this.accountInput.length > 0) {
            Button({ type: ButtonType.Circle }) {
              SymbolGlyph($r('sys.symbol.xmark'))
                .fontSize(12)
                .fontColor([this.getSurface().textSecondary])
            }
            .width(26)
            .height(26)
            .backgroundColor(this.getSurface().clearBtnBg)
            .margin({ right: 10 })
            .onClick(() => {
              this.accountInput = '';
            })
          }
        }
        .width('100%')
        .height(50)
        .backgroundColor(this.getSurface().inputBg)
        .border({ width: 0.8, color: this.getSurface().inputBorder, radius: 15 })
        .borderRadius(15)
        .alignItems(VerticalAlign.Center)

        // Password Input
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.lock'))
            .fontSize(18)
            .fontColor([this.getSurface().textSecondary])
            .margin({ left: 14 })

          TextInput({ placeholder: '登录密码', text: this.passwordInput })
            .layoutWeight(1)
            .height(50)
            .backgroundColor(Color.Transparent)
            .fontColor(this.getSurface().textPrimary)
            .placeholderColor(this.getSurface().textMuted)
            .caretColor(this.getSurface().accentBlue)
            .fontSize(15)
            .padding({ left: 2, right: 4 })
            .type(InputType.Password)
            .showPasswordIcon(false)
            .showPassword(this.showPassword)
            .onChange((val: string) => {
              this.passwordInput = val;
            })

          Button({ type: ButtonType.Circle }) {
            SymbolGlyph(this.showPassword ? $r('sys.symbol.eye') : $r('sys.symbol.eye_slash'))
              .fontSize(18)
              .fontColor([this.getSurface().textSecondary])
          }
          .width(38)
          .height(38)
          .backgroundColor(Color.Transparent)
          .margin({ right: 6 })
          .onClick(() => {
            this.showPassword = !this.showPassword;
          })
        }
        .width('100%')
        .height(50)
        .backgroundColor(this.getSurface().inputBg)
        .border({ width: 0.8, color: this.getSurface().inputBorder, radius: 15 })
        .borderRadius(15)
        .alignItems(VerticalAlign.Center)

        if (this.resultBanner.length > 0) {
          Row({ space: 8 }) {
            SymbolGlyph($r('sys.symbol.info_circle'))
              .fontSize(16)
              .fontColor([this.resultIsError ? this.getSurface().dangerRed : this.getSurface().successGreen])
            Text(this.resultBanner)
              .fontSize(13)
              .fontColor(this.resultIsError ? this.getSurface().dangerText : this.getSurface().successText)
              .layoutWeight(1)
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 10, bottom: 10 })
          .backgroundColor(this.resultIsError ? this.getSurface().dangerBg : this.getSurface().successBg)
          .borderRadius(12)
        }

        Button(this.vm.isSyncingCloud ? '正在登录...' : '登录', { type: ButtonType.Capsule, stateEffect: true })
          .width('100%')
          .height(50)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .backgroundColor(this.getSurface().accentBlue)
          .opacity(this.canSubmitLogin() ? 1 : 0.55)
          .shadow({ radius: 16, color: '#330A6CFF', offsetX: 0, offsetY: 6 })
          .margin({ top: 4 })
          .enabled(!this.vm.isSyncingCloud)
          .onClick(() => {
            this.handleLoginAndSync();
          })

        if (this.isSwitchingAccount && this.vm.cloudSession !== null) {
          Button('返回当前账号', { type: ButtonType.Capsule })
            .width('100%')
            .height(42)
            .fontSize(14)
            .fontColor(this.getSurface().textSecondary)
            .backgroundColor(this.getSurface().secondaryBtnBg)
            .onClick(() => {
              this.isSwitchingAccount = false;
              this.passwordInput = '';
              this.resultBanner = '';
            })
        }
      }
      .width('100%')
      .padding(20)
      .backgroundEffect(LiquidGlassHelper.cardBackdropEffect(
        this.getSurface().cardGlassTint,
        this.themeMgr.isDark
      ))
      .border({ width: 1, color: this.getSurface().cardBorder, radius: 28 })
      .borderRadius(28)
      .shadow({ radius: 24, color: this.getSurface().cardShadow, offsetX: 0, offsetY: 8 })

      // Helpful Multi-Device Hint
      Row({ space: 10 }) {
        SymbolGlyph($r('sys.symbol.info_circle'))
          .fontSize(15)
          .fontColor([this.getSurface().accentBlue])
          .margin({ top: 2 })
        Text('同一账号同时仅支持在一台设备上保持在线。如需与官方客户端同时控制，可使用家庭共享副账号登录。')
          .fontSize(12)
          .fontColor(this.getSurface().textSecondary)
          .lineHeight(18)
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 13, bottom: 13 })
      .backgroundColor(this.getSurface().pillSoftBg)
      .border({ width: 0.8, color: this.getSurface().pillBorder, radius: 18 })
      .borderRadius(18)
      .alignItems(VerticalAlign.Top)
    }
    .width('100%')
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // Ambient Liquid Aurora Canvas (Light & Dark adaptive)
      Stack() {
        Column()
          .width('100%')
          .height('100%')
          .linearGradient({
            angle: 175,
            colors: [
              [this.getSurface().auroraTop, 0.0],
              [this.getSurface().auroraMid, 0.45],
              [this.getSurface().auroraBottom, 1.0]
            ]
          })
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Column()
          .width('100%')
          .height('100%')
          .radialGradient({
            center: ['78%', '10%'],
            radius: '66%',
            colors: [[this.getSurface().auroraOrb1, 0.0], [this.getSurface().auroraOrb1Zero, 1.0]]
          })
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Column()
          .width('100%')
          .height('100%')
          .radialGradient({
            center: ['14%', '48%'],
            radius: '56%',
            colors: [[this.getSurface().auroraOrb2, 0.0], [this.getSurface().auroraOrb2Zero, 1.0]]
          })
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      }
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.None)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      Column({ space: 0 }) {
        // Floating Liquid Glass Navigation Header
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
              this.handleHeaderBack();
            })

            Text(this.isShowingAccountCenter() ? '账号中心' : (this.isSwitchingAccount ? '切换账号' : ''))
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.getSurface().textPrimary)
              .layoutWeight(1)
              .textAlign(TextAlign.Center)

            Button({ type: ButtonType.Circle, stateEffect: true }) {
              SymbolGlyph($r('sys.symbol.gearshape'))
                .fontSize(19)
                .fontColor([this.customOverrideEnabled ? this.getSurface().accentBlue : this.getSurface().textSecondary])
            }
            .width(42)
            .height(42)
            .backgroundColor(this.getSurface().navButtonBg)
            .border({ width: 1, color: this.getSurface().navButtonBorder, radius: 21 })
            .shadow({ radius: 12, color: this.getSurface().navButtonShadow, offsetX: 0, offsetY: 4 })
            .onClick(() => {
              this.showAdvancedServer = true;
            })
          }
          .width('100%')
          .constraintSize({ maxWidth: 520 })
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ left: 16, right: 16, top: 10, bottom: 10 })

        Scroll() {
          Column() {
            Column() {
              if (this.isShowingAccountCenter()) {
                this.accountCenterContent()
              } else {
                this.loginFormContent()
              }
            }
            .width('100%')
            .constraintSize({ maxWidth: 520 })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .padding({ left: 16, right: 16, top: 8, bottom: 32 })
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
      .width('100%')
      .height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      // Logout Confirmation Liquid Glass Modal
      if (this.showLogoutConfirm) {
        Column() {
          Column({ space: 14 }) {
            Text('退出当前账号')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.getSurface().textPrimary)
              .width('100%')

            Text('退出后将停止远程控制与云端同步，本地已发现的空调设备仍会保留。确定要退出吗？')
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
                  this.showLogoutConfirm = false;
                })

              Button('确认退出', { type: ButtonType.Capsule })
                .layoutWeight(1)
                .height(42)
                .backgroundColor(this.getSurface().dangerRed)
                .fontColor('#FFFFFF')
                .fontSize(15)
                .onClick(() => {
                  this.handleConfirmLogout();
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
          this.showLogoutConfirm = false;
        })
      }

      // Custom Service Settings Liquid Glass Modal
      if (this.showAdvancedServer) {
        Column() {
          Column({ space: 12 }) {
            Row() {
              Text('自定义服务设置')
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
                this.showAdvancedServer = false;
              })
            }
            .width('100%')

            Row() {
              Text('启用自定义服务地址')
                .fontSize(14)
                .fontColor(this.getSurface().textPrimary)
                .layoutWeight(1)

              Toggle({ type: ToggleType.Switch, isOn: this.customOverrideEnabled })
                .onChange((isOn: boolean) => {
                  this.customOverrideEnabled = isOn;
                })
            }
            .width('100%')

            TextInput({ placeholder: '服务地址（可选）', text: this.customApiUrlInput })
              .height(44)
              .backgroundColor(this.getSurface().inputBg)
              .fontColor(this.getSurface().textPrimary)
              .placeholderColor(this.getSurface().textMuted)
              .caretColor(this.getSurface().accentBlue)
              .border({ width: 0.8, color: this.getSurface().inputBorder, radius: 12 })
              .borderRadius(12)
              .fontSize(14)
              .onChange((val: string) => {
                this.customApiUrlInput = val;
              })

            TextInput({ placeholder: '消息服务地址（可选）', text: this.customMqttHostInput })
              .height(44)
              .backgroundColor(this.getSurface().inputBg)
              .fontColor(this.getSurface().textPrimary)
              .placeholderColor(this.getSurface().textMuted)
              .caretColor(this.getSurface().accentBlue)
              .border({ width: 0.8, color: this.getSurface().inputBorder, radius: 12 })
              .borderRadius(12)
              .fontSize(14)
              .onChange((val: string) => {
                this.customMqttHostInput = val;
              })

            TextInput({ placeholder: '服务通道号（可选）', text: this.customMqttPortInput })
              .height(44)
              .backgroundColor(this.getSurface().inputBg)
              .fontColor(this.getSurface().textPrimary)
              .placeholderColor(this.getSurface().textMuted)
              .caretColor(this.getSurface().accentBlue)
              .border({ width: 0.8, color: this.getSurface().inputBorder, radius: 12 })
              .borderRadius(12)
              .fontSize(14)
              .type(InputType.Number)
              .onChange((val: string) => {
                this.customMqttPortInput = val;
              })

            TextInput({ placeholder: '应用编号（可选）', text: this.customAppIdInput })
              .height(44)
              .backgroundColor(this.getSurface().inputBg)
              .fontColor(this.getSurface().textPrimary)
              .placeholderColor(this.getSurface().textMuted)
              .caretColor(this.getSurface().accentBlue)
              .border({ width: 0.8, color: this.getSurface().inputBorder, radius: 12 })
              .borderRadius(12)
              .fontSize(14)
              .onChange((val: string) => {
                this.customAppIdInput = val;
              })

            TextInput({ placeholder: '应用校验码（可选）', text: this.customAppKeyInput })
              .height(44)
              .backgroundColor(this.getSurface().inputBg)
              .fontColor(this.getSurface().textPrimary)
              .placeholderColor(this.getSurface().textMuted)
              .caretColor(this.getSurface().accentBlue)
              .border({ width: 0.8, color: this.getSurface().inputBorder, radius: 12 })
              .borderRadius(12)
              .fontSize(14)
              .onChange((val: string) => {
                this.customAppKeyInput = val;
              })

            Row({ space: 10 }) {
              Button('重置为默认', { type: ButtonType.Capsule })
                .layoutWeight(1)
                .height(42)
                .backgroundColor(this.getSurface().secondaryBtnBg)
                .fontColor(this.getSurface().textPrimary)
                .fontSize(14)
                .onClick(() => {
                  this.handleClearCustomOverride();
                })

              Button('保存', { type: ButtonType.Capsule })
                .layoutWeight(1)
                .height(42)
                .backgroundColor(this.getSurface().accentBlue)
                .fontColor('#FFFFFF')
                .fontSize(14)
                .onClick(() => {
                  this.handleSaveCustomOverride();
                })
            }
            .width('100%')
            .margin({ top: 4 })
          }
          .width('88%')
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
          this.showAdvancedServer = false;
        })
      }
    }
    .width('100%')
    .height('100%')
  }
}
