import { fileIo } from '@kit.CoreFileKit';
import { pdfService } from '@kit.PDFKit';
import { image } from '@kit.ImageKit';

/**
 * PDF 中的元素
 */
interface PdfElement {
  type: 'text' | 'image' | 'pagebreak';
  text?: string;
  textSize?: number;
  imageIndex?: number;
  pdfX?: number;  // PDF 坐标 X (points)
  pdfY?: number;  // PDF 坐标 Y (points, 从底部)
  pdfW?: number;  // 宽度 (points)
  pdfH?: number;  // 高度 (points)
  pageIdx?: number; // 所在页码索引
  lineX?: number;  // 行首 X 坐标
  lineY?: number;  // 行 Y 坐标 (PDF, 从底部)
}

/**
 * ZIP 条目
 */
interface ZipEntry {
  name: string;
  data: ArrayBuffer;
  crc: number;
  time: number;
}

/**
 * PDF 转 DOCX 转换器
 * 使用 PDF Kit 提取文字和图片，生成有效的 .docx 文件
 */
export class PdfToDocxConverter {
  private static crcTab: Uint32Array | null = null;

  /**
   * 异步转换 PDF → DOCX
   */
  static async convert(pdfPath: string, outputPath: string, keepImages: boolean): Promise<number> {
    const pdfDoc = new pdfService.PdfDocument();
    pdfDoc.loadDocument(pdfPath);
    const pageCount = pdfDoc.getPageCount();
    console.info(`PdfToDocx: PDF has ${pageCount} pages`);

    const elements: PdfElement[] = [];
    const imageDataList: ArrayBuffer[] = [];
    const imageExtList: string[] = [];
    let imgCounter = 0;
    const pageHeights: number[] = [];
    const pageWidths: number[] = [];

    for (let p = 0; p < pageCount; p++) {
      const page = pdfDoc.getPage(p);
      const pageW = page.getWidth();
      const pageH = page.getHeight();
      pageHeights.push(pageH);
      pageWidths.push(pageW);
      console.info(`PdfToDocx: Page ${p + 1} size=${pageW.toFixed(1)}x${pageH.toFixed(1)}`);

      // 提取所有图形对象
      try {
        const objects = page.getGraphicsObjects();
        console.info(`PdfToDocx: Page ${p + 1} has ${objects.length} objects`);

        // 按 Y 坐标从大到小排序（PDF 坐标 Y 从底部开始，大的在上面）
        const sorted = objects.slice().sort((a: pdfService.GraphicsObject, b: pdfService.GraphicsObject): number => {
          if (b.y !== a.y) return b.y - a.y;
          return a.x - b.x;
        });

        let lastY = -1;
        let lineTexts: string[] = [];
        let lineX = 0;
        let lineY = 0;

        for (let oi = 0; oi < sorted.length; oi++) {
          const obj = sorted[oi];

          if (obj.type === pdfService.GraphicsObjectType.OBJECT_TEXT) {
            const textObj = obj as pdfService.TextObject;
            if (textObj.text !== undefined && textObj.text.length > 0) {
              // 检查是否在同一行（Y 差距小于 5pt）
              if (lastY >= 0 && Math.abs(obj.y - lastY) < 5) {
                // 同一行，追加文字
                lineTexts.push(textObj.text);
              } else {
                // 新行：先保存上一行
                if (lineTexts.length > 0) {
                  const el: PdfElement = { type: 'text', text: lineTexts.join(''), lineX: lineX, lineY: lineY, pageIdx: p };
                  elements.push(el);
                }
                lineTexts = [textObj.text];
                lineX = obj.x;
                lineY = obj.y;
              }
              lastY = obj.y;
            }
          } else if (obj.type === pdfService.GraphicsObjectType.OBJECT_IMAGE && keepImages) {
            // 先保存当前行文字
            if (lineTexts.length > 0) {
              const el: PdfElement = { type: 'text', text: lineTexts.join(''), lineX: lineX, lineY: lineY, pageIdx: p };
              elements.push(el);
              lineTexts = [];
              lastY = -1;
            }
            try {
              const imgObj = obj as pdfService.ImageObject;
              if (imgObj.pixelMap !== undefined) {
                const packer = image.createImagePacker();
                const packOpts: image.PackingOption = { format: 'image/png', quality: 90 };
                const imgBuf = await packer.packToData(imgObj.pixelMap, packOpts);
                imageDataList.push(imgBuf);
                imageExtList.push('png');
                const el: PdfElement = {
                  type: 'image',
                  imageIndex: imgCounter,
                  pdfX: imgObj.x,
                  pdfY: imgObj.y,
                  pdfW: imgObj.width,
                  pdfH: imgObj.height,
                  pageIdx: p
                };
                elements.push(el);
                imgCounter++;
                packer.release();
                const wordY = pageH - imgObj.y - imgObj.height;
                console.info(`PdfToDocx: Image ${imgCounter} w=${imgObj.width.toFixed(1)} h=${imgObj.height.toFixed(1)} pdfX=${imgObj.x.toFixed(1)} pdfY=${imgObj.y.toFixed(1)} wordY=${wordY.toFixed(1)}`);
              }
            } catch (imgErr) {
              console.error(`PdfToDocx: Image extract failed: ${(imgErr as Error).message}`);
            }
          }
        }

        // 保存最后一行文字
        if (lineTexts.length > 0) {
          const el: PdfElement = { type: 'text', text: lineTexts.join(''), lineX: lineX, lineY: lineY, pageIdx: p };
          elements.push(el);
        }
      } catch (objErr) {
        // getGraphicsObjects 失败，尝试 getTextContent
        try {
          const text = page.getTextContent();
          if (text.length > 0) {
            const el: PdfElement = { type: 'text', text: text };
            elements.push(el);
          }
        } catch (textErr) {
          console.error(`PdfToDocx: Page ${p + 1} text extraction failed: ${(textErr as Error).message}`);
        }
      }

      // 页间分页符（除最后一页外）
      if (p < pageCount - 1) {
        const el: PdfElement = { type: 'pagebreak' };
        elements.push(el);
      }
    }

    pdfDoc.releaseDocument();

    console.info(`PdfToDocx: Extracted ${elements.length} elements, ${imgCounter} images`);

    if (elements.length === 0) {
      const el: PdfElement = { type: 'text', text: '(PDF 内容为空)' };
      elements.push(el);
    }

    // 生成 DOCX 文件
    PdfToDocxConverter.buildDocx(elements, imageDataList, imageExtList, pageWidths, pageHeights, outputPath);
    return pageCount;
  }

  // ===== CRC32 工具 =====

  private static initCrc(): void {
    if (PdfToDocxConverter.crcTab !== null) return;
    const tab = new Uint32Array(256);
    for (let n = 0; n < 256; n++) {
      let c = n;
      for (let k = 0; k < 8; k++) {
        c = (c & 1) ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
      }
      tab[n] = c;
    }
    PdfToDocxConverter.crcTab = tab;
  }

  private static crc32(data: ArrayBuffer): number {
    PdfToDocxConverter.initCrc();
    const bytes = new Uint8Array(data);
    let crc = 0xFFFFFFFF;
    for (let i = 0; i < bytes.length; i++) {
      crc = PdfToDocxConverter.crcTab![(crc ^ bytes[i]) & 0xFF] ^ (crc >>> 8);
    }
    return (crc ^ 0xFFFFFFFF) >>> 0;
  }

  private static strToBuf(str: string): ArrayBuffer {
    const bytes: number[] = [];
    for (let i = 0; i < str.length; i++) {
      const code = str.charCodeAt(i);
      if (code < 0x80) {
        bytes.push(code);
      } else if (code < 0x800) {
        bytes.push(0xC0 | (code >> 6));
        bytes.push(0x80 | (code & 0x3F));
      } else if (code < 0xD800 || code >= 0xE000) {
        bytes.push(0xE0 | (code >> 12));
        bytes.push(0x80 | ((code >> 6) & 0x3F));
        bytes.push(0x80 | (code & 0x3F));
      } else {
        // Surrogate pair
        if (i + 1 < str.length) {
          const hi = code;
          const lo = str.charCodeAt(i + 1);
          const cp = ((hi - 0xD800) << 10) + (lo - 0xDC00) + 0x10000;
          bytes.push(0xF0 | (cp >> 18));
          bytes.push(0x80 | ((cp >> 12) & 0x3F));
          bytes.push(0x80 | ((cp >> 6) & 0x3F));
          bytes.push(0x80 | (cp & 0x3F));
          i++;
        }
      }
    }
    const buf = new ArrayBuffer(bytes.length);
    const view = new Uint8Array(buf);
    for (let j = 0; j < bytes.length; j++) {
      view[j] = bytes[j];
    }
    return buf;
  }

  private static dosTime(ts: number): number {
    const d = new Date(ts);
    return (d.getHours() << 11) | (d.getMinutes() << 5) | Math.floor(d.getSeconds() / 2);
  }

  private static dosDate(ts: number): number {
    const d = new Date(ts);
    return ((d.getFullYear() - 1980) << 9) | ((d.getMonth() + 1) << 5) | d.getDate();
  }

  // ===== DOCX 构建 =====

  private static buildDocx(elements: PdfElement[], imageDataList: ArrayBuffer[], imageExtList: string[], pageWidths: number[], pageHeights: number[], outputPath: string): void {
    const ts = Date.now();
    const zipEntries: ZipEntry[] = [];

    // 生成 OOXML 内容
    const contentTypesXml = PdfToDocxConverter.buildContentTypes(imageExtList);
    const relsXml = PdfToDocxConverter.buildRels();
    const docRelsXml = PdfToDocxConverter.buildDocRels(imageExtList);
    const documentXml = PdfToDocxConverter.buildDocument(elements, imageExtList, pageWidths, pageHeights);

    // 添加 OOXML 文件到 ZIP
    PdfToDocxConverter.addEntry(zipEntries, '[Content_Types].xml', PdfToDocxConverter.strToBuf(contentTypesXml), ts);
    PdfToDocxConverter.addEntry(zipEntries, '_rels/.rels', PdfToDocxConverter.strToBuf(relsXml), ts);
    PdfToDocxConverter.addEntry(zipEntries, 'word/_rels/document.xml.rels', PdfToDocxConverter.strToBuf(docRelsXml), ts);
    PdfToDocxConverter.addEntry(zipEntries, 'word/document.xml', PdfToDocxConverter.strToBuf(documentXml), ts);

    // 添加图片文件
    for (let i = 0; i < imageDataList.length; i++) {
      const imgName = `word/media/image${i + 1}.${imageExtList[i]}`;
      PdfToDocxConverter.addEntry(zipEntries, imgName, imageDataList[i], ts);
    }

    // 计算所有 CRC32
    for (let i = 0; i < zipEntries.length; i++) {
      zipEntries[i].crc = PdfToDocxConverter.crc32(zipEntries[i].data);
    }

    // 写入 ZIP 文件
    PdfToDocxConverter.writeZip(zipEntries, outputPath);
  }

  private static addEntry(entries: ZipEntry[], name: string, data: ArrayBuffer, ts: number): void {
    entries.push({ name: name, data: data, crc: 0, time: ts });
  }

  private static buildContentTypes(exts: string[]): string {
    let xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
    xml += '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">';
    xml += '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>';
    xml += '<Default Extension="xml" ContentType="application/xml"/>';
    const seen: string[] = [];
    for (let i = 0; i < exts.length; i++) {
      const ext = exts[i].toLowerCase();
      let found = false;
      for (let j = 0; j < seen.length; j++) {
        if (seen[j] === ext) { found = true; break; }
      }
      if (!found) {
        seen.push(ext);
        xml += '<Default Extension="' + ext + '" ContentType="image/' + ext + '"/>';
      }
    }
    xml += '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>';
    xml += '</Types>';
    return xml;
  }

  private static buildRels(): string {
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      + '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      + '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
      + '</Relationships>';
  }

  private static buildDocRels(exts: string[]): string {
    let xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
    xml += '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">';
    for (let i = 0; i < exts.length; i++) {
      xml += '<Relationship Id="rImg' + (i + 1) + '" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/image' + (i + 1) + '.' + exts[i] + '"/>';
    }
    xml += '</Relationships>';
    return xml;
  }

  private static escapeXml(text: string): string {
    let result = '';
    for (let i = 0; i < text.length; i++) {
      const ch = text[i];
      if (ch === '&') result += '&amp;';
      else if (ch === '<') result += '&lt;';
      else if (ch === '>') result += '&gt;';
      else if (ch === '"') result += '&quot;';
      else if (ch === '\'') result += '&apos;';
      else result += ch;
    }
    return result;
  }

  private static readonly PAGE_W_EMU: number = 5486400; // 6 inches
  private static readonly PT_TO_EMU: number = 12700;    // 1pt = 12700 EMU
  private static readonly TWIPS_PER_PT: number = 20;    // 1pt = 20 twips

  private static buildDocument(elements: PdfElement[], imageExtList: string[], pageWidths: number[], pageHeights: number[]): string {
    let xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
    xml += '<w:document xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006" ';
    xml += 'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" ';
    xml += 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" ';
    xml += 'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" ';
    xml += 'xmlns:wp14="http://schemas.microsoft.com/office/word/2010/wordprocessingDrawing" ';
    xml += 'xmlns:wps="http://schemas.microsoft.com/office/word/2010/wordprocessingShape" ';
    xml += 'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">';
    xml += '<w:body>';

    let imgIdx = 0;
    let shapeIdx = 0;
    let currentPageIdx = 0;
    const firstPageW = (pageWidths.length > 0) ? pageWidths[0] : 595;
    const firstPageH = (pageHeights.length > 0) ? pageHeights[0] : 842;

    for (let e = 0; e < elements.length; e++) {
      const el = elements[e];

      if (el.type === 'text') {
        const text = el.text!;
        if (el.lineX !== undefined && el.lineY !== undefined && el.pageIdx !== undefined) {
          // 绝对定位文本框
          shapeIdx++;
          const pIdx = el.pageIdx;
          const actualPageH = (pIdx < pageHeights.length) ? pageHeights[pIdx] : 842;
          const actualPageW = (pIdx < pageWidths.length) ? pageWidths[pIdx] : 595;

          // 文字位置: lineX=距左边, lineY=距底部(文字底部)
          // 文本框左上角距页面顶部 = pageH - lineY - 文字行高(约14pt)
          const lineHeight = 14; // pt
          const textXEmu = Math.round(el.lineX * PdfToDocxConverter.PT_TO_EMU);
          const textYEmu = Math.round((actualPageH - el.lineY - lineHeight) * PdfToDocxConverter.PT_TO_EMU);
          // 文本框宽度: 用页面宽度减去左边距
          const textWEmu = Math.round((actualPageW - el.lineX) * PdfToDocxConverter.PT_TO_EMU);
          const textHEmu = Math.round(lineHeight * PdfToDocxConverter.PT_TO_EMU);

          const xStr = String(textXEmu < 0 ? 0 : textXEmu);
          const yStr = String(textYEmu < 0 ? 0 : textYEmu);
          const wStr = String(textWEmu < 0 ? 3000000 : textWEmu);
          const hStr = String(textHEmu);
          const sid = String(shapeIdx);

          xml += '<w:p><w:r>';
          xml += '<mc:AlternateContent>';
          xml += '<mc:Choice Requires="wps">';
          xml += '<w:drawing>';
          xml += '<wp:anchor distT="0" distB="0" distL="0" distR="0" ';
          xml += 'simplePos="0" relativeHeight="' + String(1000 + shapeIdx) + '" ';
          xml += 'behindDoc="0" locked="0" layoutInCell="1" allowOverlap="1">';
          xml += '<wp:simplePos x="0" y="0"/>';
          xml += '<wp:positionH relativeFrom="page"><wp:posOffset>' + xStr + '</wp:posOffset></wp:positionH>';
          xml += '<wp:positionV relativeFrom="page"><wp:posOffset>' + yStr + '</wp:posOffset></wp:positionV>';
          xml += '<wp:extent cx="' + wStr + '" cy="' + hStr + '"/>';
          xml += '<wp:wrapNone/>';
          xml += '<wp:docPr id="' + sid + '" name="TextBox ' + sid + '"/>';
          xml += '<a:graphic>';
          xml += '<a:graphicData uri="http://schemas.microsoft.com/office/word/2010/wordprocessingShape">';
          xml += '<wps:wsp>';
          xml += '<wps:cNvSpPr>';
          xml += '<a:spLocks noChangeArrowheads="1" noChangeShapeType="1" noTextEdit="0"/>';
          xml += '</wps:cNvSpPr>';
          xml += '<wps:spPr bwMode="auto">';
          xml += '<a:xfrm><a:off x="0" y="0"/><a:ext cx="' + wStr + '" cy="' + hStr + '"/></a:xfrm>';
          xml += '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>';
          xml += '<a:noFill/>';
          xml += '<a:ln><a:noFill/></a:ln>';
          xml += '</wps:spPr>';
          xml += '<wps:txbx>';
          xml += '<w:txbxContent>';
          xml += '<w:p><w:pPr><w:spacing w:after="0" w:line="240" w:lineRule="auto"/></w:pPr>';
          xml += '<w:r><w:rPr><w:sz w:val="21"/><w:szCs w:val="21"/></w:rPr>';
          xml += '<w:t xml:space="preserve">' + PdfToDocxConverter.escapeXml(text) + '</w:t>';
          xml += '</w:r></w:p>';
          xml += '</w:txbxContent>';
          xml += '</wps:txbx>';
          xml += '<wps:bodyPr anchor="t" lIns="0" tIns="0" rIns="0" bIns="0"/>';
          xml += '</wps:wsp>';
          xml += '</a:graphicData>';
          xml += '</a:graphic>';
          xml += '</wp:anchor>';
          xml += '</w:drawing>';
          xml += '</mc:Choice>';
          xml += '<mc:Fallback>';
          xml += '<w:r><w:t xml:space="preserve">' + PdfToDocxConverter.escapeXml(text) + '</w:t></w:r>';
          xml += '</mc:Fallback>';
          xml += '</mc:AlternateContent>';
          xml += '</w:p>';
        } else {
          // 无坐标信息，普通段落
          xml += '<w:p><w:r>';
          xml += '<w:t xml:space="preserve">' + PdfToDocxConverter.escapeXml(text) + '</w:t>';
          xml += '</w:r></w:p>';
        }
      } else if (el.type === 'image' && el.imageIndex !== undefined) {
        imgIdx++;
        const idx = String(imgIdx);

        // 获取图片所在页面的实际高度
        const pIdx = el.pageIdx !== undefined ? el.pageIdx : 0;
        const actualPageH = (pIdx < pageHeights.length) ? pageHeights[pIdx] : 842;

        // 计算图片尺寸 (EMU)
        let cxEmu: number;
        let cyEmu: number;
        let posXEmu: number;
        let posYEmu: number;

        if (el.pdfW !== undefined && el.pdfH !== undefined && el.pdfW > 0 && el.pdfH > 0) {
          cxEmu = Math.round(el.pdfW * PdfToDocxConverter.PT_TO_EMU);
          cyEmu = Math.round(el.pdfH * PdfToDocxConverter.PT_TO_EMU);
        } else {
          cxEmu = Math.floor(PdfToDocxConverter.PAGE_W_EMU * 0.8);
          cyEmu = Math.floor(cxEmu * 0.6);
        }

        if (el.pdfX !== undefined && el.pdfY !== undefined && el.pdfH !== undefined) {
          // PDF: x=距左边, y=距底部 (图片底部到页面底部)
          // Word: positionH=距页面左边, positionV=距页面顶部
          // 图片顶部距页面顶部 = pageH - pdfY - pdfH
          posXEmu = Math.round(el.pdfX * PdfToDocxConverter.PT_TO_EMU);
          posYEmu = Math.round((actualPageH - el.pdfY - el.pdfH) * PdfToDocxConverter.PT_TO_EMU);
          if (posXEmu < 0) posXEmu = 0;
          if (posYEmu < 0) posYEmu = 0;
        } else {
          posXEmu = 0;
          posYEmu = 0;
        }

        const cxStr = String(cxEmu);
        const cyStr = String(cyEmu);
        const posXStr = String(posXEmu);
        const posYStr = String(posYEmu);

        // 使用 wp:anchor 绝对定位
        xml += '<w:p><w:r>';
        xml += '<w:drawing>';
        xml += '<wp:anchor distT="0" distB="0" distL="0" distR="0" ';
        xml += 'simplePos="0" relativeHeight="' + String(imgIdx) + '" ';
        xml += 'behindDoc="0" locked="0" layoutInCell="1" allowOverlap="1">';
        xml += '<wp:simplePos x="0" y="0"/>';
        xml += '<wp:positionH relativeFrom="page"><wp:posOffset>' + posXStr + '</wp:posOffset></wp:positionH>';
        xml += '<wp:positionV relativeFrom="page"><wp:posOffset>' + posYStr + '</wp:posOffset></wp:positionV>';
        xml += '<wp:extent cx="' + cxStr + '" cy="' + cyStr + '"/>';
        xml += '<wp:wrapNone/>';
        xml += '<wp:docPr id="' + idx + '" name="Image ' + idx + '"/>';
        xml += '<a:graphic>';
        xml += '<a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">';
        xml += '<pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">';
        xml += '<pic:nvPicPr>';
        xml += '<pic:cNvPr id="' + idx + '" name="image' + idx + '"/>';
        xml += '<pic:cNvPicPr/>';
        xml += '</pic:nvPicPr>';
        xml += '<pic:blipFill>';
        xml += '<a:blip r:embed="rImg' + idx + '"/>';
        xml += '<a:stretch><a:fillRect/></a:stretch>';
        xml += '</pic:blipFill>';
        xml += '<pic:spPr>';
        xml += '<a:xfrm><a:off x="0" y="0"/><a:ext cx="' + cxStr + '" cy="' + cyStr + '"/></a:xfrm>';
        xml += '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom>';
        xml += '</pic:spPr>';
        xml += '</pic:pic>';
        xml += '</a:graphicData>';
        xml += '</a:graphic>';
        xml += '</wp:anchor>';
        xml += '</w:drawing>';
        xml += '</w:r></w:p>';
      } else if (el.type === 'pagebreak') {
        // 使用分节符分页，让每页独立成节，绝对定位才能正确关联到对应页面
        const curPgW = (currentPageIdx < pageWidths.length) ? pageWidths[currentPageIdx] : firstPageW;
        const curPgH = (currentPageIdx < pageHeights.length) ? pageHeights[currentPageIdx] : firstPageH;
        const curWTwips = Math.round(curPgW * PdfToDocxConverter.TWIPS_PER_PT);
        const curHTwips = Math.round(curPgH * PdfToDocxConverter.TWIPS_PER_PT);
        xml += '<w:p><w:pPr><w:sectPr>';
        xml += '<w:type w:val="nextPage"/>';
        xml += '<w:pgSz w:w="' + curWTwips + '" w:h="' + curHTwips + '"/>';
        xml += '<w:pgMar w:top="0" w:right="0" w:bottom="0" w:left="0" w:header="0" w:footer="0" w:gutter="0"/>';
        xml += '</w:sectPr></w:pPr></w:p>';
        currentPageIdx++;
      }
    }

    // 最后一节的分节属性
    const lastPgW = (currentPageIdx < pageWidths.length) ? pageWidths[currentPageIdx] : firstPageW;
    const lastPgH = (currentPageIdx < pageHeights.length) ? pageHeights[currentPageIdx] : firstPageH;
    const lastWTwips = Math.round(lastPgW * PdfToDocxConverter.TWIPS_PER_PT);
    const lastHTwips = Math.round(lastPgH * PdfToDocxConverter.TWIPS_PER_PT);
    xml += `<w:sectPr><w:pgSz w:w="${lastWTwips}" w:h="${lastHTwips}"/><w:pgMar w:top="0" w:right="0" w:bottom="0" w:left="0" w:header="0" w:footer="0" w:gutter="0"/></w:sectPr>`;
    xml += '</w:body></w:document>';
    return xml;
  }

  // ===== ZIP 写入 =====

  private static writeZip(entries: ZipEntry[], outputPath: string): void {
    const out = fileIo.openSync(outputPath,
      fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);

    const offsets: number[] = [];
    let offset = 0;

    for (let i = 0; i < entries.length; i++) {
      const entry = entries[i];
      offsets.push(offset);
      const nameBytes = PdfToDocxConverter.strToBuf(entry.name);
      const nameLen = nameBytes.byteLength;
      const headerSize = 30 + nameLen;

      const headerBuf = new ArrayBuffer(headerSize);
      const dv = new DataView(headerBuf);
      dv.setUint32(0, 0x04034b50, true);
      dv.setUint16(4, 20, true);
      dv.setUint16(6, 0, true);
      dv.setUint16(8, 0, true);
      dv.setUint16(10, PdfToDocxConverter.dosTime(entry.time), true);
      dv.setUint16(12, PdfToDocxConverter.dosDate(entry.time), true);
      dv.setUint32(14, entry.crc, true);
      dv.setUint32(18, entry.data.byteLength, true);
      dv.setUint32(22, entry.data.byteLength, true);
      dv.setUint16(26, nameLen, true);
      dv.setUint16(28, 0, true);
      new Uint8Array(headerBuf).set(new Uint8Array(nameBytes), 30);

      fileIo.writeSync(out.fd, headerBuf);
      fileIo.writeSync(out.fd, entry.data);
      offset += headerSize + entry.data.byteLength;
    }

    const cdStart = offset;
    for (let i = 0; i < entries.length; i++) {
      const entry = entries[i];
      const nameBytes = PdfToDocxConverter.strToBuf(entry.name);
      const nameLen = nameBytes.byteLength;
      const cdSize = 46 + nameLen;

      const cdBuf = new ArrayBuffer(cdSize);
      const dv = new DataView(cdBuf);
      dv.setUint32(0, 0x02014b50, true);
      dv.setUint16(4, 20, true);
      dv.setUint16(6, 20, true);
      dv.setUint16(8, 0, true);
      dv.setUint16(10, 0, true);
      dv.setUint16(12, PdfToDocxConverter.dosTime(entry.time), true);
      dv.setUint16(14, PdfToDocxConverter.dosDate(entry.time), true);
      dv.setUint32(16, entry.crc, true);
      dv.setUint32(20, entry.data.byteLength, true);
      dv.setUint32(24, entry.data.byteLength, true);
      dv.setUint16(28, nameLen, true);
      dv.setUint16(30, 0, true);
      dv.setUint16(32, 0, true);
      dv.setUint16(34, 0, true);
      dv.setUint16(36, 0, true);
      dv.setUint32(38, 0, true);
      dv.setUint32(42, offsets[i], true);
      new Uint8Array(cdBuf).set(new Uint8Array(nameBytes), 46);

      fileIo.writeSync(out.fd, cdBuf);
      offset += cdSize;
    }
    const cdEnd = offset;

    const eocdBuf = new ArrayBuffer(22);
    const dv = new DataView(eocdBuf);
    dv.setUint32(0, 0x06054b50, true);
    dv.setUint16(4, 0, true);
    dv.setUint16(6, 0, true);
    dv.setUint16(8, entries.length, true);
    dv.setUint16(10, entries.length, true);
    dv.setUint32(12, cdEnd - cdStart, true);
    dv.setUint32(16, cdStart, true);
    dv.setUint16(20, 0, true);
    fileIo.writeSync(out.fd, eocdBuf);

    fileIo.closeSync(out);
  }
}
