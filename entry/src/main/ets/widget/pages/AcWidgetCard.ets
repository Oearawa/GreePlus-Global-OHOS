const widgetStorage: LocalStorage = new LocalStorage();

@Entry(widgetStorage)
@Component
struct AcWidgetCard {
  @LocalStorageProp('formId') formId: string = '';
  @LocalStorageProp('hasDevice') hasDevice: boolean = false;
  @LocalStorageProp('deviceCount') deviceCount: number = 0;
  @LocalStorageProp('mac') mac: string = '';
  @LocalStorageProp('name') name: string = '我的空调';
  @LocalStorageProp('isOn') isOn: boolean = false;
  @LocalStorageProp('mode') mode: number = 1;
  @LocalStorageProp('modeText') modeText: string = '暂无空调';
  @LocalStorageProp('fanText') fanText: string = '自动';
  @LocalStorageProp('swingOn') swingOn: boolean = false;
  @LocalStorageProp('swingText') swingText: string = '定格';
  @LocalStorageProp('setTempText') setTempText: string = '--';
  @LocalStorageProp('indoorTempText') indoorTempText: string = '--';
  @LocalStorageProp('unitSymbol') unitSymbol: string = '°C';
  @LocalStorageProp('primaryColor') primaryColor: string = '#0A6CFF';
  @LocalStorageProp('softBgColor') softBgColor: string = '#EAF4FF';
  @LocalStorageProp('dimension') dimension: number = 2;

  private getCardBgResource(): Resource {
    if (!this.isOn || !this.hasDevice) {
      return $r('app.color.widget_bg_off');
    }
    switch (this.mode) {
      case 4:
        return $r('app.color.widget_bg_heat');
      case 2:
        return $r('app.color.widget_bg_dry');
      case 3:
        return $r('app.color.widget_bg_fan');
      case 0:
        return $r('app.color.widget_bg_auto');
      case 1:
      default:
        return $r('app.color.widget_bg_cool');
    }
  }

  private triggerRouterToControl(): void {
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: {
        targetPage: this.hasDevice && this.mac.length > 0 ? 'pages/DeviceControlPage' : 'pages/Index',
        mac: this.mac
      }
    });
  }

  private triggerMessageControl(controlAction: string): void {
    postCardAction(this, {
      action: 'message',
      params: {
        action: controlAction,
        formId: this.formId,
        mac: this.mac
      }
    });
  }

  @Builder
  powerIcon(iconColor: ResourceColor, size: number = 18) {
    Stack({ alignContent: Alignment.Center }) {
      Circle({ width: size - 2, height: size - 2 })
        .fill(Color.Transparent)
        .stroke(iconColor)
        .strokeWidth(1.8)
      Rect({ width: 2, height: (size - 2) * 0.48 })
        .fill(iconColor)
        .radius(1)
        .margin({ bottom: (size - 2) * 0.42 })
    }
    .width(size)
    .height(size)
  }

  build() {
    Stack() {
      // Bottom full-card backdrop: catches taps on outer padding & empty background areas
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.getCardBgResource())
        .onClick(() => {
          this.triggerRouterToControl();
        })

      // Foreground controls: non-button info/spacer regions route to App; Buttons never have an onClick ancestor
      Column() {
        if (this.dimension === 3) {
          // 2*4 宽幅卡片
          Column({ space: 6 }) {
            // 第一行：顶部标题区（点击跳详情页） + 切换设备按钮 + 圆形电源键
            Row({ space: 6 }) {
              Row({ space: 6 }) {
                Circle({ width: 8, height: 8 })
                  .fill(this.isOn ? this.primaryColor : $r('app.color.widget_text_muted'))
                Text(this.name)
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.widget_text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
              }
              .layoutWeight(1)
              .height(36)
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.triggerRouterToControl();
              })

              if (this.deviceCount > 1) {
                Button() {
                  Text('⇄')
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.widget_switch_text'))
                }
                .type(ButtonType.Circle)
                .width(34)
                .height(34)
                .backgroundColor($r('app.color.widget_switch_bg'))
                .enabled(true)
                .responseRegion({ x: 0, y: 0, width: '100%', height: '100%' })
                .onClick(() => {
                  this.triggerMessageControl('next_device');
                })
              }

              Button() {
                this.powerIcon(this.isOn ? '#FFFFFF' : $r('app.color.widget_text_primary'), 16)
              }
              .type(ButtonType.Circle)
              .width(36)
              .height(36)
              .backgroundColor(this.isOn ? this.primaryColor : $r('app.color.widget_power_off_bg'))
              .enabled(true)
              .responseRegion({ x: 0, y: 0, width: '100%', height: '100%' })
              .onClick(() => {
                this.triggerMessageControl('toggle_power');
              })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            // 第二行：左侧大温度与状态区（点击跳详情页）；右侧 36x36 - / + 圆形按钮
            Row() {
              Column({ space: 2 }) {
                Row({ space: 2 }) {
                  Text(this.hasDevice ? this.setTempText : '--')
                    .fontSize(34)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.isOn ? $r('app.color.widget_text_primary') : $r('app.color.widget_text_muted'))
                    .lineHeight(36)
                  Text(this.unitSymbol)
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.isOn ? $r('app.color.widget_text_secondary') : $r('app.color.widget_text_muted'))
                    .margin({ top: 4 })
                }
                .alignItems(VerticalAlign.Top)

                Text(this.hasDevice
                  ? `${this.modeText} · 室温 ${this.indoorTempText}${this.unitSymbol}`
                  : '打开应用添加设备')
                  .fontSize(11)
                  .fontColor($r('app.color.widget_text_secondary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .height('100%')
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Start)
              .onClick(() => {
                this.triggerRouterToControl();
              })

              Row({ space: 10 }) {
                Button() {
                  Text('−')
                    .fontSize(20)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.hasDevice && this.isOn
                      ? $r('app.color.widget_text_primary') : $r('app.color.widget_text_muted'))
                }
                .type(ButtonType.Circle)
                .width(36)
                .height(36)
                .backgroundColor($r('app.color.widget_btn_bg'))
                .enabled(true)
                .responseRegion({ x: 0, y: 0, width: '100%', height: '100%' })
                .onClick(() => {
                  this.triggerMessageControl('temp_down');
                })

                Button() {
                  Text('+')
                    .fontSize(20)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.hasDevice && this.isOn
                      ? $r('app.color.widget_text_primary') : $r('app.color.widget_text_muted'))
                }
                .type(ButtonType.Circle)
                .width(36)
                .height(36)
                .backgroundColor($r('app.color.widget_btn_bg'))
                .enabled(true)
                .responseRegion({ x: 0, y: 0, width: '100%', height: '100%' })
                .onClick(() => {
                  this.triggerMessageControl('temp_up');
                })
              }
            }
            .width('100%')
            .layoutWeight(1)
            .alignItems(VerticalAlign.Center)

            // 第三行：模式 / 风速 / 上下摆风 3 枚并排快捷胶囊
            Row({ space: 8 }) {
              Button() {
                Text(this.isOn ? `模式 · ${this.modeText}` : '模式')
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.hasDevice && this.isOn
                    ? $r('app.color.widget_text_primary') : $r('app.color.widget_text_muted'))
                  .maxLines(1)
              }
              .type(ButtonType.Capsule)
              .layoutWeight(1)
              .height(34)
              .backgroundColor($r('app.color.widget_btn_bg'))
              .enabled(true)
              .responseRegion({ x: 0, y: 0, width: '100%', height: '100%' })
              .onClick(() => {
                this.triggerMessageControl('cycle_mode');
              })

              Button() {
                Text(`风速 · ${this.fanText}`)
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.hasDevice && this.isOn
                    ? $r('app.color.widget_text_primary') : $r('app.color.widget_text_muted'))
                  .maxLines(1)
              }
              .type(ButtonType.Capsule)
              .layoutWeight(1)
              .height(34)
              .backgroundColor($r('app.color.widget_btn_bg'))
              .enabled(true)
              .responseRegion({ x: 0, y: 0, width: '100%', height: '100%' })
              .onClick(() => {
                this.triggerMessageControl('cycle_fan');
              })

              Button() {
                Text(`摆风 · ${this.swingText}`)
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.hasDevice && this.isOn && this.swingOn
                    ? '#FFFFFF' : $r('app.color.widget_text_secondary'))
                  .maxLines(1)
              }
              .type(ButtonType.Capsule)
              .layoutWeight(1)
              .height(34)
              .backgroundColor(this.hasDevice && this.isOn && this.swingOn
                ? this.primaryColor : $r('app.color.widget_btn_bg'))
              .enabled(true)
              .responseRegion({ x: 0, y: 0, width: '100%', height: '100%' })
              .onClick(() => {
                this.triggerMessageControl('toggle_swing');
              })
            }
            .width('100%')
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.SpaceBetween)
        } else {
          // 2*2 小卡片：顶部标题、中间温控区与底部空白处点击跳详情页；底部独立 34x34 控制按钮
          Column() {
            Row({ space: 4 }) {
              Row({ space: 5 }) {
                Circle({ width: 7, height: 7 })
                  .fill(this.isOn ? this.primaryColor : $r('app.color.widget_text_muted'))
                Text(this.name)
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.widget_text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
              }
              .layoutWeight(1)
              .height(34)
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.triggerRouterToControl();
              })

              if (this.deviceCount > 1) {
                Button() {
                  Text('⇄')
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.widget_switch_text'))
                }
                .type(ButtonType.Circle)
                .width(34)
                .height(34)
                .backgroundColor($r('app.color.widget_switch_bg'))
                .enabled(true)
                .responseRegion({ x: 0, y: 0, width: '100%', height: '100%' })
                .onClick(() => {
                  this.triggerMessageControl('next_device');
                })
              }
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            // 中部完整空白 + 温度信息区（整块点击跳详情页）
            Column({ space: 2 }) {
              Row({ space: 2 }) {
                Text(this.hasDevice ? this.setTempText : '--')
                  .fontSize(26)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.isOn ? $r('app.color.widget_text_primary') : $r('app.color.widget_text_muted'))
                  .lineHeight(28)
                Text(this.unitSymbol)
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.isOn ? $r('app.color.widget_text_secondary') : $r('app.color.widget_text_muted'))
                  .margin({ top: 3 })
              }
              .alignItems(VerticalAlign.Top)

              Text(this.hasDevice ? this.modeText : '暂无空调')
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.isOn ? this.primaryColor : $r('app.color.widget_text_secondary'))
                .maxLines(1)
            }
            .width('100%')
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Start)
            .onClick(() => {
              this.triggerRouterToControl();
            })

            Row() {
              Button() {
                this.powerIcon(this.isOn ? '#FFFFFF' : $r('app.color.widget_text_primary'), 15)
              }
              .type(ButtonType.Circle)
              .width(34)
              .height(34)
              .backgroundColor(this.isOn ? this.primaryColor : $r('app.color.widget_power_off_bg'))
              .enabled(true)
              .responseRegion({ x: 0, y: 0, width: '100%', height: '100%' })
              .onClick(() => {
                this.triggerMessageControl('toggle_power');
              })

              // 按钮之间的空白热区（点击跳详情页）
              Row()
                .layoutWeight(1)
                .height(34)
                .onClick(() => {
                  this.triggerRouterToControl();
                })

              Row({ space: 6 }) {
                Button() {
                  Text('−')
                    .fontSize(17)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.hasDevice && this.isOn
                      ? $r('app.color.widget_text_primary') : $r('app.color.widget_text_muted'))
                }
                .type(ButtonType.Circle)
                .width(34)
                .height(34)
                .backgroundColor($r('app.color.widget_btn_bg'))
                .enabled(true)
                .responseRegion({ x: 0, y: 0, width: '100%', height: '100%' })
                .onClick(() => {
                  this.triggerMessageControl('temp_down');
                })

                Button() {
                  Text('+')
                    .fontSize(17)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.hasDevice && this.isOn
                      ? $r('app.color.widget_text_primary') : $r('app.color.widget_text_muted'))
                }
                .type(ButtonType.Circle)
                .width(34)
                .height(34)
                .backgroundColor($r('app.color.widget_btn_bg'))
                .enabled(true)
                .responseRegion({ x: 0, y: 0, width: '100%', height: '100%' })
                .onClick(() => {
                  this.triggerMessageControl('temp_up');
                })
              }
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .height('100%')
        }
      }
      .width('100%')
      .height('100%')
      .padding(12)
    }
    .width('100%')
    .height('100%')
    .borderRadius(20)
    .clip(true)
  }
}
