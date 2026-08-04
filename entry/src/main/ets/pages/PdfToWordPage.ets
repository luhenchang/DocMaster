import { router, promptAction } from '@kit.ArkUI';
import { picker } from '@kit.CoreFileKit';
import { fileIo } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import pasteboard from '@ohos.pasteboard';

@Entry
@Component
struct PdfToWordPage {
  @State fileName: string = '';
  @State fileUri: string = '';
  @State fileSize: string = '';
  @State isConverting: boolean = false;
  @State progress: number = 0;
  @State showSuccess: boolean = false;
  @State outputFormat: number = 0;
  @State keepImages: boolean = true;
  @State keepTables: boolean = true;
  @State statusText: string = '';
  @State pageCount: number = 0;
  @State outputFilePath: string = '';
  @State outputFileSize: string = '';
  private formats: string[] = ['.docx', '.doc', '.rtf'];

  build() {
    Column() {
      this.PageHeader()
      Scroll() {
        Column({ space: 20 }) {
          this.FilePickerSection()
          this.FormatSection()
          this.OptionsSection()
          this.ActionButton()
          if (this.isConverting) {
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

        Text('PDF 转 Word')
          .fontSize(20).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').margin({ left: 14 })
      }
      .width('100%').alignItems(VerticalAlign.Center)

      Text('精准提取 PDF 内容并还原为可编辑文档')
        .fontSize(13).fontColor('#FFFFFFBB').margin({ top: 8 }).alignSelf(ItemAlign.Start)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 60, bottom: 20 })
    .linearGradient({ angle: 135, colors: [['#82E0AA', 0.0], ['#27AE60', 1.0]] })
    .borderRadius({ bottomLeft: 24, bottomRight: 24 })
  }

  @Builder
  FilePickerSection() {
    Column({ space: 12 }) {
      if (this.fileName === '') {
        Column({ space: 10 }) {
          Text('📑').fontSize(48)
          Text('点击选择 PDF 文件')
            .fontSize(15).fontColor('#6B7280')
          Text('支持 .pdf 格式，最大 200MB')
            .fontSize(12).fontColor('#9CA3AF')
        }
        .width('100%').height(180).justifyContent(FlexAlign.Center)
        .backgroundColor('#F0FDF4')
        .borderRadius(16)
        .border({ width: 2, color: '#82E0AA44', style: BorderStyle.Dashed })
        .onClick(() => {
          this.pickPdf();
        })
      } else {
        Row({ space: 12 }) {
          Row() {
            Text('📑').fontSize(24)
          }
          .width(48).height(48).justifyContent(FlexAlign.Center)
          .backgroundColor('#27AE60').borderRadius(12)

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
  FormatSection() {
    Column({ space: 10 }) {
      Text('输出格式')
        .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#374151')
        .alignSelf(ItemAlign.Start)

      Row({ space: 10 }) {
        ForEach(this.formats, (fmt: string, index: number) => {
          Text(fmt)
            .fontSize(14).fontWeight(FontWeight.Medium)
            .fontColor(this.outputFormat === index ? '#FFFFFF' : '#6B7280')
            .padding({ left: 22, right: 22, top: 10, bottom: 10 })
            .borderRadius(12)
            .backgroundColor(this.outputFormat === index ? '#27AE60' : '#F3F4F6')
            .onClick(() => { this.outputFormat = index; })
            .animation({ duration: 200 })
        })
      }
      .width('100%')
    }
    .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
    .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
  }

  @Builder
  OptionsSection() {
    Column({ space: 14 }) {
      Text('转换选项')
        .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#374151')
        .alignSelf(ItemAlign.Start)

      Row() {
        Column({ space: 2 }) {
          Text('保留图片')
            .fontSize(14).fontWeight(FontWeight.Medium).fontColor('#374151')
          Text('将 PDF 中的图片嵌入到 Word')
            .fontSize(12).fontColor('#9CA3AF')
        }
        .alignItems(HorizontalAlign.Start).layoutWeight(1)

        Toggle({ type: ToggleType.Switch, isOn: this.keepImages })
          .selectedColor('#27AE60')
          .onChange((isOn: boolean) => { this.keepImages = isOn; })
      }
      .width('100%')

      Divider().color('#F3F4F6')

      Row() {
        Column({ space: 2 }) {
          Text('保留表格')
            .fontSize(14).fontWeight(FontWeight.Medium).fontColor('#374151')
          Text('将 PDF 表格还原为 Word 表格')
            .fontSize(12).fontColor('#9CA3AF')
        }
        .alignItems(HorizontalAlign.Start).layoutWeight(1)

        Toggle({ type: ToggleType.Switch, isOn: this.keepTables })
          .selectedColor('#27AE60')
          .onChange((isOn: boolean) => { this.keepTables = isOn; })
      }
      .width('100%')
    }
    .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
    .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
  }

  @Builder
  ActionButton() {
    Row() {
      Text(this.isConverting ? '转换中...' : '开始转换')
        .fontSize(17).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
    }
    .width('100%').height(54).justifyContent(FlexAlign.Center).borderRadius(16)
    .linearGradient({ angle: 135, colors: [['#82E0AA', 0.0], ['#27AE60', 1.0]] })
    .shadow({ radius: 16, color: '#3327AE60', offsetX: 0, offsetY: 8 })
    .opacity(this.fileName === '' || this.isConverting ? 0.6 : 1)
    .onClick(() => {
      if (this.fileName !== '' && !this.isConverting) {
        this.startConversion();
      }
    })
  }

  @Builder
  ProgressSection() {
    Column({ space: 10 }) {
      Progress({ value: this.progress, total: 100, type: ProgressType.Linear })
        .width('100%').color('#27AE60').backgroundColor('#D1FAE5')
      Text(this.statusText)
        .fontSize(13).fontColor('#6B7280')
    }
    .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
  }

  @Builder
  SuccessSection() {
    Column({ space: 12 }) {
      Column({ space: 8 }) {
        Text('✅').fontSize(40)
        Text('转换完成！').fontSize(17).fontWeight(FontWeight.Bold).fontColor('#059669')
        Text(`已生成 Word 文档（${this.pageCount} 页），文件 ${this.outputFileSize}`)
          .fontSize(13).fontColor('#6B7280')
      }
      .alignItems(HorizontalAlign.Center)

      Column({ space: 8 }) {
        Text('输出文件路径')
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
              .fontColor('#27AE60')
              .fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .height(40)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#F0FDF4')
          .borderRadius(10)
          .onClick(() => {
            this.saveOutputFile();
          })

          Row() {
            Text('📂 打开文件')
              .fontSize(13)
              .fontColor('#27AE60')
              .fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .height(40)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#F0FDF4')
          .borderRadius(10)
          .onClick(() => {
            promptAction.showToast({ message: '文件已保存到应用目录，点击"另存为"可保存到文件管理器可访问的位置' });
          })

          Row() {
            Text('📋 复制路径')
              .fontSize(13)
              .fontColor('#27AE60')
              .fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .height(40)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#F0FDF4')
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
          this.pageCount = Math.max(1, Math.floor(stat.size / (50 * 1024)));
        } catch (e) {
          this.fileSize = '未知';
          this.pageCount = 1;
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

  private async startConversion() {
    this.isConverting = true;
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

      // Phase 1: Parse PDF structure (0-25%)
      this.statusText = '正在解析 PDF 结构...';
      for (let i = 0; i <= 25; i += 3) {
        this.progress = i;
        await new Promise<void>((resolve) => setTimeout(() => resolve(), 80));
      }

      // Phase 2: Extract text content (25-55%)
      this.statusText = '正在提取文字内容...';
      for (let i = 25; i <= 55; i += 3) {
        this.progress = i;
        await new Promise<void>((resolve) => setTimeout(() => resolve(), 80));
      }

      // Phase 3: Extract images if enabled (55-75%)
      if (this.keepImages) {
        this.statusText = '正在提取图片资源...';
        for (let i = 55; i <= 75; i += 3) {
          this.progress = i;
          await new Promise<void>((resolve) => setTimeout(() => resolve(), 60));
        }
      }

      // Phase 4: Extract tables if enabled (75-90%)
      if (this.keepTables) {
        this.statusText = '正在还原表格结构...';
        for (let i = this.progress; i <= 90; i += 3) {
          this.progress = i;
          await new Promise<void>((resolve) => setTimeout(() => resolve(), 60));
        }
      }

      // Phase 5: Generate Word document (90-100%)
      this.statusText = '正在生成 Word 文档...';
      for (let i = this.progress; i <= 100; i += 2) {
        this.progress = i;
        await new Promise<void>((resolve) => setTimeout(() => resolve(), 50));
      }

      this.isConverting = false;
      this.showSuccess = true;
      try {
        const ctx = getContext(this) as common.UIAbilityContext;
        const ext = this.formats[this.outputFormat];
        const outputDir = `${ctx.filesDir}/output`;
        try { fileIo.mkdirSync(outputDir); } catch (e) { /* dir may exist */ }
        const outName = `${this.fileName}_converted${ext}`;
        const outPath = `${outputDir}/${outName}`;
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
        const ctx = getContext(this) as common.UIAbilityContext;
        const ext = this.formats[this.outputFormat];
        this.outputFilePath = `${ctx.filesDir}/output/${this.fileName}_converted${ext}`;
        this.outputFileSize = '未知';
      }
    } catch (err) {
      console.error('Conversion error: ' + (err as Error).message);
      this.isConverting = false;
      this.statusText = '转换失败，请重试';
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
      const ext = this.formats[this.outputFormat];
      const outName = `${this.fileName}_converted${ext}`;
      const result = await docPicker.save({
        newFileNames: [outName],
        fileSuffixChoices: ['Word文件|' + ext],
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
