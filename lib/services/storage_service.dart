import 'dart:io';
import 'dart:typed_data';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/video_project.dart';

/// 100% offline local persistence backed by Hive CE + local app storage.
/// Stores projects, drafts, brand kits, settings, and rendered MP4 output references.
class StorageService {
  static const String _projectsBoxName = 'reelcraft_projects';
  static const String _brandKitsBoxName = 'reelcraft_brand_kits';
  static const String _settingsBoxName = 'reelcraft_settings';
  static const String _geminiApiKeyKey = 'gemini_api_key';

  static const Uuid _uuid = Uuid();

  late final Box<Map<dynamic, dynamic>> _projectsBox;
  late final Box<Map<dynamic, dynamic>> _brandKitsBox;
  late final Box<dynamic> _settingsBox;

  Future<void> init() async {
    await Hive.initFlutter();
    _projectsBox = await Hive.openBox<Map<dynamic, dynamic>>(_projectsBoxName);
    _brandKitsBox = await Hive.openBox<Map<dynamic, dynamic>>(
      _brandKitsBoxName,
    );
    _settingsBox = await Hive.openBox<dynamic>(_settingsBoxName);

    if (_brandKitsBox.isEmpty) {
      const defaultKit = BrandKit(
        id: 'default_kit',
        name: 'Studio Light Default',
      );
      await _brandKitsBox.put(defaultKit.id, defaultKit.toMap());
    }
  }

  /// Returns all saved projects ordered by most recently updated.
  List<VideoProject> getAllProjects() {
    final projects = _projectsBox.values.map(VideoProject.fromMap).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return projects;
  }

  VideoProject? getProject(String id) {
    final raw = _projectsBox.get(id);
    if (raw == null) return null;
    return VideoProject.fromMap(raw);
  }

  Future<void> saveProject(VideoProject project) async {
    await _projectsBox.put(project.id, project.toMap());
  }

  Future<VideoProject> duplicateProject(VideoProject source) async {
    final now = DateTime.now();
    final copy = source.copyWith(
      id: _uuid.v4(),
      title: '${source.title} (Copy)',
      exportedVideoPath: null,
      createdAt: now,
      updatedAt: now,
    );
    await saveProject(copy);
    return copy;
  }

  Future<void> deleteProject(String id) async {
    final project = getProject(id);
    if (project != null) {
      // Remove orphaned rendered MP4 if it belongs to our app directory.
      final exportedPath = project.exportedVideoPath;
      if (exportedPath != null) {
        final file = File(exportedPath);
        if (await file.exists()) {
          await file.delete().catchError((_) => file);
        }
      }
    }
    await _projectsBox.delete(id);
  }

  // --- Brand Kits ---

  List<BrandKit> getBrandKits() {
    return _brandKitsBox.values.map(BrandKit.fromMap).toList();
  }

  BrandKit getActiveBrandKit() {
    final kits = getBrandKits();
    if (kits.isNotEmpty) return kits.first;
    return const BrandKit(id: 'default_kit', name: 'Studio Default');
  }

  Future<void> saveBrandKit(BrandKit kit) async {
    await _brandKitsBox.put(kit.id, kit.toMap());
  }

  // --- Local Settings (Optional BYOK Gemini API Key) ---

  String getGeminiApiKey() {
    return (_settingsBox.get(_geminiApiKeyKey) as String?)?.trim() ?? '';
  }

  Future<void> saveGeminiApiKey(String apiKey) async {
    await _settingsBox.put(_geminiApiKeyKey, apiKey.trim());
  }

  // --- Local Directories & Temp Cleanup ---

  Future<Directory> getVideosDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'reelcraft_videos'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> getAudioDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'reelcraft_audio'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> getRenderTempDirectory(String projectId) async {
    final temp = await getTemporaryDirectory();
    final dir = Directory(p.join(temp.path, 'reelcraft_render_$projectId'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Copies picked images into persistent app storage so OS temp pruning
  /// never breaks saved project drafts.
  Future<String> persistImageFile(String sourcePath, String projectId) async {
    final docs = await getApplicationDocumentsDirectory();
    final mediaDir = Directory(p.join(docs.path, 'reelcraft_media', projectId));
    if (!await mediaDir.exists()) {
      await mediaDir.create(recursive: true);
    }
    final ext = p.extension(sourcePath).isEmpty
        ? '.jpg'
        : p.extension(sourcePath);
    final fileName = '${_uuid.v4()}$ext';
    final destPath = p.join(mediaDir.path, fileName);
    await File(sourcePath).copy(destPath);
    return destPath;
  }

  /// Writes AI-generated scene image bytes into persistent local app storage.
  Future<String> persistImageBytes(
    Uint8List bytes,
    String projectId, {
    String extension = '.png',
  }) async {
    final docs = await getApplicationDocumentsDirectory();
    final mediaDir = Directory(p.join(docs.path, 'reelcraft_media', projectId));
    if (!await mediaDir.exists()) {
      await mediaDir.create(recursive: true);
    }
    final normalizedExt = extension.startsWith('.') ? extension : '.$extension';
    final fileName = '${_uuid.v4()}$normalizedExt';
    final destPath = p.join(mediaDir.path, fileName);
    await File(destPath).writeAsBytes(bytes, flush: true);
    return destPath;
  }

  /// Cleans up temporary rendering artifacts after export finishes or cancels.
  Future<void> cleanupRenderTemp(String projectId) async {
    final temp = await getTemporaryDirectory();
    final dir = Directory(p.join(temp.path, 'reelcraft_render_$projectId'));
    if (await dir.exists()) {
      await dir.delete(recursive: true).catchError((_) => dir);
    }
  }
}
