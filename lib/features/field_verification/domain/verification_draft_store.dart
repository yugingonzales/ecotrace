import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'verification_draft.dart';

/// Persists field verification work so an interrupted session can be resumed.
class VerificationDraftStore {
  const VerificationDraftStore({this.preferences});

  final SharedPreferences? preferences;

  static const _keyPrefix = 'ecotrace.verification_draft.';

  Future<SharedPreferences> _preferences() async =>
      preferences ?? await SharedPreferences.getInstance();

  Future<VerificationDraft?> read(String treeId) async {
    final values = await _preferences();
    final raw = values.getString(_key(treeId));
    if (raw == null) return null;
    try {
      return VerificationDraft.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } on Object {
      // A corrupt draft must not prevent the user from starting a new one.
      await remove(treeId);
      return null;
    }
  }

  Future<void> write(String treeId, VerificationDraft draft) async {
    final values = await _preferences();
    await values.setString(_key(treeId), jsonEncode(draft.toJson()));
  }

  Future<void> remove(String treeId) async {
    final values = await _preferences();
    await values.remove(_key(treeId));
  }

  String _key(String treeId) => '$_keyPrefix$treeId';
}
