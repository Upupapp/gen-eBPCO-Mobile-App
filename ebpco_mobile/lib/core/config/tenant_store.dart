import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Which municipality this installation is applying to.
///
/// ## Why this exists
///
/// One app, one store listing, every municipality. `AppConfig.apiBaseUrl` is
/// still compiled in and still correct, because with one schema per tenant
/// there is a single API serving all of them -- what varies is not where to
/// call but *who the caller is about*, and that cannot be known at build time.
///
/// So the app asks on first launch and remembers the answer. It travels on
/// every request as a header the API treats as a hint: it chooses which
/// branding to serve and which schema to look an account up in. From sign-in
/// onwards the access token carries its own tenant claim and the API refuses a
/// header that disagrees with it -- so a tampered value cannot read another
/// municipality's data, it just fails to find the account.
///
/// ## Secure storage, and a memory cache in front of it
///
/// Not because the slug is a secret -- it is in every URL -- but because it
/// belongs with the session it scopes, and clearing one must clear the other.
/// Reading it is on the path of every request, including the once-a-second live
/// update poll, so the value is held in memory after the first read; the
/// platform keychain is not something to touch at 1 Hz.
class TenantStore {
  TenantStore._();

  /// A single instance, because the memory cache below is only useful if
  /// everyone shares it.
  static final TenantStore instance = TenantStore._();

  static const _slugKey = 'ebpco_tenant_slug';
  static const _nameKey = 'ebpco_tenant_name';

  final _storage = const FlutterSecureStorage();

  String? _slug;
  String? _name;
  bool _loaded = false;

  /// The chosen municipality's subdomain label, or null if none has been chosen.
  String? get slug => _slug;

  /// Its display name, for the screens that say which LGU this is.
  String? get name => _name;

  bool get hasChosen => _slug != null;

  /// Reads the stored choice once, at startup, before the first screen.
  Future<void> restore() async {
    if (_loaded) return;
    try {
      _slug = await _storage.read(key: _slugKey);
      _name = await _storage.read(key: _nameKey);
    } on Exception {
      // A keychain that cannot be read leaves the app in the "not chosen yet"
      // state, which shows the picker again. Annoying once; never wrong.
      _slug = null;
      _name = null;
    }
    _loaded = true;
  }

  Future<void> choose({required String slug, required String name}) async {
    _slug = slug;
    _name = name;
    _loaded = true;
    try {
      await _storage.write(key: _slugKey, value: slug);
      await _storage.write(key: _nameKey, value: name);
    } on Exception {
      // Held in memory for this run. The picker reappears next launch, which is
      // better than refusing to let someone past it now.
    }
  }

  /// Forgets the choice. Used by "change municipality" in Settings.
  ///
  /// The caller must also drop the session: an access token is minted for one
  /// tenant and is worthless -- and refused -- against another.
  Future<void> clear() async {
    _slug = null;
    _name = null;
    try {
      await _storage.delete(key: _slugKey);
      await _storage.delete(key: _nameKey);
    } on Exception {
      // The in-memory value is already gone, which is what every read checks.
    }
  }
}
