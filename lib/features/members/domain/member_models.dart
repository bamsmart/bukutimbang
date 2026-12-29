/// Invitation status values stored in `anggota.status_undangan`.
enum InvitationStatus {
  notInvited('belum_diundang'),
  invited('diundang'),
  active('aktif');

  final String dbValue;
  const InvitationStatus(this.dbValue);

  static InvitationStatus fromDbValue(String value) {
    return InvitationStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => throw ArgumentError.value(
        value,
        'value',
        'Unknown status_undangan',
      ),
    );
  }
}

/// Debt state values stored in `anggota.keadaan_utang`.
enum DebtState {
  normal('normal'),
  disputed('dipersoalkan'),
  frozen('dibekukan');

  final String dbValue;
  const DebtState(this.dbValue);

  static DebtState fromDbValue(String value) {
    return DebtState.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => throw ArgumentError.value(
        value,
        'value',
        'Unknown keadaan_utang',
      ),
    );
  }
}

/// Domain model for a row in `anggota`.
class Member {
  final String id;
  final String businessId;
  final String name;
  final String? nickname;
  final String? whatsappNumber;
  final String? accountId;
  final InvitationStatus invitationStatus;
  final DebtState debtState;
  final String? heir;
  final bool isActive;
  final String createdAt;

  const Member({
    required this.id,
    required this.businessId,
    required this.name,
    required this.invitationStatus,
    required this.debtState,
    required this.isActive,
    required this.createdAt,
    this.nickname,
    this.whatsappNumber,
    this.accountId,
    this.heir,
  });

  bool get hasNickname => nickname != null && nickname!.trim().isNotEmpty;

  bool get hasWhatsappNumber =>
      whatsappNumber != null && whatsappNumber!.trim().isNotEmpty;

  /// Last 4 digits of [whatsappNumber] for distinguishing duplicate names,
  /// or `null` if the member has fewer than 4 digits recorded.
  String? get last4PhoneDigits {
    final digits = extractPhoneDigits(whatsappNumber);
    if (digits.length < 4) return null;
    return digits.substring(digits.length - 4);
  }

  /// Concise disambiguation parts (nickname and/or last 4 phone digits)
  /// displayed below the name when duplicate names exist.
  List<String> get disambiguationParts {
    final parts = <String>[];
    if (hasNickname) {
      parts.add(nickname!.trim());
    }
    final last4 = last4PhoneDigits;
    if (last4 != null) {
      parts.add('•••$last4');
    }
    return parts;
  }
}

/// Normalizes a member name for duplicate comparison: trims, collapses inner
/// whitespace to a single space, and lowercases.
String normalizeMemberName(String name) {
  return name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
}

/// Extracts digits only from a raw phone/WhatsApp string.
String extractPhoneDigits(String? raw) {
  if (raw == null) return '';
  return raw.replaceAll(RegExp(r'[^0-9]'), '');
}

/// Normalizes an optional phone/WhatsApp number for storage.
///
/// Returns `null` when empty or containing no digits. Preserves a leading `+`
/// followed by digits only.
String? normalizeWhatsappNumber(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final hasLeadingPlus = trimmed.startsWith('+');
  final digits = extractPhoneDigits(trimmed);
  if (digits.isEmpty) return null;
  return hasLeadingPlus ? '+$digits' : digits;
}

/// Normalizes an optional text field such as nickname, returning `null` if blank.
String? normalizeOptionalText(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// Result of checking whether a name already exists in the same business.
class DuplicateNameCheck {
  final List<Member> matchingMembers;

  const DuplicateNameCheck(this.matchingMembers);

  bool get hasDuplicate => matchingMembers.isNotEmpty;
}

/// Validation result for creating or editing a member.
class MemberValidation {
  /// Non-null when `name` is empty (`'required'`).
  final String? nameError;

  /// True when another member in the same business shares the same name and
  /// the user has not yet provided a nickname to distinguish them.
  final bool needsNicknameWarning;

  const MemberValidation({
    this.nameError,
    this.needsNicknameWarning = false,
  });

  bool get isValid => nameError == null;
}

MemberValidation validateMemberInput({
  required String name,
  String? nickname,
  bool hasDuplicateName = false,
}) {
  final cleanName = name.trim();
  final cleanNickname = normalizeOptionalText(nickname);
  return MemberValidation(
    nameError: cleanName.isEmpty ? 'required' : null,
    needsNicknameWarning: hasDuplicateName && cleanNickname == null,
  );
}

/// Checks whether [member] matches a search [query] against name, nickname,
/// or WhatsApp number (including digit-only matching for last 4 digits).
bool matchesMemberQuery(Member member, String query) {
  final normalizedQuery = query.trim().toLowerCase();
  if (normalizedQuery.isEmpty) return true;

  if (member.name.toLowerCase().contains(normalizedQuery)) {
    return true;
  }
  if (member.nickname != null &&
      member.nickname!.toLowerCase().contains(normalizedQuery)) {
    return true;
  }
  if (member.whatsappNumber != null) {
    if (member.whatsappNumber!.toLowerCase().contains(normalizedQuery)) {
      return true;
    }
    final queryDigits = extractPhoneDigits(normalizedQuery);
    if (queryDigits.isNotEmpty &&
        extractPhoneDigits(member.whatsappNumber).contains(queryDigits)) {
      return true;
    }
  }
  return false;
}

/// Outstanding financial balances for a member, computed live from `buku_kas`
/// (never stored as a separate balance column).
class MemberBalanceSummary {
  final int debtRupiah;
  final int depositRupiah;
  final int unpaidHarvestRupiah;
  final int unpaidReceiptCount;

  const MemberBalanceSummary({
    this.debtRupiah = 0,
    this.depositRupiah = 0,
    this.unpaidHarvestRupiah = 0,
    this.unpaidReceiptCount = 0,
  });

  bool get hasOutstandingBalance =>
      debtRupiah > 0 || depositRupiah > 0 || unpaidHarvestRupiah > 0;
}

/// Member entry in the outstanding debt list (includes inactive members with
/// remaining debt, per K5).
class MemberDebtSummary {
  final Member member;
  final int debtRupiah;

  const MemberDebtSummary({
    required this.member,
    required this.debtRupiah,
  });
}
