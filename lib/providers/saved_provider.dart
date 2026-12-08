import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Saved report IDs, kept on the phone with shared_preferences (F8).
///
/// Reading or writing the phone storage can fail. Then [error] holds a
/// message for the screen, and a failed [toggle] is undone, so the app
/// never shows a change that was not really saved.
class SavedProvider extends ChangeNotifier {
  /// [storage] opens the phone storage. The app uses the real
  /// shared_preferences; tests can pass one that fails.
  SavedProvider({Future<SharedPreferences> Function()? storage})
      : _storage = storage ?? SharedPreferences.getInstance;

  static const String _key = 'saved_report_ids';

  final Future<SharedPreferences> Function() _storage;
  final Set<String> _ids = {};
  bool _isLoaded = false;
  String? _error;

  Set<String> get ids => Set.unmodifiable(_ids);
  bool isSaved(String id) => _ids.contains(id);

  /// True once [load] has finished, even if it failed.
  bool get isLoaded => _isLoaded;

  /// What went wrong in the last [load] or [toggle], or null if it worked.
  String? get error => _error;

  /// Reads the saved IDs from the phone.
  Future<void> load() async {
    try {
      final prefs = await _storage();
      final saved = prefs.getStringList(_key) ?? const <String>[];
      _ids
        ..clear()
        ..addAll(saved);
      _error = null;
    } catch (_) {
      _error = 'Could not read your saved reports on this phone.';
    }
    _isLoaded = true;
    notifyListeners();
  }

  /// Saves [id], or removes it if it is already saved.
  ///
  /// The change shows at once. If it cannot be written to the phone, it is
  /// undone and [error] says what failed.
  Future<void> toggle(String id) async {
    final wasSaved = _ids.contains(id);
    if (wasSaved) {
      _ids.remove(id);
    } else {
      _ids.add(id);
    }
    _error = null;
    notifyListeners();

    try {
      final prefs = await _storage();
      final written = await prefs.setStringList(_key, _ids.toList());
      if (!written) throw Exception('The phone did not save the list.');
    } catch (_) {
      // Put it back the way it was.
      if (wasSaved) {
        _ids.add(id);
      } else {
        _ids.remove(id);
      }
      _error = wasSaved
          ? 'Could not remove the report. Try again.'
          : 'Could not save the report. Try again.';
      notifyListeners();
    }
  }
}
