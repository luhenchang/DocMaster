import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';

/**
 * 生成真实 .docx 文件（ZIP + Office Open XML 格式）
 * 将图片直接嵌入 Word 文档，每张图片占一页
 */

export interface ImageEntry {
  path: string;
  ext: string;
}

export interface ImageLayout {
  width: number;   // 宽度百分比 10-100
  height: number;  // 高度百分比 10-100
  x: number;       // X位置 0=靠左 50=居中 100=靠右
  y: number;       // Y位置 0=靠上 50=居中 100=靠下
}

interface ImageDimension {
  width: number;
  height: number;
}

interface ZipEntry {
  name: string;
  data: ArrayBuffer;
  crc: number;
  time: number;
}

export class DocxBuilder {
  private static crcTab: Uint32Array | null = null;

  private static initCrc(): void {
    if (DocxBuilder.crcTab !== null) return;
    const tab = new Uint32Array(256);
    for (let n = 0; n < 256; n++) {
      let c = n;
      for (let k = 0; k < 8; k++) {
        c = (c & 1) ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
      }
      tab[n] = c;
    }
    DocxBuilder.crcTab = tab;
  }

  private static crc32(data: ArrayBuffer): number {
    DocxBuilder.initCrc();
    const bytes = new Uint8Array(data);
    let crc = 0xFFFFFFFF;
    for (let i = 0; i < bytes.length; i++) {
      crc = DocxBuilder.crcTab![(crc ^ bytes[i]) & 0xFF] ^ (crc >>> 8);
    }
    return (crc ^ 0xFFFFFFFF) >>> 0;
  }

  private static dosTime(ts: number): number {
    const d = new Date(ts);
    return (d.getHours() << 11) | (d.getMinutes() << 5) | Math.floor(d.getSeconds() / 2);
  }

  private static dosDate(ts: number): number {
    const d = new Date(ts);
    return ((d.getFullYear() - 1980) << 9) | ((d.getMonth() + 1) << 5) | d.getDate();
  }

  /**
   * 构建 .docx 文件
   */
  static build(imageEntries: ImageEntry[], outputPath: string, layouts: ImageLayout[]): void {
    const ts = Date.now();
    const zipEntries: ZipEntry[] = [];

    // 1. 读取所有图片数据
    const imageDataList: ArrayBuffer[] = [];
    const imageExtList: string[] = [];
    for (let i = 0; i < imageEntries.length; i++) {
      const entry = imageEntries[i];
      const file = fileIo.openSync(entry.path, fileIo.OpenMode.READ_ONLY);
      const stat = fileIo.statSync(entry.path);
      const buf = new ArrayBuffer(stat.size);
      fileIo.readSync(file.fd, buf);
      fileIo.closeSync(file);
      imageDataList.push(buf);
      imageExtList.push(entry.ext);
    }

    // 2. 获取每张图片尺寸
    const dimensions = DocxBuilder.getImageDimensions(imageEntries);

    // 3. 生成 OOXML 文件
    const contentTypesXml = DocxBuilder.buildContentTypes(imageExtList);
    const relsXml = DocxBuilder.buildRels();
    const docRelsXml = DocxBuilder.buildDocRels(imageExtList);
    const documentXml = DocxBuilder.buildDocument(imageDataList, dimensions, layouts);

    // 4. 添加 OOXML 文件到 ZIP
    DocxBuilder.addEntry(zipEntries, '[Content_Types].xml', DocxBuilder.strToBuf(contentTypesXml), ts);
    DocxBuilder.addEntry(zipEntries, '_rels/.rels', DocxBuilder.strToBuf(relsXml), ts);
    DocxBuilder.addEntry(zipEntries, 'word/_rels/document.xml.rels', DocxBuilder.strToBuf(docRelsXml), ts);
    DocxBuilder.addEntry(zipEntries, 'word/document.xml', DocxBuilder.strToBuf(documentXml), ts);

    // 5. 添加图片文件
    for (let i = 0; i < imageDataList.length; i++) {
      const imgName = `word/media/image${i + 1}.${imageExtList[i]}`;
      DocxBuilder.addEntry(zipEntries, imgName, imageDataList[i], ts);
    }

    // 6. 计算所有 CRC32
    for (let i = 0; i < zipEntries.length; i++) {
      zipEntries[i].crc = DocxBuilder.crc32(zipEntries[i].data);
    }

    // 7. 写入 ZIP 文件
    DocxBuilder.writeZip(zipEntries, outputPath);
  }

  private static addEntry(entries: ZipEntry[], name: string, data: ArrayBuffer, ts: number): void {
    const entry: ZipEntry = {
      name: name,
      data: data,
      crc: 0,
      time: ts
    };
    entries.push(entry);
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
      } else {
        bytes.push(0xE0 | (code >> 12));
        bytes.push(0x80 | ((code >> 6) & 0x3F));
        bytes.push(0x80 | (code & 0x3F));
      }
    }
    const buf = new ArrayBuffer(bytes.length);
    const view = new Uint8Array(buf);
    for (let i = 0; i < bytes.length; i++) {
      view[i] = bytes[i];
    }
    return buf;
  }

  private static writeZip(entries: ZipEntry[], outputPath: string): void {
    const out = fileIo.openSync(outputPath,
      fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);

    const offsets: number[] = [];
    let offset = 0;

    // Local file headers + data
    for (let i = 0; i < entries.length; i++) {
      const entry = entries[i];
      offsets.push(offset);
      const nameBytes = DocxBuilder.strToBuf(entry.name);
      const nameLen = nameBytes.byteLength;
      const headerSize = 30 + nameLen;

      const headerBuf = new ArrayBuffer(headerSize);
      const dv = new DataView(headerBuf);
      dv.setUint32(0, 0x04034b50, true);
      dv.setUint16(4, 20, true);
      dv.setUint16(6, 0, true);
      dv.setUint16(8, 0, true);
      dv.setUint16(10, DocxBuilder.dosTime(entry.time), true);
      dv.setUint16(12, DocxBuilder.dosDate(entry.time), true);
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

    // Central directory
    const cdStart = offset;
    for (let i = 0; i < entries.length; i++) {
      const entry = entries[i];
      const nameBytes = DocxBuilder.strToBuf(entry.name);
      const nameLen = nameBytes.byteLength;
      const cdSize = 46 + nameLen;

      const cdBuf = new ArrayBuffer(cdSize);
      const dv = new DataView(cdBuf);
      dv.setUint32(0, 0x02014b50, true);
      dv.setUint16(4, 20, true);
      dv.setUint16(6, 20, true);
      dv.setUint16(8, 0, true);
      dv.setUint16(10, 0, true);
      dv.setUint16(12, DocxBuilder.dosTime(entry.time), true);
      dv.setUint16(14, DocxBuilder.dosDate(entry.time), true);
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

    // EOCD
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

  // ===== OOXML 生成 =====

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
        const ct = ext === 'png' ? 'image/png'
          : ext === 'gif' ? 'image/gif'
            : ext === 'bmp' ? 'image/bmp'
              : 'image/jpeg';
        xml += '<Default Extension="' + ext + '" ContentType="' + ct + '"/>';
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

  private static readonly PAGE_W_EMU: number = 5486400;  // 6 inches
  private static readonly PAGE_H_EMU: number = 8229600;  // 9 inches

  private static buildDocument(imageDataList: ArrayBuffer[], dims: ImageDimension[], layouts: ImageLayout[]): string {
    let xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
    xml += '<w:document xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006" ';
    xml += 'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" ';
    xml += 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" ';
    xml += 'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" ';
    xml += 'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">';
    xml += '<w:body>';

    for (let i = 0; i < imageDataList.length; i++) {
      const dim = dims[i];
      const layout = layouts[i];
      let cx = dim.width * 9525;
      let cy = dim.height * 9525;

      // 先按比例缩放图片以适应页面
      if (cx > DocxBuilder.PAGE_W_EMU) {
        const ratio = DocxBuilder.PAGE_W_EMU / cx;
        cx = DocxBuilder.PAGE_W_EMU;
        cy = cy * ratio;
      }
      if (cy > DocxBuilder.PAGE_H_EMU) {
        const ratio = DocxBuilder.PAGE_H_EMU / cy;
        cy = DocxBuilder.PAGE_H_EMU;
        cx = cx * ratio;
      }

      // 应用用户设置的宽高百分比
      cx = cx * layout.width / 100;
      cy = cy * layout.height / 100;

      // 计算位置偏移
      // 可用水平空间（6英寸）：EMU = 5486400
      // 可用垂直空间（9英寸）：EMU = 8229600
      const remainX = DocxBuilder.PAGE_W_EMU - cx;
      const remainY = DocxBuilder.PAGE_H_EMU - cy;
      const offsetX = remainX * layout.x / 100;
      const offsetY = remainY * layout.y / 100;

      // 将偏移转换为 Word 单位
      // X偏移转为 left indent（twips，1英寸=1440twips）
      const leftIndent = Math.floor(offsetX * 1440 / 914400);
      // Y偏移转为 space before（twips）
      const spaceBefore = Math.floor(offsetY * 1440 / 914400);

      const cxStr = String(Math.floor(cx));
      const cyStr = String(Math.floor(cy));
      const idx = String(i + 1);
      const indentStr = String(leftIndent);
      const beforeStr = String(spaceBefore);

      xml += '<w:p>';
      // 段落属性：位置控制
      // pageBreakBefore：让此段落在新页开始，不生成多余空段落（WPS 兼容关键）
      xml += '<w:pPr>';
      if (i > 0) {
        xml += '<w:pageBreakBefore/>';
      }
      xml += '<w:spacing w:before="' + beforeStr + '" w:beforeAutospacing="0" w:line="0" w:lineRule="exact"/>';
      xml += '<w:ind w:left="' + indentStr + '"/>';
      xml += '</w:pPr>';
      xml += '<w:r>';
      xml += '<w:drawing>';
      xml += '<wp:inline distT="0" distB="0" distL="0" distR="0">';
      xml += '<wp:extent cx="' + cxStr + '" cy="' + cyStr + '"/>';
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
      xml += '</wp:inline>';
      xml += '</w:drawing>';
      xml += '</w:r></w:p>';
    }

    xml += '</w:body></w:document>';
    return xml;
  }

  private static getImageDimensions(entries: ImageEntry[]): ImageDimension[] {
    const results: ImageDimension[] = [];
    for (let i = 0; i < entries.length; i++) {
      let w = 800;
      let h = 600;
      try {
        const src = image.createImageSource(entries[i].path);
        const info = src.getImageInfoSync();
        w = info.size.width;
        h = info.size.height;
      } catch (e) {
        // fallback to default
      }
      const dim: ImageDimension = { width: w, height: h };
      results.push(dim);
    }
    return results;
  }
}
