import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/api/citizen_api.dart';
import '../../core/api/problem.dart';
import '../../domain/dates.dart';
import '../../domain/display.dart';
import '../../domain/lgu_place.dart';
import '../../domain/password_policy.dart';
import '../../domain/person_name.dart';
import '../../domain/status_map.dart';
import '../../services/session_service.dart';
import '../../services/status_map_loader.dart';
import '../../theme/app_typography.dart';
import '../../theme/soft_widget.dart';
import '../../widgets/password_checklist.dart';
import '../../widgets/soft_chrome.dart';
import '../../widgets/soft_page.dart';
import '../../widgets/valid_id_form.dart';
import '../profile/legal_screen.dart';
import 'registration_success_screen.dart';

/// Sign Up → Enter Required Information → Create Account, the same as the
/// citizen portal's `register.page.ts`: Personal, Contact (incl. real email
/// verification), Valid ID, Security. The "Applicant type" step (2026-10-21)
/// was dropped on 4 Nov 2026 (owner): every application asks "Applying as"
/// itself, which is the answer that counts. With the portal's
/// rules: 18+ on the Manila day, a PH mobile in any shape (sent 09XXXXXXXXX),
/// 4-digit postal code, the server's password
/// policy, Terms and Privacy both agreed, and the portal's escape hatch when
/// the Municipality cannot send a verification code at all.
///
/// Creating the account also signs in and sends the valid ID, so the account
/// is waiting for verification right away. A business is never required.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  int _step = 1;
  String? _error;
  final _scroll = ScrollController();

  /// Every step change starts at the top with no leftover error.
  void _goTo(int step) {
    setState(() {
      _step = step;
      _error = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
  }
  bool _submitting = false;

  // Step 2 — Personal
  final _firstName = TextEditingController();
  final _middleName = TextEditingController();
  final _lastName = TextEditingController();
  String _suffix = noSuffix;
  DateTime? _dob;
  String? _sex;
  String? _civilStatus;
  String _nationality = 'Filipino';
  final _otherNationality = TextEditingController();

  // Step 3 — Contact
  final _email = TextEditingController();
  final _mobile = TextEditingController();
  final _street = TextEditingController();
  String? _barangay;
  final _postal = TextEditingController(text: lguPostalCode);
  final _code = TextEditingController();
  bool _codeSent = false;
  bool _emailVerified = false;
  bool _sendingCode = false;
  bool _confirmingCode = false;
  String? _codeNotice;
  String? _codeError;
  String? _skipVerification;
  String _verifiedFor = '';

  // Step 4 — Valid ID
  final _validId = ValidIdDraft();

  // Step 5 — Security
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _obscure = true;
  bool _obscureConfirm = true;
  bool _acceptedTerms = false;
  bool _acceptedPrivacy = false;

  @override
  void initState() {
    super.initState();
    _email.addListener(_onEmailEdited);
    _password.addListener(() => setState(() {}));
    // The suffix and the newer civil statuses need the standards-round
    // server; the status map says whether it is there.
    StatusMapLoader.instance.ensure();
  }

  @override
  void dispose() {
    _scroll.dispose();
    for (final c in [
      _firstName, _middleName, _lastName, _otherNationality, _email, _mobile, _street, _postal, _code, _password, _confirmPassword,
    ]) {
      c.dispose();
    }
    _validId.dispose();
    super.dispose();
  }

  /// A code belongs to the address it was sent to — editing the email after
  /// sending or confirming resets verification, as on the portal.
  void _onEmailEdited() {
    // Compared lower-cased (ED-11): the same address in other capitals is the same address.
    if ((_codeSent || _emailVerified || _skipVerification != null) && normaliseEmail(_email.text) != _verifiedFor) {
      setState(() {
        _codeSent = false;
        _emailVerified = false;
        _code.clear();
        _codeNotice = null;
        _codeError = null;
        _skipVerification = null;
      });
    }
  }

  /// Age on today's Manila date, as the server counts it.
  int _ageFrom(DateTime dob) {
    final now = manilaTodayDate();
    var age = now.year - dob.year;
    if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) age -= 1;
    return age;
  }

  void _afterPersonal() {
    if (_firstName.text.trim().isEmpty ||
        _lastName.text.trim().isEmpty ||
        _dob == null ||
        _sex == null ||
        _civilStatus == null) {
      setState(() => _error = 'Please complete all required fields.');
      return;
    }
    if (_ageFrom(_dob!) < 18) {
      setState(() => _error = 'You must be at least 18 years old to register.');
      return;
    }
    if (_nationality == 'Other' && _otherNationality.text.trim().isEmpty) {
      setState(() => _error = 'Please specify your nationality.');
      return;
    }
    _goTo(2);
  }

  Future<void> _sendCode() async {
    final email = normaliseEmail(_email.text);
    if (!_emailPattern.hasMatch(email)) {
      setState(() => _codeError = 'Please enter a valid email address.');
      return;
    }
    setState(() {
      _sendingCode = true;
      _codeError = null;
      _codeNotice = null;
      _error = null;
    });
    try {
      final result = await CitizenApi.instance.requestEmailVerification(email);
      if (!mounted) return;
      setState(() {
        _verifiedFor = email;
        if (result.kind == 'sent') {
          _codeSent = true;
          _skipVerification = null;
          _codeNotice = 'A 6-digit code was sent. It expires in a few minutes.';
        } else if (result.kind == 'too-soon') {
          _codeSent = true;
          _codeNotice = result.detail;
        } else {
          _codeSent = false;
          _skipVerification =
              '${result.detail} You can continue without verifying now, and verify this email later from your Profile.';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _verifiedFor = email;
        _skipVerification = 'Could not reach the Municipality’s system to send a code. '
            'You can continue without verifying now, and verify this email later from your Profile.';
      });
    } finally {
      if (mounted) setState(() => _sendingCode = false);
    }
  }

  Future<void> _confirmCode() async {
    if (!RegExp(r'^\d{6}$').hasMatch(_code.text.trim())) {
      setState(() => _codeError = 'Enter the 6-digit code exactly as sent.');
      return;
    }
    setState(() {
      _confirmingCode = true;
      _codeError = null;
      _codeNotice = null;
    });
    try {
      await CitizenApi.instance.confirmEmailVerification(normaliseEmail(_email.text), _code.text.trim());
      if (!mounted) return;
      setState(() {
        _emailVerified = true;
        _codeSent = false;
        _code.clear();
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _codeError = e.citizenMessage);
    } finally {
      if (mounted) setState(() => _confirmingCode = false);
    }
  }

  void _afterContact() {
    final missing = <(bool, String)>[
      (_email.text.trim().isEmpty, 'Email'),
      (_mobile.text.trim().isEmpty, 'Mobile number'),
      (_street.text.trim().isEmpty, 'House number / street'),
      (_barangay == null, 'Barangay'),
      (_postal.text.trim().isEmpty, 'Postal code'),
    ];
    final firstMissing = missing.where((m) => m.$1).firstOrNullValue;
    if (firstMissing != null) {
      setState(() => _error = '${firstMissing.$2} is required.');
      return;
    }
    if (!_emailPattern.hasMatch(_email.text.trim())) {
      setState(() => _error = 'Please enter a valid email address.');
      return;
    }
    // Any way a PH mobile is written (ED-09); sent as 09XXXXXXXXX.
    if (normaliseMobile(_mobile.text) == null) {
      setState(() => _error = mobileProblem);
      return;
    }
    if (!RegExp(r'^\d{4}$').hasMatch(_postal.text.trim())) {
      setState(() => _error = 'Postal code must be exactly 4 digits.');
      return;
    }
    if (!_emailVerified && _codeSent && _skipVerification == null) {
      setState(() => _error = 'Please confirm the code sent to your email, or use Resend Code if it did not arrive.');
      return;
    }
    _goTo(3);
  }

  void _afterValidId() {
    final problem = _validId.problem;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    _goTo(4);
  }

  PasswordContext get _passwordContext =>
      PasswordContext(email: normaliseEmail(_email.text), firstName: _firstName.text.trim(), lastName: _lastName.text.trim());

  Future<void> _submit() async {
    final rejection = firstPasswordRejectionMessage(_password.text, _passwordContext);
    if (rejection != null) {
      setState(() => _error = rejection);
      return;
    }
    if (_password.text != _confirmPassword.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    if (!_acceptedTerms || !_acceptedPrivacy) {
      setState(() => _error = 'You must agree to the Terms & Conditions and Privacy Policy.');
      return;
    }
    final session = context.read<SessionService>();
    final email = normaliseEmail(_email.text);
    final password = _password.text;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await CitizenApi.instance.register(
        firstName: namePart(_firstName.text),
        middleName: namePart(_middleName.text).isEmpty ? null : namePart(_middleName.text),
        lastName: namePart(_lastName.text),
        // An older server refuses the field; the select is only offered when the server has it.
        suffix: StatusMap.instance.fromServer ? suffixValueOf(_suffix) : null,
        dateOfBirth: isoDay(_dob!),
        sex: _sex!,
        civilStatus: _civilStatus!,
        nationality: _nationality == 'Other' ? _otherNationality.text.trim() : _nationality,
        email: email,
        mobileNumber: normaliseMobile(_mobile.text)!,
        street: _street.text.trim(),
        barangay: _barangay!,
        city: lguCity,
        province: lguProvince,
        postalCode: _postal.text.trim(),
        password: password,
      );
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.citizenMessage;
        _submitting = false;
      });
      return;
    }

    // Then sign in with the same email and password and send the ID, so the
    // account is waiting for verification at once. Neither failing fails
    // sign-up: the success screen says to sign in and upload the ID under
    // Profile instead. Nothing here says whether the email was already in
    // use; the server answers registration the same way either way.
    var signedIn = false;
    var idSent = false;
    try {
      signedIn = await session.login(email, password);
      if (signedIn) {
        await session.submitVerification(
          idType: _validId.idType!,
          idNumber: _validId.idNumber.text,
          front: _validId.front!,
          back: _validId.back,
        );
        idSent = true;
      }
    } catch (_) {
      // Told on the success screen.
    }
    if (!mounted) return;
    setState(() => _submitting = false);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => RegistrationSuccessScreen(signedIn: signedIn, idSent: idSent)),
    );
  }

  void _openLegal({required bool privacy}) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => LegalScreen(showPrivacy: privacy)));

  @override
  Widget build(BuildContext context) {
    const titles = ['Personal details', 'Contact & address', 'Valid ID', 'Secure your account'];
    return SoftPageScaffold(
      title: 'Create Account',
      body: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StepIndicator(step: _step),
            const SizedBox(height: 18),
            Text(titles[_step - 1], style: SoftType.h1.copyWith(fontSize: 24)),
            const SizedBox(height: 18),
            if (_step == 1) _personalStep(),
            if (_step == 2) _contactStep(),
            if (_step == 3) _validIdStep(),
            if (_step == 4) _securityStep(),
          ],
        ),
      ),
    );
  }

  Widget _errorLine() => _error == null
      ? const SizedBox.shrink()
      : Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(_error!, style: AppTypography.error));

  Widget _field(
    String label,
    TextEditingController controller, {
    TextInputType? keyboardType,
    List<TextInputFormatter>? formatters,
    String? hint,
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SoftFieldLabel(label),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            inputFormatters: formatters,
            textCapitalization: capitalization,
            style: SoftType.field,
            decoration: InputDecoration(hintText: hint),
          ),
        ],
      ),
    );
  }

  Widget _navRow({required VoidCallback onBack, required String nextLabel, required VoidCallback onNext, bool busy = false}) {
    return Row(
      children: [
        Expanded(child: SoftPillButton(label: 'Back', kind: SoftPillKind.outline, onPressed: busy ? null : onBack)),
        const SizedBox(width: 12),
        Expanded(flex: 2, child: SoftPillButton(label: nextLabel, busy: busy, onPressed: onNext)),
      ],
    );
  }

  Widget _dropdown(String label, String? value, List<String> options, ValueChanged<String?> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SoftFieldLabel(label),
          DropdownButtonFormField<String>(
            initialValue: value,
            hint: const Text('Select'),
            isExpanded: true,
            borderRadius: BorderRadius.circular(SoftRadius.md),
            menuMaxHeight: 360,
            items: options.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _personalStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field('First name *', _firstName, capitalization: TextCapitalization.words),
        _field('Middle name', _middleName, capitalization: TextCapitalization.words),
        _field('Last name *', _lastName, capitalization: TextCapitalization.words),
        // The suffix select (ED-01) and the server's own sex and civil status
        // lists (owner, ED-16), once the status map says which server this is.
        ListenableBuilder(
          listenable: StatusMap.instance,
          builder: (context, _) {
            final map = StatusMap.instance;
            final civilStatuses = map.civilStatusChoices.keys.toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (map.fromServer)
                  _dropdown('Suffix', _suffix, suffixOptions, (v) => setState(() => _suffix = v ?? noSuffix)),
                const SoftFieldLabel('Date of birth *'),
                SoftPickerField(
                  value: _dob == null ? null : formatDate(isoDay(_dob!)),
                  placeholder: 'Select date',
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dob ?? DateTime(2000, 1, 1),
                      firstDate: DateTime(1900),
                      lastDate: manilaTodayDate(),
                    );
                    if (picked != null) setState(() => _dob = picked);
                  },
                ),
                const SizedBox(height: 16),
                _dropdown('Sex *', _sex, map.choices('sex').keys.toList(), (v) => setState(() => _sex = v)),
                _dropdown(
                  'Civil status *',
                  civilStatuses.contains(_civilStatus) ? _civilStatus : null,
                  civilStatuses,
                  (v) => setState(() => _civilStatus = v),
                ),
              ],
            );
          },
        ),
        _dropdown('Nationality *', _nationality, nationalities, (v) => setState(() => _nationality = v ?? _nationality)),
        if (_nationality == 'Other') _field('Specify your nationality *', _otherNationality, capitalization: TextCapitalization.words),
        _errorLine(),
        _navRow(onBack: () => Navigator.of(context).maybePop(), nextLabel: 'Continue', onNext: _afterPersonal),
      ],
    );
  }

  Widget _contactStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SoftFieldLabel('Email *'),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          enabled: !_emailVerified,
          style: SoftType.field,
          decoration: InputDecoration(
            hintText: 'you@example.com',
            suffixIcon: _emailVerified
                ? const Padding(padding: EdgeInsets.only(right: 12), child: Icon(Icons.check_circle_rounded, color: SoftColors.verifiedInk))
                : null,
          ),
        ),
        const SizedBox(height: 8),
        if (_emailVerified)
          const Align(alignment: Alignment.centerLeft, child: SoftStatusPill(label: 'Email verified', tone: SoftStatusTone.verified))
        else
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _sendingCode ? null : _sendCode,
              child: Text(_sendingCode ? 'Sending…' : (_codeSent ? 'Resend Code' : 'Verify Email')),
            ),
          ),
        if (_codeSent && !_emailVerified) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                  style: SoftType.field,
                  decoration: const InputDecoration(hintText: '6-digit code'),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(width: 110, child: SoftPillButton(label: 'Confirm', busy: _confirmingCode, onPressed: _confirmCode)),
            ],
          ),
        ],
        if (_codeNotice != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_codeNotice!, style: SoftType.cellLabel)),
        if (_codeError != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_codeError!, style: AppTypography.error)),
        if (_skipVerification != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_skipVerification!, style: SoftType.cellLabel.copyWith(color: SoftColors.pendingInk)),
          ),
        const SizedBox(height: 16),
        _field(
          'Mobile number *',
          _mobile,
          keyboardType: TextInputType.phone,
          hint: mobileHint,
          // +63, spaces and dashes are fine (ED-09): the number is sent as 09XXXXXXXXX.
          formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-. ()]')), LengthLimitingTextInputFormatter(20)],
        ),
        _field('House number / street *', _street),
        _dropdown('Barangay *', _barangay, lguBarangays, (v) => setState(() => _barangay = v)),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SoftFieldLabel('City / municipality'),
                  TextField(controller: TextEditingController(text: lguCity), enabled: false, style: SoftType.field),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SoftFieldLabel('Province'),
                  TextField(controller: TextEditingController(text: lguProvince), enabled: false, style: SoftType.field),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _field(
          'Postal code *',
          _postal,
          keyboardType: TextInputType.number,
          hint: '4 digits',
          formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
        ),
        _errorLine(),
        _navRow(onBack: () => _goTo(1), nextLabel: 'Continue', onNext: _afterContact),
      ],
    );
  }

  Widget _validIdStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'The Municipality checks your ID before you can submit applications. '
          'You can prepare applications while you wait.',
          style: SoftType.body,
        ),
        const SizedBox(height: 18),
        ValidIdForm(draft: _validId, onChanged: () => setState(() => _error = null)),
        const SizedBox(height: 20),
        _errorLine(),
        _navRow(onBack: () => _goTo(2), nextLabel: 'Continue', onNext: _afterValidId),
      ],
    );
  }

  Widget _passwordField(String label, TextEditingController controller, bool obscure, VoidCallback toggle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SoftFieldLabel(label),
          TextField(
            controller: controller,
            obscureText: obscure,
            style: SoftType.field,
            decoration: InputDecoration(
              suffixIcon: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: IconButton(
                  tooltip: obscure ? 'Show password' : 'Hide password',
                  icon: Icon(obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: SoftColors.muted),
                  onPressed: toggle,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _agreeRow({required bool value, required ValueChanged<bool> onChanged, required String linkLabel, required VoidCallback onLink}) {
    return Row(
      children: [
        Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
        Flexible(child: GestureDetector(onTap: () => onChanged(!value), child: Text('I agree to the ', style: SoftType.body.copyWith(color: SoftColors.ink)))),
        GestureDetector(onTap: onLink, child: Text(linkLabel, style: SoftType.sectionLink.copyWith(fontSize: 14))),
      ],
    );
  }

  Widget _securityStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _passwordField('Password *', _password, _obscure, () => setState(() => _obscure = !_obscure)),
        PasswordChecklist(password: _password.text, context_: _passwordContext),
        const SizedBox(height: 12),
        _passwordField('Confirm password *', _confirmPassword, _obscureConfirm, () => setState(() => _obscureConfirm = !_obscureConfirm)),
        _agreeRow(
          value: _acceptedTerms,
          onChanged: (v) => setState(() => _acceptedTerms = v),
          linkLabel: 'Terms & Conditions',
          onLink: () => _openLegal(privacy: false),
        ),
        _agreeRow(
          value: _acceptedPrivacy,
          onChanged: (v) => setState(() => _acceptedPrivacy = v),
          linkLabel: 'Privacy Policy',
          onLink: () => _openLegal(privacy: true),
        ),
        const SizedBox(height: 12),
        _errorLine(),
        _navRow(onBack: () => _goTo(3), nextLabel: 'Create Account', onNext: _submit, busy: _submitting),
      ],
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNullValue => isEmpty ? null : first;
}

class _StepIndicator extends StatelessWidget {
  final int step;
  const _StepIndicator({required this.step});

  @override
  Widget build(BuildContext context) {
    const labels = ['Personal', 'Contact', 'Valid ID', 'Security'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Step $step of ${labels.length} · ${labels[step - 1]}', style: SoftType.eyebrow),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < labels.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  height: 6,
                  decoration: BoxDecoration(
                    color: i < step ? SoftColors.primary : SoftColors.line,
                    borderRadius: BorderRadius.circular(SoftRadius.pill),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
