import { router, promptAction } from '@kit.ArkUI';
import { picker } from '@kit.CoreFileKit';
import { fileIo } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { pdfService } from '@kit.PDFKit';
import pasteboard from '@ohos.pasteboard';

@Entry
@Component
struct PdfToImagePage {
  @State fileName: string = '';
  @State fileUri: string = '';
  @State fileSize: string = '';
  @State isConverting: boolean = false;
  @State progress: number = 0;
  @State showSuccess: boolean = false;
  @State selectedFormat: number = 1;
  @State pageCount: number = 0;
  @State statusText: string = '';
  @State outputFilePath: string = '';
  @State outputFileSize: string = '';
  private formats: string[] = ['标准 PNG', '高清 BMP', '压缩 JPG'];
  private imageFormatMap: pdfService.ImageFormat[] = [pdfService.ImageFormat.PNG, pdfService.ImageFormat.BMP, pdfService.ImageFormat.JPEG];
  private formatExtMap: string[] = ['.png', '.bmp', '.jpg'];
  private pdfDocument: pdfService.PdfDocument = new pdfService.PdfDocument();

  build() {
    Column() {
      this.PageHeader()
      Scroll() {
        Column({ space: 20 }) {
          this.FilePickerSection()
          this.FormatSection()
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
          Text('←')
            .fontSize(22)
            .fontColor('#FFFFFF')
            .fontWeight(FontWeight.Bold)
        }
        .width(40)
        .height(40)
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#FFFFFF33')
        .borderRadius(12)
        .onClick(() => { router.back(); })

        Text('PDF 转图片')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .margin({ left: 14 })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Text('将 PDF 文档逐页转换为高质量图片')
        .fontSize(13)
        .fontColor('#FFFFFFBB')
        .margin({ top: 8 })
        .alignSelf(ItemAlign.Start)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 60, bottom: 20 })
    .linearGradient({
      angle: 135,
      colors: [['#FF6B6B', 0.0], ['#EE5A24', 1.0]]
    })
    .borderRadius({ bottomLeft: 24, bottomRight: 24 })
  }

  @Builder
  FilePickerSection() {
    Column({ space: 12 }) {
      if (this.fileName === '') {
        Column({ space: 10 }) {
          Text('📄')
            .fontSize(48)
          Text('点击选择 PDF 文件')
            .fontSize(15)
            .fontColor('#6B7280')
          Text('支持 .pdf 格式，最大 100MB')
            .fontSize(12)
            .fontColor('#9CA3AF')
        }
        .width('100%')
        .height(180)
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#FFF5F5')
        .borderRadius(16)
        .border({ width: 2, color: '#FF6B6B44', style: BorderStyle.Dashed })
        .onClick(() => {
          this.pickFile();
        })
      } else {
        Row({ space: 12 }) {
          Row() {
            Text('📄')
              .fontSize(24)
          }
          .width(48)
          .height(48)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#FF6B6B')
          .borderRadius(12)

          Column({ space: 4 }) {
            Text(this.fileName)
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1F2937')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(`PDF 文档 · ${this.fileSize}`)
              .fontSize(12)
              .fontColor('#9CA3AF')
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
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Text('✕')
            .fontSize(18)
            .fontColor('#9CA3AF')
            .onClick(() => {
              this.fileName = '';
              this.fileUri = '';
              this.showSuccess = false;
            })
        }
        .width('100%')
        .padding(16)
        .backgroundColor('#FFFFFF')
        .borderRadius(16)
        .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
      }
    }
  }

  @Builder
  FormatSection() {
    Column({ space: 10 }) {
      Text('图片画质')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor('#374151')
        .alignSelf(ItemAlign.Start)

      Row({ space: 10 }) {
        ForEach(this.formats, (fmt: string, index: number) => {
          Text(fmt)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.selectedFormat === index ? '#FFFFFF' : '#6B7280')
            .padding({ left: 16, right: 16, top: 10, bottom: 10 })
            .borderRadius(12)
            .backgroundColor(this.selectedFormat === index ? '#FF6B6B' : '#F3F4F6')
            .onClick(() => { this.selectedFormat = index; })
            .animation({ duration: 200 })
        })
      }
      .width('100%')

      Text('BMP 无损格式最清晰，文件较大；PNG 均衡；JPG 文件最小但有压缩')
        .fontSize(11)
        .fontColor('#9CA3AF')
        .alignSelf(ItemAlign.Start)
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
    .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
  }

  @Builder
  ActionButton() {
    Row() {
      Text(this.isConverting ? '转换中...' : '开始转换')
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor('#FFFFFF')
    }
    .width('100%')
    .height(54)
    .justifyContent(FlexAlign.Center)
    .borderRadius(16)
    .linearGradient({
      angle: 135,
      colors: [['#FF6B6B', 0.0], ['#EE5A24', 1.0]]
    })
    .shadow({ radius: 16, color: '#33FF6B6B', offsetX: 0, offsetY: 8 })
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
        .width('100%')
        .color('#FF6B6B')
        .backgroundColor('#FEE2E2')
      Text(this.statusText)
        .fontSize(13)
        .fontColor('#6B7280')
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
  }

  @Builder
  SuccessSection() {
    Column({ space: 12 }) {
      Column({ space: 8 }) {
        Text('✅')
          .fontSize(40)
        Text('转换完成！')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor('#059669')
        Text(`已生成 ${this.pageCount} 张 ${this.formats[this.selectedFormat]} 图片，共 ${this.outputFileSize}`)
          .fontSize(13)
          .fontColor('#6B7280')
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
              .fontColor('#FF6B6B')
              .fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .height(40)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#FFF5F5')
          .borderRadius(10)
          .onClick(() => {
            this.saveOutputFile();
          })

          Row() {
            Text('📂 打开文件')
              .fontSize(13)
              .fontColor('#FF6B6B')
              .fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .height(40)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#FFF5F5')
          .borderRadius(10)
          .onClick(() => {
            promptAction.showToast({ message: '文件已保存到应用目录，点击"另存为"可保存到文件管理器可访问的位置' });
          })

          Row() {
            Text('📋 复制路径')
              .fontSize(13)
              .fontColor('#FF6B6B')
              .fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1)
          .height(40)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#FFF5F5')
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
    .width('100%')
    .padding(24)
    .backgroundColor('#ECFDF5')
    .borderRadius(16)
    .alignItems(HorizontalAlign.Center)
  }

  private async pickFile() {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const docPicker = new picker.DocumentViewPicker(context);
      const result = await docPicker.select({
        fileSuffixFilters: ['.pdf'],
        maxSelectNumber: 1,
      });
      if (result.length > 0) {
        this.fileUri = result[0];
        // 从 URI 提取文件名
        const parts = this.fileUri.split('/');
        this.fileName = decodeURIComponent(parts[parts.length - 1]);
        // 获取文件大小
        const stat = fileIo.statSync(this.fileUri);
        this.fileSize = this.formatSize(stat.size);
      }
    } catch (err) {
      console.error('文件选择失败: ' + (err as Error).message);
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

      // 将选取的 PDF 文件复制到应用沙箱目录（PDF Kit 需要本地文件路径）
      this.statusText = '正在读取 PDF 文件...';
      this.progress = 10;
      const sandboxPath = `${ctx.filesDir}/temp_convert.pdf`;
      const srcFile = fileIo.openSync(this.fileUri, fileIo.OpenMode.READ_ONLY);
      const destFile = fileIo.openSync(sandboxPath, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
      const bufSize = 8192;
      const buf = new ArrayBuffer(bufSize);
      while (true) {
        const readLen = fileIo.readSync(srcFile.fd, buf);
        if (readLen <= 0) break;
        fileIo.writeSync(destFile.fd, buf, { length: readLen });
      }
      fileIo.closeSync(srcFile);
      fileIo.closeSync(destFile);

      // 验证沙箱文件完整性
      const sandboxStat = fileIo.statSync(sandboxPath);
      console.error(`沙箱文件大小: ${sandboxStat.size} 字节，源文件路径: ${this.fileUri}`);

      // 先释放上一次加载的文档，避免状态累积
      try { this.pdfDocument.releaseDocument(); } catch (e) { /* 首次可能未加载 */ }

      // 使用 PDF Kit 加载文档
      this.statusText = '正在加载 PDF 文档...';
      this.progress = 20;
      const loadResult = this.pdfDocument.loadDocument(sandboxPath);
      console.error(`loadDocument 返回值: ${loadResult}，PARSE_SUCCESS=${pdfService.ParseResult.PARSE_SUCCESS}`);
      if (loadResult !== pdfService.ParseResult.PARSE_SUCCESS) {
        this.isConverting = false;
        this.statusText = 'PDF 文档加载失败，请确认文件是否有效';
        return;
      }

      // 获取实际页数
      this.pageCount = this.pdfDocument.getPageCount();
      console.error(`PDF 共 ${this.pageCount} 页`);

      // 创建全新的输出目录（用时间戳避免旧文件干扰）
      const timestamp = Date.now();
      const outputDir = `${ctx.filesDir}/output/pdf_images_${timestamp}`;
      fileIo.mkdirSync(outputDir, true);
      console.error(`输出目录: ${outputDir}`);

      // 调用官方 API 将 PDF 每页转换为图片
      this.statusText = '正在转换图片...';
      this.progress = 30;
      const imageFormat = this.imageFormatMap[this.selectedFormat];
      console.error(`调用 convertToImage，格式: ${imageFormat}`);
      const success = this.pdfDocument.convertToImage(outputDir, imageFormat);
      console.error(`convertToImage 返回值: ${success}`);

      // 释放文档资源
      this.pdfDocument.releaseDocument();

      // 查看输出目录内容
      const allFiles = fileIo.listFileSync(outputDir);
      console.error(`输出目录文件列表: ${JSON.stringify(allFiles)}，共 ${allFiles.length} 个文件`);

      if (success) {
        this.progress = 100;
        this.statusText = '转换完成！';
        // 计算输出文件总大小
        let totalSize = 0;
        for (const f of allFiles) {
          const fStat = fileIo.statSync(`${outputDir}/${f}`);
          totalSize += fStat.size;
        }
        this.outputFilePath = outputDir;
        this.outputFileSize = this.formatSize(totalSize);
        this.isConverting = false;
        this.showSuccess = true;
      } else {
        this.isConverting = false;
        this.statusText = '转换失败，请重试';
      }
    } catch (err) {
      console.error('转换失败: ' + (err as Error).message);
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
      console.error('复制失败: ' + (err as Error).message);
    }
  }

  private async saveOutputFile(): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const docPicker = new picker.DocumentViewPicker(context);
      const ext = this.formatExtMap[this.selectedFormat];
      // 获取输出目录中所有图片文件
      const files = fileIo.listFileSync(this.outputFilePath);
      if (files.length === 0) {
        promptAction.showToast({ message: '没有可保存的图片文件' });
        return;
      }
      // 将所有图片文件名传给文件选择器，一次性保存全部
      const result = await docPicker.save({
        newFileNames: files,
        fileSuffixChoices: [`${this.formats[this.selectedFormat]}|${ext}`],
      } as picker.DocumentSaveOptions);
      // 逐个复制文件到用户选择的位置
      const bufSize = 8192;
      const buf = new ArrayBuffer(bufSize);
      let savedCount = 0;
      for (let i = 0; i < result.length; i++) {
        const srcPath = `${this.outputFilePath}/${files[i]}`;
        const srcFile = fileIo.openSync(srcPath, fileIo.OpenMode.READ_ONLY);
        const destFile = fileIo.openSync(result[i], fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
        while (true) {
          const readLen = fileIo.readSync(srcFile.fd, buf);
          if (readLen <= 0) break;
          fileIo.writeSync(destFile.fd, buf, { length: readLen });
        }
        fileIo.closeSync(srcFile);
        fileIo.closeSync(destFile);
        savedCount++;
      }
      promptAction.showToast({ message: `已保存 ${savedCount} 张图片` });
    } catch (err) {
      console.error('保存失败: ' + (err as Error).message);
      promptAction.showToast({ message: '保存失败: ' + (err as Error).message });
    }
  }

}
