import { AppSurfacePalette, AppThemeManager } from '../common/theme/AppThemeManager';
import { LiquidGlassHelper } from '../common/theme/LiquidGlassHelper';
import { CardRefreshUtil } from '../common/utils/CardRefreshUtil';
import { HapticUtil } from '../common/utils/HapticUtil';
import { UserMessageUtil } from '../common/utils/UserMessageUtil';
import { DeviceCard } from '../components/DeviceCard';
import { GreeDeviceModel } from '../model/GreeDeviceModel';
import { GreeCloudSyncResult } from '../model/GreeProtocolTypes';
import { ManualIpProbeResult } from '../service/GreeLocalService';
import { AcControlViewModel } from '../viewmodel/AcControlViewModel';

export interface DeviceControlRouteParams {
  mac: string;
}

@Entry
@ComponentV2
struct Index {
  private readonly vm: AcControlViewModel = AcControlViewModel.getInstance();
  private readonly themeMgr: AppThemeManager = AppThemeManager.getInstance();

  @Local private isPullRefreshing: boolean = false;
  @Local private showAddIpModal: boolean = false;
  @Local private manualIpInput: string = '';
  @Local private manualNameInput: string = '';
  @Local private manualErrorText: string = '';
  @Local private isProbingIp: boolean = false;
  @Local private showVoiceCardGuideSheet: boolean = false;

  private getSurface(): AppSurfacePalette {
    return this.themeMgr.getSurface();
  }

  aboutToAppear(): void {
    this.vm.refreshNetworkInfo();
  }

  onPageShow(): void {
    this.vm.refreshNetworkInfo();
    this.vm.refreshAllDevicesStatus(false).catch(() => {});
  }

  private getHomeDisplayTitle(): string {
    if (this.vm.cloudSession !== null && this.vm.cloudSession.homeName.trim().length > 0) {
      return this.vm.cloudSession.homeName.trim();
    }
    return '我的家';
  }

  private buildHomeSubtitle(): string {
    const count: number = this.vm.devices.length;
    if (count === 0) {
      return '请登录账号或添加设备';
    }
    return `${count} 台设备`;
  }

  private getAddMenuItems(): MenuElement[] {
    return [
      {
        value: this.vm.isScanning ? '正在查找...' : '查找附近空调',
        action: (): void => {
          HapticUtil.tick();
          this.vm.scanLan().then(() => {
            if (this.vm.statusBanner.length > 0) {
              try {
                this.getUIContext().getPromptAction().showToast({
                  message: this.vm.statusBanner,
                  duration: 2200
                });
              } catch {
              }
            }
          }).catch(() => {});
        }
      },
      {
        value: '手动添加设备',
        action: (): void => {
          this.manualErrorText = '';
          this.showAddIpModal = true;
        }
      },
      {
        value: this.vm.isSyncingCloud ? '正在同步...' : '同步账号设备',
        action: (): void => {
          HapticUtil.tick();
          if (this.vm.cloudSession === null) {
            this.openCloudLogin();
          } else {
            this.handleCloudSyncNow().catch(() => {});
          }
        }
      },
      {
        value: '桌面卡片与使用提示',
        action: (): void => {
          this.showVoiceCardGuideSheet = true;
        }
      }
    ];
  }

  private async handleRefreshWidgetsNow(): Promise<void> {
    try {
      const hostContext = this.getUIContext().getHostContext();
      if (hostContext !== undefined) {
        await CardRefreshUtil.refreshAllCards(hostContext);
      }
      this.getUIContext().getPromptAction().showToast({
        message: '已刷新桌面卡片',
        duration: 1800
      });
    } catch {
    }
  }

  @Builder
  voiceAndCardGuideSheet() {
    Scroll() {
      Column({ space: 14 }) {
        Column({ space: 10 }) {
          Text('添加与使用桌面卡片')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.getSurface().textPrimary)
            .width('100%')

          Text('支持 2×2 快捷开关与 2×4 调温大卡片：长按桌面应用图标选择「服务卡片」，或双指捏合桌面添加「空调控制」卡片。')
            .fontSize(13)
            .fontColor(this.getSurface().textSecondary)
            .lineHeight(20)
            .width('100%')

          Button('刷新桌面卡片', { type: ButtonType.Capsule })
            .width('100%')
            .height(40)
            .backgroundColor(this.getSurface().accentBlueSoft)
            .fontColor(this.getSurface().accentBlue)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .onClick(() => {
              this.handleRefreshWidgetsNow();
            })
        }
        .width('100%')
        .padding(16)
        .backgroundColor(this.getSurface().sheetCardBg)
        .borderRadius(18)

        Column({ space: 10 }) {
          Text('多设备防互踢小贴士')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.getSurface().textPrimary)
            .width('100%')

          Text('同一账号同时仅支持在一台设备上保持在线。如果您同时在官方手机应用与本应用中控制空调，建议在官方应用中创建一个家庭共享副账号供本应用单独登录使用，即可避免互相挤下线。')
            .fontSize(13)
            .fontColor(this.getSurface().textSecondary)
            .lineHeight(20)
            .width('100%')
        }
        .width('100%')
        .padding(16)
        .backgroundColor(this.getSurface().sheetCardBg)
        .borderRadius(18)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 24 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.getSurface().sheetBg)
    .scrollBar(BarState.Off)
  }

  private openDeviceControl(device: GreeDeviceModel): void {
    this.vm.selectDevice(device.mac).catch(() => {});
    const routeParams: DeviceControlRouteParams = { mac: device.mac };
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/DeviceControlPage',
      params: routeParams
    }).catch(() => {});
  }

  private openCloudLogin(): void {
    this.getUIContext().getRouter().pushUrl({
      url: 'pages/CloudLoginPage'
    }).catch(() => {});
  }

  private async handleCloudSyncNow(): Promise<void> {
    const res: GreeCloudSyncResult = await this.vm.syncCloudDevicesNow();
    if (res.tokenExpired) {
      this.openCloudLogin();
      return;
    }
    if (!res.success) {
      try {
        this.getUIContext().getPromptAction().showToast({
          message: UserMessageUtil.toUserMessage(res.message, UserMessageUtil.ERR_NETWORK_OFFLINE),
          duration: 2200
        });
      } catch {
      }
    }
  }

  private async handleManualIpSubmit(): Promise<void> {
    if (this.isProbingIp) {
      return;
    }
    this.manualErrorText = '';
    this.isProbingIp = true;
    try {
      const result: ManualIpProbeResult = await this.vm.addManualIp(this.manualIpInput, this.manualNameInput);
      if (result.device === null) {
        this.manualErrorText = UserMessageUtil.toUserMessage(result.message, UserMessageUtil.ERR_INVALID_ADDRESS);
        return;
      }
      this.showAddIpModal = false;
      this.manualIpInput = '';
      this.manualNameInput = '';
      try {
        this.getUIContext().getPromptAction().showToast({
          message: result.responded ? '已添加设备' : '已保存，暂未收到空调响应',
          duration: 2200
        });
      } catch {
      }
    } finally {
      this.isProbingIp = false;
    }
  }

  build() {
    Stack() {
      // Ambient Liquid Aurora Canvas (seamless full-screen radial gradients, Light & Dark)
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
            center: ['14%', '46%'],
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
        // Floating Liquid Glass Home Header
        Row() {
          Row({ space: 12 }) {
            Column({ space: 4 }) {
              Text(this.getHomeDisplayTitle())
                .fontSize(26)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.getSurface().textPrimary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              Text(this.buildHomeSubtitle())
                .fontSize(13)
                .fontColor(this.getSurface().textSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            // Account / Cloud Action Liquid Glass Circle Button
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              SymbolGlyph($r('sys.symbol.person_crop_circle_fill_1'))
                .fontSize(20)
                .fontColor([this.vm.needRelogin
                  ? this.getSurface().dangerRed
                  : (this.vm.cloudSession !== null ? this.getSurface().accentBlue : this.getSurface().textPrimary)])
            }
            .width(42)
            .height(42)
            .backgroundColor(this.getSurface().navButtonBg)
            .border({ width: 1, color: this.getSurface().navButtonBorder, radius: 21 })
            .shadow({ radius: 12, color: this.getSurface().navButtonShadow, offsetX: 0, offsetY: 4 })
            .onClick(() => {
              this.openCloudLogin();
            })

            // Add / Scan Menu Liquid Glass Circle Button
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              SymbolGlyph($r('sys.symbol.plus'))
                .fontSize(20)
                .fontColor([this.getSurface().textPrimary])
            }
            .width(42)
            .height(42)
            .backgroundColor(this.getSurface().navButtonBg)
            .border({ width: 1, color: this.getSurface().navButtonBorder, radius: 21 })
            .shadow({ radius: 12, color: this.getSurface().navButtonShadow, offsetX: 0, offsetY: 4 })
            .bindMenu(this.getAddMenuItems())
            .bindSheet($$this.showVoiceCardGuideSheet, this.voiceAndCardGuideSheet(), {
              height: SheetSize.MEDIUM,
              showClose: true,
              backgroundColor: this.getSurface().sheetBg,
              title: { title: '桌面卡片与使用提示' }
            })
          }
          .width('100%')
          .constraintSize({ maxWidth: 640 })
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ left: 20, right: 20, top: 14, bottom: 14 })

        if (this.vm.needRelogin) {
          Row() {
            Row({ space: 10 }) {
              SymbolGlyph($r('sys.symbol.info_circle'))
                .fontSize(16)
                .fontColor([this.getSurface().dangerRed])
              Text('登录已过期，请重新登录')
                .fontSize(12)
                .fontColor(this.getSurface().dangerText)
                .layoutWeight(1)
              Text('去登录')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.getSurface().accentBlue)
                .onClick(() => {
                  this.openCloudLogin();
                })
            }
            .width('100%')
            .constraintSize({ maxWidth: 640 })
            .padding({ left: 14, right: 14, top: 11, bottom: 11 })
            .backgroundColor(this.getSurface().dangerBg)
            .border({ width: 0.8, color: this.getSurface().dangerBorder, radius: 16 })
            .borderRadius(16)
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .padding({ left: 16, right: 16, bottom: 10 })
        }

        // Device Grid / Pull-to-refresh List
        Refresh({ refreshing: $$this.isPullRefreshing }) {
          if (this.vm.devices.length === 0) {
            Scroll() {
              Column() {
                Column({ space: 16 }) {
                  Stack() {
                    SymbolGlyph($r('sys.symbol.snowflake'))
                      .fontSize(34)
                      .fontColor([this.getSurface().accentBlue])
                  }
                  .width(74)
                  .height(74)
                  .backgroundColor(this.getSurface().accentBlueSoft)
                  .border({ width: 1, color: this.getSurface().pillBorder, radius: 24 })
                  .borderRadius(24)
                  .alignContent(Alignment.Center)

                  Column({ space: 8 }) {
                    Text(this.vm.cloudSession === null ? '还没有添加空调' : '暂无可用空调')
                      .fontSize(20)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.getSurface().textPrimary)

                    Text(this.vm.cloudSession === null
                      ? '登录账号或查找附近空调即可开始控制'
                      : '下拉刷新或点击右上角 + 号查找附近空调')
                      .fontSize(13)
                      .fontColor(this.getSurface().textSecondary)
                      .textAlign(TextAlign.Center)
                      .lineHeight(20)
                      .padding({ left: 12, right: 12 })
                  }
                  .alignItems(HorizontalAlign.Center)

                  Button(this.vm.cloudSession === null ? '登录账号' : '同步账号设备')
                    .type(ButtonType.Capsule)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor('#FFFFFF')
                    .backgroundColor(this.getSurface().accentBlue)
                    .height(46)
                    .padding({ left: 30, right: 30 })
                    .shadow({ radius: 16, color: '#330A6CFF', offsetX: 0, offsetY: 6 })
                    .onClick(() => {
                      HapticUtil.tick();
                      if (this.vm.cloudSession === null) {
                        this.openCloudLogin();
                      } else {
                        this.handleCloudSyncNow();
                      }
                    })
                }
                .width('100%')
                .constraintSize({ maxWidth: 640 })
                .padding({ top: 38, bottom: 38, left: 22, right: 22 })
                .backgroundEffect(LiquidGlassHelper.cardBackdropEffect(
                  this.getSurface().cardGlassTint,
                  this.themeMgr.isDark
                ))
                .border({ width: 1, color: this.getSurface().cardBorder, radius: 28 })
                .borderRadius(28)
                .shadow({ radius: 24, color: this.getSurface().cardShadow, offsetX: 0, offsetY: 8 })
                .alignItems(HorizontalAlign.Center)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
              .padding({ left: 16, right: 16, top: 44, bottom: 80 })
            }
            .width('100%')
            .height('100%')
            .scrollBar(BarState.Off)
          } else {
            List({ space: 14 }) {
              ForEach(this.vm.devices, (device: GreeDeviceModel) => {
                ListItem() {
                  Row() {
                    Column() {
                      DeviceCard({
                        device: device,
                        onOpenControl: (): void => {
                          this.openDeviceControl(device);
                        },
                        onTogglePower: (): void => {
                          this.vm.togglePower(device.mac);
                        }
                      })
                    }
                    .width('100%')
                    .constraintSize({ maxWidth: 640 })
                  }
                  .width('100%')
                  .justifyContent(FlexAlign.Center)
                }
              }, (device: GreeDeviceModel) => device.mac)
            }
            .width('100%')
            .height('100%')
            .scrollBar(BarState.Off)
            .padding({ left: 16, right: 16, top: 4, bottom: 32 })
          }
        }
        .layoutWeight(1)
        .onRefreshing(() => {
          const refreshTask: Promise<void> = this.vm.devices.length > 0
            ? this.vm.refreshAllDevicesStatus(true).then((ok: boolean) => {
              if (!ok && this.vm.statusBanner.length > 0) {
                try {
                  this.getUIContext().getPromptAction().showToast({
                    message: this.vm.statusBanner,
                    duration: 2000
                  });
                } catch {
                }
              }
            })
            : (this.vm.cloudSession !== null
              ? this.vm.syncCloudDevicesNow().then(() => {})
              : this.vm.scanLan());
          refreshTask.finally(() => {
            setTimeout(() => {
              this.isPullRefreshing = false;
            }, 400);
          });
        })
      }
      .width('100%')
      .height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      // Manual Device Add Liquid Glass Dialog
      if (this.showAddIpModal) {
        Column() {
          Column({ space: 14 }) {
            Text('手动添加设备')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.getSurface().textPrimary)
              .width('100%')

            Text('请输入空调所在网络的连接地址，添加到当前列表')
              .fontSize(13)
              .fontColor(this.getSurface().textSecondary)
              .lineHeight(19)
              .width('100%')

            TextInput({ placeholder: '请输入空调的网络地址', text: this.manualIpInput })
              .height(46)
              .backgroundColor(this.getSurface().inputBg)
              .fontColor(this.getSurface().textPrimary)
              .placeholderColor(this.getSurface().textMuted)
              .caretColor(this.getSurface().accentBlue)
              .border({ width: 0.8, color: this.getSurface().inputBorder, radius: 14 })
              .borderRadius(14)
              .onChange((val: string) => {
                this.manualIpInput = val;
              })

            TextInput({ placeholder: '设备名称（可选，如 客厅空调）', text: this.manualNameInput })
              .height(46)
              .backgroundColor(this.getSurface().inputBg)
              .fontColor(this.getSurface().textPrimary)
              .placeholderColor(this.getSurface().textMuted)
              .caretColor(this.getSurface().accentBlue)
              .border({ width: 0.8, color: this.getSurface().inputBorder, radius: 14 })
              .borderRadius(14)
              .onChange((val: string) => {
                this.manualNameInput = val;
              })

            if (this.manualErrorText.length > 0) {
              Text(this.manualErrorText)
                .fontSize(12)
                .fontColor(this.getSurface().dangerRed)
                .width('100%')
            }

            Row({ space: 10 }) {
              Button('取消')
                .type(ButtonType.Capsule)
                .fontSize(14)
                .fontColor(this.getSurface().textPrimary)
                .backgroundColor(this.getSurface().secondaryBtnBg)
                .height(42)
                .layoutWeight(1)
                .onClick(() => {
                  this.showAddIpModal = false;
                })

              Button(this.isProbingIp ? '连接中...' : '添加')
                .type(ButtonType.Capsule)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor('#FFFFFF')
                .backgroundColor(this.getSurface().accentBlue)
                .height(42)
                .layoutWeight(1)
                .enabled(!this.isProbingIp)
                .onClick(() => {
                  this.handleManualIpSubmit();
                })
            }
            .width('100%')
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
        .alignItems(HorizontalAlign.Center)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
        .onClick(() => {
          this.showAddIpModal = false;
        })
      }
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
