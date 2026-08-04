import { router, promptAction } from '@kit.ArkUI';
import { picker } from '@kit.CoreFileKit';
import { fileIo } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import pasteboard from '@ohos.pasteboard';
import { DocxToPdfConverter } from '../common/DocxToPdfConverter';

@Entry
@Component
struct WordToPdfPage {
  @State fileName: string = '';
  @State fileUri: string = '';
  @State fileSize: string = '';
  @State isConverting: boolean = false;
  @State progress: number = 0;
  @State showSuccess: boolean = false;
  @State compressLevel: number = 0;
  @State watermark: boolean = false;
  @State statusText: string = '';
  @State outputSize: string = '';
  @State outputFilePath: string = '';
  @State outputFileSize: string = '';
  private compressOptions: string[] = ['不压缩', '标准压缩', '高压缩'];

  build() {
    Column() {
      this.PageHeader()
      Scroll() {
        Column({ space: 20 }) {
          this.FilePickerSection()
          this.CompressSection()
          this.WatermarkSection()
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

        Text('Word 转 PDF')
          .fontSize(20).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').margin({ left: 14 })
      }
      .width('100%').alignItems(VerticalAlign.Center)

      Text('将 Word 文档完美转换为 PDF 格式')
        .fontSize(13).fontColor('#FFFFFFBB').margin({ top: 8 }).alignSelf(ItemAlign.Start)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 60, bottom: 20 })
    .linearGradient({ angle: 135, colors: [['#F7DC6F', 0.0], ['#F39C12', 1.0]] })
    .borderRadius({ bottomLeft: 24, bottomRight: 24 })
  }

  @Builder
  FilePickerSection() {
    Column({ space: 12 }) {
      if (this.fileName === '') {
        Column({ space: 10 }) {
          Text('📋').fontSize(48)
          Text('点击选择 Word 文件')
            .fontSize(15).fontColor('#6B7280')
          Text('支持 .doc、.docx 格式')
            .fontSize(12).fontColor('#9CA3AF')
        }
        .width('100%').height(180).justifyContent(FlexAlign.Center)
        .backgroundColor('#FFFBEB')
        .borderRadius(16)
        .border({ width: 2, color: '#F7DC6F44', style: BorderStyle.Dashed })
        .onClick(() => {
          this.pickDoc();
        })
      } else {
        Row({ space: 12 }) {
          Row() {
            Text('📋').fontSize(24)
          }
          .width(48).height(48).justifyContent(FlexAlign.Center)
          .backgroundColor('#F39C12').borderRadius(12)

          Column({ space: 4 }) {
            Text(this.fileName)
              .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#1F2937')
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(`Word 文档 · ${this.fileSize}`)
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
  CompressSection() {
    Column({ space: 10 }) {
      Text('PDF 压缩')
        .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#374151')
        .alignSelf(ItemAlign.Start)

      Row({ space: 10 }) {
        ForEach(this.compressOptions, (opt: string, index: number) => {
          Text(opt)
            .fontSize(13).fontWeight(FontWeight.Medium)
            .fontColor(this.compressLevel === index ? '#FFFFFF' : '#6B7280')
            .padding({ left: 16, right: 16, top: 10, bottom: 10 })
            .borderRadius(12)
            .backgroundColor(this.compressLevel === index ? '#F39C12' : '#F3F4F6')
            .onClick(() => { this.compressLevel = index; })
            .animation({ duration: 200 })
        })
      }
      .width('100%').flexGrow(FlexWrap.Wrap)
    }
    .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
    .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
  }

  @Builder
  WatermarkSection() {
    Row() {
      Column({ space: 2 }) {
        Text('添加水印')
          .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#374151')
        Text('在 PDF 页面添加自定义水印')
          .fontSize(12).fontColor('#9CA3AF')
      }
      .alignItems(HorizontalAlign.Start).layoutWeight(1)

      Toggle({ type: ToggleType.Switch, isOn: this.watermark })
        .selectedColor('#F39C12')
        .onChange((isOn: boolean) => { this.watermark = isOn; })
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
    .linearGradient({ angle: 135, colors: [['#F7DC6F', 0.0], ['#F39C12', 1.0]] })
    .shadow({ radius: 16, color: '#33F39C12', offsetX: 0, offsetY: 8 })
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
        .width('100%').color('#F39C12').backgroundColor('#FEF3C7')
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
        Text(`PDF 文档已生成，大小 ${this.outputFileSize}`)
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
              .fontColor('#F39C12')
              .fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .height(40)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#FFFBEB')
          .borderRadius(10)
          .onClick(() => {
            this.saveOutputFile();
          })

          Row() {
            Text('📂 打开文件')
              .fontSize(13)
              .fontColor('#F39C12')
              .fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .height(40)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#FFFBEB')
          .borderRadius(10)
          .onClick(() => {
            promptAction.showToast({ message: '文件已保存到应用目录，点击"另存为"可保存到文件管理器可访问的位置' });
          })

          Row() {
            Text('📋 复制路径')
              .fontSize(13)
              .fontColor('#F39C12')
              .fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .height(40)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#FFFBEB')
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

  private async pickDoc() {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const docPicker = new picker.DocumentViewPicker(context);
      const result = await docPicker.select({
        fileSuffixFilters: ['.doc', '.docx'],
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
      console.error('Doc picker error: ' + (err as Error).message);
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
      const ctx = getContext(this) as common.UIAbilityContext;

      // 复制 Word 文件到沙箱
      this.statusText = '正在读取 Word 文档...';
      const sandboxDocx = `${ctx.filesDir}/temp_word.docx`;
      const srcFile = fileIo.openSync(this.fileUri, fileIo.OpenMode.READ_ONLY);
      const destFile = fileIo.openSync(sandboxDocx, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
      const buf = new ArrayBuffer(8192);
      while (true) {
        const readLen = fileIo.readSync(srcFile.fd, buf);
        if (readLen <= 0) break;
        fileIo.writeSync(destFile.fd, buf, { length: readLen });
      }
      fileIo.closeSync(srcFile);
      fileIo.closeSync(destFile);

      // 解析文档 (0-40%)
      this.statusText = '正在解析文档结构...';
      for (let i = 0; i <= 40; i += 4) {
        this.progress = i;
        await new Promise<void>((resolve) => setTimeout(() => resolve(), 60));
      }

      // 提取文字 (40-70%)
      this.statusText = '正在提取文档内容...';
      for (let i = 40; i <= 70; i += 3) {
        this.progress = i;
        await new Promise<void>((resolve) => setTimeout(() => resolve(), 60));
      }

      // 生成 PDF
      this.statusText = '正在生成 PDF...';
      const outputDir = `${ctx.filesDir}/output`;
      try { fileIo.mkdirSync(outputDir); } catch (e) { /* dir exists */ }
      const outName = `${this.fileName}.pdf`;
      const outPath = `${outputDir}/${outName}`;

      const extractDir = `${ctx.filesDir}/temp_extract`;
      await DocxToPdfConverter.convert(sandboxDocx, outPath, extractDir);

      for (let i = 70; i <= 100; i += 3) {
        this.progress = i;
        await new Promise<void>((resolve) => setTimeout(() => resolve(), 40));
      }

      const outStat = fileIo.statSync(outPath);
      this.outputFilePath = outPath;
      this.outputFileSize = this.formatSize(outStat.size);

      // 清理临时文件
      try { fileIo.unlinkSync(sandboxDocx); } catch (e) { /* ignore */ }
      try { DocxToPdfConverter.removeDir(extractDir); } catch (e) { /* ignore */ }

      this.progress = 100;
      this.isConverting = false;
      this.showSuccess = true;
    } catch (err) {
      console.error('Conversion error: ' + (err as Error).message);
      this.isConverting = false;
      this.statusText = '转换失败: ' + (err as Error).message;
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
      const outName = `${this.fileName}.pdf`;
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
