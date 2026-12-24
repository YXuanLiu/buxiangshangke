import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';

/// 纯离线标准 Word（OOXML .docx）文档生成器
/// 生成的 .docx 完全符合 Office Open XML 标准，兼容 WPS、Microsoft Word 与微信/QQ 预览：
/// - 自动排版 A4 纸张（标准页边距）
/// - 顶部自动带出学生姓名、学号、专业班级与学年标题
/// - 一、个人荣誉与证书汇总表（带表头底色与实线边框）
/// - 二、逐项高清原图证明材料附页（解析图片真实宽高按 A4 页宽等比自适应，不裁切不撑版）
class DocxExportHelper {
  /// 构建标准 .docx 字节流（纯内存/文件可测）
  static Future<Uint8List> buildAchievementsDocxBytes({
    required StudentProfile profile,
    required String scopeTitle,
    required List<AchievementItem> items,
  }) async {
    final archive = Archive();
    final List<_EmbeddedMedia> mediaList = [];
    final Set<String> usedExts = {};

    int docPrId = 1;
    final bodyBuf = StringBuffer();

    // 1. 居中主标题
    final mainTitle = scopeTitle == '全部学年'
        ? '个人荣誉与证书证明材料汇总'
        : '$scopeTitle 个人荣誉与证书证明材料';
    bodyBuf.writeln(_paragraph(
      mainTitle,
      align: 'center',
      bold: true,
      halfPtSize: 36, // 18pt 二号/小二标题
      spaceAfter: 160,
    ));

    // 2. 学生信息栏
    final infoParts = <String>[
      if (profile.name.isNotEmpty) '姓名：${profile.name}',
      if (profile.studentId.isNotEmpty) '学号：${profile.studentId}',
      if (profile.major.isNotEmpty) '专业：${profile.major}',
      if (profile.className.isNotEmpty) '班级：${profile.className}',
      '统计范围：$scopeTitle（共 ${items.length} 项）',
    ];
    bodyBuf.writeln(_paragraph(
      infoParts.join('    '),
      align: 'center',
      halfPtSize: 21,
      colorHex: '475569',
      spaceAfter: 240,
    ));

    // 3. 第一部分：汇总表
    bodyBuf.writeln(_paragraph(
      '一、荣誉与证书汇总清单',
      bold: true,
      halfPtSize: 28,
      colorHex: '0F766E',
      spaceBefore: 120,
      spaceAfter: 140,
    ));

    bodyBuf.writeln(_buildSummaryTable(items));

    // 4. 第二部分：证明材料原图附页
    bodyBuf.writeln(_paragraph(
      '二、证明材料原件附页',
      bold: true,
      halfPtSize: 28,
      colorHex: '0F766E',
      spaceBefore: 280,
      spaceAfter: 140,
    ));

    if (items.isEmpty) {
      bodyBuf.writeln(_paragraph('暂无荣誉或证书记录。', halfPtSize: 22));
    } else {
      for (int i = 0; i < items.length; i++) {
        final item = items[i];
        bodyBuf.writeln(_paragraph(
          '${i + 1}. ${item.title}',
          bold: true,
          halfPtSize: 24,
          spaceBefore: 180,
          spaceAfter: 60,
        ));
        final metaLine = [
          '学年：${item.academicYear}',
          '类别：${item.category}',
          '级别：${item.level}',
          '日期：${item.formattedDate}',
          if (item.note.trim().isNotEmpty) '备注：${item.note.trim()}',
        ].join('  |  ');
        bodyBuf.writeln(_paragraph(
          metaLine,
          halfPtSize: 20,
          colorHex: '475569',
          spaceAfter: 100,
        ));

        int attachedCount = 0;
        for (final path in item.imagePaths) {
          final file = File(path);
          if (!file.existsSync()) continue;
          try {
            final bytes = await file.readAsBytes();
            if (bytes.isEmpty) continue;
            final ext = _detectImageExt(bytes, path);
            usedExts.add(ext);
            final rId = 'rIdImg${mediaList.length + 1}';
            final mediaName = 'image${mediaList.length + 1}.$ext';
            mediaList.add(_EmbeddedMedia(
              rId: rId,
              fileName: mediaName,
              bytes: bytes,
            ));

            final (pxW, pxH) = _readImageDimensions(bytes);
            final (emuW, emuH) = _fitEmuToA4(pxW, pxH);
            bodyBuf.writeln(_imageParagraph(
              rId: rId,
              docPrId: docPrId++,
              name: mediaName,
              cx: emuW,
              cy: emuH,
            ));
            attachedCount++;
          } catch (_) {}
        }

        if (attachedCount == 0) {
          bodyBuf.writeln(_paragraph(
            '（未附证明图片）',
            halfPtSize: 20,
            colorHex: '94A3B8',
            spaceAfter: 100,
          ));
        }
      }
    }

    // 组装 OOXML 全部必需文件
    _addTextFile(archive, '[Content_Types].xml', _buildContentTypesXml(usedExts));
    _addTextFile(archive, '_rels/.rels', _rootRelsXml);
    _addTextFile(archive, 'word/styles.xml', _stylesXml);
    _addTextFile(
      archive,
      'word/_rels/document.xml.rels',
      _buildDocumentRelsXml(mediaList),
    );
    _addTextFile(
      archive,
      'word/document.xml',
      _wrapDocumentXml(bodyBuf.toString()),
    );

    for (final m in mediaList) {
      archive.addFile(ArchiveFile('word/media/${m.fileName}', m.bytes.length, m.bytes));
    }

    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded);
  }

  /// 生成 .docx 到本地临时目录并调起系统分享（可直接发给微信/QQ 或保存本地）
  static Future<String> exportAndShareDocx({
    required StudentProfile profile,
    required String scopeTitle,
    required List<AchievementItem> items,
  }) async {
    final bytes = await buildAchievementsDocxBytes(
      profile: profile,
      scopeTitle: scopeTitle,
      items: items,
    );
    final dir = await getTemporaryDirectory();
    final safeScope = scopeTitle.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    final safeName = profile.name.isNotEmpty
        ? '${profile.name.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '')}_'
        : '';
    final fileName = '$safeName${safeScope}_荣誉与证书证明材料.docx';
    final outFile = File('${dir.path}/$fileName');
    await outFile.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            outFile.path,
            mimeType:
                'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
            name: fileName,
          ),
        ],
        text: '$scopeTitle 荣誉与证书证明材料（Word 文档）',
      ),
    );
    return outFile.path;
  }

  static void _addTextFile(Archive archive, String path, String content) {
    final data = utf8.encode(content);
    archive.addFile(ArchiveFile(path, data.length, data));
  }

  static String _xmlEsc(String input) {
    final cleaned = input.replaceAll(
      RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'),
      '',
    );
    return cleaned
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static String _paragraph(
    String text, {
    String align = 'left',
    bool bold = false,
    int halfPtSize = 22,
    String? colorHex,
    int spaceBefore = 0,
    int spaceAfter = 80,
  }) {
    final colorXml = colorHex != null ? '<w:color w:val="$colorHex"/>' : '';
    final boldXml = bold ? '<w:b/>' : '';
    return '''
<w:p>
  <w:pPr>
    <w:jc w:val="$align"/>
    <w:spacing w:before="$spaceBefore" w:after="$spaceAfter" w:line="300" w:lineRule="auto"/>
  </w:pPr>
  <w:r>
    <w:rPr>
      <w:rFonts w:ascii="Microsoft YaHei" w:hAnsi="Microsoft YaHei" w:eastAsia="Microsoft YaHei"/>
      $boldXml
      $colorXml
      <w:sz w:val="$halfPtSize"/>
      <w:szCs w:val="$halfPtSize"/>
    </w:rPr>
    <w:t xml:space="preserve">${_xmlEsc(text)}</w:t>
  </w:r>
</w:p>''';
  }

  static String _buildSummaryTable(List<AchievementItem> items) {
    // 总宽 9026 twips（适配 A4 减左右页边距）
    const widths = [680, 3146, 1280, 1020, 1400, 1500];
    const headers = ['序号', '荣誉 / 证书名称', '分类', '级别', '获得日期', '备注'];

    final sb = StringBuffer();
    sb.writeln('''
<w:tbl>
  <w:tblPr>
    <w:tblW w:w="9026" w:type="dxa"/>
    <w:tblBorders>
      <w:top w:val="single" w:sz="6" w:space="0" w:color="94A3B8"/>
      <w:left w:val="single" w:sz="6" w:space="0" w:color="94A3B8"/>
      <w:bottom w:val="single" w:sz="6" w:space="0" w:color="94A3B8"/>
      <w:right w:val="single" w:sz="6" w:space="0" w:color="94A3B8"/>
      <w:insideH w:val="single" w:sz="4" w:space="0" w:color="CBD5E1"/>
      <w:insideV w:val="single" w:sz="4" w:space="0" w:color="CBD5E1"/>
    </w:tblBorders>
    <w:tblCellMar>
      <w:top w:w="90" w:type="dxa"/>
      <w:left w:w="100" w:type="dxa"/>
      <w:bottom w:w="90" w:type="dxa"/>
      <w:right w:w="100" w:type="dxa"/>
    </w:tblCellMar>
  </w:tblPr>
  <w:tblGrid>
    ${widths.map((w) => '<w:gridCol w:w="$w"/>').join()}
  </w:tblGrid>''');

    // 表头行
    sb.writeln('<w:tr><w:trPr><w:tblHeader/></w:trPr>');
    for (int i = 0; i < headers.length; i++) {
      sb.writeln(_tableCell(
        headers[i],
        width: widths[i],
        bold: true,
        fillHex: 'E6F4F1',
        align: i == 1 || i == 5 ? 'left' : 'center',
      ));
    }
    sb.writeln('</w:tr>');

    if (items.isEmpty) {
      sb.writeln('<w:tr>');
      sb.writeln(_tableCell('暂无记录', width: 9026, align: 'center', gridSpan: 6));
      sb.writeln('</w:tr>');
    } else {
      for (int i = 0; i < items.length; i++) {
        final it = items[i];
        final rowCells = [
          '${i + 1}',
          it.title,
          it.category,
          it.level,
          it.formattedDate,
          it.note.trim().isEmpty ? '-' : it.note.trim(),
        ];
        sb.writeln('<w:tr>');
        for (int c = 0; c < rowCells.length; c++) {
          sb.writeln(_tableCell(
            rowCells[c],
            width: widths[c],
            align: c == 1 || c == 5 ? 'left' : 'center',
          ));
        }
        sb.writeln('</w:tr>');
      }
    }

    sb.writeln('</w:tbl>');
    return sb.toString();
  }

  static String _tableCell(
    String text, {
    required int width,
    bool bold = false,
    String? fillHex,
    String align = 'left',
    int gridSpan = 1,
  }) {
    final shdXml = fillHex != null
        ? '<w:shd w:val="clear" w:color="auto" w:fill="$fillHex"/>'
        : '';
    final spanXml = gridSpan > 1 ? '<w:gridSpan w:val="$gridSpan"/>' : '';
    final boldXml = bold ? '<w:b/>' : '';
    return '''
<w:tc>
  <w:tcPr>
    <w:tcW w:w="$width" w:type="dxa"/>
    $spanXml
    $shdXml
    <w:vAlign w:val="center"/>
  </w:tcPr>
  <w:p>
    <w:pPr>
      <w:jc w:val="$align"/>
      <w:spacing w:before="20" w:after="20"/>
    </w:pPr>
    <w:r>
      <w:rPr>
        <w:rFonts w:ascii="Microsoft YaHei" w:hAnsi="Microsoft YaHei" w:eastAsia="Microsoft YaHei"/>
        $boldXml
        <w:sz w:val="19"/>
        <w:szCs w:val="19"/>
      </w:rPr>
      <w:t xml:space="preserve">${_xmlEsc(text)}</w:t>
    </w:r>
  </w:p>
</w:tc>''';
  }

  static String _imageParagraph({
    required String rId,
    required int docPrId,
    required String name,
    required int cx,
    required int cy,
  }) {
    return '''
<w:p>
  <w:pPr>
    <w:jc w:val="center"/>
    <w:spacing w:before="60" w:after="140"/>
  </w:pPr>
  <w:r>
    <w:drawing>
      <wp:inline distT="0" distB="0" distL="0" distR="0"
        xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing">
        <wp:extent cx="$cx" cy="$cy"/>
        <wp:effectExtent l="0" t="0" r="0" b="0"/>
        <wp:docPr id="$docPrId" name="${_xmlEsc(name)}"/>
        <wp:cNvGraphicFramePr>
          <a:graphicFrameLocks xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" noChangeAspect="1"/>
        </wp:cNvGraphicFramePr>
        <a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">
          <a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">
            <pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">
              <pic:nvPicPr>
                <pic:cNvPr id="$docPrId" name="${_xmlEsc(name)}"/>
                <pic:cNvPicPr/>
              </pic:nvPicPr>
              <pic:blipFill>
                <a:blip r:embed="$rId" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"/>
                <a:stretch><a:fillRect/></a:stretch>
              </pic:blipFill>
              <pic:spPr>
                <a:xfrm>
                  <a:off x="0" y="0"/>
                  <a:ext cx="$cx" cy="$cy"/>
                </a:xfrm>
                <a:prstGeom prst="rect"><a:avLst/></a:prstGeom>
              </pic:spPr>
            </pic:pic>
          </a:graphicData>
        </a:graphic>
      </wp:inline>
    </w:drawing>
  </w:r>
</w:p>''';
  }

  /// 纯字节头检测图片真实扩展名（避免后缀与内容不符导致 WPS 报错）
  static String _detectImageExt(Uint8List bytes, String path) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'png';
    }
    if (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
      return 'jpeg';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45) {
      return 'webp';
    }
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'png';
    return 'jpeg';
  }

  /// 零内存开销读取 PNG / JPEG 原始像素宽高
  static (int width, int height) _readImageDimensions(Uint8List bytes) {
    // PNG IHDR: bytes 16..23
    if (bytes.length >= 24 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      final bd = ByteData.sublistView(bytes);
      final w = bd.getUint32(16, Endian.big);
      final h = bd.getUint32(20, Endian.big);
      if (w > 0 && h > 0) return (w, h);
    }

    // JPEG SOF0/SOF2 marker scan
    if (bytes.length >= 4 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
      int offset = 2;
      while (offset + 9 < bytes.length) {
        if (bytes[offset] != 0xFF) {
          offset++;
          continue;
        }
        final marker = bytes[offset + 1];
        offset += 2;
        if (marker == 0xD9 || marker == 0xDA) break;
        if (offset + 2 > bytes.length) break;
        final segLen = (bytes[offset] << 8) | bytes[offset + 1];
        if (segLen < 2 || offset + segLen > bytes.length) break;
        if (marker == 0xC0 ||
            marker == 0xC1 ||
            marker == 0xC2 ||
            marker == 0xC3) {
          if (offset + 7 < bytes.length) {
            final h = (bytes[offset + 3] << 8) | bytes[offset + 4];
            final w = (bytes[offset + 5] << 8) | bytes[offset + 6];
            if (w > 0 && h > 0) return (w, h);
          }
          break;
        }
        offset += segLen;
      }
    }
    return (1200, 850);
  }

  /// 按 A4 页面内容区自适应等比缩放为 Word EMU（1 cm = 360000 EMU）
  static (int cx, int cy) _fitEmuToA4(int pxW, int pxH) {
    const double maxW = 5400000; // 15.0 cm
    const double maxH = 6300000; // 17.5 cm
    final aspect = pxW / pxH;
    double w = maxW;
    double h = w / aspect;
    if (h > maxH) {
      h = maxH;
      w = h * aspect;
    }
    return (w.round(), h.round());
  }

  static String _buildContentTypesXml(Set<String> exts) {
    final imgTypes = StringBuffer();
    if (exts.contains('png')) {
      imgTypes.writeln('<Default Extension="png" ContentType="image/png"/>');
    }
    if (exts.contains('jpeg') || exts.contains('jpg')) {
      imgTypes.writeln('<Default Extension="jpeg" ContentType="image/jpeg"/>');
      imgTypes.writeln('<Default Extension="jpg" ContentType="image/jpeg"/>');
    }
    if (exts.contains('webp')) {
      imgTypes.writeln('<Default Extension="webp" ContentType="image/webp"/>');
    }
    return '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  $imgTypes
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
  <Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>
</Types>''';
  }

  static String _buildDocumentRelsXml(List<_EmbeddedMedia> mediaList) {
    final sb = StringBuffer();
    sb.writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
    sb.writeln(
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
    );
    sb.writeln(
      '  <Relationship Id="rIdStyles" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>',
    );
    for (final m in mediaList) {
      sb.writeln(
        '  <Relationship Id="${m.rId}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/${m.fileName}"/>',
      );
    }
    sb.writeln('</Relationships>');
    return sb.toString();
  }

  static String _wrapDocumentXml(String bodyContent) {
    return '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document
  xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"
  xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"
  xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"
  xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"
  xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">
  <w:body>
$bodyContent
    <w:sectPr>
      <w:pgSz w:w="11906" w:h="16838"/>
      <w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440" w:header="720" w:footer="720" w:gutter="0"/>
    </w:sectPr>
  </w:body>
</w:document>''';
  }

  static const String _rootRelsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>''';

  static const String _stylesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:docDefaults>
    <w:rPrDefault>
      <w:rPr>
        <w:rFonts w:ascii="Microsoft YaHei" w:hAnsi="Microsoft YaHei" w:eastAsia="Microsoft YaHei"/>
        <w:sz w:val="22"/>
        <w:szCs w:val="22"/>
      </w:rPr>
    </w:rPrDefault>
  </w:docDefaults>
</w:styles>''';
}

class _EmbeddedMedia {
  final String rId;
  final String fileName;
  final Uint8List bytes;

  const _EmbeddedMedia({
    required this.rId,
    required this.fileName,
    required this.bytes,
  });
}
