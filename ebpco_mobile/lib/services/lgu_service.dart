import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../core/config/app_config.dart';
import '../core/config/tenant_store.dart';
import '../theme/app_colors.dart';

/// Who this installation's municipality is, and what it looks like.
///
/// ## Why the app asks the server
///
/// Until now the brand red, the seal and the words "Municipality of Castilla,
/// Sorsogon" were compiled in. One app serving every LGU cannot do that: the
/// person who downloads it picks their municipality on first launch, and the
/// app has to look like theirs from that moment on.
///
/// `GET /lgu` already carried all of it — the API has served the name, tagline,
/// colours, seal, offices and signatories since the LGU became a settings row.
/// This is the mobile app catching up to its own backend, the same way the
/// citizen portal did.
///
/// ## Failure is quiet and non-blocking
///
/// If the call fails the app keeps the neutral defaults and carries on. Someone
/// opening the app to check whether their permit was released does not care
/// what colour the buttons are, and a branding fetch must never stand between
/// them and that answer.
class LguService extends ChangeNotifier {
  LguService._();

  static final LguService instance = LguService._();

  Color _primary = AppColors.primary500;
  Color _deep = AppColors.primary700;
  Color _accent = AppColors.gold500;
  String? _officialName;
  String? _sealUrl;
  String _cityName = '';
  String _provinceName = '';
  String _postalCode = '';
  List<String> _barangays = const [];
  bool _loaded = false;

  Color get primary => _primary;
  Color get deep => _deep;
  Color get accent => _accent;

  /// "Municipality of Castilla", or null before an LGU is known.
  String? get officialName => _officialName;
  String? get sealUrl => _sealUrl;

  /// "Castilla" — the municipality alone, for an address line.
  String get cityName => _cityName;
  String get provinceName => _provinceName;
  String get postalCode => _postalCode;

  /// The municipality's barangays, empty until they load.
  ///
  /// Not bundled per LGU: the API derives them from the configured PSGC code
  /// against the national list it ships, so there is one source for all 42,046
  /// rather than a copy inside every build of this app.
  List<String> get barangays => _barangays;

  bool get loaded => _loaded;

  /// The municipality's name as the picker recorded it — available immediately,
  /// before the branding call returns, so the first screen can already say
  /// which LGU this is.
  String? get chosenName => TenantStore.instance.name;

  /// The name to put on a screen, in order of how much it is trusted.
  ///
  /// The official name from the API first ("Municipality of Castilla"), then
  /// whatever the picker recorded, then nothing. Empty is a real answer and the
  /// callers handle it: a screen that says the wrong municipality is worse than
  /// one that names none, because a permit application goes to whoever is
  /// named.
  String get displayName => _officialName ?? TenantStore.instance.name ?? '';

  Future<void> load() async {
    final tenant = TenantStore.instance.slug;
    try {
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/lgu'),
        headers: {'X-EBPCO-Tenant': ?tenant},
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) return;
      final body = jsonDecode(response.body);
      if (body is! Map) return;

      final colours = body['colours'];
      if (colours is Map) {
        _primary = _hex(colours['primary']) ?? _primary;
        _deep = _hex(colours['deep']) ?? _deep;
        _accent = _hex(colours['accent']) ?? _accent;
      }

      final lgu = body['lgu'];
      if (lgu is Map) {
        if (lgu['officialName'] is String) _officialName = lgu['officialName'] as String;
        if (lgu['name'] is String) _cityName = lgu['name'] as String;
        if (lgu['province'] is String) _provinceName = lgu['province'] as String;
      }

      final contact = body['contact'];
      if (contact is Map && contact['zipCode'] is String) {
        _postalCode = contact['zipCode'] as String;
      }

      final seal = body['seal'];
      if (seal is Map && seal['url'] is String) {
        final url = seal['url'] as String;
        // Relative, as the API serves it — resolved against the API host, not
        // the app's own (there isn't one).
        _sealUrl = url.startsWith('http') ? url : '${AppConfig.apiBaseUrl}$url';
      }

      _loaded = true;
      notifyListeners();
      // Separate call: the barangay list is large and only the address forms
      // want it, so it does not hold up the branding every screen waits on.
      unawaited(_loadBarangays());
    } on Exception {
      // Keep the neutral defaults. Nothing is said to the user: the branding is
      // not the thing they opened the app for.
    }
  }

  Future<void> _loadBarangays() async {
    final tenant = TenantStore.instance.slug;
    try {
      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/lgu/barangays'),
        headers: {'X-EBPCO-Tenant': ?tenant},
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return;
      final body = jsonDecode(response.body);
      if (body is! List) return;
      _barangays = body.whereType<String>().toList(growable: false);
      notifyListeners();
    } on Exception {
      // The address dropdowns show no options, which is honest. Offering
      // another municipality's barangays would be worse than offering none.
    }
  }

  /// Forgets the branding. Paired with changing municipality, so the old LGU's
  /// colours and seal do not linger over the new one's data.
  void reset() {
    _primary = AppColors.primary500;
    _deep = AppColors.primary700;
    _accent = AppColors.gold500;
    _officialName = null;
    _sealUrl = null;
    _cityName = '';
    _provinceName = '';
    _postalCode = '';
    _barangays = const [];
    _loaded = false;
    notifyListeners();
  }

  /// Sets the place data as `GET /lgu` and `GET /lgu/barangays` would, so a
  /// test runs against the sample LGU preset (San Jose, Batangas) without a
  /// server. [reset] puts the neutral defaults back.
  @visibleForTesting
  void useForTest({
    String? officialName,
    String cityName = '',
    String provinceName = '',
    String postalCode = '',
    List<String> barangays = const [],
  }) {
    _officialName = officialName;
    _cityName = cityName;
    _provinceName = provinceName;
    _postalCode = postalCode;
    _barangays = List.unmodifiable(barangays);
    _loaded = true;
    notifyListeners();
  }

  /// `#1f4e8c` → Color, and anything else → null.
  ///
  /// Strict because this reaches the theme: a half-parsed colour is a screen
  /// nobody can read, and the default is always a safe answer.
  static Color? _hex(Object? value) {
    if (value is! String) return null;
    final match = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(value.trim());
    if (match == null) return null;
    return Color(int.parse('FF${match.group(1)!}', radix: 16));
  }
}
