import { router, promptAction } from '@kit.ArkUI';
import { picker } from '@kit.CoreFileKit';
import { fileIo } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import pasteboard from '@ohos.pasteboard';
import { DocxBuilder, ImageEntry, ImageLayout } from '../common/DocxBuilder';

@Entry
@Component
struct ImageToWordPage {
  @State images: string[] = [];
  @State imageUris: string[] = [];
  @State totalSize: string = '';
  @State isConverting: boolean = false;
  @State progress: number = 0;
  @State showSuccess: boolean = false;
  @State statusText: string = '';
  @State outputFilePath: string = '';
  @State outputFileSize: string = '';
  @State imageWidths: number[] = [];
  @State imageHeights: number[] = [];
  @State imageXPos: number[] = [];
  @State imageYPos: number[] = [];
  private scroller: Scroller = new Scroller();

  build() {
    Column() {
      this.PageHeader()
      Scroll(this.scroller) {
        Column({ space: 20 }) {
          this.FilePickerSection()
          this.ImageListSection()
          this.ImageSizeSection()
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

        Text('图片转 Word')
          .fontSize(20).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').margin({ left: 14 })
      }
      .width('100%').alignItems(VerticalAlign.Center)

      Text('将图片嵌入 Word 文档，每张图片一页')
        .fontSize(13).fontColor('#FFFFFFBB').margin({ top: 8 }).alignSelf(ItemAlign.Start)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 60, bottom: 20 })
    .linearGradient({ angle: 135, colors: [['#45B7D1', 0.0], ['#2980B9', 1.0]] })
    .borderRadius({ bottomLeft: 24, bottomRight: 24 })
  }

  @Builder
  FilePickerSection() {
    Column({ space: 12 }) {
      if (this.images.length === 0) {
        Column({ space: 10 }) {
          Text('🖼️').fontSize(48)
          Text('点击选择图片')
            .fontSize(15).fontColor('#6B7280')
          Text('支持 JPG、PNG、BMP，可选多张')
            .fontSize(12).fontColor('#9CA3AF')
        }
        .width('100%').height(180).justifyContent(FlexAlign.Center)
        .backgroundColor('#EFF6FF')
        .borderRadius(16)
        .border({ width: 2, color: '#45B7D144', style: BorderStyle.Dashed })
        .onClick(() => {
          this.pickImages();
        })
      } else {
        Column({ space: 10 }) {
          Row() {
            Text(`已选择 ${this.images.length} 张图片`)
              .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#374151')
              .layoutWeight(1)
            Text(`共 ${this.totalSize}`)
              .fontSize(12).fontColor('#9CA3AF')
            Text('＋').fontSize(20).fontColor('#45B7D1').fontWeight(FontWeight.Bold)
              .margin({ left: 12 })
              .onClick(() => { this.pickImages(); })
          }
          .width('100%')

          Text('✕ 清空')
            .fontSize(12).fontColor('#EF4444')
            .alignSelf(ItemAlign.End)
            .onClick(() => {
              this.images = [];
              this.imageUris = [];
              this.showSuccess = false;
            })
        }
        .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
        .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
      }
    }
  }

  @Builder
  ImageListSection() {
    if (this.images.length > 0) {
      Column({ space: 8 }) {
        Text('图片列表')
          .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#374151')
          .alignSelf(ItemAlign.Start)

        ForEach(this.images, (name: string, idx: number) => {
          Row({ space: 10 }) {
            Text(`${idx + 1}`)
              .fontSize(12).fontColor('#FFFFFF').fontWeight(FontWeight.Bold)
              .width(24).height(24).textAlign(TextAlign.Center)
              .backgroundColor('#45B7D1').borderRadius(12)

            Image(this.imageUris[idx])
              .width(44).height(44).objectFit(ImageFit.Cover).borderRadius(6)

            Column({ space: 2 }) {
              Text(name)
                .fontSize(13).fontColor('#374151').fontWeight(FontWeight.Medium)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(`第 ${idx + 1} 页`)
                .fontSize(11).fontColor('#9CA3AF')
            }
            .alignItems(HorizontalAlign.Start).layoutWeight(1)
          }
          .width('100%').padding(10).backgroundColor('#F9FAFB').borderRadius(10)
        })
      }
      .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
      .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
    }
  }

  @Builder
  ImageSizeSection() {
    if (this.images.length > 0) {
      Column({ space: 12 }) {
        Text('图片布局（每页单独设置）')
          .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#374151')
          .alignSelf(ItemAlign.Start)

        Text('全部铺满居中')
          .fontSize(11).fontColor('#FFFFFF')
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .borderRadius(6).backgroundColor('#45B7D1')
          .onClick(() => {
            const n = this.images.length;
            this.imageWidths = new Array<number>(n).fill(100);
            this.imageHeights = new Array<number>(n).fill(100);
            this.imageXPos = new Array<number>(n).fill(50);
            this.imageYPos = new Array<number>(n).fill(50);
          })
          .alignSelf(ItemAlign.End)

        ForEach(this.images, (name: string, idx: number) => {
          Column({ space: 6 }) {
            Row() {
              Text(`第 ${idx + 1} 页`)
                .fontSize(13).fontWeight(FontWeight.Medium).fontColor('#374151')
              Text(name)
                .fontSize(11).fontColor('#9CA3AF')
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1).margin({ left: 6 })
            }
            .width('100%')

            Row({ space: 12 }) {
              // 实时预览
              Stack() {
                Column()
                  .width(80).height(113)
                  .backgroundColor('#FFFFFF')
                  .border({ width: 1, color: '#D1D5DB' })
                  .borderRadius(3)

                Image(this.imageUris[idx])
                  .width(80 * this.imageWidths[idx] / 100)
                  .height(113 * this.imageHeights[idx] / 100)
                  .objectFit(ImageFit.Cover)
                  .borderRadius(2)
                  .border({ width: 1, color: '#45B7D1' })
                  .position({
                    x: 80 * (1 - this.imageWidths[idx] / 100) * this.imageXPos[idx] / 100,
                    y: 113 * (1 - this.imageHeights[idx] / 100) * this.imageYPos[idx] / 100
                  })
              }
              .width(80).height(113)

              // 滑块
              Column({ space: 4 }) {
                Row() {
                  Text('宽').fontSize(11).fontColor('#6B7280').width(18)
                  Slider({ value: this.imageWidths[idx], min: 10, max: 100, step: 5 })
                    .blockColor('#45B7D1').trackColor('#E5E7EB').selectedColor('#45B7D1')
                    .layoutWeight(1)
                    .onChange((value: number) => {
                      const arr = this.imageWidths.slice(); arr[idx] = value; this.imageWidths = arr;
                    })
                  Text(`${this.imageWidths[idx]}%`).fontSize(10).fontColor('#374151').width(32).textAlign(TextAlign.End)
                }.width('100%')

                Row() {
                  Text('高').fontSize(11).fontColor('#6B7280').width(18)
                  Slider({ value: this.imageHeights[idx], min: 10, max: 100, step: 5 })
                    .blockColor('#45B7D1').trackColor('#E5E7EB').selectedColor('#45B7D1')
                    .layoutWeight(1)
                    .onChange((value: number) => {
                      const arr = this.imageHeights.slice(); arr[idx] = value; this.imageHeights = arr;
                    })
                  Text(`${this.imageHeights[idx]}%`).fontSize(10).fontColor('#374151').width(32).textAlign(TextAlign.End)
                }.width('100%')

                Row() {
                  Text('X').fontSize(11).fontColor('#6B7280').width(18)
                  Slider({ value: this.imageXPos[idx], min: 0, max: 100, step: 5 })
                    .blockColor('#F59E0B').trackColor('#E5E7EB').selectedColor('#F59E0B')
                    .layoutWeight(1)
                    .onChange((value: number) => {
                      const arr = this.imageXPos.slice(); arr[idx] = value; this.imageXPos = arr;
                    })
                  Text(this.imageXPos[idx] < 30 ? '左' : this.imageXPos[idx] > 70 ? '右' : '中')
                    .fontSize(10).fontColor('#374151').width(32).textAlign(TextAlign.End)
                }.width('100%')

                Row() {
                  Text('Y').fontSize(11).fontColor('#6B7280').width(18)
                  Slider({ value: this.imageYPos[idx], min: 0, max: 100, step: 5 })
                    .blockColor('#8B5CF6').trackColor('#E5E7EB').selectedColor('#8B5CF6')
                    .layoutWeight(1)
                    .onChange((value: number) => {
                      const arr = this.imageYPos.slice(); arr[idx] = value; this.imageYPos = arr;
                    })
                  Text(this.imageYPos[idx] < 30 ? '上' : this.imageYPos[idx] > 70 ? '下' : '中')
                    .fontSize(10).fontColor('#374151').width(32).textAlign(TextAlign.End)
                }.width('100%')
              }
              .layoutWeight(1)
            }
            .width('100%')

            // 快捷预设
            Row({ space: 8 }) {
              Text('铺满居中').fontSize(11).fontColor('#45B7D1')
                .padding({ left: 8, right: 8, top: 4, bottom: 4 }).borderRadius(6).backgroundColor('#EFF6FF')
                .onClick(() => {
                  const w = this.imageWidths.slice(); const h = this.imageHeights.slice();
                  const x = this.imageXPos.slice(); const y = this.imageYPos.slice();
                  w[idx] = 100; h[idx] = 100; x[idx] = 50; y[idx] = 50;
                  this.imageWidths = w; this.imageHeights = h; this.imageXPos = x; this.imageYPos = y;
                })
              Text('左上角').fontSize(11).fontColor('#45B7D1')
                .padding({ left: 8, right: 8, top: 4, bottom: 4 }).borderRadius(6).backgroundColor('#EFF6FF')
                .onClick(() => {
                  const w = this.imageWidths.slice(); const h = this.imageHeights.slice();
                  const x = this.imageXPos.slice(); const y = this.imageYPos.slice();
                  w[idx] = 60; h[idx] = 60; x[idx] = 0; y[idx] = 0;
                  this.imageWidths = w; this.imageHeights = h; this.imageXPos = x; this.imageYPos = y;
                })
              Text('居中缩小').fontSize(11).fontColor('#45B7D1')
                .padding({ left: 8, right: 8, top: 4, bottom: 4 }).borderRadius(6).backgroundColor('#EFF6FF')
                .onClick(() => {
                  const w = this.imageWidths.slice(); const h = this.imageHeights.slice();
                  const x = this.imageXPos.slice(); const y = this.imageYPos.slice();
                  w[idx] = 70; h[idx] = 70; x[idx] = 50; y[idx] = 50;
                  this.imageWidths = w; this.imageHeights = h; this.imageXPos = x; this.imageYPos = y;
                })
              Text('右下角').fontSize(11).fontColor('#45B7D1')
                .padding({ left: 8, right: 8, top: 4, bottom: 4 }).borderRadius(6).backgroundColor('#EFF6FF')
                .onClick(() => {
                  const w = this.imageWidths.slice(); const h = this.imageHeights.slice();
                  const x = this.imageXPos.slice(); const y = this.imageYPos.slice();
                  w[idx] = 60; h[idx] = 60; x[idx] = 100; y[idx] = 100;
                  this.imageWidths = w; this.imageHeights = h; this.imageXPos = x; this.imageYPos = y;
                })
            }
            .width('100%')
          }
          .width('100%').padding(10).backgroundColor('#F9FAFB').borderRadius(10)
        })
      }
      .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(16)
      .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
    }
  }

  @Builder
  ActionButton() {
    Row() {
      Text(this.isConverting ? '生成中...' : '生成 Word')
        .fontSize(17).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
    }
    .width('100%').height(54).justifyContent(FlexAlign.Center).borderRadius(16)
    .linearGradient({ angle: 135, colors: [['#45B7D1', 0.0], ['#2980B9', 1.0]] })
    .shadow({ radius: 16, color: '#3345B7D1', offsetX: 0, offsetY: 8 })
    .opacity(this.images.length === 0 || this.isConverting ? 0.6 : 1)
    .onClick(() => {
      if (this.images.length > 0 && !this.isConverting) {
        this.startConversion();
      }
    })
  }

  @Builder
  ProgressSection() {
    Column({ space: 10 }) {
      Progress({ value: this.progress, total: 100, type: ProgressType.Linear })
        .width('100%').color('#45B7D1').backgroundColor('#DBEAFE')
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
        Text('生成完成！').fontSize(17).fontWeight(FontWeight.Bold).fontColor('#059669')
        Text(`已嵌入 ${this.images.length} 张图片，文件 ${this.outputFileSize}`)
          .fontSize(13).fontColor('#6B7280')
      }
      .alignItems(HorizontalAlign.Center)

      Column({ space: 8 }) {
        Text('输出文件路径')
          .fontSize(13).fontWeight(FontWeight.Medium).fontColor('#374151')
          .alignSelf(ItemAlign.Start)

        Row({ space: 8 }) {
          Text(this.outputFilePath)
            .fontSize(12).fontColor('#6B7280').fontFamily('monospace')
            .layoutWeight(1).maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text('📋').fontSize(18)
            .onClick(() => { this.copyToClipboard(this.outputFilePath); })
        }
        .width('100%').padding(12).backgroundColor('#F9FAFB').borderRadius(10)

        Row({ space: 10 }) {
          Row() {
            Text('💾 另存为')
              .fontSize(13).fontColor('#45B7D1').fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1).height(40).justifyContent(FlexAlign.Center)
          .backgroundColor('#EFF6FF').borderRadius(10)
          .onClick(() => { this.saveOutputFile(); })

          Row() {
            Text('📋 复制路径')
              .fontSize(13).fontColor('#45B7D1').fontWeight(FontWeight.Medium)
          }
          .layoutWeight(1).height(40).justifyContent(FlexAlign.Center)
          .backgroundColor('#EFF6FF').borderRadius(10)
          .onClick(() => { this.copyToClipboard(this.outputFilePath); })
        }
        .width('100%')
      }
      .width('100%').padding(16).backgroundColor('#FFFFFF').borderRadius(12)
    }
    .width('100%').padding(24).backgroundColor('#ECFDF5').borderRadius(16)
    .alignItems(HorizontalAlign.Center)
  }

  private async pickImages() {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const photoPicker = new picker.PhotoViewPicker(context);
      const result = await photoPicker.select({
        MIMEType: picker.PhotoViewMIMETypes.IMAGE_VIDEO_TYPE,
        maxSelectNumber: 20,
      });
      if (result.photoUris.length > 0) {
        let names: string[] = [];
        let uris: string[] = [];
        let totalBytes = 0;

        for (let i = 0; i < result.photoUris.length; i++) {
          const uri = result.photoUris[i];
          uris.push(uri);
          const parts = uri.split('/');
          names.push(decodeURIComponent(parts[parts.length - 1]));
          try {
            const stat = fileIo.statSync(uri);
            totalBytes += stat.size;
          } catch (e) {
            // ignore
          }
        }

        this.imageUris = uris;
        this.images = names;
        this.totalSize = this.formatSize(totalBytes);
        this.imageWidths = new Array<number>(uris.length).fill(100);
        this.imageHeights = new Array<number>(uris.length).fill(100);
        this.imageXPos = new Array<number>(uris.length).fill(50);
        this.imageYPos = new Array<number>(uris.length).fill(50);
      }
    } catch (err) {
      console.error('Photo picker error: ' + (err as Error).message);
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

  private buildLayouts(): ImageLayout[] {
    const layouts: ImageLayout[] = [];
    for (let i = 0; i < this.images.length; i++) {
      const layout: ImageLayout = {
        width: this.imageWidths[i],
        height: this.imageHeights[i],
        x: this.imageXPos[i],
        y: this.imageYPos[i]
      };
      layouts.push(layout);
    }
    return layouts;
  }

  private async startConversion() {
    this.isConverting = true;
    this.progress = 0;
    this.showSuccess = false;

    // 自动滑到进度条
    setTimeout(() => {
      this.scroller.scrollEdge(Edge.Bottom);
    }, 200);

    try {
      this.statusText = '正在读取图片...';
      for (let i = 0; i <= 20; i += 4) {
        this.progress = i;
        await new Promise<void>((resolve) => setTimeout(() => resolve(), 60));
      }

      // 准备图片数据
      const entries: ImageEntry[] = [];
      for (let i = 0; i < this.imageUris.length; i++) {
        const rawExt = this.images[i].split('.').pop() || 'jpg';
        const ext = rawExt.toLowerCase();
        const validExt = (ext === 'png' || ext === 'jpg' || ext === 'jpeg' || ext === 'bmp' || ext === 'gif')
          ? ext : 'jpg';
        const entry: ImageEntry = { path: this.imageUris[i], ext: validExt };
        entries.push(entry);
      }

      this.statusText = '正在获取图片尺寸...';
      this.progress = 30;
      await new Promise<void>((resolve) => setTimeout(() => resolve(), 100));

      this.statusText = '正在生成 Word 文档...';
      for (let i = 30; i <= 80; i += 5) {
        this.progress = i;
        await new Promise<void>((resolve) => setTimeout(() => resolve(), 60));
      }

      // 生成 .docx
      const ctx = getContext(this) as common.UIAbilityContext;
      const outputDir = `${ctx.filesDir}/output`;
      try { fileIo.mkdirSync(outputDir); } catch (e) { /* dir exists */ }
      const outName = 'images_to_word.docx';
      const outPath = `${outputDir}/${outName}`;

      DocxBuilder.build(entries, outPath, this.buildLayouts());

      this.statusText = '正在保存文件...';
      for (let i = 80; i <= 100; i += 4) {
        this.progress = i;
        await new Promise<void>((resolve) => setTimeout(() => resolve(), 50));
      }

      const outStat = fileIo.statSync(outPath);
      this.outputFilePath = outPath;
      this.outputFileSize = this.formatSize(outStat.size);

      this.isConverting = false;
      this.showSuccess = true;

      // 自动滑到保存区域
      setTimeout(() => {
        this.scroller.scrollEdge(Edge.Bottom);
      }, 300);

    } catch (err) {
      console.error('Docx generation error: ' + (err as Error).message);
      this.isConverting = false;
      this.statusText = '生成失败: ' + (err as Error).message;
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
      const result = await docPicker.save({
        newFileNames: ['images_to_word.docx'],
        fileSuffixChoices: ['Word文件|.docx'],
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
}
