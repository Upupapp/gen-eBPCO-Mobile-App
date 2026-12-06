import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../core/config/app_config.dart';
import '../core/config/tenant_store.dart';
import '../theme/app_colors.dart';

/// One of the LGU's offices as `GET /lgu` serves it (`offices.<key>`): the
/// name every screen and paper prints, its short form, and how to reach it.
/// Blank strings are "not published"; the screens leave them out.
class LguOfficeInfo {
  final String name;
  final String shortName;
  final String email;
  final String phone;
  final String hours;
  final String address;

  const LguOfficeInfo({
    required this.name,
    this.shortName = '',
    this.email = '',
    this.phone = '',
    this.hours = '',
    this.address = '',
  });

  static LguOfficeInfo? fromJson(Object? json) {
    if (json is! Map) return null;
    String text(String key) => json[key] is String ? (json[key] as String).trim() : '';
    final name = text('name');
    if (name.isEmpty) return null;
    return LguOfficeInfo(
      name: name,
      shortName: text('shortName'),
      email: text('email'),
      phone: text('phone'),
      hours: text('hours'),
      address: text('address'),
    );
  }
}

/// Who this installation's municipality is, and what it looks like.
///
/// ## Why the app asks the server
///
/// The brand colour, the seal, the town's name, its offices and its blank
/// forms used to be compiled in for a single LGU. One app serving every LGU
/// cannot do that: the person who downloads it picks their municipality on
/// first launch, and the app has to look like theirs from that moment on.
///
/// `GET /lgu` carries all of it: the name, tagline, colours, seal, photo,
/// contact details, offices, signatories and uploaded forms, since the LGU
/// became a settings row. This is the mobile app reading its own backend, the
/// same way the citizen portal does.
///
/// ## Failure is quiet and non-blocking
///
/// If the call fails the app keeps the neutral defaults and carries on. Someone
/// opening the app to check whether their permit was released does not care
/// what colour the buttons are, and a branding fetch must never stand between
/// them and that answer. Where a fact is missing (no seal, no photo, no office
/// email), the screens show a neutral picture or leave the line out: never
/// another LGU's.
class LguService extends ChangeNotifier {
  LguService._();

  static final LguService instance = LguService._();

  Color _primary = AppColors.primary500;
  Color _deep = AppColors.primary700;
  Color _accent = AppColors.gold500;
  String? _officialName;
  String? _sealUrl;
  String? _photoUrl;
  String _cityName = '';
  String _provinceName = '';
  String _postalCode = '';
  String _contactAddress = '';
  String _contactPhone = '';
  String _contactEmail = '';
  Map<String, LguOfficeInfo> _offices = const {};
  Map<String, String> _forms = const {};
  List<String> _barangays = const [];
  bool _loaded = false;

  Color get primary => _primary;
  Color get deep => _deep;
  Color get accent => _accent;

  /// "Municipality of San Jose", or null before an LGU is known.
  String? get officialName => _officialName;

  /// The LGU's seal and photo (absolute URLs), or null when it set none: the
  /// screens then show the neutral eBPCO mark or a plain branded panel.
  String? get sealUrl => _sealUrl;
  String? get photoUrl => _photoUrl;

  /// "San Jose" — the municipality alone, for an address line.
  String get cityName => _cityName;

  /// "Batangas" — the province's name.
  String get provinceName => _provinceName;
  String get postalCode => _postalCode;

  /// The LGU's published address, phone and email (`contact`); blank when
  /// not published.
  String get contactAddress => _contactAddress;
  String get contactPhone => _contactPhone;
  String get contactEmail => _contactEmail;

  /// The office under [key] (obo, zoning, fire, health, treasury, mayor), or
  /// null before `GET /lgu` has named it.
  LguOfficeInfo? office(String key) => _offices[key];

  /// The LGU's uploaded blank form for a permit type (the settings' form key,
  /// e.g. "Electrical Permit"), as an absolute URL, or null when it uploaded none.
  String? formUrl(String key) => _forms[key];

  /// The header every call to this LGU's files carries (the API is one host
  /// for every municipality; the header says which one).
  Map<String, String> get requestHeaders {
    final tenant = TenantStore.instance.slug;
    return {'X-EBPCO-Tenant': ?tenant};
  }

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
  /// The official name from the API first ("Municipality of San Jose"), then
  /// whatever the picker recorded, then nothing. Empty is a real answer and the
  /// callers handle it: a screen that says the wrong municipality is worse than
  /// one that names none, because a permit application goes to whoever is
  /// named.
  String get displayName => _officialName ?? TenantStore.instance.name ?? '';

  Future<void> load() async {
    try {
      final response = await http
          .get(Uri.parse('${AppConfig.apiBaseUrl}/lgu'), headers: requestHeaders)
          .timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) return;
      final body = jsonDecode(response.body);
      if (body is! Map) return;
      _apply(body);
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

  /// Reads a `GET /lgu` answer. Anything missing or of the wrong shape keeps
  /// its neutral default.
  void _apply(Map<dynamic, dynamic> body) {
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
      // `{code, name}` from the national list; a bare string is read too.
      final province = lgu['province'];
      if (province is String) _provinceName = province;
      if (province is Map && province['name'] is String) _provinceName = province['name'] as String;
    }

    final contact = body['contact'];
    if (contact is Map) {
      String text(String key) => contact[key] is String ? (contact[key] as String).trim() : '';
      _postalCode = text('zipCode');
      _contactAddress = text('address');
      _contactPhone = text('phone');
      _contactEmail = text('email');
    }

    _sealUrl = _fileUrl(body['seal']);
    _photoUrl = _fileUrl(body['photo']);

    final offices = body['offices'];
    if (offices is Map) {
      _offices = {
        for (final entry in offices.entries)
          if (entry.key is String) entry.key as String: ?LguOfficeInfo.fromJson(entry.value),
      };
    }

    final forms = body['forms'];
    if (forms is Map) {
      _forms = {
        for (final entry in forms.entries)
          if (entry.key is String) entry.key as String: ?_fileUrl(entry.value),
      };
    }
  }

  /// `{url: "/lgu/seal?v=…"}` → an absolute URL. Relative, as the API serves
  /// it — resolved against the API host, not the app's own (there isn't one).
  static String? _fileUrl(Object? file) {
    if (file is! Map || file['url'] is! String) return null;
    final url = (file['url'] as String).trim();
    if (url.isEmpty) return null;
    return url.startsWith('http') ? url : '${AppConfig.apiBaseUrl}$url';
  }

  Future<void> _loadBarangays() async {
    try {
      final response = await http
          .get(Uri.parse('${AppConfig.apiBaseUrl}/lgu/barangays'), headers: requestHeaders)
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return;
      final body = jsonDecode(response.body);
      if (body is! List) return;
      _barangays = _barangayNames(body);
      notifyListeners();
    } on Exception {
      // The address dropdowns show no options, which is honest. Offering
      // another municipality's barangays would be worse than offering none.
    }
  }

  /// The names in a `GET /lgu/barangays` answer: `[{code, name}]` from the
  /// national list (bare strings are read too).
  static List<String> _barangayNames(List<dynamic> body) => [
        for (final item in body)
          if (item is String && item.trim().isNotEmpty)
            item.trim()
          else if (item is Map && item['name'] is String && (item['name'] as String).trim().isNotEmpty)
            (item['name'] as String).trim(),
      ];

  /// Forgets the branding. Paired with changing municipality, so the old LGU's
  /// colours and seal do not linger over the new one's data.
  void reset() {
    _primary = AppColors.primary500;
    _deep = AppColors.primary700;
    _accent = AppColors.gold500;
    _officialName = null;
    _sealUrl = null;
    _photoUrl = null;
    _cityName = '';
    _provinceName = '';
    _postalCode = '';
    _contactAddress = '';
    _contactPhone = '';
    _contactEmail = '';
    _offices = const {};
    _forms = const {};
    _barangays = const [];
    _loaded = false;
    notifyListeners();
  }

  /// Sets the LGU as `GET /lgu` ([body], read the same way) and
  /// `GET /lgu/barangays` would, so a test runs against the sample LGU preset
  /// (San Jose, Batangas) without a server. [reset] puts the neutral defaults
  /// back.
  @visibleForTesting
  void useForTest({
    String? officialName,
    String cityName = '',
    String provinceName = '',
    String postalCode = '',
    List<String> barangays = const [],
    Map<String, dynamic>? body,
  }) {
    if (body != null) _apply(body);
    _officialName = officialName ?? _officialName;
    if (cityName.isNotEmpty) _cityName = cityName;
    if (provinceName.isNotEmpty) _provinceName = provinceName;
    if (postalCode.isNotEmpty) _postalCode = postalCode;
    _barangays = List.unmodifiable(barangays);
    _loaded = true;
    notifyListeners();
  }

  /// Reads a `GET /lgu/barangays` answer as [load] does (tests).
  @visibleForTesting
  static List<String> barangayNamesOf(List<dynamic> body) => _barangayNames(body);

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
