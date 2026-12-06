import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/citizen_api.dart';
import '../../core/api/problem.dart';
import '../../domain/dates.dart';
import '../../domain/display.dart';
import '../../domain/lgu_place.dart';
import '../../domain/lgu_contact.dart';
import '../../domain/person_name.dart';
import '../../domain/status_map.dart';
import '../../services/session_service.dart';
import '../../services/status_map_loader.dart';
import '../../theme/app_typography.dart';
import '../../theme/soft_widget.dart';
import '../../widgets/soft_card.dart';
import '../../widgets/soft_chrome.dart';
import '../../widgets/soft_page.dart';
import '../../widgets/message_bar.dart';

/// `PATCH /me` — `null` clears a field, an omitted key leaves it alone,
/// same rule the web portal's `buildRectification` enforces. Only the
/// fields the server actually lets a citizen correct are editable here;
/// dateOfBirth/sex/civilStatus/nationality stay read-only, matching
/// `profile.page.ts`'s own "contact MEO to correct these four" notice.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _firstName;
  late final TextEditingController _middleName;
  late final TextEditingController _lastName;
  late final TextEditingController _mobile;
  late final TextEditingController _street;
  late final TextEditingController _postal;
  late String _suffix;
  String? _barangay;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = context.read<SessionService>().profile;
    _firstName = TextEditingController(text: p?.firstName ?? '');
    _middleName = TextEditingController(text: p?.middleName ?? '');
    _lastName = TextEditingController(text: p?.lastName ?? '');
    _suffix = suffixOptionOf(p?.suffix);
    // Shown "0917 123 4567" (EV-18); any PH shape may be typed back.
    _mobile = TextEditingController(text: p?.mobileNumber == null ? '' : formatMobile(p!.mobileNumber));
    _street = TextEditingController(text: p?.street ?? '');
    _postal = TextEditingController(text: p?.postalCode ?? '');
    _barangay = p?.barangay;
    // The suffix select needs the standards-round server (the status map says).
    StatusMapLoader.instance.ensure();
  }

  @override
  void dispose() {
    for (final c in [_firstName, _middleName, _lastName, _mobile, _street, _postal]) {
      c.dispose();
    }
    super.dispose();
  }

  /// The portal's `buildRectification`: only what changed is sent; a required
  /// field left blank is ignored, an emptied optional field is sent as null
  /// (clears it) only if something was there before.
  Map<String, dynamic> _buildPatch() {
    final p = context.read<SessionService>().profile;
    final patch = <String, dynamic>{};
    void required(String key, String next, String? before) {
      if (next.isNotEmpty && next != (before ?? '')) patch[key] = next;
    }

    void clearable(String key, String next, String? before) {
      if (next.isEmpty) {
        if (before != null && before.isNotEmpty) patch[key] = null;
      } else if (next != before) {
        patch[key] = next;
      }
    }

    // Names go as typed, trimmed: the server normalises them (the app never re-cases a name).
    required('firstName', namePart(_firstName.text), p?.firstName);
    required('lastName', namePart(_lastName.text), p?.lastName);
    // The same number written another way is no change (ED-09); a new one goes as 09XXXXXXXXX.
    final mobileText = _mobile.text.trim();
    final mobile = normaliseMobile(mobileText);
    if (mobileText.isNotEmpty && (mobile ?? mobileText) != (normaliseMobile(p?.mobileNumber) ?? p?.mobileNumber ?? '')) {
      patch['mobileNumber'] = mobile ?? mobileText;
    }
    clearable('middleName', namePart(_middleName.text), p?.middleName);
    // An older server refuses the field: only sent when the status map came from the server.
    if (StatusMap.instance.fromServer) clearable('suffix', suffixValueOf(_suffix) ?? '', p?.suffix);
    clearable('street', _street.text.trim(), p?.street);
    clearable('barangay', _barangay ?? '', p?.barangay);
    clearable('city', lguCity, p?.city);
    clearable('province', lguProvince, p?.province);
    clearable('postalCode', _postal.text.trim(), p?.postalCode);
    return patch;
  }

  Future<void> _save() async {
    final patch = _buildPatch();
    final postal = patch['postalCode'];
    final mobile = patch['mobileNumber'];
    if (postal is String && !RegExp(r'^[0-9]{4}$').hasMatch(postal)) {
      setState(() => _error = 'A Philippine postal code is four digits.');
      return;
    }
    if (mobile is String && normaliseMobile(mobile) == null) {
      setState(() => _error = mobileProblem);
      return;
    }
    if (patch.isEmpty) {
      setState(() => _error = null);
      ScaffoldMessenger.of(context).showSnackBar(messageBar('Nothing to correct — those details are already on file.'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await CitizenApi.instance.patchMe(patch);
      if (!mounted) return;
      await context.read<SessionService>().refreshProfile();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(messageBar('Sent to the Municipality.'));
      Navigator.of(context).pop();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.citizenMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String label, TextEditingController controller, {TextInputType? keyboardType, String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SoftFieldLabel(label),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            style: SoftType.field,
            decoration: hint == null ? null : InputDecoration(hintText: hint),
          ),
        ],
      ),
    );
  }

  /// One "On record" row: "—" when nothing is recorded (EV-17).
  Widget _heldRow(String label, String shown) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Expanded(child: Text(label, style: SoftType.cellLabel.copyWith(fontSize: 13))),
          Text(shown, style: SoftType.cellValue),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<SessionService>().profile;
    return SoftPageScaffold(
      title: 'Edit Profile',
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field('First name', _firstName),
            _field('Middle name', _middleName),
            _field('Last name', _lastName),
            ListenableBuilder(
              listenable: StatusMap.instance,
              builder: (context, _) => !StatusMap.instance.fromServer
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SoftFieldLabel('Suffix'),
                          DropdownButtonFormField<String>(
                            initialValue: _suffix,
                            isExpanded: true,
                            borderRadius: BorderRadius.circular(SoftRadius.md),
                            items: [
                              for (final option in {...suffixOptions, _suffix})
                                DropdownMenuItem(value: option, child: Text(option)),
                            ],
                            onChanged: (v) => setState(() => _suffix = v ?? noSuffix),
                          ),
                        ],
                      ),
                    ),
            ),
            const SoftFieldLabel('Email (cannot be changed)'),
            TextField(controller: TextEditingController(text: p?.email ?? ''), enabled: false, style: SoftType.field.copyWith(color: SoftColors.muted)),
            const SizedBox(height: 16),
            _field('Mobile number', _mobile, keyboardType: TextInputType.phone, hint: mobileHint),
            _field('Street address', _street),
            const SoftFieldLabel('Barangay'),
            DropdownButtonFormField<String>(
              initialValue: lguBarangays.contains(_barangay) ? _barangay : null,
              isExpanded: true,
              borderRadius: BorderRadius.circular(SoftRadius.md),
              items: lguBarangays.map((b) => DropdownMenuItem(value: b, child: Text(b))).toList(),
              onChanged: (v) => setState(() => _barangay = v),
            ),
            const SizedBox(height: 16),
            _field('Postal code', _postal, keyboardType: TextInputType.number),
            const SizedBox(height: 4),
            const SoftSectionHeader(title: 'On record'),
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _heldRow('Date of birth', formatDate(p?.dateOfBirth)),
                  const Divider(height: 1, color: SoftColors.line),
                  _heldRow('Sex', orDash(p?.sex)),
                  const Divider(height: 1, color: SoftColors.line),
                  _heldRow('Civil status', orDash(p?.civilStatus)),
                  const Divider(height: 1, color: SoftColors.line),
                  _heldRow('Nationality', orDash(p?.nationality)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'To correct any of these four, contact the ${municipalEngineer.shortName}'
              '${municipalEngineer.mobile == null ? '' : ' on ${municipalEngineer.mobile}'}.',
              style: SoftType.cellLabel.copyWith(fontSize: 13),
            ),
            const SizedBox(height: 20),
            if (_error != null) ...[
              Text(_error!, style: AppTypography.error),
              const SizedBox(height: 14),
            ],
            const SizedBox(height: 10),
            SoftPillButton(label: 'Save Changes', busy: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
