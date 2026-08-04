import { router, promptAction } from '@kit.ArkUI';
import { picker } from '@kit.CoreFileKit';
import { fileIo } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { pdfService } from '@kit.PDFKit';
import pasteboard from '@ohos.pasteboard';

@Entry
@Component
struct ImageToPdfPage {
  @State images: string[] = [];
  @State imageUris: string[] = [];
  @State totalSize: string = '';
  @State isConverting: boolean = false;
  @State progress: number = 0;
  @State showSuccess: boolean = false;
  @State pageSize: number = 0;
  @State orientation: number = 0;
  @State statusText: string = '';
  @State outputFilePath: string = '';
  @State outputFileSize: string = '';
  @State imageWidths: number[] = [];
  @State imageHeights: number[] = [];
  @State imageXPos: number[] = [];  // 0=靠左, 50=居中, 100=靠右
  @State imageYPos: number[] = [];  // 0=靠上, 50=居中, 100=靠下
  private sizes: string[] = ['A4', 'A3', 'Letter', '自定义'];
  private orientations: string[] = ['纵向', '横向'];
  private pdfDocument: pdfService.PdfDocument = new pdfService.PdfDocument();
  // 页面尺寸（单位：点，1点 = 1/72英寸）
  private pageSizes: number[][] = [[595, 842], [842, 1191], [612, 792], [595, 842]];
  private scroller: Scroller = new Scroller();

  build() {
    Column() {
      this.PageHeader()
      Scroll(this.scroller) {
        Column({ space: 20 }) {
          this.FilePickerSection()
          this.PageSizeSection()
          this.OrientationSection()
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

        Text('图片转 PDF')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .margin({ left: 14 })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Text('将多张图片合并生成一个 PDF 文档')
        .fontSize(13)
        .fontColor('#FFFFFFBB')
        .margin({ top: 8 })
        .alignSelf(ItemAlign.Start)
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 60, bottom: 20 })
    .linearGradient({
      angle: 135,
      colors: [['#4ECDC4', 0.0], ['#2ECC71', 1.0]]
    })
    .borderRadius({ bottomLeft: 24, bottomRight: 24 })
  }

  @Builder
  FilePickerSection() {
    Column({ space: 10 }) {
      Text('选择图片')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor('#374151')
        .alignSelf(ItemAlign.Start)

      if (this.images.length === 0) {
        Column({ space: 10 }) {
          Text('🖼️')
            .fontSize(48)
          Text('点击选择图片文件')
            .fontSize(15)
            .fontColor('#6B7280')
          Text('支持 JPG、PNG、BMP 格式，可多选')
            .fontSize(12)
            .fontColor('#9CA3AF')
        }
        .width('100%')
        .height(180)
        .justifyContent(FlexAlign.Center)
        .backgroundColor('#F0FDF4')
        .borderRadius(16)
        .border({ width: 2, color: '#4ECDC444', style: BorderStyle.Dashed })
        .onClick(() => {
          this.pickImages();
        })
      } else {
        Column({ space: 10 }) {
          ForEach(this.images, (img: string, index: number) => {
            Row({ space: 12 }) {
              Image(this.imageUris[index])
                .width(56)
                .height(56)
                .objectFit(ImageFit.Cover)
                .borderRadius(8)
                .backgroundColor('#E5E7EB')

              Column({ space: 2 }) {
                Text(img)
                  .fontSize(14)
                  .fontColor('#1F2937')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(`图片 ${index + 1}`)
                  .fontSize(11)
                  .fontColor('#9CA3AF')
                Text(this.imageUris[index])
                  .fontSize(10)
                  .fontColor('#9CA3AF')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Text(`${index + 1}`)
                .fontSize(12)
                .fontColor('#FFFFFF')
                .width(24)
                .height(24)
                .textAlign(TextAlign.Center)
                .backgroundColor('#4ECDC4')
                .borderRadius(12)
            }
            .width('100%')
            .padding(12)
            .backgroundColor('#F9FAFB')
            .borderRadius(12)
          })

          Row() {
            Text('+ 添加更多图片')
              .fontSize(14)
              .fontColor('#4ECDC4')
              .fontWeight(FontWeight.Medium)
          }
          .width('100%')
          .height(44)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#F0FDF4')
          .borderRadius(12)
          .border({ width: 1, color: '#4ECDC444', style: BorderStyle.Dashed })
          .onClick(() => {
            this.pickImages();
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
  PageSizeSection() {
    Column({ space: 10 }) {
      Text('页面尺寸')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor('#374151')
        .alignSelf(ItemAlign.Start)

      Row({ space: 10 }) {
        ForEach(this.sizes, (s: string, index: number) => {
          Text(s)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.pageSize === index ? '#FFFFFF' : '#6B7280')
            .padding({ left: 20, right: 20, top: 10, bottom: 10 })
            .borderRadius(12)
            .backgroundColor(this.pageSize === index ? '#4ECDC4' : '#F3F4F6')
            .onClick(() => { this.pageSize = index; })
            .animation({ duration: 200 })
        })
      }
      .width('100%')
      .flexGrow(FlexWrap.Wrap)
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
    .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
  }

  @Builder
  OrientationSection() {
    Column({ space: 10 }) {
      Text('页面方向')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor('#374151')
        .alignSelf(ItemAlign.Start)
      Row({ space: 10 }) {
        ForEach(this.orientations, (o: string, index: number) => {
          Text(o)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.orientation === index ? '#FFFFFF' : '#6B7280')
            .padding({ left: 28, right: 28, top: 10, bottom: 10 })
            .borderRadius(12)
            .backgroundColor(this.orientation === index ? '#4ECDC4' : '#F3F4F6')
            .onClick(() => { this.orientation = index; })
            .animation({ duration: 200 })
        })
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
    .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
  }

  @Builder
  ImageSizeSection() {
    if (this.images.length > 0) {
      Column({ space: 12 }) {
        Text('图片布局（每页单独设置）')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor('#374151')
          .alignSelf(ItemAlign.Start)

        // 全部居中按钮
        Text('全部铺满居中')
          .fontSize(11)
          .fontColor('#FFFFFF')
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .borderRadius(6)
          .backgroundColor('#4ECDC4')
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
            // 页码标签
            Row() {
              Text(`第 ${idx + 1} 页`)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor('#374151')
              Text(name)
                .fontSize(11)
                .fontColor('#9CA3AF')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
                .margin({ left: 6 })
            }
            .width('100%')

            // 预览 + 滑块
            Row({ space: 12 }) {
              // ===== 实时预览 =====
              Stack() {
                // 页面背景
                Column()
                  .width(this.orientation === 0 ? 80 : 113)
                  .height(this.orientation === 0 ? 113 : 80)
                  .backgroundColor('#FFFFFF')
                  .border({ width: 1, color: '#D1D5DB' })
                  .borderRadius(3)

                // 图片区域
                Image(this.imageUris[idx])
                  .width(this.orientation === 0
                    ? 80 * this.imageWidths[idx] / 100
                    : 113 * this.imageWidths[idx] / 100)
                  .height(this.orientation === 0
                    ? 113 * this.imageHeights[idx] / 100
                    : 80 * this.imageHeights[idx] / 100)
                  .objectFit(ImageFit.Cover)
                  .borderRadius(2)
                  .border({ width: 1, color: '#4ECDC4' })
                  .position({
                    x: (this.orientation === 0
                      ? 80 * (1 - this.imageWidths[idx] / 100)
                      : 113 * (1 - this.imageWidths[idx] / 100)) * this.imageXPos[idx] / 100,
                    y: (this.orientation === 0
                      ? 113 * (1 - this.imageHeights[idx] / 100)
                      : 80 * (1 - this.imageHeights[idx] / 100)) * this.imageYPos[idx] / 100
                  })
              }
              .width(this.orientation === 0 ? 80 : 113)
              .height(this.orientation === 0 ? 113 : 80)

              // ===== 滑块区域 =====
              Column({ space: 4 }) {
                // 宽度
                Row() {
                  Text('宽')
                    .fontSize(11)
                    .fontColor('#6B7280')
                    .width(18)
                  Slider({
                    value: this.imageWidths[idx],
                    min: 10,
                    max: 100,
                    step: 5,
                  })
                    .blockColor('#4ECDC4')
                    .trackColor('#E5E7EB')
                    .selectedColor('#4ECDC4')
                    .layoutWeight(1)
                    .onChange((value: number) => {
                      const arr = this.imageWidths.slice();
                      arr[idx] = value;
                      this.imageWidths = arr;
                    })
                  Text(`${this.imageWidths[idx]}%`)
                    .fontSize(10)
                    .fontColor('#374151')
                    .width(32)
                    .textAlign(TextAlign.End)
                }
                .width('100%')

                // 高度
                Row() {
                  Text('高')
                    .fontSize(11)
                    .fontColor('#6B7280')
                    .width(18)
                  Slider({
                    value: this.imageHeights[idx],
                    min: 10,
                    max: 100,
                    step: 5,
                  })
                    .blockColor('#4ECDC4')
                    .trackColor('#E5E7EB')
                    .selectedColor('#4ECDC4')
                    .layoutWeight(1)
                    .onChange((value: number) => {
                      const arr = this.imageHeights.slice();
                      arr[idx] = value;
                      this.imageHeights = arr;
                    })
                  Text(`${this.imageHeights[idx]}%`)
                    .fontSize(10)
                    .fontColor('#374151')
                    .width(32)
                    .textAlign(TextAlign.End)
                }
                .width('100%')

                // X位置
                Row() {
                  Text('X')
                    .fontSize(11)
                    .fontColor('#6B7280')
                    .width(18)
                  Slider({
                    value: this.imageXPos[idx],
                    min: 0,
                    max: 100,
                    step: 5,
                  })
                    .blockColor('#F59E0B')
                    .trackColor('#E5E7EB')
                    .selectedColor('#F59E0B')
                    .layoutWeight(1)
                    .onChange((value: number) => {
                      const arr = this.imageXPos.slice();
                      arr[idx] = value;
                      this.imageXPos = arr;
                    })
                  Text(this.imageXPos[idx] < 30 ? '左'
                    : this.imageXPos[idx] > 70 ? '右' : '中')
                    .fontSize(10)
                    .fontColor('#374151')
                    .width(32)
                    .textAlign(TextAlign.End)
                }
                .width('100%')

                // Y位置
                Row() {
                  Text('Y')
                    .fontSize(11)
                    .fontColor('#6B7280')
                    .width(18)
                  Slider({
                    value: this.imageYPos[idx],
                    min: 0,
                    max: 100,
                    step: 5,
                  })
                    .blockColor('#8B5CF6')
                    .trackColor('#E5E7EB')
                    .selectedColor('#8B5CF6')
                    .layoutWeight(1)
                    .onChange((value: number) => {
                      const arr = this.imageYPos.slice();
                      arr[idx] = value;
                      this.imageYPos = arr;
                    })
                  Text(this.imageYPos[idx] < 30 ? '上'
                    : this.imageYPos[idx] > 70 ? '下' : '中')
                    .fontSize(10)
                    .fontColor('#374151')
                    .width(32)
                    .textAlign(TextAlign.End)
                }
                .width('100%')
              }
              .layoutWeight(1)
            }
            .width('100%')

            // 快捷预设
            Row({ space: 8 }) {
              Text('铺满居中')
                .fontSize(11)
                .fontColor('#4ECDC4')
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .borderRadius(6)
                .backgroundColor('#F0FDF4')
                .onClick(() => {
                  const w = this.imageWidths.slice();
                  const h = this.imageHeights.slice();
                  const x = this.imageXPos.slice();
                  const y = this.imageYPos.slice();
                  w[idx] = 100; h[idx] = 100; x[idx] = 50; y[idx] = 50;
                  this.imageWidths = w;
                  this.imageHeights = h;
                  this.imageXPos = x;
                  this.imageYPos = y;
                })
              Text('左上角')
                .fontSize(11)
                .fontColor('#4ECDC4')
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .borderRadius(6)
                .backgroundColor('#F0FDF4')
                .onClick(() => {
                  const w = this.imageWidths.slice();
                  const h = this.imageHeights.slice();
                  const x = this.imageXPos.slice();
                  const y = this.imageYPos.slice();
                  w[idx] = 60; h[idx] = 60; x[idx] = 0; y[idx] = 0;
                  this.imageWidths = w;
                  this.imageHeights = h;
                  this.imageXPos = x;
                  this.imageYPos = y;
                })
              Text('居中缩小')
                .fontSize(11)
                .fontColor('#4ECDC4')
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .borderRadius(6)
                .backgroundColor('#F0FDF4')
                .onClick(() => {
                  const w = this.imageWidths.slice();
                  const h = this.imageHeights.slice();
                  const x = this.imageXPos.slice();
                  const y = this.imageYPos.slice();
                  w[idx] = 70; h[idx] = 70; x[idx] = 50; y[idx] = 50;
                  this.imageWidths = w;
                  this.imageHeights = h;
                  this.imageXPos = x;
                  this.imageYPos = y;
                })
              Text('右下角')
                .fontSize(11)
                .fontColor('#4ECDC4')
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .borderRadius(6)
                .backgroundColor('#F0FDF4')
                .onClick(() => {
                  const w = this.imageWidths.slice();
                  const h = this.imageHeights.slice();
                  const x = this.imageXPos.slice();
                  const y = this.imageYPos.slice();
                  w[idx] = 60; h[idx] = 60; x[idx] = 100; y[idx] = 100;
                  this.imageWidths = w;
                  this.imageHeights = h;
                  this.imageXPos = x;
                  this.imageYPos = y;
                })
            }
            .width('100%')
          }
          .width('100%')
          .padding(10)
          .backgroundColor('#F9FAFB')
          .borderRadius(10)
        })
      }
      .width('100%')
      .padding(16)
      .backgroundColor('#FFFFFF')
      .borderRadius(16)
      .shadow({ radius: 8, color: '#0A000000', offsetX: 0, offsetY: 2 })
    }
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
      colors: [['#4ECDC4', 0.0], ['#2ECC71', 1.0]]
    })
    .shadow({ radius: 16, color: '#334ECDC4', offsetX: 0, offsetY: 8 })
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
      .width('100%')
      .color('#4ECDC4')
      .backgroundColor('#D1FAE5')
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
        Text('✅').fontSize(40)
        Text('转换完成！').fontSize(17).fontWeight(FontWeight.Bold).fontColor('#059669')
        Text(`已生成 PDF 文档（${this.images.length} 页），文件 ${this.outputFileSize}`).fontSize(13).fontColor('#6B7280')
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
              .fontColor('#4ECDC4')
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
              .fontColor('#4ECDC4')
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
              .fontColor('#4ECDC4')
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
    .width('100%')
    .padding(24)
    .backgroundColor('#ECFDF5')
    .borderRadius(16)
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
            // ignore stat errors
          }
        }

        this.imageUris = uris;
        this.images = names;
        this.totalSize = this.formatSize(totalBytes);
        // 初始化每张图的宽高百分比（默认100%）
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

  private async startConversion() {
    this.isConverting = true;
    this.progress = 0;
    this.showSuccess = false;
    // 开始转换时自动滑到进度条区域
    setTimeout(() => {
      this.scroller.scrollEdge(Edge.Bottom);
    }, 200);

    try {
      const ctx = getContext(this) as common.UIAbilityContext;

      // 释放上一次文档（避免状态累积）
      try { this.pdfDocument.releaseDocument(); } catch (e) { /* 首次可能未加载 */ }

      // 计算页面尺寸（根据选择和方向）
      const pageDims = this.pageSizes[this.pageSize];
      let pw = pageDims[0];
      let ph = pageDims[1];
      if (this.orientation === 1) {
        // 横向：交换宽高
        const tmp = pw;
        pw = ph;
        ph = tmp;
      }

      // 创建空白 PDF 文档
      this.statusText = '正在创建 PDF 文档...';
      this.progress = 5;
      const created = this.pdfDocument.createDocument(pw, ph);
      if (!created) {
        this.isConverting = false;
        this.statusText = '创建文档失败，请重试';
        return;
      }

      // 创建临时目录存放图片（PDF Kit 需要本地文件路径）
      const tempDir = `${ctx.filesDir}/temp_images`;
      try { fileIo.mkdirSync(tempDir, true); } catch (e) { /* 目录可能已存在 */ }

      // 逐页添加图片
      const totalPages = this.imageUris.length;
      for (let i = 0; i < totalPages; i++) {
        this.statusText = `正在处理图片 ${i + 1}/${totalPages}...`;
        this.progress = 5 + Math.floor(((i + 1) / totalPages) * 85);

        // 将图片复制到沙箱目录
        const ext = this.images[i].split('.').pop() || 'jpg';
        const sandboxImgPath = `${tempDir}/img_${i}.${ext}`;
        const srcFile = fileIo.openSync(this.imageUris[i], fileIo.OpenMode.READ_ONLY);
        const destFile = fileIo.openSync(sandboxImgPath, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
        const bufSize = 8192;
        const buf = new ArrayBuffer(bufSize);
        while (true) {
          const readLen = fileIo.readSync(srcFile.fd, buf);
          if (readLen <= 0) break;
          fileIo.writeSync(destFile.fd, buf, { length: readLen });
        }
        fileIo.closeSync(srcFile);
        fileIo.closeSync(destFile);

        // 第一张用初始页，其余插入新页
        let page: pdfService.PdfPage;
        if (i === 0) {
          page = this.pdfDocument.getPage(0);
        } else {
          page = this.pdfDocument.insertBlankPage(i, pw, ph);
        }
        page.addImageObject(
          sandboxImgPath,
          (pw - pw * this.imageWidths[i] / 100) * this.imageXPos[i] / 100,
          (ph - ph * this.imageHeights[i] / 100) * (100 - this.imageYPos[i]) / 100,
          pw * this.imageWidths[i] / 100,
          ph * this.imageHeights[i] / 100
        );
        console.info(`ImageToPdf: page[${i}] widths=${this.imageWidths[i]}% heights=${this.imageHeights[i]}% -> w=${pw * this.imageWidths[i] / 100} h=${ph * this.imageHeights[i] / 100}`);
      }

      // 保存 PDF 文件
      this.statusText = '正在保存 PDF 文件...';
      this.progress = 95;
      const outputDir = `${ctx.filesDir}/output`;
      try { fileIo.mkdirSync(outputDir); } catch (e) { /* 目录可能已存在 */ }
      const outPath = `${outputDir}/images_to_pdf.pdf`;
      const saved = this.pdfDocument.saveDocument(outPath);

      // 释放文档资源
      this.pdfDocument.releaseDocument();

      // 清理临时图片
      try {
        const tempFiles = fileIo.listFileSync(tempDir);
        for (const f of tempFiles) {
          fileIo.unlinkSync(`${tempDir}/${f}`);
        }
      } catch (e) { /* 忽略清理错误 */ }

      if (saved) {
        this.progress = 100;
        this.statusText = '转换完成！';
        const outStat = fileIo.statSync(outPath);
        this.outputFilePath = outPath;
        this.outputFileSize = this.formatSize(outStat.size);
        this.isConverting = false;
        this.showSuccess = true;
        // 转换完成后自动滑动到保存区域
        setTimeout(() => {
          this.scroller.scrollEdge(Edge.Bottom);
        }, 300);
      } else {
        this.isConverting = false;
        this.statusText = '保存失败，请重试';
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
      console.error('Copy error: ' + (err as Error).message);
    }
  }

  private async saveOutputFile(): Promise<void> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const docPicker = new picker.DocumentViewPicker(context);
      const result = await docPicker.save({
        newFileNames: ['images_to_pdf.pdf'],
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

}
