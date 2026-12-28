import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:kifdamari/database/dao/kif_dao.dart';
import 'package:kifdamari/database/entity/kif_entity.dart';
import 'package:kifdamari/logic/diagram_generator.dart';
import 'package:kifdamari/logic/kif_file_reader.dart';
import 'package:kifdamari/logic/kif_parser.dart';
import 'package:kifdamari/widgets/app_settings.dart';
import 'package:path_provider/path_provider.dart';

class _CellGlyph {
  final int cellX;
  final int cellY;
  final int minX;
  final int minY;
  final int maxX;
  final int maxY;
  final Color background;

  const _CellGlyph({
    required this.cellX,
    required this.cellY,
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
    required this.background,
  });
}

class ThumbnailManager {
  /// サムネイル画像の仕様のバージョン。
  /// 2: 駒文字を元の大きさの約92%に統一。
  /// 3: 盤面の背景を薄い木目の色に統一。
  /// 4: 盤面の背景色をさらに2割薄く調整。
  /// 5: 駒の視認性のため背景をさらに白めに調整。
  /// 6: 少し黄色く明るめに調整。
  /// 7: 背景色を #F4D9A3 に調整。
  /// 8: 背景色を白に戻す。
  /// 9: 背景色を #F4D9A3 に戻す。
  /// 10: 盤面の背景色を白に戻す。
  static const int thumbnailStyleVersion = 10;
  static const String _styleVersionKey = 'thumbnailStyleVersion';

  static Future<Directory> _getThumbDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    final thumbDir = Directory('${appDir.path}/thumbnails');
    if (!await thumbDir.exists()) {
      await thumbDir.create(recursive: true);
    }
    return thumbDir;
  }

  static String _fileName(int tabId, int kifId) =>
      'thumb_${tabId}_${kifId}_v$thumbnailStyleVersion.png';

  static Future<String> saveThumbnail(int tabId, int kifId, Uint8List bytes) async {
    final dir = await _getThumbDir();
    final file = File('${dir.path}/${_fileName(tabId, kifId)}');
    await file.writeAsBytes(bytes);
    await FileImage(file).evict(); // キャッシュクリア
    return file.path; 
  }

  /// 既存サムネイルの背景を盤面の木目背景色に置き換える。
  ///
  /// 現在の背景色（白・旧木目色のどちらでも）を、残りの線画を保ったまま
  /// 乗算で新しい木目色に合わせる。既に現在の木目色の画像はそのまま返し、
  /// 移行が途中で中断しても二重に色が変わらないようにする。
  static Future<Uint8List?> recolorThumbnailBackground(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      final image = frame.image;
      try {
        final width = image.width;
        final height = image.height;
        final byteData =
            await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (byteData == null) return null;
        final pixels = Uint8List.fromList(
          byteData.buffer.asUint8List(
            byteData.offsetInBytes,
            byteData.lengthInBytes,
          ),
        );

        final wood = DiagramGenerator.boardBackgroundColor;
        final wr = (wood.r * 255.0).round();
        final wg = (wood.g * 255.0).round();
        final wb = (wood.b * 255.0).round();

        // 余白の左上付近の色を元の背景色として、目的の木目色へ乗算で寄せる。
        final sample = (2 * width + 2) * 4;
        final sr = sample + 2 < pixels.length ? pixels[sample] : 255;
        final sg = sample + 2 < pixels.length ? pixels[sample + 1] : 255;
        final sb = sample + 2 < pixels.length ? pixels[sample + 2] : 255;
        if ((sr - wr).abs() <= 4 &&
            (sg - wg).abs() <= 4 &&
            (sb - wb).abs() <= 4) {
          return bytes;
        }
        final double scaleR = wr / math.max(1, sr);
        final double scaleG = wg / math.max(1, sg);
        final double scaleB = wb / math.max(1, sb);

        for (var i = 0; i < pixels.length; i += 4) {
          if (pixels[i + 3] == 0) continue;
          pixels[i] =
              math.min(255, (pixels[i] * scaleR).round());
          pixels[i + 1] =
              math.min(255, (pixels[i + 1] * scaleG).round());
          pixels[i + 2] =
              math.min(255, (pixels[i + 2] * scaleB).round());
        }

        final completer = Completer<ui.Image>();
        ui.decodeImageFromPixels(
          pixels,
          width,
          height,
          ui.PixelFormat.rgba8888,
          completer.complete,
        );
        final recolored = await completer.future;
        try {
          final output =
              await recolored.toByteData(format: ui.ImageByteFormat.png);
          if (output == null) return null;
          return output.buffer.asUint8List(
            output.offsetInBytes,
            output.lengthInBytes,
          );
        } finally {
          recolored.dispose();
        }
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  /// 旧バージョンで生成済みのサムネイルを現在の仕様にそろえる。
  ///
  /// v2 未満は駒文字サイズを目標サイズに拡大・縮小し、v3 未満は盤面の
  /// 背景を薄い木目の色に置き換える。画像形式が想定外の場合は棋譜から再生成する。
  static Future<int> migrateExistingThumbnails({
    KifDao? kifDao,
    AppSettings? settings,
  }) async {
    final appSettings = settings ?? AppSettings();
    final previousVersion = appSettings.get<int>(_styleVersionKey) ?? 0;
    if (previousVersion >= thumbnailStyleVersion) {
      return 0;
    }

    final dao = kifDao ?? KifDao();
    final kifs = await dao.getAllKifs();
    final targets = kifs
        .where((kif) => kif.imgPath != null && kif.imgPath!.isNotEmpty)
        .toList();
    if (targets.isEmpty) return 0;

    var migratedCount = 0;

    for (final kif in targets) {
      final localPath = KifFileReader.toLocalPath(kif.imgPath!);
      final file = File(localPath);
      if (!await file.exists()) continue;

      try {
        final oldBytes = await file.readAsBytes();
        Uint8List? newBytes;
        var hasNewBackground = false;

        if (previousVersion < 2) {
          newBytes = await rescaleThumbnailPng(oldBytes);
          if (newBytes == null) {
            // 再生成は現在の背景色（木目）で作られる。
            newBytes = await _regenerateFromKif(kif);
            hasNewBackground = newBytes != null;
          }
        } else {
          newBytes = oldBytes;
        }
        if (newBytes == null) continue;

        if (previousVersion < 10 && !hasNewBackground) {
          newBytes = await recolorThumbnailBackground(newBytes) ?? newBytes;
        }

        final newPath = await saveThumbnail(kif.tabId, kif.kifId, newBytes);
        if (newPath != localPath) {
          try {
            await file.writeAsBytes(newBytes);
          } catch (_) {}
        }
        await FileImage(file).evict();

        final updatedKif = KifEntity(
          id: kif.id,
          tabId: kif.tabId,
          kifId: kif.kifId,
          title: kif.title,
          detail: kif.detail,
          kifOrder: kif.kifOrder,
          kifPath: kif.kifPath,
          imgPath: newPath,
          color: kif.color,
          pendingTreeUri: kif.pendingTreeUri,
        );
        await dao.updateKif(updatedKif);
        migratedCount++;
      } catch (e) {
        debugPrint('既存サムネイルの更新に失敗しました: $e');
      }
    }

    await appSettings.set(_styleVersionKey, thumbnailStyleVersion);
    return migratedCount;
  }

  /// DiagramGenerator が生成したサムネイル画像の駒文字だけを目標比率に拡大・縮小する。
  static Future<Uint8List?> rescaleThumbnailPng(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      final image = frame.image;
      try {
        final width = image.width;
        final height = image.height;
        if (width != DiagramGenerator.totalSize.toInt() ||
            height != DiagramGenerator.totalSize.toInt()) {
          return null;
        }

        final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (byteData == null) return null;
        final pixels = byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        );

        final glyphs = _detectGlyphs(pixels, width);
        if (glyphs.isEmpty) return bytes;

        var maxGlyphHeight = 0;
        for (final glyph in glyphs) {
          final h = glyph.maxY - glyph.minY + 1;
          if (h > maxGlyphHeight) maxGlyphHeight = h;
        }

        final oldRatio = _detectOldRatio(maxGlyphHeight);
        if (oldRatio == null) return bytes;

        final factor = DiagramGenerator.pieceFontSizeRatio / oldRatio;
        if ((factor - 1.0).abs() < 0.01) return bytes;

        final margin = DiagramGenerator.margin.toInt();
        final cell = DiagramGenerator.cellSize.toInt();
        const inset = 8;

        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawImage(image, Offset.zero, Paint());

        final imagePaint = Paint()..filterQuality = FilterQuality.high;
        for (final glyph in glyphs) {
          final inner = Rect.fromLTWH(
            (margin + glyph.cellX * cell + inset).toDouble(),
            (margin + glyph.cellY * cell + inset).toDouble(),
            (cell - inset * 2).toDouble(),
            (cell - inset * 2).toDouble(),
          );
          canvas.drawRect(inner, Paint()..color = glyph.background);

          final center = Offset(
            (glyph.minX + glyph.maxX + 1) / 2.0,
            (glyph.minY + glyph.maxY + 1) / 2.0,
          );
          final destination = Rect.fromCenter(
            center: center,
            width: inner.width * factor,
            height: inner.height * factor,
          );

          canvas.save();
          canvas.clipRect(inner);
          canvas.drawImageRect(image, inner, destination, imagePaint);
          canvas.restore();
        }

        final picture = recorder.endRecording();
        final scaledImage = await picture.toImage(width, height);
        try {
          final output = await scaledImage.toByteData(
            format: ui.ImageByteFormat.png,
          );
          if (output == null) return null;
          return output.buffer.asUint8List(
            output.offsetInBytes,
            output.lengthInBytes,
          );
        } finally {
          scaledImage.dispose();
        }
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  static List<_CellGlyph> _detectGlyphs(Uint8List pixels, int width) {
    final margin = DiagramGenerator.margin.toInt();
    final cell = DiagramGenerator.cellSize.toInt();
    const inset = 8;
    final glyphs = <_CellGlyph>[];

    for (var cy = 0; cy < 9; cy++) {
      for (var cx = 0; cx < 9; cx++) {
        final left = margin + cx * cell + inset;
        final top = margin + cy * cell + inset;
        final right = margin + (cx + 1) * cell - inset;
        final bottom = margin + (cy + 1) * cell - inset;
        var minX = right;
        var minY = bottom;
        var maxX = -1;
        var maxY = -1;

        for (var py = top; py < bottom; py++) {
          for (var px = left; px < right; px++) {
            final index = (py * width + px) * 4;
            final r = pixels[index];
            final g = pixels[index + 1];
            final b = pixels[index + 2];
            final a = pixels[index + 3];
            if (a > 128 && r < 80 && g < 80 && b < 80) {
              if (px < minX) minX = px;
              if (px > maxX) maxX = px;
              if (py < minY) minY = py;
              if (py > maxY) maxY = py;
            }
          }
        }

        if (maxX < 0) continue;

        final bgIndex = ((top + 2) * width + (left + 2)) * 4;
        final background = Color.fromARGB(
          pixels[bgIndex + 3],
          pixels[bgIndex],
          pixels[bgIndex + 1],
          pixels[bgIndex + 2],
        );
        glyphs.add(_CellGlyph(
          cellX: cx,
          cellY: cy,
          minX: minX,
          minY: minY,
          maxX: maxX,
          maxY: maxY,
          background: background,
        ));
      }
    }

    return glyphs;
  }

  static double? _detectOldRatio(int maxGlyphHeight) {
    final normalized = maxGlyphHeight / DiagramGenerator.cellSize;
    // 元の0.8は最大文字高さが約0.74マス、85%(0.68)は約0.63マス、
    // 目標の0.736は約0.68マス。
    if (normalized >= 0.71) return 0.8;
    if (normalized <= 0.655) return 0.68;
    return null;
  }

  static Future<Uint8List?> _regenerateFromKif(KifEntity kif) async {
    final kifPath = kif.kifPath;
    if (kifPath == null || kifPath.isEmpty) return null;

    final content = await KifFileReader.readText(kifPath);
    if (content == null) return null;

    final tree = KifParser.decode(content);
    final uiImage = await DiagramGenerator.generate(tree.root.state);
    try {
      final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;
      return byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
    } finally {
      uiImage.dispose();
    }
  }
}
