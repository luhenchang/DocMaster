import { fileIo } from '@kit.CoreFileKit';
import { pdfService } from '@kit.PDFKit';
import zlib from '@ohos.zlib';
import { image } from '@kit.ImageKit';

/**
 * 文档元素类型
 */
interface DocElement {
  type: 'text' | 'image' | 'pagebreak';
  text?: string;
  imageRId?: string;
  displayCx?: number;  // EMU 单位的显示宽度
  displayCy?: number;  // EMU 单位的显示高度
  posX?: number;  // 相对于页面左上角的 X 偏移 (EMU)
  posY?: number;  // 相对于页面左上角的 Y 偏移 (EMU)
}

/**
 * 从 .docx 文件提取文字和图片并生成有效 PDF
 */
export class DocxToPdfConverter {

  /**
   * 异步转换 .docx → PDF
   */
  static async convert(docxPath: string, outputPath: string, extractDir: string): Promise<void> {
    // 1. 解压整个 .docx (ZIP) 到目录
    try { fileIo.mkdirSync(extractDir); } catch (e) { /* exists */ }
    await zlib.decompressFile(docxPath, extractDir);

    // 2. 读取 rels 获取 rId → 图片路径映射
    const relsMap = DocxToPdfConverter.parseRels(extractDir);

    // 3. 读取 document.xml 并按顺序提取内容元素
    const elements = DocxToPdfConverter.parseDocument(extractDir, relsMap);

    // 4. 生成 PDF
    DocxToPdfConverter.createPdf(elements, extractDir, outputPath);
  }

  /**
   * 递归删除目录
   */
  static removeDir(dirPath: string): void {
    try {
      const entries = fileIo.listFileSync(dirPath);
      for (let i = 0; i < entries.length; i++) {
        const fullPath = `${dirPath}/${entries[i]}`;
        try {
          const s = fileIo.statSync(fullPath);
          if (s.isDirectory()) {
            DocxToPdfConverter.removeDir(fullPath);
          } else {
            fileIo.unlinkSync(fullPath);
          }
        } catch (e) { /* ignore */ }
      }
      fileIo.rmdirSync(dirPath);
    } catch (e) { /* dir not exist */ }
  }

  /**
   * 解析 word/_rels/document.xml.rels，返回 rId → 图片绝对路径映射
   */
  private static parseRels(extractDir: string): Map<string, string> {
    const map = new Map<string, string>();
    const relsPath = `${extractDir}/word/_rels/document.xml.rels`;
    try {
      const data = DocxToPdfConverter.readFile(relsPath);
      const xml = DocxToPdfConverter.decodeUtf8(data);

      let pos = 0;
      while (true) {
        const idx = xml.indexOf('<Relationship', pos);
        if (idx < 0) break;
        const tagEnd = xml.indexOf('>', idx);
        if (tagEnd < 0) break;
        const tag = xml.substring(idx, tagEnd + 1);

        const idMatch = tag.match(/Id="(rId\d+)"/);
        const targetMatch = tag.match(/Target="([^"]+)"/);
        const typeMatch = tag.match(/Type="([^"]+)"/);

        if (idMatch !== null && targetMatch !== null && typeMatch !== null) {
          if (typeMatch[1].includes('/image')) {
            // Target 是相对 word/ 的路径，如 "media/image1.png"
            const absPath = `${extractDir}/word/${targetMatch[1]}`;
            map.set(idMatch[1], absPath);
          }
        }
        pos = tagEnd + 1;
      }
    } catch (e) { /* rels not found */ }
    return map;
  }

  /**
   * 解析 word/document.xml，按顺序提取文字段落和图片
   */
  private static parseDocument(extractDir: string, relsMap: Map<string, string>): DocElement[] {
    const xmlPath = `${extractDir}/word/document.xml`;
    try {
      const data = DocxToPdfConverter.readFile(xmlPath);
      const xml = DocxToPdfConverter.decodeUtf8(data);
      return DocxToPdfConverter.extractElements(xml, relsMap);
    } catch (e) {
      const el: DocElement = { type: 'text', text: '(无法读取文档内容)' };
      return [el];
    }
  }

  /**
   * 从 XML 中按顺序提取元素
   */
  private static extractElements(xml: string, relsMap: Map<string, string>): DocElement[] {
    const elements: DocElement[] = [];
    let i = 0;
    let currentParagraphText = '';
    let inParagraph = false;
    let inPPr = false;
    let pendingPageBreak = false; // sectPr 在 pPr 内时，延迟到 </w:p> 后分页
    let pCount = 0; // 段落计数器

    console.info(`Parse: XML length=${xml.length}, relsMap size=${relsMap.size}`);

    while (i < xml.length) {
      if (xml[i] !== '<') {
        i++;
        continue;
      }

      const tagEnd = xml.indexOf('>', i);
      if (tagEnd < 0) break;
      const tag = xml.substring(i, tagEnd + 1);

      // === mc:Choice 跳过（文本框/图形内容，避免重复） ===
      if (tag.startsWith('<mc:Choice')) {
        const choiceEnd = xml.indexOf('</mc:Choice>', i);
        if (choiceEnd > 0) {
          i = choiceEnd + '</mc:Choice>'.length;
        } else {
          i = tagEnd + 1;
        }
        continue;
      }

      // === mc:Fallback 标签直接跳过，内容正常解析 ===
      if (tag.startsWith('<mc:Fallback') || tag === '</mc:Fallback>') {
        i = tagEnd + 1;
        continue;
      }
      if (tag.startsWith('<mc:AlternateContent') || tag === '</mc:AlternateContent>') {
        i = tagEnd + 1;
        continue;
      }

      // 段落属性开始
      if (tag === '<w:pPr>' || tag.startsWith('<w:pPr ')) {
        inPPr = true;
        i = tagEnd + 1;
        continue;
      }

      // 段落属性结束
      if (tag === '</w:pPr>') {
        inPPr = false;
        i = tagEnd + 1;
        continue;
      }

      // 段落开始
      if (tag === '<w:p>' || tag.startsWith('<w:p ')) {
        // 先推送之前累积的文字（可能在 mc:Fallback 内 <w:p> 之前累积了文字）
        if (currentParagraphText.length > 0) {
          elements.push({ type: 'text', text: currentParagraphText });
          currentParagraphText = '';
        }
        pCount++;
        inParagraph = true;
        console.info(`Parse: <w:p> #${pCount} at pos=${i}`);
        i = tagEnd + 1;
        continue;
      }

      // 段落结束
      if (tag === '</w:p>') {
        console.info(`Parse: </w:p> #${pCount} text="${currentParagraphText}" inPara=${inParagraph}`);
        if (currentParagraphText.length > 0) {
          elements.push({ type: 'text', text: currentParagraphText });
          currentParagraphText = '';
        }
        inParagraph = false;
        inPPr = false;
        // sectPr 在 pPr 内时，分页在段落结束后产生
        if (pendingPageBreak) {
          elements.push({ type: 'pagebreak' });
          pendingPageBreak = false;
        }
        i = tagEnd + 1;
        continue;
      }

      // 分页标记
      if (tag.startsWith('<w:pageBreakBefore')) {
        console.info(`Parse: pageBreakBefore inPPr=${inPPr} inPara=${inParagraph}`);
        if (inParagraph && currentParagraphText.length > 0) {
          const textEl: DocElement = { type: 'text', text: currentParagraphText };
          elements.push(textEl);
          currentParagraphText = '';
        }
        const pbEl: DocElement = { type: 'pagebreak' };
        elements.push(pbEl);
        i = tagEnd + 1;
        continue;
      }

      if (tag.startsWith('<w:lastRenderedPageBreak')) {
        console.info(`Parse: lastRenderedPageBreak inPPr=${inPPr} inPara=${inParagraph}`);
        if (inParagraph && currentParagraphText.length > 0) {
          const textEl: DocElement = { type: 'text', text: currentParagraphText };
          elements.push(textEl);
          currentParagraphText = '';
        }
        const pbEl: DocElement = { type: 'pagebreak' };
        elements.push(pbEl);
        i = tagEnd + 1;
        continue;
      }

      // <w:sectPr> 分节符 = 分页
      if (tag.startsWith('<w:sectPr')) {
        console.info(`Parse: sectPr inPPr=${inPPr} inPara=${inParagraph}`);
        // 关键：跳过 sectPr 内部所有内容，直到 </w:sectPr>
        const sectEnd = xml.indexOf('</w:sectPr>', i);
        if (sectEnd > 0) {
          i = sectEnd + '</w:sectPr>'.length;
        } else {
          i = tagEnd + 1;
        }
        const isContinuous = tag.includes('type="continuous"');
        if (inPPr) {
          // sectPr 在 pPr 内：是段落属性，标记延迟分页
          // </w:p> 会推送文字，然后推送分页
          if (!isContinuous) {
            pendingPageBreak = true;
          }
        } else {
          // sectPr 在 pPr 外部：立即推送文字并分页
          if (currentParagraphText.length > 0) {
            elements.push({ type: 'text', text: currentParagraphText });
            currentParagraphText = '';
          }
          if (!isContinuous) {
            elements.push({ type: 'pagebreak' });
          }
          inParagraph = false;
        }
        continue;
      }

      // 文字标签（即使不在段落内也捕获，避免文字丢失）
      if (tag === '<w:t>' || tag.startsWith('<w:t ')) {
        const textStart = tagEnd + 1;
        const textEnd = xml.indexOf('</w:t>', textStart);
        if (textEnd > 0) {
          const captured = xml.substring(textStart, textEnd);
          currentParagraphText += captured;
          console.info(`Parse: <w:t> captured="${captured}" total="${currentParagraphText}"`);
          i = textEnd + 6;
          continue;
        }
      }

      // 图片引用
      if (tag.startsWith('<a:blip')) {
        const embedMatch = tag.match(/r:embed="(rId\d+)"/);
        if (embedMatch !== null) {
          const rId = embedMatch[1];
          console.info(`Parse: <a:blip> rId=${rId} hasInMap=${relsMap.has(rId)} inPara=${inParagraph}`);
          if (relsMap.has(rId)) {
            if (inParagraph && currentParagraphText.length > 0) {
              const textEl: DocElement = { type: 'text', text: currentParagraphText };
              elements.push(textEl);
              console.info(`Parse: -> saved TEXT before image: "${currentParagraphText}"`);
              currentParagraphText = '';
            }
            // 在当前 <wp:inline> 或 <wp:anchor> 容器内搜索 <wp:extent> 和位置信息
            let dispCx = 0;
            let dispCy = 0;
            let imgPosX = -1;
            let imgPosY = -1;
            // 找到包含当前 <a:blip> 的最近的 <wp:inline> 或 <wp:anchor> 容器
            const searchBackFull = xml.substring(Math.max(0, i - 3000), i);
            const lastInline = searchBackFull.lastIndexOf('<wp:inline');
            const lastAnchor = searchBackFull.lastIndexOf('<wp:anchor');
            const containerStart = Math.max(lastInline, lastAnchor);
            let isAnchor = lastAnchor > lastInline;
            if (containerStart >= 0) {
              // 只在容器内搜索 <wp:extent>
              const containerXml = searchBackFull.substring(containerStart);
              let extentMatch = containerXml.match(/<wp:extent[^>]*cx="(\d+)"[^>]*cy="(\d+)"/);
              if (extentMatch === null) {
                extentMatch = containerXml.match(/<wp:extent[^>]*cy="(\d+)"[^>]*cx="(\d+)"/);
                if (extentMatch !== null) {
                  dispCx = parseInt(extentMatch[2]);
                  dispCy = parseInt(extentMatch[1]);
                }
              } else {
                dispCx = parseInt(extentMatch[1]);
                dispCy = parseInt(extentMatch[2]);
              }
              // 解析 <wp:positionH> 和 <wp:positionV> 获取绝对位置
              if (isAnchor) {
                const posHMatch = containerXml.match(/<wp:positionH[^>]*>(?:.*?<wp:posOffset>(\d+)<\/wp:posOffset>)?/);
                const posVMatch = containerXml.match(/<wp:positionV[^>]*>(?:.*?<wp:posOffset>(\d+)<\/wp:posOffset>)?/);
                if (posHMatch !== null && posHMatch[1] !== undefined) {
                  imgPosX = parseInt(posHMatch[1]);
                }
                if (posVMatch !== null && posVMatch[1] !== undefined) {
                  imgPosY = parseInt(posVMatch[1]);
                }
              }
            }
            // 回退：在容器内搜索 <a:ext> (在 <pic:spPr> 中)
            if (dispCx === 0) {
              const searchFwd = xml.substring(i, Math.min(xml.length, i + 1000));
              let extMatch = searchFwd.match(/<a:ext[^>]*cx="(\d+)"[^>]*cy="(\d+)"/);
              if (extMatch === null) {
                extMatch = searchFwd.match(/<a:ext[^>]*cy="(\d+)"[^>]*cx="(\d+)"/);
                if (extMatch !== null) {
                  dispCx = parseInt(extMatch[2]);
                  dispCy = parseInt(extMatch[1]);
                }
              } else {
                dispCx = parseInt(extMatch[1]);
                dispCy = parseInt(extMatch[2]);
              }
            }
            console.info(`Parse: image display cx=${dispCx} cy=${dispCy} posX=${imgPosX} posY=${imgPosY}`);
            if (dispCx === 0) {
              const debugXml = xml.substring(Math.max(0, i - 300), Math.min(xml.length, i + 300));
              console.info(`Parse: XML near <a:blip>: ${debugXml.substring(0, 200)}`);
            }
            const imgEl: DocElement = { type: 'image', imageRId: rId, displayCx: dispCx, displayCy: dispCy, posX: imgPosX, posY: imgPosY };
            elements.push(imgEl);
          }
        }
        i = tagEnd + 1;
        continue;
      }

      // 显式分页标记
      if (tag.includes('w:type="page"') && !inPPr) {
        console.info(`Parse: br type=page inPara=${inParagraph}`);
        if (inParagraph && currentParagraphText.length > 0) {
          const textEl: DocElement = { type: 'text', text: currentParagraphText };
          elements.push(textEl);
          currentParagraphText = '';
        }
        const pbEl: DocElement = { type: 'pagebreak' };
        elements.push(pbEl);
        i = tagEnd + 1;
        continue;
      }

      i = tagEnd + 1;
    }

    // 最后一段
    if (currentParagraphText.length > 0) {
      const el: DocElement = { type: 'text', text: currentParagraphText };
      elements.push(el);
      console.info(`Parse: final leftover text="${currentParagraphText}"`);
    }

    if (elements.length === 0) {
      const el: DocElement = { type: 'text', text: '(文档内容为空)' };
      elements.push(el);
    }

    // 清理末尾多余的 pagebreak（避免生成空白尾页）
    while (elements.length > 0 && elements[elements.length - 1].type === 'pagebreak') {
      elements.pop();
    }

    return elements;
  }

  /**
   * 使用 PDF Kit 生成包含文字和图片的 PDF
   */
  private static createPdf(elements: DocElement[], extractDir: string, outputPath: string): void {
    const pdfDoc = new pdfService.PdfDocument();

    // A4 尺寸 (points)
    const pageW = 595;
    const pageH = 842;
    const marginL = 72;
    const marginT = 72;
    const marginB = 72;
    const fontSize = 12;
    const lineH = 18;
    const usableW = pageW - marginL * 2;
    const maxCharsPerLine = Math.floor(usableW / (fontSize * 0.55));
    const usableH = pageH - marginT - marginB;

    try { pdfDoc.releaseDocument(); } catch (e) { /* first time */ }
    pdfDoc.createDocument(pageW, pageH);

    // 文字样式
    const textStyle = new pdfService.TextStyle();
    textStyle.textSize = fontSize;
    textStyle.textColor = 0x000000;
    textStyle.isBold = false;
    textStyle.isItalic = false;

    // 尝试使用系统 CJK 字体
    const fontInfo = new pdfService.FontInfo();
    const cjkFontPaths = [
      '/system/fonts/HarmonyOS_Sans_SC.ttf',
      '/system/fonts/HarmonyOS_Sans.ttf',
      '/system/fonts/HarmonyOS_Sans_TC.ttf',
    ];
    let fontSet = false;
    // 先列出系统字体目录内容（调试用）
    try {
      const fontList = fileIo.listFileSync('/system/fonts/');
      console.info(`DocxToPdf: System fonts count=${fontList.length}`);
      // 打印前20个字体文件名
      for (let fn = 0; fn < Math.min(fontList.length, 20); fn++) {
        console.info(`DocxToPdf:   font[${fn}]=${fontList[fn]}`);
      }
    } catch (e) {
      console.info(`DocxToPdf: Cannot list /system/fonts/: ${(e as Error).message}`);
    }
    for (let fi = 0; fi < cjkFontPaths.length; fi++) {
      try {
        const stat = fileIo.statSync(cjkFontPaths[fi]);
        fontInfo.fontPath = cjkFontPaths[fi];
        fontSet = true;
        console.info(`DocxToPdf: Using font: ${cjkFontPaths[fi]} size=${stat.size}`);
        break;
      } catch (e) {
        console.info(`DocxToPdf: Font not found: ${cjkFontPaths[fi]}`);
      }
    }
    if (!fontSet) {
      fontInfo.fontName = 'sans-serif';
      console.info('DocxToPdf: No CJK font found, using sans-serif');
    }
    textStyle.fontInfo = fontInfo;

    // 当前页面状态
    let currentPage: pdfService.PdfPage = pdfDoc.getPage(0);
    let pageIndex = 0;
    let cursorY = usableH;

    // 调试日志：输出提取到的元素
    console.info(`DocxToPdf: ${elements.length} elements extracted`);
    for (let idx = 0; idx < elements.length; idx++) {
      const dbg = elements[idx];
      if (dbg.type === 'text') {
        console.info(`  [${idx}] TEXT: "${dbg.text!.substring(0, 50)}"`);
      } else if (dbg.type === 'image') {
        console.info(`  [${idx}] IMAGE: rId=${dbg.imageRId}`);
      } else {
        console.info(`  [${idx}] PAGEBREAK`);
      }
    }

    for (let e = 0; e < elements.length; e++) {
      const el = elements[e];

      if (el.type === 'text') {
        const lines = DocxToPdfConverter.wrapText(el.text!, maxCharsPerLine);
        console.info(`Rendering text element: ${lines.length} lines, cursorY=${cursorY}`);
        for (let li = 0; li < lines.length; li++) {
          // 检查是否需要新页
          if (cursorY < lineH) {
            pageIndex++;
            currentPage = pdfDoc.insertBlankPage(pageIndex, pageW, pageH);
            cursorY = usableH;
          }
          const line = lines[li];
          if (line.length > 0) {
            const y = marginB + cursorY - lineH;
            console.info(`  addText: "${line.substring(0, 30)}" at (${marginL}, ${y}), page=${pageIndex}`);
            try {
              currentPage.addTextObject(line, marginL, y, textStyle);
              console.info(`  addText: SUCCESS`);
            } catch (err) {
              console.error(`  addText: FAILED - ${(err as Error).message}`);
            }
          }
          cursorY -= lineH;
        }
      } else if (el.type === 'image') {
        const imgPath = el.imageRId !== undefined ? DocxToPdfConverter.getImagePath(extractDir, el.imageRId, elements) : '';
        if (imgPath.length === 0) continue;

        // 优先使用 Word 文档中指定的显示尺寸（EMU 转 points：1pt = 12700 EMU）
        let drawW = 0;
        let drawH = 0;
        const cxEmu = el.displayCx !== undefined ? el.displayCx : 0;
        const cyEmu = el.displayCy !== undefined ? el.displayCy : 0;

        if (cxEmu > 0 && cyEmu > 0) {
          // 使用 Word 中的显示尺寸
          drawW = cxEmu / 12700;
          drawH = cyEmu / 12700;
          console.info(`Image render: using Word display size ${drawW.toFixed(1)}x${drawH.toFixed(1)} pt`);
        } else {
          // 回退：使用图片原始像素尺寸
          try {
            const src = image.createImageSource(imgPath);
            const info = src.getImageInfoSync();
            drawW = info.size.width;
            drawH = info.size.height;
            src.release();
          } catch (err) {
            continue;
          }
          console.info(`Image render: using natural size ${drawW}x${drawH} px`);
        }

        if (drawW === 0 || drawH === 0) continue;

        // 缩放到可用区域内
        const maxImgW = usableW;
        const maxImgH = usableH * 0.8;
        if (drawW > maxImgW) {
          const ratio = maxImgW / drawW;
          drawW = maxImgW;
          drawH = drawH * ratio;
        }
        if (drawH > maxImgH) {
          const ratio = maxImgH / drawH;
          drawH = maxImgH;
          drawW = drawW * ratio;
        }

        // 检查当前页是否放得下
        if (cursorY < drawH + lineH) {
          pageIndex++;
          currentPage = pdfDoc.insertBlankPage(pageIndex, pageW, pageH);
          cursorY = usableH;
        }

        // 根据 Word 中的绝对位置放置
        const emuPerPt = 12700;
        const rawPosX = el.posX !== undefined ? el.posX : -1;
        const rawPosY = el.posY !== undefined ? el.posY : -1;
        let x: number;
        let y: number;
        if (rawPosX >= 0 && rawPosY >= 0) {
          // relativeFrom="page" 表示相对于页面左上角，不加 margin
          x = rawPosX / emuPerPt;
          y = pageH - rawPosY / emuPerPt - drawH;
          // 边界检查，确保图片在页面内
          if (x < 0) x = 0;
          if (x + drawW > pageW) x = pageW - drawW;
          if (y < 0) y = 0;
          if (y + drawH > pageH) y = pageH - drawH;
          console.info(`Image render: absolute pos posX=${rawPosX} posY=${rawPosY} -> (${x.toFixed(1)}, ${y.toFixed(1)})`);
        } else {
          // 回退：左对齐 + 流式布局
          x = marginL;
          y = marginB + cursorY - drawH;
          console.info(`Image render: flow layout at (${x.toFixed(1)}, ${y.toFixed(1)})`);
        }
        console.info(`Image render: final ${drawW.toFixed(1)}x${drawH.toFixed(1)} at (${x.toFixed(1)}, ${y.toFixed(1)}) page=${pageIndex}`);
        currentPage.addImageObject(imgPath, x, y, drawW, drawH);
        if (rawPosX < 0) {
          cursorY -= drawH + lineH;
        } else {
          // 绝对定位的图片更新 cursorY 到图片底部
          cursorY = y - marginB - lineH;
          if (cursorY < 0) cursorY = 0;
        }
      } else if (el.type === 'pagebreak') {
        pageIndex++;
        currentPage = pdfDoc.insertBlankPage(pageIndex, pageW, pageH);
        cursorY = usableH;
      }
    }

    pdfDoc.saveDocument(outputPath);
    pdfDoc.releaseDocument();
  }

  /**
   * 从 elements 中查找 imageRId 对应的路径（通过 relsMap 间接获取）
   * 这里直接读取 rels 映射后的文件
   */
  private static getImagePath(extractDir: string, rId: string, _elements: DocElement[]): string {
    // 重新解析 rels（简化处理）
    const rels = DocxToPdfConverter.parseRels(extractDir);
    return rels.has(rId) ? rels.get(rId)! : '';
  }

  private static readFile(path: string): Uint8Array {
    const file = fileIo.openSync(path, fileIo.OpenMode.READ_ONLY);
    const stat = fileIo.statSync(path);
    const data = new ArrayBuffer(stat.size);
    fileIo.readSync(file.fd, data);
    fileIo.closeSync(file);
    return new Uint8Array(data);
  }

  private static wrapText(text: string, maxChars: number): string[] {
    const rawLines = text.split('\n');
    const result: string[] = [];
    for (let i = 0; i < rawLines.length; i++) {
      const line = rawLines[i];
      if (line.length <= maxChars) {
        result.push(line);
      } else {
        let remaining = line;
        while (remaining.length > maxChars) {
          result.push(remaining.substring(0, maxChars));
          remaining = remaining.substring(maxChars);
        }
        if (remaining.length > 0) {
          result.push(remaining);
        }
      }
    }
    return result;
  }

  /**
   * UTF-8 解码（支持中文）
   */
  private static decodeUtf8(bytes: Uint8Array): string {
    const codePoints: number[] = [];
    let i = 0;
    while (i < bytes.length) {
      const b = bytes[i];
      if (b < 0x80) {
        codePoints.push(b);
        i++;
      } else if ((b & 0xE0) === 0xC0 && i + 1 < bytes.length) {
        codePoints.push(((b & 0x1F) << 6) | (bytes[i + 1] & 0x3F));
        i += 2;
      } else if ((b & 0xF0) === 0xE0 && i + 2 < bytes.length) {
        codePoints.push(((b & 0x0F) << 12) | ((bytes[i + 1] & 0x3F) << 6) | (bytes[i + 2] & 0x3F));
        i += 3;
      } else if ((b & 0xF8) === 0xF0 && i + 3 < bytes.length) {
        const cp = ((b & 0x07) << 18) | ((bytes[i + 1] & 0x3F) << 12)
          | ((bytes[i + 2] & 0x3F) << 6) | (bytes[i + 3] & 0x3F);
        const offset = cp - 0x10000;
        codePoints.push(0xD800 + (offset >> 10));
        codePoints.push(0xDC00 + (offset & 0x3FF));
        i += 4;
      } else {
        i++;
      }
    }
    let result = '';
    const batchSize = 8192;
    for (let j = 0; j < codePoints.length; j += batchSize) {
      const end = Math.min(j + batchSize, codePoints.length);
      let batch = '';
      for (let k = j; k < end; k++) {
        batch += String.fromCharCode(codePoints[k]);
      }
      result += batch;
    }
    return result;
  }
}
