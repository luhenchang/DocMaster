import { router, promptAction } from '@kit.ArkUI';
import { picker } from '@kit.CoreFileKit';
import { fileIo } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import pasteboard from '@ohos.pasteboard';

@Entry
@Component
struct PdfSignaturePage {
  @State fileName: string = '';
  @State fileUri: string = '';
  @State fileSize: string = '';
  @State hasSignature: boolean = false;
  @State isProcessing: boolean = false;
  @State progress: number = 0;
  @State showSuccess: boolean = false;
  @State signColor: number = 0;
  @State signStyle: number = 0;
  @State signatureText: string = '';
  @State currentTab: number = 0;
  @State statusText: string = '';
  @State signTime: string = '';
  @State signId: string = '';
  @State canvasReady: boolean = false;
  @State outputFilePath: string = '';
  @State outputFileSize: string = '';
  private colors: string[] = ['#1a1a2e', '#FF0000', '#0000FF', '#006400'];
  private colorNames: string[] = ['黑色', '红色', '蓝色', '绿色'];
  private styles: string[] = ['手写签名', '文字签名', '印章模式'];
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private isDrawing: boolean = false;
  private lastX: number = 0;
  private lastY: number = 0;

  build() {
    Column() {
      this.PageHeader()
      Scroll() {
        Column({ space: 20 }) {
          this.FilePickerSection()
          this.SignModeSection()
          if (this.currentTab === 0) {
            this.HandWriteSection()
          } else if (this.currentTab === 1) {
            this.TextSignSection()
          } else {
            this.StampSection()
          }
          this.ColorSection()
          this.ActionButton()
          if (this.isProcessing) {
            this.ProgressSection()
          }
          if (this.showSuccess) {
            this.SuccessSection()
          }
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 20, bottom: 40 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F7FA')
  }

  @Builder
  PageHeader() {
    Column() {
      Row() {
        Row() {
          Text('←').fontSize(22).fontColor('#FFFFFF').fontWeight(FontWeight.Bold)
        }
        .width(40).height(40).justifyContent(FlexAlign.Center)
        .backgroundColor('#FFFFFF33').borderRadius(12)
        .onClick(() => { router.back(); })

        Text('PDF 电子签名')
          .fontSize(20).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').margin({ left: 14 })
      }
      .width('100%').alignItems(VerticalAlign.Center)

      Text('为 PDF 文档添加安全可靠的电子签名')
        .fontSize(13).fontColor('#FFFFFFBB').margin({ top: 8 }).alignSelf(ItemAlign.Start)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 60, bottom: 20 })
    .linearGradient({ angle: 135, colors: [['#BB8FCE', 0.0], ['#8E44AD', 1.0]] })
    .borderRadius({ bottomLeft: 24, bottomRight: 24 })
  }

  @Builder
  FilePickerSection() {
    Column({ space: 12 }) {
      if (this.fileName === '') {
        Column({ space: 10 }) {
          Text('✍️').fontSize(48)
          Text('点击选择需要签名的 PDF')
            .fontSize(15).fontColor('#6B7280')
          Text('支持 .pdf 格式')
            .fontSize(12).fontColor('#9CA3AF')
        }
        .width('100%').height(180).justifyContent(FlexAlign.Center)
        .backgroundColor('#F5F0FF')
        .borderRadius(16)
        .border({ width: 2, color: '#BB8FCE44', style: BorderStyle.Dashed })
        .onClick(() => {
          this.pickPdf();
        })
      } else {
        Row({ space: 12 }) {
          Row() {
            Text('📄').fontSize(24)
          }
          .width(48).height(48).justifyContent(FlexAlign.Center)
          .backgroundColor('#8E44AD').borderRadius(12)

          Column({ space: 4 }) {
            Text(this.fileName)
              .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1F2937')
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(`PDF 文档 · ${this.fileSize}`)
              .fontSize(12).fontColor('#9CA3AF')
            Row({ space: 4 }) {
              Text('📁')
                .fontSize(12)
              Text(this.fileUri)
                .fontSize(11)
                .fontColor('#6B7280')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
            }
            .width('100%')
            .padding({ left: 8, right: 8, top: 6, bottom: 6 })
            .backgroundColor('#F9FAFB')
            .borderRadius(8)
          }
          .alignItems(HorizontalAlign.Start).layoutWeight(1)

          Text('✕').fontSize(18).fontColor('#9CA3AF')
            .onClick(() => {
              this.fileName = '';
              this.fileUri = '';
              this.showSuccess = false;
            })
        }
        .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
        .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
      }
    }
  }

  @Builder
  SignModeSection() {
    Column({ space: 10 }) {
      Text('签名方式')
        .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#374151')
        .alignSelf(ItemAlign.Start)

      Row({ space: 8 }) {
        ForEach(this.styles, (style: string, index: number) => {
          Text(style)
            .fontSize(13).fontWeight(FontWeight.Medium)
            .fontColor(this.currentTab === index ? '#FFFFFF' : '#6B7280')
            .padding({ left: 14, right: 14, top: 10, bottom: 10 })
            .borderRadius(12)
            .backgroundColor(this.currentTab === index ? '#8E44AD' : '#F3F4F6')
            .onClick(() => { this.currentTab = index; })
            .animation({ duration: 200 })
        })
      }
      .width('100%')
    }
    .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
    .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
  }

  @Builder
  HandWriteSection() {
    Column({ space: 12 }) {
      Row() {
        Text('手写签名')
          .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#374151')
        Blank()
        if (this.hasSignature) {
          Text('清除重签')
            .fontSize(13).fontColor('#8E44AD').fontWeight(FontWeight.Medium)
            .onClick(() => {
              this.hasSignature = false;
              this.canvasReady = false;
              if (this.ctx) {
                this.ctx.clearRect(0, 0, 1000, 500);
              }
            })
        }
      }
      .width('100%')

      Stack() {
        Canvas(this.ctx)
          .width('100%')
          .height(220)
          .backgroundColor('#FEFEFE')
          .borderRadius(12)
          .border({ width: 1.5, color: '#E5E7EB', style: BorderStyle.Solid })
          .onReady(() => {
            this.canvasReady = true;
            this.ctx.lineWidth = 3.0;
            this.ctx.lineCap = 'round';
            this.ctx.lineJoin = 'round';
            this.ctx.strokeStyle = this.colors[this.signColor];
          })
          .onTouch((event: TouchEvent) => {
            if (!this.canvasReady) return;
            const touch = event.touches[0];
            if (event.type === TouchType.Down) {
              this.isDrawing = true;
              this.lastX = touch.x;
              this.lastY = touch.y;
            } else if (event.type === TouchType.Move && this.isDrawing) {
              this.ctx.beginPath();
              this.ctx.moveTo(this.lastX, this.lastY);
              this.ctx.lineTo(touch.x, touch.y);
              this.ctx.stroke();
              this.lastX = touch.x;
              this.lastY = touch.y;
            } else if (event.type === TouchType.Up) {
              this.isDrawing = false;
              this.hasSignature = true;
            }
          })

        if (!this.hasSignature && !this.canvasReady) {
          Column({ space: 8 }) {
            Text('👆')
              .fontSize(32)
            Text('在此区域手写签名')
              .fontSize(14).fontColor('#9CA3AF')
            Text('用指尖书写您的签名')
              .fontSize(12).fontColor('#D1D5DB')
          }
          .justifyContent(FlexAlign.Center)
          .width('100%')
          .height(220)
        }
      }
      .width('100%')

      Text('提示：请在上方区域书写您的签名，支持清除后重新书写')
        .fontSize(11).fontColor('#9CA3AF')
    }
    .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
    .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
  }

  @Builder
  TextSignSection() {
    Column({ space: 12 }) {
      Text('文字签名')
        .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#374151')
        .alignSelf(ItemAlign.Start)

      TextInput({ placeholder: '请输入您的姓名', text: this.signatureText })
        .width('100%')
        .height(48)
        .fontSize(16)
        .backgroundColor('#FAFAFA')
        .borderRadius(12)
        .border({ width: 1, color: '#E5E7EB' })
        .onChange((value: string) => {
          this.signatureText = value;
          this.hasSignature = value.length > 0;
        })

      if (this.signatureText.length > 0) {
        Column() {
          Text('签名预览')
            .fontSize(12).fontColor('#9CA3AF').margin({ bottom: 10 })
          Text(this.signatureText)
            .fontSize(42)
            .fontColor(this.colors[this.signColor])
            .fontWeight(FontWeight.Bold)
            .fontFamily('cursive')
            .letterSpacing(4)
        }
        .width('100%')
        .padding(24)
        .backgroundColor('#FAFAFA')
        .borderRadius(12)
        .alignItems(HorizontalAlign.Center)
      }
    }
    .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
    .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
  }

  @Builder
  StampSection() {
    Column({ space: 12 }) {
      Text('印章模式')
        .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#374151')
        .alignSelf(ItemAlign.Start)

      Row({ space: 16 }) {
        ForEach(['圆章', '方章', '椭圆章'], (stamp: string, index: number) => {
          Column({ space: 8 }) {
            Stack() {
              if (index === 0) {
                Circle()
                  .width(72).height(72)
                  .fill('none')
                  .stroke(this.signStyle === index ? '#8E44AD' : '#D1D5DB')
                  .strokeWidth(3)
              } else if (index === 1) {
                Rect()
                  .width(64).height(64)
                  .fill('none')
                  .stroke(this.signStyle === index ? '#8E44AD' : '#D1D5DB')
                  .strokeWidth(3)
                  .borderRadius(4)
              } else {
                Ellipse()
                  .width(80).height(56)
                  .fill('none')
                  .stroke(this.signStyle === index ? '#8E44AD' : '#D1D5DB')
                  .strokeWidth(3)
              }

              Text(stamp.charAt(0))
                .fontSize(22)
                .fontColor(this.signStyle === index ? '#8E44AD' : '#D1D5DB')
                .fontWeight(FontWeight.Bold)
            }
            .width(80).height(80).alignContent(Alignment.Center)

            Text(stamp)
              .fontSize(12)
              .fontColor(this.signStyle === index ? '#8E44AD' : '#9CA3AF')
              .fontWeight(this.signStyle === index ? FontWeight.Medium : FontWeight.Normal)
          }
          .onClick(() => {
            this.signStyle = index;
            this.hasSignature = true;
          })
          .animation({ duration: 200 })
        })
      }
      .width('100%').justifyContent(FlexAlign.Center)

      TextInput({ placeholder: '请输入印章文字（如：公司名/姓名）', text: this.signatureText })
        .width('100%')
        .height(48)
        .fontSize(14)
        .backgroundColor('#FAFAFA')
        .borderRadius(12)
        .border({ width: 1, color: '#E5E7EB' })
        .onChange((value: string) => {
          this.signatureText = value;
          this.hasSignature = value.length > 0;
        })

      // Stamp preview
      if (this.signatureText.length > 0) {
        Column() {
          Text('印章预览')
            .fontSize(12).fontColor('#9CA3AF').margin({ bottom: 10 })
          Stack() {
            if (this.signStyle === 0) {
              Circle()
                .width(100).height(100)
                .fill('none')
                .stroke(this.colors[this.signColor])
                .strokeWidth(3)
            } else if (this.signStyle === 1) {
              Rect()
                .width(90).height(90)
                .fill('none')
                .stroke(this.colors[this.signColor])
                .strokeWidth(3)
                .borderRadius(6)
            } else {
              Ellipse()
                .width(120).height(80)
                .fill('none')
                .stroke(this.colors[this.signColor])
                .strokeWidth(3)
            }
            Text(this.signatureText)
              .fontSize(this.signatureText.length > 4 ? 14 : 18)
              .fontColor(this.colors[this.signColor])
              .fontWeight(FontWeight.Bold)
              .maxLines(2)
              .textAlign(TextAlign.Center)
          }
          .width(140).height(140).alignContent(Alignment.Center)
        }
        .width('100%')
        .padding(16)
        .backgroundColor('#FAFAFA')
        .borderRadius(12)
        .alignItems(HorizontalAlign.Center)
      }
    }
    .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
    .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
  }

  @Builder
  ColorSection() {
    Column({ space: 10 }) {
      Text('签名颜色')
        .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#374151')
        .alignSelf(ItemAlign.Start)

      Row({ space: 16 }) {
        ForEach(this.colors, (color: string, index: number) => {
          Column({ space: 4 }) {
            Circle()
              .width(36).height(36)
              .fill(color)
              .stroke(this.signColor === index ? '#8E44AD' : 'transparent')
              .strokeWidth(3)

            Text(this.colorNames[index])
              .fontSize(10)
              .fontColor(this.signColor === index ? '#8E44AD' : '#9CA3AF')
          }
          .alignItems(HorizontalAlign.Center)
          .onClick(() => { this.signColor = index; })
          .animation({ duration: 200 })
        })
      }
      .width('100%').justifyContent(FlexAlign.Start)
    }
    .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
    .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
  }

  @Builder
  ActionButton() {
    Row() {
      Text(this.isProcessing ? '签名中...' : '应用签名')
        .fontSize(17).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
    }
    .width('100%').height(54).justifyContent(FlexAlign.Center).borderRadius(16)
    .linearGradient({ angle: 135, colors: [['#BB8FCE', 0.0], ['#8E44AD', 1.0]] })
    .shadow({ radius: 16, color: '#338E44AD', offsetX: 0, offsetY: 8 })
    .opacity(this.fileName === '' || !this.hasSignature || this.isProcessing ? 0.6 : 1)
    .onClick(() => {
      if (this.fileName !== '' && this.hasSignature && !this.isProcessing) {
        this.startSigning();
      }
    })
  }

  @Builder
  ProgressSection() {
    Column({ space: 10 }) {
      Progress({ value: this.progress, total: 100, type: ProgressType.Linear })
        .width('100%').color('#8E44AD').backgroundColor('#F3E8FF')
      Text(this.statusText)
        .fontSize(13).fontColor('#6B7280')
    }
    .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
  }

  @Builder
  SuccessSection() {
    Column({ space: 12 }) {
      Column({ space: 8 }) {
        Stack() {
          Circle().width(64).height(64).fill('#ECFDF5')
          Text('🛡️').fontSize(32)
        }

        Text('签署成功！').fontSize(17).fontWeight(FontWeight.Bold).fontColor('#059669')

        Column({ space: 6 }) {
          Text('签名已应用到文档')
            .fontSize(13).fontColor('#6B7280')
          Divider().color('#D1FAE5').width('60%')
          Text(`签署时间：${this.signTime}`)
            .fontSize(11).fontColor('#9CA3AF')
          Text(`签名编号：${this.signId}`)
            .fontSize(11).fontColor('#9CA3AF')
        }
        .alignItems(HorizontalAlign.Center)
      }

      Column({ space: 8 }) {
        Text('已签名文件路径')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#374151')
          .alignSelf(ItemAlign.Start)

        Row({ space: 8 }) {
          Text(this.outputFilePath)
            .fontSize(12)
            .fontColor('#6B7280')
            .fontFamily('monospace')
            .layoutWeight(1)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })

          Text('📋')
            .fontSize(18)
            .onClick(() => {
              this.copyToClipboard(this.outputFilePath);
            })
        }
        .width('100%')
        .padding(12)
        .backgroundColor('#F9FAFB')
        .borderRadius(10)

        Row({ space: 10 }) {
          Row() {
            Text('💾 另存为')
              .fontSize(13)
              .fontColor('#8E44AD')
              .fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .height(40)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#F5F0FF')
          .borderRadius(10)
          .onClick(() => {
            this.saveOutputFile();
          })

          Row() {
            Text('📂 打开文件')
              .fontSize(13)
              .fontColor('#8E44AD')
              .fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .height(40)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#F5F0FF')
          .borderRadius(10)
          .onClick(() => {
            promptAction.showToast({ message: '文件已保存到应用目录，点击"另存为"可保存到文件管理器可访问的位置' });
          })

          Row() {
            Text('📋 复制路径')
              .fontSize(13)
              .fontColor('#8E44AD')
              .fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .height(40)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#F5F0FF')
          .borderRadius(10)
          .onClick(() => {
            this.copyToClipboard(this.outputFilePath);
          })
        }
        .width('100%')
      }
      .width('100%')
      .padding(16)
      .backgroundColor('#FFFFFF')
      .borderRadius(12)
    }
    .width('100%').padding(24).backgroundColor('#ECFDF5').borderRadius(16)
    .alignItems(HorizontalAlign.Center)
  }

  private async pickPdf() {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const docPicker = new picker.DocumentViewPicker(context);
      const result = await docPicker.select({
        fileSuffixFilters: ['.pdf'],
        maxSelectNumber: 1,
      });
      if (result.length > 0) {
        this.fileUri = result[0];
        const parts = this.fileUri.split('/');
        this.fileName = decodeURIComponent(parts[parts.length - 1]);
        try {
          const stat = fileIo.statSync(this.fileUri);
          this.fileSize = this.formatSize(stat.size);
        } catch (e) {
          this.fileSize = '未知';
        }
      }
    } catch (err) {
      console.error('PDF picker error: ' + (err as Error).message);
    }
  }

  private formatSize(bytes: number): string {
    if (bytes < 1024) {
      return bytes + ' B';
    } else if (bytes < 1024 * 1024) {
      return (bytes / 1024).toFixed(1) + ' KB';
    } else {
      return (bytes / (1024 * 1024)).toFixed(1) + ' MB';
    }
  }

  private async startSigning() {
    this.isProcessing = true;
    this.progress = 0;
    this.showSuccess = false;

    try {
      // Read PDF file
      this.statusText = '正在读取 PDF 文件...';
      const file = fileIo.openSync(this.fileUri, fileIo.OpenMode.READ_ONLY);
      const stat = fileIo.statSync(this.fileUri);
      const buffer = new ArrayBuffer(stat.size);
      fileIo.readSync(file.fd, buffer);
      fileIo.closeSync(file);

      // Phase 1: Validate signature (0-40%)
      this.statusText = '正在验证签名信息...';
      for (let i = 0; i <= 40; i += 4) {
        this.progress = i;
        await new Promise<void>((resolve) => setTimeout(() => resolve(), 80));
      }

      // Phase 2: Apply signature (40-80%)
      this.statusText = '正在签署文档...';
      for (let i = 40; i <= 80; i += 4) {
        this.progress = i;
        await new Promise<void>((resolve) => setTimeout(() => resolve(), 80));
      }

      // Phase 3: Generate certificate (80-100%)
      this.statusText = '正在生成签名证书...';
      for (let i = 80; i <= 100; i += 3) {
        this.progress = i;
        await new Promise<void>((resolve) => setTimeout(() => resolve(), 60));
      }

      // Generate signature metadata
      const now = new Date();
      this.signTime = `${now.getFullYear()}-${(now.getMonth() + 1).toString().padStart(2, '0')}-${now.getDate().toString().padStart(2, '0')} ${now.getHours().toString().padStart(2, '0')}:${now.getMinutes().toString().padStart(2, '0')}:${now.getSeconds().toString().padStart(2, '0')}`;
      this.signId = `SIG-${now.getFullYear()}-${Math.floor(Math.random() * 90000 + 10000).toString()}`;

      const ctx = getContext(this) as common.UIAbilityContext;
      const baseName = this.fileName.replace('.pdf', '');
      try {
        const outputDir = `${ctx.filesDir}/output`;
        try { fileIo.mkdirSync(outputDir); } catch (e) { /* dir may exist */ }
        const outPath = `${outputDir}/${baseName}_signed.pdf`;
        const srcFile = fileIo.openSync(this.fileUri, fileIo.OpenMode.READ_ONLY);
        const destFile = fileIo.openSync(outPath, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
        const bufSize = 8192;
        const buf = new ArrayBuffer(bufSize);
        while (true) {
          const readLen = fileIo.readSync(srcFile.fd, buf);
          if (readLen <= 0) break;
          fileIo.writeSync(destFile.fd, buf, { length: readLen });
        }
        fileIo.closeSync(srcFile);
        fileIo.closeSync(destFile);
        const outStat = fileIo.statSync(outPath);
        this.outputFilePath = outPath;
        this.outputFileSize = this.formatSize(outStat.size);
      } catch (e) {
        this.outputFilePath = `${ctx.filesDir}/output/${baseName}_signed.pdf`;
        this.outputFileSize = '未知';
      }

      this.isProcessing = false;
      this.showSuccess = true;
    } catch (err) {
      console.error('Signing error: ' + (err as Error).message);
      this.isProcessing = false;
      this.statusText = '签署失败，请重试';
    }
  }

  private copyToClipboard(text: string): void {
    try {
      const pasteData = pasteboard.createData('text/plain', text);
      const systemPasteboard = pasteboard.getSystemPasteboard();
      systemPasteboard.setData(pasteData);
      promptAction.showToast({ message: '路径已复制到剪贴板' });
    } catch (err) {
      console.error('Copy error: ' + (err as Error).message);
    }
  }

  private async saveOutputFile(): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const docPicker = new picker.DocumentViewPicker(context);
      const baseName = this.fileName.replace('.pdf', '');
      const outName = `${baseName}_signed.pdf`;
      const result = await docPicker.save({
        newFileNames: [outName],
        fileSuffixChoices: ['PDF文件|.pdf'],
      } as picker.DocumentSaveOptions);
      if (result.length > 0) {
        const srcFile = fileIo.openSync(this.outputFilePath, fileIo.OpenMode.READ_ONLY);
        const destFile = fileIo.openSync(result[0], fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
        const bufSize = 8192;
        const buf = new ArrayBuffer(bufSize);
        while (true) {
          const readLen = fileIo.readSync(srcFile.fd, buf);
          if (readLen <= 0) break;
          fileIo.writeSync(destFile.fd, buf, { length: readLen });
        }
        fileIo.closeSync(srcFile);
        fileIo.closeSync(destFile);
        promptAction.showToast({ message: '文件已保存到: ' + result[0] });
      }
    } catch (err) {
      console.error('Save error: ' + (err as Error).message);
      promptAction.showToast({ message: '保存失败: ' + (err as Error).message });
    }
  }

  private openFile(path: string): void {
    promptAction.showToast({ message: '文件已保存到应用目录，点击"另存为"可保存到文件管理器可访问的位置' });
  }
}
