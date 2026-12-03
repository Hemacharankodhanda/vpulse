import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../features/downloads/view/pages/pdf_viewer_page.dart';
import '../../providers/core_providers.dart';
import 'downloaded_item.dart';

const String kPrefDownloadedFiles = 'pulse_downloaded_files_v1';

final downloadsServiceProvider = Provider<DownloadsService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return DownloadsService(prefs);
});

final downloadsProvider =
    AsyncNotifierProvider<DownloadsNotifier, List<DownloadedItem>>(
  DownloadsNotifier.new,
);

class DownloadsNotifier extends AsyncNotifier<List<DownloadedItem>> {
  @override
  Future<List<DownloadedItem>> build() async {
    try {
      final service = ref.watch(downloadsServiceProvider);
      return service.getAll();
    } catch (_) {
      return const [];
    }
  }

  Future<DownloadedItem> saveBytes({
    required String id,
    required String title,
    required String subtitle,
    String courseName = '',
    required String fileName,
    required DownloadCategory category,
    required Uint8List bytes,
  }) async {
    final service = ref.read(downloadsServiceProvider);
    final saved = await service.saveBytes(
      id: id,
      title: title,
      subtitle: subtitle,
      courseName: courseName,
      fileName: fileName,
      category: category,
      bytes: bytes,
    );
    final updated = await service.getAll();
    state = AsyncData(updated);
    return saved;
  }

  Future<void> deleteItem(String id) async {
    final service = ref.read(downloadsServiceProvider);
    await service.delete(id);
    final updated = await service.getAll();
    state = AsyncData(updated);
  }

  Future<void> refresh() async {
    final service = ref.read(downloadsServiceProvider);
    state = AsyncData(await service.getAll());
  }
}

class DownloadsService {
  final SharedPreferences _prefs;

  DownloadsService(this._prefs);

  static String sanitizeFileName(String raw) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    return cleaned.isEmpty ? 'document.pdf' : cleaned;
  }

  Future<Directory> _categoryDir(DownloadCategory category) async {
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory('${root.path}/pulse_downloads/${category.name}');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<List<DownloadedItem>> getAll() async {
    final raw = _prefs.getString(kPrefDownloadedFiles);
    if (raw == null || raw.isEmpty) return const [];

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final items = decoded
          .map((e) => DownloadedItem.fromJson(e as Map<String, dynamic>))
          .where((item) => item.filePath.isNotEmpty && File(item.filePath).existsSync())
          .toList()
        ..sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
      return items;
    } catch (_) {
      return const [];
    }
  }

  Future<DownloadedItem> saveBytes({
    required String id,
    required String title,
    required String subtitle,
    String courseName = '',
    required String fileName,
    required DownloadCategory category,
    required Uint8List bytes,
  }) async {
    final dir = await _categoryDir(category);
    final safeName = sanitizeFileName(fileName);
    final file = File('${dir.path}/$safeName');
    await file.writeAsBytes(bytes, flush: true);

    final existing = (await getAll()).where((e) => e.id != id).toList();
    final item = DownloadedItem(
      id: id,
      title: title,
      subtitle: subtitle,
      courseName: courseName,
      fileName: safeName,
      filePath: file.path,
      category: category,
      sizeBytes: bytes.length,
      downloadedAt: DateTime.now(),
    );

    final updated = [item, ...existing];
    await _persist(updated);
    return item;
  }

  Future<void> delete(String id) async {
    final existing = await getAll();
    final target = existing.where((e) => e.id == id).firstOrNull;
    if (target != null) {
      final file = File(target.filePath);
      if (await file.exists()) {
        await file.delete();
      }
    }
    final remaining = existing.where((e) => e.id != id).toList();
    await _persist(remaining);
  }

  /// Opens PDFs directly inside the app via [PdfViewerPage], and opens all
  /// other file formats externally via [OpenFilex] (with share fallback).
  Future<void> openItem(BuildContext context, DownloadedItem item) async {
    final file = File(item.filePath);
    if (!await file.exists()) return;

    bool isPdf = item.fileName.toLowerCase().endsWith('.pdf');
    if (!isPdf) {
      try {
        final header = await file.openRead(0, 5).fold<List<int>>(
          <int>[],
          (prev, chunk) => prev..addAll(chunk),
        );
        if (header.length >= 4 &&
            String.fromCharCodes(header.take(4)) == '%PDF') {
          isPdf = true;
        }
      } catch (_) {}
    }

    if (isPdf) {
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PdfViewerPage(item: item),
        ),
      );
      return;
    }

    final result = await OpenFilex.open(item.filePath);
    if (result.type != ResultType.done) {
      await shareOrOpen(item);
    }
  }

  Future<void> shareOrOpen(DownloadedItem item) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(item.filePath)],
        subject: item.title,
      ),
    );
  }

  Future<void> _persist(List<DownloadedItem> items) async {
    final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
    await _prefs.setString(kPrefDownloadedFiles, encoded);
  }
}
