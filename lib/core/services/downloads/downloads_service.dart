import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
    required String fileName,
    required DownloadCategory category,
    required Uint8List bytes,
  }) async {
    final service = ref.read(downloadsServiceProvider);
    final saved = await service.saveBytes(
      id: id,
      title: title,
      subtitle: subtitle,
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
