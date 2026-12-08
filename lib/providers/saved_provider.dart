import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Saved report IDs, kept on the phone with shared_preferences (F8).
///
/// Each account has its own list, so the next person who signs in on the
/// same phone does not see it. main.dart calls [setUser] on every sign-in
/// and sign-out.
///
/// Reading or writing the phone storage can fail. Then [error] holds a
/// message for the screen, and a failed [toggle] is undone, so the app
/// never shows a change that was not really saved.
class SavedProvider extends ChangeNotifier {
  /// [storage] opens the phone storage. The app uses the real
  /// shared_preferences; tests can pass one that fails.
  SavedProvider({Future<SharedPreferences> Function()? storage})
      : _storage = storage ?? SharedPreferences.getInstance;

  /// One list for the whole phone, as the app stored it before each account
  /// had its own. It is used when no user is set (in tests).
  static const String _phoneKey = 'saved_report_ids';

  final Future<SharedPreferences> Function() _storage;
  final Set<String> _ids = {};
  String? _userId;
  bool _isLoaded = false;
  String? _error;

  static String _keyFor(String? userId) =>
      userId == null ? _phoneKey : '${_phoneKey}_$userId';

  Set<String> get ids => Set.unmodifiable(_ids);
  bool isSaved(String id) => _ids.contains(id);

  /// True once [load] has finished, even if it failed.
  bool get isLoaded => _isLoaded;

  /// What went wrong in the last [load] or [toggle], or null if it worked.
  String? get error => _error;

  /// Shows the list of [userId], or nothing after sign-out (null).
  Future<void> setUser(String? userId) async {
    if (userId == _userId) return;
    _userId = userId;
    _ids.clear();
    _error = null;
    _isLoaded = false;
    notifyListeners();
    if (userId != null) await load();
  }

  /// Reads the saved IDs from the phone.
  Future<void> load() async {
    final userId = _userId;
    final key = _keyFor(userId);
    try {
      final prefs = await _storage();
      // The first account that signs in after the update keeps the list
      // that was saved for the whole phone.
      if (userId != null &&
          !prefs.containsKey(key) &&
          prefs.containsKey(_phoneKey)) {
        await prefs.setStringList(
            key, prefs.getStringList(_phoneKey) ?? const <String>[]);
        await prefs.remove(_phoneKey);
      }
      final saved = prefs.getStringList(key) ?? const <String>[];
      if (userId != _userId) return; // signed in as someone else meanwhile
      _ids
        ..clear()
        ..addAll(saved);
      _error = null;
    } catch (_) {
      if (userId != _userId) return;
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
    final userId = _userId;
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
      if (userId != _userId) return; // signed out meanwhile
      final written = await prefs.setStringList(_keyFor(userId), _ids.toList());
      if (!written) throw Exception('The phone did not save the list.');
    } catch (_) {
      if (userId != _userId) return;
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
