import '../services/lgu_service.dart';

/// The chosen LGU's offices and contact details, from its own settings
/// (`GET /lgu`: `offices`, `contact`). Nothing here is one LGU's fact: before
/// the settings arrive (or where the LGU published none) the offices carry the
/// generic names the API itself defaults to, and a blank email, number or
/// address is left out on screen rather than filled in. Never put a real
/// LGU's contact details in this file.
class LguOffice {
  final String name;
  final String shortName;

  /// Blank when the LGU published none.
  final String email;

  /// The office's number as published, or null when there is none.
  final String? mobile;
  final String handles;
  const LguOffice({required this.name, required this.shortName, required this.email, required this.mobile, required this.handles});
}

/// One office as every screen and document names it: the full name, and the
/// short form for chips and tight cells only.
class OfficeName {
  final String name;
  final String short;
  const OfficeName(this.name, this.short);
}

/// The office under [key] in the LGU's settings, or [fallback] (the API's own
/// default) until they say otherwise.
OfficeName _officeName(String key, OfficeName fallback) {
  final office = LguService.instance.office(key);
  if (office == null) return fallback;
  return OfficeName(office.name, office.shortName.isEmpty ? fallback.short : office.shortName);
}

/// The ONE place an office's name comes from — the portal's `OFFICES`
/// (design review, 4 Nov 2026: one permit named its issuer three ways, and
/// the pay page sent cash to a fourth). The names are the LGU's settings
/// (`offices.obo`, `.zoning`, `.fire`, `.treasury`), the same ones the server
/// prints on a permit, so the permit, the server, the portals and the app agree.
abstract final class Offices {
  /// The fallbacks are the API's defaults (lgu-settings `DEFAULT_SETTINGS`).
  static const _buildingOfficial = OfficeName('Office of the Building Official', 'OBO');
  static const _zoning = OfficeName('Planning and Development Office (Zoning Administrator)', 'Zoning');
  static const _fireStation = OfficeName('Bureau of Fire Protection', 'BFP');
  static const _treasurer = OfficeName("Treasurer's Office", "Treasurer's Office");

  static OfficeName get buildingOfficial => _officeName('obo', _buildingOfficial);
  static OfficeName get zoning => _officeName('zoning', _zoning);
  static OfficeName get fireStation => _officeName('fire', _fireStation);

  /// Its short form stays "Treasurer's Office": it is said in running text
  /// ("Pay at the Treasurer's Office"), where an acronym would not read.
  static OfficeName get treasurer => OfficeName(_officeName('treasury', _treasurer).name, _treasurer.short);
}

/// Where a citizen pays.
class PayingOffice {
  final String name;
  final String short;

  /// Where the office is: its own address in the LGU's settings, else the
  /// LGU's published address; blank when neither is published.
  final String place;
  final String cashierLabel;
  const PayingOffice({required this.name, required this.short, required this.place, required this.cashierLabel});
}

/// Where a citizen pays (design review I2): the Treasurer's Office, whose
/// Cashier verifies the payment and issues the Official Receipt — the portal's
/// `MUNICIPAL_TREASURER`. The pay screen, the Order of Payment, the Payments
/// list and the receipt all read this, so the screen and the paper the
/// citizen brings say the same thing.
PayingOffice get municipalTreasurer {
  final office = LguService.instance.office('treasury');
  final place = (office?.address ?? '').isNotEmpty ? office!.address : LguService.instance.contactAddress;
  return PayingOffice(
    name: Offices.treasurer.name,
    short: Offices.treasurer.short,
    place: place,
    cashierLabel: 'Cashier',
  );
}

/// Where to pay in person, word for word as the portal's pay page and the
/// Order of Payment say it; the place only when the LGU published one.
String get onsitePaymentWhere {
  final treasurer = municipalTreasurer;
  final where = treasurer.place.isEmpty ? '' : ', ${treasurer.place}';
  return 'Pay at the ${treasurer.name} (${treasurer.cashierLabel})$where. Bring your Order of Payment.';
}

/// [key]'s office, reachable as the LGU published it.
LguOffice _reachable(String key, OfficeName name, String handles) {
  final office = LguService.instance.office(key);
  final phone = office?.phone ?? '';
  return LguOffice(
    name: name.name,
    shortName: name.short,
    email: office?.email ?? '',
    mobile: phone.isEmpty ? null : phone,
    handles: handles,
  );
}

/// The issuing office for building permits ([Offices.buildingOfficial]),
/// with its published email and number.
LguOffice get municipalEngineer => _reachable(
      'obo',
      Offices.buildingOfficial,
      'Building permits, ancillary permits and certificates of occupancy',
    );

/// The zoning clearance's issuer ([Offices.zoning]).
LguOffice get planningAndDevelopment => _reachable(
      'zoning',
      Offices.zoning,
      'Locational clearance and certificates of zoning compliance',
    );

/// The LGU's published address (its town hall), or blank.
String get municipalHallAddress => LguService.instance.contactAddress;

const inquiryTurnaround = 'Inquiries are answered within 3 working days.';

/// A bank-transfer deposit account, once the Municipality supplies one.
class BankTransferInfo {
  final String bankName;
  final String accountName;
  final String accountNumber;
  final String branch;
  const BankTransferInfo({required this.bankName, required this.accountName, required this.accountNumber, required this.branch});
}

/// `null` means "not supplied" — ported verbatim from the web portal's own
/// `DEFAULT_BANK_INFO`. This was previously a fabricated account number on
/// that portal (a real bank, an invented number) and was set to null
/// specifically because a labelled fake account can still be copied, and a
/// partially-real one (right bank, wrong number) is the most dangerous form
/// of all. Never fill this in with a plausible value — only with what the
/// Municipality actually publishes.
const BankTransferInfo? defaultBankInfo = null;
