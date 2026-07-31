import 'package:flutter/foundation.dart';

import '../../../../core/services/local_security_service.dart';
import '../../../../domain/models/blacklist_item.dart';

class BlacklistViewModel extends ChangeNotifier {
  BlacklistViewModel({required LocalSecurityService localSecurity})
      : _localSecurity = localSecurity {
    load();
  }

  final LocalSecurityService _localSecurity;

  List<BlacklistItem> _items = [];
  bool _loading = true;
  String? _error;

  List<BlacklistItem> get items => _items;
  bool get loading => _loading;
  String? get error => _error;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _items = await _localSecurity.getBlacklist();
      _loading = false;
    } catch (e) {
      _error = e.toString();
      _loading = false;
    }
    notifyListeners();
  }

  Future<void> remove(String id) async {
    try {
      await _localSecurity.removeBlacklist(id);
      _items.removeWhere((item) => item.id == id);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }
}
