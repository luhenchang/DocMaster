import { router } from '@kit.ArkUI';

interface FeatureItem {
  icon: string;
  title: string;
  subtitle: string;
  colors: string[];
  route: string;
}

@Entry
@Component
struct Index {
  @State features: FeatureItem[] = [
    { icon: '📄', title: 'PDF 转图片', subtitle: '高清转换，逐页导出', colors: ['#FF6B6B', '#EE5A24'], route: 'pages/PdfToImagePage' },
    { icon: '🖼️', title: '图片转 PDF', subtitle: '多图合并，一键生成', colors: ['#4ECDC4', '#2ECC71'], route: 'pages/ImageToPdfPage' },
    { icon: '📝', title: '图片转 Word', subtitle: '图片嵌入 Word 文档', colors: ['#45B7D1', '#2980B9'], route: 'pages/ImageToWordPage' },
    { icon: '📋', title: 'Word 转 PDF', subtitle: '完美保留文档排版', colors: ['#F7DC6F', '#F39C12'], route: 'pages/WordToPdfPage' },
    { icon: '📑', title: 'PDF 转 Word', subtitle: '精准还原文档内容', colors: ['#82E0AA', '#27AE60'], route: 'pages/PdfToWordPage' },
    { icon: '✍️', title: 'PDF 电子签名', subtitle: '安全便捷的电子签章', colors: ['#BB8FCE', '#8E44AD'], route: 'pages/PdfSignaturePage' },
  ];

  build() {
    Stack({ alignContent: Alignment.Top }) {
      // Background gradient
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 180,
          colors: [['#667eea', 0.0], ['#764ba2', 0.4], ['#f0f4f8', 0.4]]
        })

      Scroll() {
        Column() {
          // Header
          this.HeaderSection()
          // Feature Grid
          this.FeatureGrid()
          // Footer
          this.FooterSection()
        }
        .width('100%')
      }
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  HeaderSection() {
    Column() {
      Row() {
        Text('欢迎使用')
          .fontSize(15)
          .fontColor('#FFFFFFCC')
          .margin({ top: 8 })
      }
      .width('100%')
      .padding({ left: 24 })

      Row() {
        Text('DocMaster')
          .fontSize(36)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .letterSpacing(1.5)
      }
      .width('100%')
      .padding({ left: 24, top: 4 })

      Row() {
        Text('智能文档转换工具')
          .fontSize(14)
          .fontColor('#FFFFFFBB')
      }
      .width('100%')
      .padding({ left: 24, top: 6 })

      // Decorative dots
      Row({ space: 6 }) {
        ForEach([1, 2, 3], (item: number) => {
          Circle()
            .width(item === 2 ? 8 : 6)
            .height(item === 2 ? 8 : 6)
            .fill('#FFFFFF88')
        })
      }
      .width('100%')
      .padding({ left: 24, top: 16 })
    }
    .width('100%')
    .padding({ top: 60, bottom: 24 })
  }

  @Builder
  FeatureGrid() {
    Column({ space: 16 }) {
      // Row 1
      Row({ space: 14 }) {
        this.FeatureCard(this.features[0])
        this.FeatureCard(this.features[1])
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)

      // Row 2
      Row({ space: 14 }) {
        this.FeatureCard(this.features[2])
        this.FeatureCard(this.features[3])
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)

      // Row 3
      Row({ space: 14 }) {
        this.FeatureCard(this.features[4])
        this.FeatureCard(this.features[5])
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 8 })
  }

  @Builder
  FeatureCard(feature: FeatureItem) {
    Column() {
      // Icon with gradient background
      Stack() {
        Row()
          .width(52)
          .height(52)
          .borderRadius(14)
          .linearGradient({
            angle: 135,
            colors: [[feature.colors[0], 0.0], [feature.colors[1], 1.0]]
          })
        Text(feature.icon)
          .fontSize(26)
      }
      .alignContent(Alignment.Center)

      Column({ space: 4 }) {
        Text(feature.title)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1a1a2e')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Text(feature.subtitle)
          .fontSize(11)
          .fontColor('#9ca3af')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding({ top: 12 })

      // Arrow indicator
      Row() {
        Blank()
        Text('→')
          .fontSize(18)
          .fontColor(feature.colors[0])
          .fontWeight(FontWeight.Bold)
      }
      .width('100%')
      .padding({ top: 8 })
    }
    .width('45%')
    .padding({ left: 16, right: 14, top: 18, bottom: 16 })
    .backgroundColor('#FFFFFF')
    .borderRadius(18)
    .shadow({
      radius: 16,
      color: '#0D000000',
      offsetX: 0,
      offsetY: 6
    })
    .onClick(() => {
      router.pushUrl({ url: feature.route });
    })
  }

  @Builder
  FooterSection() {
    Column({ space: 6 }) {
      Row()
        .width(40)
        .height(4)
        .borderRadius(2)
        .backgroundColor('#D1D5DB')
        .margin({ top: 20, bottom: 12 })

      Text('DocMaster v1.0.0')
        .fontSize(12)
        .fontColor('#9ca3af')

      Text('让文档处理更简单')
        .fontSize(11)
        .fontColor('#c0c4cc')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
    .padding({ bottom: 32 })
  }
}
