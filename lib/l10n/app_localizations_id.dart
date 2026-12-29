// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Indonesian (`id`).
class AppLocalizationsId extends AppLocalizations {
  AppLocalizationsId([String locale = 'id']) : super(locale);

  @override
  String get appName => 'BukuTimbang';

  @override
  String get homeTitle => 'BukuTimbang';

  @override
  String get homeSubtitle => 'Catat timbangan karet dan sawit tanpa sinyal.';

  @override
  String get homeSampleWeightLabel => 'Contoh berat bersih';

  @override
  String get homeSampleWeightValue => '125,5 kg';

  @override
  String get homeStartButton => 'Mulai timbang';

  @override
  String get homeOfflineReadyStatus => 'Siap dipakai tanpa sinyal';

  @override
  String get signInTitle => 'Masuk ke BukuTimbang';

  @override
  String get signInSubtitle =>
      'Catat timbangan karet dan sawit sekali saja, angka sama untuk semua pihak.';

  @override
  String get signInWithGoogleButton => 'Masuk dengan Google';

  @override
  String get signInCancelledMessage => 'Masuk dibatalkan. Silakan coba lagi.';

  @override
  String get signInFailedMessage =>
      'Gagal masuk. Periksa jaringan lalu coba lagi.';

  @override
  String get signInRetryButton => 'Coba lagi';

  @override
  String get rolePickerTitle => 'Apa pekerjaan Anda?';

  @override
  String get rolePickerSubtitle => 'Pilih satu dulu. Nanti bisa ditambah.';

  @override
  String get roleCollectorTitle => 'Saya beli hasil kebun';

  @override
  String get roleCollectorSubtitle => 'Pengepul atau toke';

  @override
  String get roleOwnerTitle => 'Saya punya kebun';

  @override
  String get roleOwnerSubtitle => 'Dikerjakan orang lain';

  @override
  String get roleWorkerTitle => 'Saya menggarap kebun';

  @override
  String get roleWorkerSubtitle => 'Menyadap atau memanen';

  @override
  String get modeCollectorTitle => 'Mode Pengepul';

  @override
  String get modeOwnerTitle => 'Mode Pemilik Lahan';

  @override
  String get modeWorkerTitle => 'Mode Penggarap';

  @override
  String get collectorSetupHint =>
      'Siapkan bisnis pertama Anda untuk mulai menimbang.';

  @override
  String get ownerPlotsHint =>
      'Daftarkan lahan pertama Anda untuk mulai memantau hasil kebun.';

  @override
  String get workerWaitingHint =>
      'Menunggu undangan dari pemilik lahan untuk mulai mencatat panen.';

  @override
  String get profileTitle => 'Profil';

  @override
  String get profileSwitchModeSection => 'Ganti mode';

  @override
  String get profileDevicesTile => 'HP yang dipakai';

  @override
  String get profileDevicesSubtitle =>
      'Lihat atau keluarkan HP yang terhubung ke akun ini.';

  @override
  String get profileBackupAccountTitle => 'Akun Google cadangan';

  @override
  String profileBackupAccountLinked(String email) {
    return 'Terhubung: $email';
  }

  @override
  String get profileBackupAccountNotLinked =>
      'Belum ditautkan. Tautkan agar akun tetap bisa dibuka jika HP atau akun utama bermasalah.';

  @override
  String get profileBackupAccountLinkButton => 'Tautkan akun Google cadangan';

  @override
  String get profileBackupAccountSuccess =>
      'Akun Google cadangan berhasil ditautkan.';

  @override
  String get profileBackupAccountHasDataError =>
      'Akun cadangan ini sudah punya data sendiri dan tidak bisa ditautkan.';

  @override
  String get profileBackupAccountFailed =>
      'Gagal menautkan akun cadangan. Silakan coba lagi.';

  @override
  String get profileBackupReminderTitle => 'Amankan akun Anda';

  @override
  String get profileBackupReminderBody =>
      'Sudah lebih dari 7 hari memakai BukuTimbang. Tautkan akun Google cadangan di Profil.';

  @override
  String get profileSignOutButton => 'Keluar';

  @override
  String get signOutUnsyncedTitle => 'Masih ada catatan belum terkirim';

  @override
  String signOutUnsyncedMessage(int count) {
    return 'Masih ada $count catatan belum terkirim. Jika keluar sekarang, catatan di HP ini berisiko tidak terkirim.';
  }

  @override
  String get actionCancel => 'Batal';

  @override
  String get actionForceSignOut => 'Tetap keluar';

  @override
  String get devicesTitle => 'HP yang dipakai';

  @override
  String get devicesLostPhoneAdvice =>
      'Jika HP hilang atau dicuri, keluarkan dari daftar di bawah lalu kunci HP lewat layanan Temukan Perangkat Saya dari Google.';

  @override
  String get devicesCurrentBadge => 'HP ini';

  @override
  String get devicesRevokedBadge => 'Sudah dikeluarkan';

  @override
  String get devicesRevokeButton => 'Keluarkan';

  @override
  String get devicesRevokedNotice =>
      'HP ini sudah dikeluarkan dari akun. Silakan masuk ulang.';

  @override
  String devicesDefaultName(String code) {
    return 'Perangkat $code';
  }

  @override
  String get syncAllSynced => 'Semua catatan sudah terkirim';

  @override
  String syncPendingCount(int count) {
    return '$count catatan belum terkirim';
  }

  @override
  String get syncServerDegradedMessage =>
      'Server sedang bermasalah, catatan aman di HP ini';

  @override
  String syncActionRequiredCount(int count) {
    return 'Perlu tindakan ($count)';
  }

  @override
  String get actionRequiredTitle => 'Perlu tindakan';

  @override
  String get actionRequiredEmpty => 'Tidak ada kiriman yang ditolak server.';

  @override
  String get actionRequiredMarkDone => 'Tandai selesai';

  @override
  String get photoUploadingLabel => 'Foto sedang dikirim';

  @override
  String get consentTitle => 'Persetujuan pemakaian data';

  @override
  String get consentIntro =>
      'Sebelum memakai BukuTimbang, pahami data apa saja yang disimpan:';

  @override
  String get consentItemNamePhone =>
      'Nama dan nomor WhatsApp untuk mencatat anggota, penggarap, dan pemilik lahan.';

  @override
  String get consentItemPhoto =>
      'Foto timbangan, nota, panen, dan kesepakatan sebagai bukti bagi pihak terkait.';

  @override
  String get consentItemLocation =>
      'Lokasi HP hanya dicatat saat Anda mengambil foto panen atau kegiatan kebun.';

  @override
  String get consentItemContact =>
      'Kontak hanya dibaca satu per satu jika Anda memilihnya, bukan seluruh buku telepon.';

  @override
  String get consentAgreeButton => 'Setuju';

  @override
  String get consentDeclineButton => 'Tidak setuju';

  @override
  String get consentDeclinedNotice =>
      'Aplikasi tidak bisa dipakai tanpa persetujuan pemakaian data. Anda dapat keluar dari akun ini.';

  @override
  String get profileDeleteAccountTile => 'Hapus akun';

  @override
  String get profileDeleteAccountSubtitle =>
      'Tutup akun dan hapus data pribadi Anda.';

  @override
  String get deleteAccountTitle => 'Hapus akun';

  @override
  String get deleteAccountWhatRemovedTitle => 'Yang akan dihapus';

  @override
  String get deleteAccountWhatRemovedBody =>
      'Nama, nomor WhatsApp, kontak pemulihan, dan akses masuk akun Anda akan dihapus.';

  @override
  String get deleteAccountWhatKeptTitle => 'Yang tetap disimpan';

  @override
  String get deleteAccountWhatKeptBody =>
      'Nota dan catatan timbangan yang menjadi bukti pihak lain tetap disimpan tanpa nomor telepon Anda.';

  @override
  String deleteAccountObligationsWarning(int tenancies, int debts) {
    return 'Akun ini masih memiliki $tenancies garapan aktif dan $debts catatan utang aktif. Penghapusan tetap bisa dilanjutkan setelah Anda menegaskan.';
  }

  @override
  String get deleteAccountOfflineError =>
      'Hapus akun membutuhkan koneksi internet. Sambungkan jaringan lalu coba lagi.';

  @override
  String get deleteAccountTypePrompt =>
      'Ketik HAPUS untuk menegaskan penghapusan akun:';

  @override
  String get deleteAccountInputHint => 'Ketik HAPUS';

  @override
  String get deleteAccountConfirmButton => 'Hapus akun permanen';

  @override
  String get createBusinessTitle => 'Buat bisnis';

  @override
  String get createBusinessQuestion => 'Apa nama bisnis Anda?';

  @override
  String get createBusinessNameLabel => 'Nama bisnis';

  @override
  String get createBusinessNameHint => 'Contoh: Timbangan Karet';

  @override
  String get createBusinessNameRequired => 'Nama bisnis wajib diisi';

  @override
  String get createBusinessCommodityLabel => 'Komoditas';

  @override
  String get commodityRubber => 'Karet';

  @override
  String get commodityPalmOilComingSoon => 'Sawit (menyusul)';

  @override
  String get createBusinessLocationLabel => 'Tempat timbang pertama';

  @override
  String get createBusinessLocationHint => 'Contoh: Rumah Yu Sri';

  @override
  String get createBusinessLocationRequired => 'Tempat timbang wajib diisi';

  @override
  String get createBusinessQualityLabel => 'Kualitas bawaan';

  @override
  String get createBusinessQualityDefault => 'Umum';

  @override
  String get createBusinessQualityRequired => 'Kualitas wajib diisi';

  @override
  String get createBusinessSaveButton => 'Simpan bisnis';

  @override
  String get collectorHomeTodayLabel => 'Getah dibeli hari ini';

  @override
  String collectorHomeTodayReceipts(int count) {
    return '$count nota';
  }

  @override
  String get collectorHomeWeighNowButton => 'Timbang sekarang';

  @override
  String get collectorHomeUnpaidTitle => 'Belum dibayar';

  @override
  String get collectorHomeUnpaidNone => 'Semua nota sudah dibayar.';

  @override
  String collectorHomeUnpaidSummary(int count) {
    return '$count nota belum dibayar';
  }

  @override
  String get collectorHomeSetupButton => 'Buat bisnis pertama';

  @override
  String get navHome => 'Beranda';

  @override
  String get navMembers => 'Orang';

  @override
  String get navReports => 'Laporan';

  @override
  String get navSettings => 'Atur';

  @override
  String get businessSettingsTitle => 'Pengaturan bisnis';

  @override
  String get businessSettingsRenameButton => 'Simpan nama';

  @override
  String get businessSettingsLocationsTitle => 'Tempat timbang';

  @override
  String get businessSettingsQualitiesTitle => 'Kualitas';

  @override
  String get businessSettingsAddLocationHint => 'Tambah tempat baru';

  @override
  String get businessSettingsAddQualityHint => 'Tambah kualitas baru';

  @override
  String get businessSettingsAddButton => 'Tambah';

  @override
  String get businessSettingsDeleteButton => 'Hapus';

  @override
  String get businessSettingsDeactivateButton => 'Nonaktifkan';

  @override
  String get businessSettingsInactiveBadge => 'Nonaktif';

  @override
  String get businessSettingsHistoryTitle => 'Riwayat perubahan';

  @override
  String get businessSettingsHistoryEmpty => 'Belum ada perubahan tercatat.';

  @override
  String get membersTitle => 'Anggota';

  @override
  String get membersSearchHint => 'Cari nama, julukan, atau nomor';

  @override
  String get membersAddButton => 'Tambah anggota';

  @override
  String get membersEmpty =>
      'Belum ada anggota. Tambah anggota pertama untuk mulai menimbang.';

  @override
  String get membersSearchEmpty => 'Anggota tidak ditemukan.';

  @override
  String get membersNoWhatsapp => 'Tanpa nomor WA';

  @override
  String get memberStatusActive => 'Aktif';

  @override
  String get memberStatusInvited => 'Diundang';

  @override
  String get memberStatusNotInvited => 'Belum diundang';

  @override
  String get memberStatusInactive => 'Nonaktif';

  @override
  String get addMemberTitle => 'Tambah anggota';

  @override
  String get addMemberPickContactButton => 'Pilih satu kontak HP';

  @override
  String get addMemberPickContactHint =>
      'Hanya membaca satu kontak yang Anda pilih, bukan semua kontak.';

  @override
  String get addMemberNameLabel => 'Nama anggota';

  @override
  String get addMemberNameHint => 'Contoh: Pak Slamet';

  @override
  String get addMemberNameRequired => 'Nama anggota wajib diisi';

  @override
  String get addMemberNicknameLabel => 'Julukan (opsional)';

  @override
  String get addMemberNicknameHint => 'Contoh: Budi Pasar atau RT 02';

  @override
  String get addMemberDuplicateWarning =>
      'Nama ini sudah ada. Isi julukan agar mudah dibedakan saat menimbang.';

  @override
  String get addMemberWhatsappLabel => 'Nomor WhatsApp (opsional)';

  @override
  String get addMemberWhatsappHint => 'Contoh: 081234567890';

  @override
  String get addMemberSaveButton => 'Simpan anggota';

  @override
  String get memberDetailTitle => 'Rincian anggota';

  @override
  String get memberDetailStatusLabel => 'Status';

  @override
  String get memberDetailEditTitle => 'Ubah data anggota';

  @override
  String get memberDetailPhoneChangeHint =>
      'Jika nomor WA diubah, undangan lama yang belum dipakai otomatis dimatikan.';

  @override
  String get memberDetailSaveButton => 'Simpan perubahan';

  @override
  String get memberDetailSavedMessage => 'Perubahan anggota disimpan.';

  @override
  String get memberDetailNotFound => 'Data anggota tidak ditemukan.';

  @override
  String get memberDetailInviteButton => 'Undang lewat WhatsApp';

  @override
  String get memberDetailResendInviteButton => 'Kirim ulang undangan WA';

  @override
  String memberDetailInviteMessage(String name, String url) {
    return 'Halo $name, buka tautan ini untuk konfirmasi anggota BukuTimbang (berlaku 7 hari): $url';
  }

  @override
  String get memberDetailInviteCreated =>
      'Undangan dibuat. Jika sedang tanpa sinyal, tautan baru bisa dibuka setelah data terkirim.';

  @override
  String memberDetailLinkedAccountLabel(String account) {
    return 'Akun terhubung: $account';
  }

  @override
  String get memberDetailUnlinkButton => 'Lepaskan akun';

  @override
  String get memberDetailUnlinkTitle => 'Lepaskan akun anggota?';

  @override
  String get memberDetailUnlinkBody =>
      'Akun lama tidak lagi bisa melihat data anggota ini. Nota dan utang tetap aman, dan Anda bisa mengundang ulang.';

  @override
  String get memberDetailUnlinkConfirm => 'Lepaskan';

  @override
  String get memberDetailUnlinkedMessage =>
      'Akun berhasil dilepaskan. Anda bisa mengirim undangan baru.';

  @override
  String get memberDetailDeactivateButton => 'Nonaktifkan anggota';

  @override
  String get memberDetailDeactivateTitle => 'Nonaktifkan anggota?';

  @override
  String get memberDetailDeactivateBody =>
      'Anggota tidak akan muncul di pilihan menimbang, tetapi riwayat nota tetap tersimpan.';

  @override
  String get memberDetailDeactivateBalanceWarning =>
      'Anggota ini masih memiliki saldo belum beres. Ia akan hilang dari pilihan menimbang, tetapi tetap tampil di Belum dibayar dan daftar utang:';

  @override
  String memberDetailBalanceDebt(String amount) {
    return 'Sisa utang: $amount';
  }

  @override
  String memberDetailBalanceDeposit(String amount) {
    return 'Titipan: $amount';
  }

  @override
  String memberDetailBalanceUnpaid(int count, String amount) {
    return 'Belum dibayar ($count nota): $amount';
  }

  @override
  String get memberDetailDeactivateConfirm => 'Tetap nonaktifkan';

  @override
  String get memberDetailDeactivatedMessage => 'Anggota dinonaktifkan.';

  @override
  String get businessSettingsPricesTile => 'Rencana harga';

  @override
  String get businessSettingsPricesSubtitle =>
      'Atur harga per kg untuk hari ini atau minimal 7 hari.';

  @override
  String get pricesTitle => 'Harga';

  @override
  String get pricesTodayCardTitle => 'Harga berlaku hari ini';

  @override
  String get pricesAllLocations => 'Semua tempat';

  @override
  String get pricesNotSetYet => 'Belum diatur';

  @override
  String get pricesCalendarEmpty => 'Belum ada rencana harga pada bulan ini.';

  @override
  String get pricesAddButton => 'Atur harga';

  @override
  String get pricesPerKgUnit => '/kg';

  @override
  String pricesRangeLabel(String start, String end) {
    return '$start s/d $end';
  }

  @override
  String get priceFormTitle => 'Isi harga';

  @override
  String get priceFormPeriodLabel => 'Masa berlaku';

  @override
  String get priceFormTodayOption => 'Hari ini';

  @override
  String get priceFormRangeOption => 'Minimal 7 hari';

  @override
  String get priceFormStartDateLabel => 'Mulai (YYYY-MM-DD)';

  @override
  String get priceFormEndDateLabel => 'Sampai (YYYY-MM-DD)';

  @override
  String get priceFormLocationLabel => 'Tempat timbang';

  @override
  String get priceFormQualitiesLabel => 'Harga per kg';

  @override
  String priceFormLastPriceHint(String price) {
    return 'Harga terakhir: $price/kg';
  }

  @override
  String get priceFormPriceHint => 'Contoh: 14000';

  @override
  String get priceFormSaveButton => 'Simpan harga';

  @override
  String get priceRangeShortError =>
      'Rentang 2 sampai 6 hari tidak diperbolehkan. Pilih 1 hari (Hari ini) atau minimal 7 hari.';

  @override
  String get priceRangeOrderError =>
      'Tanggal selesai harus sama atau setelah tanggal mulai.';

  @override
  String get priceRangeInvalidDateError =>
      'Format tanggal tidak valid. Gunakan YYYY-MM-DD.';

  @override
  String get priceValueRequiredError =>
      'Isi minimal satu harga per kg lebih dari Rp0.';

  @override
  String get priceValueInvalidError =>
      'Harga harus berupa angka rupiah bulat lebih dari 0.';

  @override
  String get priceOverlapWarningTitle => 'Rentang tanggal bertabrakan';

  @override
  String priceOverlapWarningBody(int count) {
    return 'Sudah ada $count rencana harga di tanggal yang sama. Harga yang disimpan terakhir akan dipakai untuk tanggal tersebut.';
  }

  @override
  String get priceOutlierDialogTitle => 'Periksa harga lagi';

  @override
  String get priceOutlierDialogBody =>
      'Harga baru berbeda lebih dari 20% dari harga terakhir. Pastikan tidak kelebihan atau kekurangan angka nol.';

  @override
  String get priceOutlierOldLabel => 'Harga lama';

  @override
  String get priceOutlierNewLabel => 'Harga baru';

  @override
  String get priceOutlierConfirmButton => 'Tetap simpan';

  @override
  String get priceSavedMessage => 'Rencana harga disimpan.';

  @override
  String get businessSettingsDeductionsTile => 'Aturan potongan';

  @override
  String get businessSettingsDeductionsSubtitle =>
      'Atur potongan air, karung, pembulatan, dan izin ubah saat timbang.';

  @override
  String get deductionsTitle => 'Potongan';

  @override
  String get deductionsEmpty =>
      'Belum ada aturan potongan. Nota akan menampilkan Tanpa potongan.';

  @override
  String get deductionsAddButton => 'Tambah potongan';

  @override
  String get deductionsSettingsTitle => 'Pembulatan dan izin ubah';

  @override
  String get deductionsRoundingLabel => 'Pembulatan potongan';

  @override
  String get deductionsRoundingNone => 'Tanpa pembulatan';

  @override
  String get deductionsRounding100g => 'Ke 0,1 kg';

  @override
  String get deductionsRounding1000g => 'Ke 1 kg';

  @override
  String get deductionsAllowOverrideLabel =>
      'Boleh ubah potongan saat menimbang';

  @override
  String get deductionsAllowOverrideSubtitle =>
      'Jika mati, kolom potongan di layar Timbang hanya bisa dibaca.';

  @override
  String get deductionsMaxLimitLabel => 'Batas maksimal potongan (%)';

  @override
  String get deductionsMaxLimitHint => 'Contoh: 15 (opsional)';

  @override
  String get deductionsSaveSettingsButton => 'Simpan pengaturan potongan';

  @override
  String get deductionsSettingsSavedMessage => 'Pengaturan potongan disimpan.';

  @override
  String get deductionFormTitle => 'Isi potongan';

  @override
  String get deductionFormNameLabel => 'Nama potongan';

  @override
  String get deductionFormNameHint => 'Contoh: Air atau Karung';

  @override
  String get deductionFormMethodLabel => 'Cara hitung';

  @override
  String get deductionMethodPercent => 'Persen (%)';

  @override
  String get deductionMethodPerWeighing => 'Kg per timbangan';

  @override
  String get deductionMethodPerSack => 'Kg per karung';

  @override
  String get deductionFormValuePercentLabel => 'Besarnya (%)';

  @override
  String get deductionFormValueKgLabel => 'Besarnya (kg)';

  @override
  String get deductionFormScopeLabel => 'Berlaku untuk';

  @override
  String get deductionScopeBusiness => 'Semua bisnis';

  @override
  String get deductionScopeLocation => 'Tempat';

  @override
  String get deductionScopeQuality => 'Kualitas';

  @override
  String get deductionScopeMember => 'Anggota';

  @override
  String get deductionFormValidFromLabel => 'Mulai berlaku (YYYY-MM-DD)';

  @override
  String get deductionFormExampleTitle => 'Contoh untuk 100 kg (2 karung)';

  @override
  String deductionFormExampleLine(String deduction, String netto) {
    return 'Potongan $deduction, bersih $netto';
  }

  @override
  String get deductionFormSaveButton => 'Simpan potongan';

  @override
  String get deductionFormSavedMessage => 'Aturan potongan disimpan.';

  @override
  String get deductionFormInvalidError =>
      'Periksa nama, angka potongan, dan tanggal mulai.';

  @override
  String get weighingTitle => 'Catat timbang';

  @override
  String get weighingPickMemberTitle => 'Siapa yang setor?';

  @override
  String get weighingSessionsTitle => 'Daftar sesi timbang';

  @override
  String get weighingSessionsEmpty => 'Belum ada sesi timbang.';

  @override
  String get weighingSessionOpenBadge => 'Buka';

  @override
  String get weighingSessionClosedBadge => 'Tutup';

  @override
  String weighingSessionSummary(int receipts, String kg, String total) {
    return '$receipts nota • $kg • $total';
  }

  @override
  String get weighingQualityLabel => 'Kualitas';

  @override
  String get weighingBrutoLabel => 'Berat kotor (kg)';

  @override
  String weighingParsedPreview(String kg) {
    return 'Terbaca: $kg';
  }

  @override
  String get weighingTaraLabel => 'Tara / wadah (kg)';

  @override
  String get weighingSackCountLabel => 'Jumlah karung';

  @override
  String get weighingDelivererLabel => 'Diantar oleh (opsional)';

  @override
  String get weighingSpecialPriceLabel => 'Harga khusus (Rp/kg)';

  @override
  String get weighingSpecialPriceReasonLabel => 'Alasan harga khusus';

  @override
  String get weighingSpecialPriceBadge => 'Harga khusus';

  @override
  String get weighingAdjustmentLabel => 'Penyesuaian rupiah (+/-)';

  @override
  String get weighingAdjustmentNoteLabel => 'Keterangan penyesuaian';

  @override
  String get weighingAdjustmentNoteRequired =>
      'Keterangan penyesuaian wajib diisi.';

  @override
  String get weighingDeductionReadOnlyHint =>
      'Potongan otomatis (ubah potongan saat menimbang dimatikan).';

  @override
  String get weighingNoDeductionLabel => 'Tanpa potongan';

  @override
  String get weighingAddItemButton => 'Tambah timbangan';

  @override
  String get weighingFinishButton => 'Selesai & cek nota';

  @override
  String weighingTotalBarLabel(String kg, String total) {
    return 'Total: $kg • $total';
  }

  @override
  String get weighingTaraExceedsBrutoError =>
      'Tara tidak boleh sama atau melebihi berat kotor.';

  @override
  String get weighingInvalidWeightError =>
      'Masukkan berat kotor lebih dari 0 kg.';

  @override
  String get weighingUnusualWeightTitle => 'Berat terlihat sangat besar';

  @override
  String weighingUnusualWeightBody(String kg) {
    return 'Berat $kg lebih dari 3 kali kebiasaan anggota ini. Yakin angkanya sudah benar?';
  }

  @override
  String get weighingUnusualWeightConfirm => 'Ya, sudah benar';

  @override
  String get weighingDuplicateRapidTitle => 'Ini karung yang berbeda?';

  @override
  String weighingDuplicateRapidBody(String kg) {
    return 'Berat $kg baru saja dimasukkan kurang dari 1 menit lalu.';
  }

  @override
  String get weighingBackdatedBadge => 'Dicatat belakangan';

  @override
  String get weighingDuplicateDeviceBadge => 'Mungkin tercatat dua kali';

  @override
  String get weighingAttachPhotoButton => 'Tambah foto timbangan';

  @override
  String get weighingPhotoAttached => 'Foto tersimpan di HP';

  @override
  String get weighingPhotoRequiredError =>
      'Berat melewati batas wajib foto. Ambil foto dulu sebelum selesai.';

  @override
  String get weighingResumeDraftTitle => 'Lanjutkan draf timbangan?';

  @override
  String weighingResumeDraftBody(String kg) {
    return 'Ada draf timbangan yang belum selesai ($kg). Lanjutkan atau mulai baru?';
  }

  @override
  String get weighingResumeDraftButton => 'Lanjutkan';

  @override
  String get weighingDiscardDraftButton => 'Buang draf';
}
