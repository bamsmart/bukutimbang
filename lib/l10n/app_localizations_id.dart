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
  String get datePickerUseButton => 'Pakai';

  @override
  String get datePickerClearTooltip => 'Kosongkan tanggal';

  @override
  String get datePickerEmptyHint => 'Pilih tanggal';

  @override
  String get datePickerMissingError => 'Pilih tanggalnya dulu.';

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
  String get syncPendingOverOneDayMessage =>
      'Ada catatan yang lebih dari sehari belum terkirim. Sambungkan HP ke internet.';

  @override
  String get syncClockSkewedMessage =>
      'Jam HP ini tidak tepat. Perbaiki di pengaturan tanggal dan waktu HP.';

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
  String get commodityOilPalm => 'Sawit';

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
  String get workerGreetingNoName => 'Halo';

  @override
  String workerGreeting(String name) {
    return 'Halo, $name';
  }

  @override
  String get workerHarvestCardTitle => 'Saya baru panen';

  @override
  String get workerHarvestCardHint => 'Foto hasilnya';

  @override
  String get workerSaleCardTitle => 'Saya sudah jual';

  @override
  String get workerSaleCardHint => 'Foto notanya';

  @override
  String get workerTodoTitle => 'Yang harus dikerjakan';

  @override
  String get workerListUnreadable =>
      'Belum bisa dibaca. Tutup lalu buka lagi aplikasinya.';

  @override
  String get workerTodoEmpty => 'Tidak ada. Semua sudah beres.';

  @override
  String workerTodoSend(String amount, String owner) {
    return 'Kirim $amount ke $owner';
  }

  @override
  String workerOwnerOfPlot(String plot) {
    return 'pemilik $plot';
  }

  @override
  String workerSaleOn(String plot, String date) {
    return '$plot, dijual $date';
  }

  @override
  String workerLateDays(String plot, int days) {
    return '$plot, terlambat $days hari';
  }

  @override
  String workerDueToday(String plot) {
    return '$plot, hari ini';
  }

  @override
  String workerDueTomorrow(String plot) {
    return '$plot, besok';
  }

  @override
  String workerDueOn(String plot, String date) {
    return '$plot, $date';
  }

  @override
  String get workerTodoWeekly => 'Kabari hasil minggu lalu';

  @override
  String workerTodoAgreement(String plot) {
    return 'Lihat aturan $plot';
  }

  @override
  String get workerTodoAgreementHint => 'Pemilik menunggu jawaban Anda';

  @override
  String get workerNavMoney => 'Uang';

  @override
  String get workerNavPlots => 'Kebun';

  @override
  String get workerMoneyShareTitle => 'Bagian Anda dari semua penjualan';

  @override
  String get workerMoneyOwedTitle => 'Belum dikirim ke pemilik';

  @override
  String get workerMoneyOwedEmpty => 'Semua uang pemilik sudah dikirim.';

  @override
  String get workerMoneyMoreTitle => 'Lainnya';

  @override
  String get workerPlotsMoreTitle => 'Pekerjaan dan catatan';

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
  String get priceFormStartDateLabel => 'Mulai';

  @override
  String get priceFormEndDateLabel => 'Sampai';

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
  String get priceRangeInvalidDateError => 'Pilih tanggalnya dulu.';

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
  String get deductionFormValidFromLabel => 'Mulai berlaku';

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
  String get actionFailedMessage =>
      'Tindakan belum berhasil. Periksa isian, lalu coba lagi.';

  @override
  String get weighingStartButton => 'Mulai timbang';

  @override
  String get weighingPickLocationTitle => 'Timbang di mana?';

  @override
  String get weighingNoLocation =>
      'Belum ada tempat timbang. Tambahkan dulu di pengaturan usaha.';

  @override
  String weighingPreviousSessionTitle(String date) {
    return 'Sesi $date belum ditutup';
  }

  @override
  String get weighingPreviousSessionBody =>
      'Lanjutkan sesi itu, atau buka sesi baru untuk hari ini?';

  @override
  String get weighingNewSessionButton => 'Sesi baru';

  @override
  String get weighingDraftsSectionTitle => 'Belum selesai';

  @override
  String weighingDraftCount(int count) {
    return '$count draf belum selesai';
  }

  @override
  String get weighingDiscardDraftBody => 'Timbangan di draf ini akan dihapus.';

  @override
  String get weighingCloseSessionButton => 'Tutup sesi';

  @override
  String get weighingCloseSessionHasDrafts =>
      'Selesaikan atau buang draf dulu sebelum menutup sesi.';

  @override
  String get weighingSackCountInvalidError =>
      'Jumlah karung harus angka bulat.';

  @override
  String get weighingAdjustmentInvalidError =>
      'Penyesuaian harus angka rupiah, misalnya 5000 atau -5000.';

  @override
  String correctionNewPriceForQualityLabel(String quality) {
    return 'Harga baru $quality (Rp/kg)';
  }

  @override
  String weighingPendingTitle(String weight) {
    return '$weight belum ditambahkan';
  }

  @override
  String get weighingPendingBody =>
      'Berat ini sudah diketik, tetapi belum masuk nota. Tambahkan dulu? Kalau salah ketik, pilih Batal lalu hapus angkanya.';

  @override
  String get weighingPendingConfirm => 'Tambahkan dan lanjut';

  @override
  String get weighingPendingTaraError =>
      'Tara atau jumlah karung belum masuk nota. Isi beratnya lalu tekan Tambah timbangan, atau kosongkan kolomnya.';

  @override
  String get weighingTaraCheckHint => 'Periksa tara';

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

  @override
  String get receiptReviewTitle => 'Periksa nota';

  @override
  String get receiptLockedTitle => 'Nota terkunci';

  @override
  String get receiptNotFound => 'Nota tidak ditemukan.';

  @override
  String get receiptNumberLabel => 'Nomor nota';

  @override
  String get receiptDraftBadge => 'Draf';

  @override
  String get receiptLockedBadge => 'Terkunci';

  @override
  String get receiptPricePendingBadge => 'Menunggu harga';

  @override
  String get receiptCancelledBadge => 'Dibatalkan';

  @override
  String receiptReplacedBanner(String number) {
    return 'Nota ini sudah diganti oleh nota $number.';
  }

  @override
  String get receiptMemberLabel => 'Anggota';

  @override
  String get receiptDelivererLabel => 'Diantar oleh';

  @override
  String get receiptDateLabel => 'Tanggal';

  @override
  String get receiptLocationLabel => 'Tempat';

  @override
  String get receiptWeighingsTitle => 'Rincian timbangan';

  @override
  String get receiptBrutoLabel => 'Berat kotor';

  @override
  String get receiptTaraLabel => 'Tara';

  @override
  String receiptDeductionLine(String name) {
    return 'Potongan $name';
  }

  @override
  String get receiptNettoLabel => 'Netto';

  @override
  String receiptPricePerKgLabel(String price) {
    return '$price/kg';
  }

  @override
  String get receiptPricePendingText => 'Menunggu harga';

  @override
  String get receiptAdjustmentLabel => 'Penyesuaian';

  @override
  String get receiptTotalNettoLabel => 'Total netto';

  @override
  String get receiptTotalValueLabel => 'Total nilai';

  @override
  String get receiptPaymentPaidLabel => 'Sudah dibayar';

  @override
  String get receiptPaymentRemainingLabel => 'Sisa tagihan';

  @override
  String get receiptLockButton => 'Kunci nota';

  @override
  String receiptLockedSuccess(String number) {
    return 'Nota $number berhasil dikunci.';
  }

  @override
  String get receiptShareButton => 'Bagikan nota';

  @override
  String get receiptShareOtherNumberButton => 'Kirim ke nomor lain';

  @override
  String get receiptShareWhatsappOpened =>
      'WhatsApp dibuka untuk membagikan nota.';

  @override
  String get receiptShareFallbackUsed =>
      'WhatsApp tidak tersedia. Tautan nota disalin ke menu berbagi.';

  @override
  String get receiptShareFailed => 'Gagal membuka aplikasi berbagi.';

  @override
  String get receiptShareOtherNumberTitle => 'Kirim ke nomor WhatsApp lain';

  @override
  String get receiptShareOtherNumberHint => 'Contoh: 081234567890';

  @override
  String get receiptShareSendButton => 'Kirim';

  @override
  String get receiptFeedbackSectionTitle => 'Tanggapan anggota';

  @override
  String get receiptFeedbackNone => 'Belum ditanggapi';

  @override
  String get receiptFeedbackMatched => 'Cocok';

  @override
  String get receiptFeedbackDisputed => 'Disanggah';

  @override
  String get receiptFeedbackDisputedReplied => 'Disanggah, sudah dijawab';

  @override
  String receiptFeedbackMemberReason(String reason) {
    return 'Alasan anggota: $reason';
  }

  @override
  String receiptFeedbackCollectorReply(String reply) {
    return 'Penjelasan Anda: $reply';
  }

  @override
  String get receiptReplyFieldLabel => 'Tulis penjelasan Anda';

  @override
  String get receiptReplyFieldHint =>
      'Contoh: Potongan 5% sudah sesuai kadar air saat ditimbang';

  @override
  String get receiptReplyButton => 'Kirim penjelasan';

  @override
  String get receiptReplySaved =>
      'Penjelasan tersimpan. Angka nota tetap tidak berubah.';

  @override
  String get collectorHomeRecentReceiptsTitle => 'Nota terbaru & tanggapan';

  @override
  String get debtSectionTitle => 'Utang anggota';

  @override
  String get debtOpenHistoryButton => 'Lihat utang & riwayat';

  @override
  String debtScreenTitle(String memberName) {
    return 'Utang • $memberName';
  }

  @override
  String get debtBalanceLabel => 'Saldo utang saat ini';

  @override
  String debtDepositBalanceLabel(String amount) {
    return 'Titipan anggota: $amount';
  }

  @override
  String get debtStateNormal => 'Normal';

  @override
  String get debtStateDisputed => 'Dipersoalkan';

  @override
  String get debtStateFrozen => 'Dibekukan';

  @override
  String get debtStateAutoDeductionOffHint =>
      'Potong utang otomatis dimatikan (terisi Rp0 saat bayar nota).';

  @override
  String debtHeirLabel(String heirName) {
    return 'Ahli waris: $heirName';
  }

  @override
  String get debtAddButton => 'Tambah utang';

  @override
  String get debtPayButton => 'Bayar utang';

  @override
  String get debtManageStateButton => 'Ubah keadaan utang';

  @override
  String get debtManageStateTitle => 'Keadaan utang anggota';

  @override
  String get debtHeirFieldLabel => 'Nama ahli waris (wajib saat dibekukan)';

  @override
  String get debtStateReasonLabel => 'Catatan perubahan (opsional)';

  @override
  String get debtStateSaveButton => 'Simpan keadaan';

  @override
  String get debtStateSavedMessage => 'Keadaan utang diperbarui.';

  @override
  String get debtHistoryTitle => 'Riwayat utang';

  @override
  String get debtHistoryEmpty => 'Belum ada catatan utang atau cicilan.';

  @override
  String get debtTypeNewDebt => 'Utang baru';

  @override
  String get debtTypeOpeningBalance => 'Saldo awal utang';

  @override
  String get debtTypeCashInstallment => 'Cicilan tunai';

  @override
  String get debtTypeDebtDeduction => 'Potong utang nota';

  @override
  String get debtTypeReversal => 'Pembatalan (pembalik)';

  @override
  String debtDueDateLabel(String date) {
    return 'Jatuh tempo: $date';
  }

  @override
  String get debtReversedBadge => 'Sudah dibatalkan';

  @override
  String get debtReverseButton => 'Batalkan';

  @override
  String get debtReverseDialogTitle => 'Batalkan catatan ini?';

  @override
  String get debtReverseDialogBody =>
      'Catatan lama tetap tersimpan dan baris pembalik akan dibuat agar saldo kembali.';

  @override
  String get debtReverseReasonLabel => 'Alasan pembatalan';

  @override
  String get debtReverseReasonHint => 'Contoh: Salah ketik angka';

  @override
  String get debtReverseConfirmButton => 'Buat pembalik';

  @override
  String get debtReverseSuccess => 'Baris pembalik berhasil dibuat.';

  @override
  String get debtAlreadyReversedError => 'Baris ini sudah pernah dibatalkan.';

  @override
  String get debtSendDetailWaButton => 'Kirim rincian WA';

  @override
  String get debtSendDetailWaOpened =>
      'WhatsApp dibuka. Periksa pesan lalu tekan kirim sendiri.';

  @override
  String get debtSendDetailWaFallback =>
      'WhatsApp tidak tersedia. Rincian utang disalin untuk dibagikan.';

  @override
  String debtViewPhotosButton(int count) {
    return 'Foto kesepakatan ($count)';
  }

  @override
  String get debtAddFollowUpPhotoButton => 'Tambah foto susulan';

  @override
  String get debtPhotoSavedMessage => 'Foto kesepakatan tersimpan di HP.';

  @override
  String get debtPhotosDialogTitle => 'Foto kesepakatan';

  @override
  String get debtAddScreenTitle => 'Tambah utang';

  @override
  String get debtOpeningBalanceToggle =>
      'Utang lama sebelum pakai aplikasi (saldo awal)';

  @override
  String get debtAmountLabel => 'Jumlah (Rp)';

  @override
  String get debtAmountInvalidError => 'Masukkan jumlah lebih dari Rp0.';

  @override
  String get debtDueDateFieldLabel => 'Jatuh tempo (boleh dikosongkan)';

  @override
  String get debtNoteFieldLabel => 'Catatan (opsional)';

  @override
  String get debtAttachPhotoButton => 'Tambah foto kesepakatan (opsional)';

  @override
  String get debtPhotoAttachedLabel => 'Foto kesepakatan siap disimpan';

  @override
  String get debtSaveNewButton => 'Simpan utang';

  @override
  String get debtSavedMessage => 'Utang berhasil dicatat.';

  @override
  String get debtPayScreenTitle => 'Bayar utang';

  @override
  String get debtPayAmountLabel => 'Jumlah pembayaran (Rp)';

  @override
  String get debtPaySourceCash => 'Tunai';

  @override
  String get debtPaySourceTransfer => 'Transfer';

  @override
  String debtPayExceedsWarning(String balance) {
    return 'Pembayaran melebihi saldo utang ($balance).';
  }

  @override
  String get debtPayRejectExcessOption => 'Tolak kelebihan (perbaiki angka)';

  @override
  String debtPayStoreAsDepositOption(String excess) {
    return 'Jadikan kelebihannya titipan ($excess)';
  }

  @override
  String get debtPaySubmitButton => 'Simpan pembayaran';

  @override
  String get debtPaySuccessMessage => 'Pembayaran utang berhasil dicatat.';

  @override
  String paymentScreenTitle(String memberName) {
    return 'Bayar $memberName';
  }

  @override
  String paymentReceiptMeta(String weightText, String totalText) {
    return '$weightText, $totalText';
  }

  @override
  String get paymentRemainingBillLabel => 'Sisa tagihan';

  @override
  String get paymentMemberDebtLabel => 'Saldo utang';

  @override
  String get paymentMemberDepositLabel => 'Titipan tersedia';

  @override
  String get paymentDebtDeductionQuestion => 'Potong utangnya berapa?';

  @override
  String paymentDebtDeductionLimitHint(String limit) {
    return 'Batas potong utang: $limit';
  }

  @override
  String get paymentDebtDeductionOwnerShareNote =>
      'Bagian pemilik lahan tidak ikut dipotong utang.';

  @override
  String paymentDebtDeductionNotOffered(String state) {
    return 'Utang sedang $state, potong utang bawaan Rp0.';
  }

  @override
  String get paymentDebtDeductionNoneOption => 'Tidak dipotong';

  @override
  String get paymentDebtDeductionMaxOption => 'Paling banyak';

  @override
  String get paymentDebtDeductionFieldLabel => 'Potong utang (Rp)';

  @override
  String paymentDebtDeductionExceedsError(String limit) {
    return 'Potong utang tidak boleh melebihi batas $limit.';
  }

  @override
  String get paymentUseDepositLabel => 'Pakai titipan (Rp)';

  @override
  String get paymentUseDepositExceedsError =>
      'Titipan yang dipakai melebihi batas yang tersedia.';

  @override
  String get paymentCashAmountLabel => 'Uang tunai / transfer (Rp)';

  @override
  String get paymentRoundingSectionLabel =>
      'Pembulatan uang tunai (maks Rp1.000)';

  @override
  String get paymentRoundingNone => 'Tanpa pembulatan';

  @override
  String get paymentRoundingDown => 'Bulatkan turun';

  @override
  String get paymentRoundingUp => 'Bulatkan naik';

  @override
  String get paymentRoundingAmountLabel => 'Jumlah pembulatan (Rp)';

  @override
  String get paymentRoundingExceedsError =>
      'Pembulatan tidak boleh melebihi Rp1.000.';

  @override
  String get paymentReceiverNoteLabel => 'Diterima oleh / catatan (opsional)';

  @override
  String get paymentReceiverNoteHint =>
      'Contoh: Diterima istri atau nomor bukti transfer';

  @override
  String paymentOverpaymentTitle(String excess) {
    return 'Kelebihan bayar $excess';
  }

  @override
  String get paymentOverpaymentToDeposit =>
      'Jadikan titipan untuk nota berikutnya';

  @override
  String get paymentOverpaymentToDebt => 'Jadikan utang anggota';

  @override
  String paymentHandoverHeroLabel(String memberName) {
    return 'Serahkan uang ke $memberName';
  }

  @override
  String paymentRemainingDebtAfter(String amount) {
    return 'Utang setelah bayar: $amount';
  }

  @override
  String get paymentSubmitButton => 'Simpan pembayaran';

  @override
  String get paymentSavedSuccess => 'Pembayaran berhasil dicatat.';

  @override
  String get paymentStatusUnpaid => 'Belum dibayar';

  @override
  String get paymentStatusPartial => 'Dibayar sebagian';

  @override
  String get paymentStatusPaid => 'Lunas';

  @override
  String get paymentStatusOverpaid => 'Lebih bayar';

  @override
  String get paymentPayReceiptButton => 'Bayar nota';

  @override
  String get paymentHistorySectionTitle => 'Riwayat pembayaran';

  @override
  String get paymentHistoryEmpty => 'Belum ada pembayaran untuk nota ini.';

  @override
  String get paymentCancelledBadge => 'Dibatalkan';

  @override
  String get paymentCancelButton => 'Batalkan pembayaran';

  @override
  String get paymentCancelDialogTitle => 'Batalkan pembayaran ini?';

  @override
  String get paymentCancelReasonLabel => 'Alasan pembatalan';

  @override
  String get paymentCancelReasonHint =>
      'Contoh: Salah catat atau transfer gagal';

  @override
  String get paymentCancelConfirmButton => 'Batalkan sekarang';

  @override
  String get paymentCancelSuccess =>
      'Pembayaran dibatalkan dengan baris pembalik.';

  @override
  String get paymentMultiScreenTitle => 'Bayar beberapa nota';

  @override
  String get paymentMultiEmpty =>
      'Tidak ada nota belum dibayar untuk anggota ini.';

  @override
  String get paymentMultiAmountLabel => 'Jumlah uang yang dibayarkan (Rp)';

  @override
  String get paymentMultiSubmitButton => 'Bayar nota terpilih';

  @override
  String get paymentMultiAllocationPreviewTitle =>
      'Pembagian dari nota terlama';

  @override
  String get paymentDuplicateScreenTitle => 'Mungkin dibayar dua kali';

  @override
  String get paymentDuplicateEmpty =>
      'Tidak ada nota yang diduga dibayar dua kali.';

  @override
  String paymentDuplicateBanner(String devices, String amount) {
    return 'Nota ini diduga dibayar dua kali dari dua HP ($devices), lebih bayar $amount.';
  }

  @override
  String get paymentDuplicateChoiceBothPaid =>
      'Memang dibayar dua kali (jadi titipan)';

  @override
  String get paymentDuplicateChoiceRecordedTwice =>
      'Tercatat dua kali (batalkan satu)';

  @override
  String get paymentDuplicateResolvedSuccess =>
      'Dugaan bayar ganda sudah diselesaikan.';

  @override
  String get pricePendingLockButton => 'Harga menyusul';

  @override
  String get pricePendingListTitle => 'Daftar harga menyusul';

  @override
  String get pricePendingEmpty => 'Tidak ada nota yang menunggu harga.';

  @override
  String get pricePendingFillSectionTitle => 'Isi harga per kualitas';

  @override
  String pricePendingPriceFieldLabel(String qualityName) {
    return 'Harga $qualityName (Rp/kg)';
  }

  @override
  String pricePendingAdvancePaidLabel(String amount) {
    return 'Uang muka: $amount';
  }

  @override
  String get pricePendingGiveAdvanceButton => 'Beri uang muka';

  @override
  String get pricePendingAdvanceDialogTitle => 'Catat uang muka';

  @override
  String get pricePendingAdvanceAmountLabel => 'Jumlah uang muka (Rp)';

  @override
  String get pricePendingAdvanceSaved => 'Uang muka berhasil dicatat.';

  @override
  String get pricePendingSubmitButton => 'Simpan harga dan kunci nota';

  @override
  String pricePendingFillSuccess(int count) {
    return '$count nota berhasil diisi harganya.';
  }

  @override
  String get pricePendingStillWaiting => 'Masih menunggu harga kualitas lain';

  @override
  String pricePendingOverpaidPreview(String amount) {
    return 'Lebih bayar $amount';
  }

  @override
  String pricePendingRemainingPreview(String amount) {
    return 'Sisa tagihan $amount';
  }

  @override
  String pricePendingSummaryCallout(int count, String weight) {
    return '$count nota ($weight) masih menunggu harga';
  }

  @override
  String get correctionScreenTitle => 'Koreksi atau batalkan nota';

  @override
  String get correctionButton => 'Koreksi / Batalkan';

  @override
  String get correctionModeFix => 'Koreksi angka / anggota';

  @override
  String get correctionModeCancelOnly => 'Batalkan nota saja';

  @override
  String get correctionReasonLabel => 'Alasan koreksi atau pembatalan (wajib)';

  @override
  String get correctionReasonHint =>
      'Contoh: Harga salah ketik atau salah pilih anggota';

  @override
  String get correctionReasonRequiredError =>
      'Alasan wajib diisi sebelum melanjutkan.';

  @override
  String get correctionNewPriceLabel => 'Harga per kg baru (Rp)';

  @override
  String get correctionNewMemberLabel => 'Anggota nota pengganti';

  @override
  String get correctionSubmitFixButton => 'Simpan koreksi dan kunci';

  @override
  String get correctionSubmitCancelButton => 'Batalkan nota sekarang';

  @override
  String get correctionSuccess => 'Nota berhasil dikoreksi.';

  @override
  String get correctionCancelSuccess =>
      'Nota dibatalkan. Pembayaran yang ada dipindahkan ke titipan.';

  @override
  String get correctionChainTitle => 'Riwayat koreksi nota';

  @override
  String get correctionStatusCancelled => 'Dibatalkan';

  @override
  String get correctionStatusActive => 'Berlaku';

  @override
  String get correctionOldLabel => 'Nota lama';

  @override
  String get correctionNewLabel => 'Nota baru';

  @override
  String correctionDeltaLabel(String delta) {
    return 'Selisih: $delta';
  }

  @override
  String get correctionBulkTitle => 'Koreksi banyak nota';

  @override
  String correctionBulkSubmitButton(int count) {
    return 'Koreksi $count nota sekaligus';
  }

  @override
  String get reportsScreenTitle => 'Laporan pengepul';

  @override
  String get reportsTabSummary => 'Rekap';

  @override
  String get reportsTabUnpaid => 'Belum dibayar';

  @override
  String get reportsTabCharts => 'Grafik';

  @override
  String get reportsPeriodSession => 'Per sesi';

  @override
  String get reportsPeriodMonth => 'Per bulan';

  @override
  String get reportsPeriodRange => 'Rentang';

  @override
  String get reportsEmptyTitle => 'Belum ada nota terkunci';

  @override
  String get reportsEmptyDescription =>
      'Mulai timbang untuk melihat rekap kg, rupiah, dan belum dibayar.';

  @override
  String get reportsStartWeighingButton => 'Timbang sekarang';

  @override
  String get reportsTotalKgLabel => 'Total berat bersih';

  @override
  String get reportsTotalValueLabel => 'Total rupiah';

  @override
  String get reportsTotalPaidLabel => 'Sudah dibayar';

  @override
  String get reportsTotalUnpaidLabel => 'Belum dibayar';

  @override
  String get reportsShowCancelledToggle => 'Tampilkan nota dibatalkan';

  @override
  String get reportsPerMemberTitle => 'Rincian per anggota';

  @override
  String get reportsMonthUpdatedBadge => 'Diperbarui';

  @override
  String get reportsUnpaidEmpty => 'Semua nota sudah lunas.';

  @override
  String get reportsUnpaidOldestHint => 'Diurutkan dari nota paling lama.';

  @override
  String get reportsChartKgTitle => 'Berat bersih per bulan (kg)';

  @override
  String get reportsChartPriceTitle => 'Harga rata-rata per bulan (Rp/kg)';

  @override
  String get reportsChartNoData => 'Belum ada data bulanan untuk ditampilkan.';

  @override
  String reportsAveragePriceLabel(String price) {
    return 'Harga rata-rata: $price/kg';
  }

  @override
  String get plotsOwnerHomeTitle => 'Kebun saya';

  @override
  String get plotsWorkerHomeTitle => 'Garapan saya';

  @override
  String get plotsEmptyOwnerHint =>
      'Belum ada kebun terdaftar. Daftarkan kebun pertama Anda.';

  @override
  String get plotsEmptyWorkerHint =>
      'Belum ada kebun garapan. Tunggu undangan dari pemilik kebun.';

  @override
  String get plotsAddButton => 'Tambah kebun';

  @override
  String get plotsRegisterTitle => 'Kebun baru';

  @override
  String get plotsStep1Question => 'Kebunnya apa?';

  @override
  String get plotsStep2Question => 'Siapa yang menggarap?';

  @override
  String get plotsStep3Question => 'Berapa bagian Anda?';

  @override
  String get plotsNameLabel => 'Nama kebun';

  @override
  String get plotsNameHint => 'Contoh: Kebun Simpang';

  @override
  String get plotsAreaLabel => 'Luas (hektare)';

  @override
  String get plotsAreaHint => 'Contoh: 2 atau 1,5';

  @override
  String get plotsPlantingYearLabel => 'Tahun tanam (opsional)';

  @override
  String get plotsAlreadyProducingLabel => 'Kebun sudah menghasilkan';

  @override
  String get plotsMaxIdleDaysLabel => 'Batas hari kosong (hari)';

  @override
  String get plotsMaxRemitDaysLabel => 'Batas hari setor (hari)';

  @override
  String get plotsCollectionPointTitle => 'Titik tempat kumpul (opsional)';

  @override
  String get plotsCollectionLatLabel => 'Garis lintang (lat)';

  @override
  String get plotsCollectionLngLabel => 'Garis bujur (lng)';

  @override
  String get plotsWorkerModeSelf => 'Saya garap sendiri';

  @override
  String get plotsWorkerModeWithApp => 'Penggarap pakai aplikasi (undang WA)';

  @override
  String get plotsWorkerModeNoPhone => 'Penggarap tanpa smartphone';

  @override
  String get plotsKnownWorkersTitle => 'Penggarap yang sudah dikenal';

  @override
  String get plotsWorkerNameLabel => 'Nama penggarap';

  @override
  String get plotsWageModeShare => 'Bagi hasil';

  @override
  String get plotsWageModeWage => 'Upah (bagian pemilik 100%)';

  @override
  String get plotsPresetHalf => 'Bagi dua (50%)';

  @override
  String get plotsPresetThird => 'Bagi tiga (1/3)';

  @override
  String get plotsPresetQuarter => 'Bagi empat (25%)';

  @override
  String get plotsPresetTwoFifths => 'Bagi lima (40%)';

  @override
  String get plotsCustomPercentLabel => 'Persentase bagian pemilik (0–100%)';

  @override
  String get plotsPercentRequiredError =>
      'Pilih atau isi persentase bagi hasil terlebih dahulu.';

  @override
  String get plotsPayMethodViaWorker => 'Uang lewat penggarap';

  @override
  String get plotsPayMethodSeparate => 'Dibayar terpisah';

  @override
  String get plotsPaperPhotoButton =>
      'Lampirkan foto perjanjian kertas (opsional)';

  @override
  String get plotsPaperPhotoAttached => 'Foto perjanjian kertas terlampir';

  @override
  String get plotsNextButton => 'Lanjut';

  @override
  String get plotsBackButton => 'Kembali';

  @override
  String get plotsSaveAndInviteButton => 'Simpan dan kirim undangan';

  @override
  String get plotsSavePlotButton => 'Simpan kebun';

  @override
  String get plotsSavedSuccess => 'Kebun berhasil didaftarkan.';

  @override
  String get plotsStatusWaitingWorker => 'Menunggu persetujuan penggarap';

  @override
  String get plotsStatusActive => 'Aktif';

  @override
  String plotsCodeLabel(String code) {
    return 'Kode kebun: $code';
  }

  @override
  String get plotsCodePendingLabel => 'Kode terbit setelah penggarap setuju';

  @override
  String get plotsAgreementTitle => 'Persetujuan penggarap';

  @override
  String get plotsAgreementMonitoringTitle => 'Aturan pemantauan dan setor';

  @override
  String plotsAgreementMonitoringBody(int remitDays, int idleDays) {
    return 'Sebelum setuju, ketahui aturan kebun ini: batas hari setor $remitDays hari, batas hari kosong $idleDays hari, ada pemeriksaan otomatis, pengambilan lokasi saat memotret panen/kegiatan, dan kemungkinan cek acak oleh pemilik.';
  }

  @override
  String get plotsAgreementAcceptButton => 'Setuju dan aktifkan';

  @override
  String get plotsAgreementRejectButton => 'Tolak';

  @override
  String get plotsAgreementAcceptedSuccess =>
      'Garapan aktif dan kode kebun telah terbit.';

  @override
  String get plotsAgreementRejectedMessage =>
      'Undangan ditolak. Pemilik kebun diberi kabar.';

  @override
  String get plotsShareRuleChangeButton => 'Ubah bagi hasil';

  @override
  String get plotsUpdateAreaButton => 'Ubah luas';

  @override
  String get plotsDetachAccountButton => 'Lepaskan akun & undang ulang';

  @override
  String get plotsPaperAgreementBadge => 'Disetujui di kertas';

  @override
  String get plotSettingsTitle => 'Atur kebun';

  @override
  String get plotSettingsOpenButton => 'Atur luas dan penggarap';

  @override
  String get plotSettingsAreaTitle => 'Luas kebun';

  @override
  String get plotSettingsAreaQuestion => 'Berapa luas kebun sekarang?';

  @override
  String plotSettingsAreaExplain(String area) {
    return 'Sekarang tercatat $area. Luas baru berlaku mulai bulan ini. Bulan yang lalu tidak berubah.';
  }

  @override
  String get plotSettingsAreaReasonTypo => 'Dulu salah isi';

  @override
  String get plotSettingsAreaReasonAdded => 'Kebun bertambah';

  @override
  String get plotSettingsAreaReasonSold => 'Sebagian kebun dijual';

  @override
  String get plotSettingsAreaMissing => 'Luas belum diisi. Contoh: 2 atau 1,5.';

  @override
  String get plotSettingsAreaReasonMissing =>
      'Pilih dulu kenapa luasnya berubah.';

  @override
  String get plotSettingsAreaSave => 'Simpan luas baru';

  @override
  String get plotSettingsAreaSaved => 'Luas kebun sudah diubah.';

  @override
  String plotSettingsShareLine(String share) {
    return 'Bagian Anda sekarang $share';
  }

  @override
  String plotSettingsShareWaiting(String share, String name) {
    return 'Usulan $share menunggu persetujuan $name';
  }

  @override
  String plotSettingsShareWorkerAsks(String share) {
    return 'Penggarap mengusulkan bagian Anda $share';
  }

  @override
  String plotSettingsApproveShare(String share) {
    return 'Setujui bagian Anda $share';
  }

  @override
  String plotSettingsShareExplain(String name) {
    return 'Bagian yang lama tetap berlaku sampai $name setuju.';
  }

  @override
  String plotSettingsPaperExplain(String name) {
    return '$name belum punya akun. Potret perjanjian baru yang sudah ditandatangani.';
  }

  @override
  String get plotSettingsPaperPhotoButton => 'Potret perjanjian';

  @override
  String get plotSettingsPaperPhotoRequired =>
      'Bagi hasil belum berubah, karena perjanjiannya belum dipotret.';

  @override
  String get plotSettingsShareSame =>
      'Bagian ini sama dengan yang sekarang. Pilih yang lain.';

  @override
  String plotSettingsShareSend(String name) {
    return 'Kirim usulan ke $name';
  }

  @override
  String plotSettingsShareProposed(String name) {
    return 'Usulan dikirim. Bagian lama berlaku sampai $name setuju.';
  }

  @override
  String get plotSettingsShareSaved => 'Bagi hasil baru sudah berlaku.';

  @override
  String get plotSettingsResendInviteButton => 'Kirim ulang undangan WA';

  @override
  String get plotSettingsInviteToAppButton => 'Undang ke aplikasi lewat WA';

  @override
  String get plotSettingsDetachButton => 'Ganti akun penggarap';

  @override
  String plotSettingsDetachTitle(String name) {
    return 'Ganti akun $name?';
  }

  @override
  String get plotSettingsDetachBody =>
      'Akun yang lama tidak bisa membuka kebun ini lagi. Catatan dan uangnya tetap. Undangan baru dikirim lewat WA.';

  @override
  String get plotSettingsDetachConfirm => 'Ganti dan undang ulang';

  @override
  String get plotSettingsReinviteReason => 'Diundang ulang oleh pemilik';

  @override
  String get plotSettingsAddWorkerButton => 'Tambah penggarap';

  @override
  String get plotSettingsWorkerNameMissing => 'Nama penggarap belum diisi.';

  @override
  String get plotSettingsSaveWorkerButton => 'Simpan penggarap';

  @override
  String plotSettingsWorkerAdded(String name) {
    return '$name sudah ditambahkan.';
  }

  @override
  String plotSettingsInviteWaMessage(String name, String plotName, String url) {
    return 'Halo $name, Anda diundang menggarap $plotName lewat BukuTimbang. Buka tautan ini untuk membaca pembagian hasil dan menyetujuinya: $url';
  }

  @override
  String get plotsShareChangeTitle => 'Bagi hasil baru';

  @override
  String get plotsShareChangeQuestion => 'Pemilik mengusulkan bagi hasil baru';

  @override
  String plotsShareChangeNow(String workerShare, String ownerShare) {
    return 'Sekarang: Anda $workerShare, pemilik $ownerShare';
  }

  @override
  String plotsShareChangeNew(String workerShare, String ownerShare) {
    return 'Usulan: Anda $workerShare, pemilik $ownerShare';
  }

  @override
  String get plotsShareChangeAccept => 'Setuju bagi hasil baru';

  @override
  String get plotsShareChangeDecline => 'Belum setuju';

  @override
  String get plotsShareChangeAccepted => 'Bagi hasil baru sudah berlaku.';

  @override
  String get plotsShareChangeDeclined =>
      'Bagian lama tetap berlaku. Pemilik diberi kabar.';

  @override
  String get plotsWageBadge => 'Upah (100% pemilik)';

  @override
  String get plotQrScreenTitle => 'Kode QR kebun';

  @override
  String get plotQrShowToCollectorHint =>
      'Tunjukkan kode ini ke pengepul saat menimbang.';

  @override
  String get plotQrCopyCodeButton => 'Salin kode';

  @override
  String get plotQrCodeCopied => 'Kode kebun disalin.';

  @override
  String get plotScanTitle => 'Hubungkan ke kebun';

  @override
  String get plotScanCameraButton => 'Pindai kode QR';

  @override
  String get plotScanManualLabel => 'Atau ketik kode kebun';

  @override
  String get plotScanManualHint => 'Contoh: K7Q2M9AB';

  @override
  String get plotScanAddCodeButton => 'Tambah kebun';

  @override
  String get plotScanInvalidCodeError =>
      'Kode kebun tidak valid atau sudah dimatikan.';

  @override
  String get plotScanCommodityMismatchError =>
      'Komoditas kebun tidak cocok dengan bisnis Anda. Nota tetap bisa dikunci tanpa dihubungkan.';

  @override
  String get plotScanSplitKgTitle => 'Bagi kg per kebun';

  @override
  String plotScanSplitKgMismatchError(String expectedKg) {
    return 'Jumlah kg kebun harus sama dengan total netto ($expectedKg).';
  }

  @override
  String plotScanDebtCapLabel(String cap) {
    return 'Batas potong utang: $cap';
  }

  @override
  String get plotScanSamePartyBadge => 'Pihak yang sama';

  @override
  String get plotScanRetroactiveBadge => 'Dihubungkan susulan';

  @override
  String get plotScanConfirmButton => 'Pakai kebun ini';

  @override
  String get plotOriginPromptTitle => 'Dari kebun mana?';

  @override
  String get plotOriginPromptBody =>
      'Anggota ini pernah menjual dari kebun bagi hasil. Apakah hasil ini dari kebun bagi hasil?';

  @override
  String get plotOriginScanOption => 'Pindai kode kebun';

  @override
  String get plotOriginNotSharePlotOption => 'Bukan dari kebun bagi hasil';

  @override
  String get plotLinkRetroactiveButton => 'Hubungkan ke kebun';

  @override
  String get plotLinkRetroactiveSuccess =>
      'Nota berhasil dihubungkan susulan ke kebun.';

  @override
  String plotLinkDebtExceededWarning(String excess) {
    return 'Potongan utang sebelumnya melebihi bagian penggarap sebesar $excess. Pembayaran lama tidak diubah dan bagian pemilik tetap penuh.';
  }

  @override
  String get plotLinkedSectionTitle => 'Terhubung ke kebun';

  @override
  String get plotRejectReceiptTitle => 'Tolak nota kebun';

  @override
  String get plotRejectReceiptHint =>
      'Jelaskan mengapa nota ini bukan panen dari kebun ini.';

  @override
  String get plotRejectReasonLabel => 'Alasan penolakan';

  @override
  String get plotRejectSubmitButton => 'Tolak nota';

  @override
  String get plotRejectSuccess =>
      'Nota ditolak dan tidak masuk hitungan kebun.';

  @override
  String get gardenHarvestButton => 'Panen';

  @override
  String get gardenSellButton => 'Jual';

  @override
  String get gardenHistoryButton => 'Riwayat';

  @override
  String get gardenNextTasksTitle => 'Pekerjaan berikutnya';

  @override
  String get gardenShareSummaryTitle => 'Bagi hasil kebun';

  @override
  String get gardenSelectPlotTitle => 'Pilih kebun';

  @override
  String get gardenSelectPlotHint =>
      'Pilih kebun yang dipanen sebelum memotret.';

  @override
  String get gardenNearestPlotBadge => 'Kebun terdekat';

  @override
  String get gardenHarvestScreenTitle => 'Catat panen';

  @override
  String get gardenCapturePhotoButton => 'Ambil foto';

  @override
  String get gardenPhotoBlurryWarning =>
      'Foto terlihat buram. Potret ulang atau kirim dengan tanda buram?';

  @override
  String get gardenPhotoRetakeButton => 'Foto ulang';

  @override
  String get gardenPhotoKeepBlurryButton => 'Tetap pakai foto ini';

  @override
  String get gardenRubberCloseUpHint =>
      'Potret getah dari dekat agar kebersihan terlihat jelas.';

  @override
  String get gardenNoPhotoToggle => 'Kamera tidak bisa dipakai';

  @override
  String get gardenNoPhotoReasonLabel => 'Kenapa tidak ada foto?';

  @override
  String get gardenNoPhotoReasonRequired =>
      'Isi alasan mengapa tidak ada foto panen.';

  @override
  String get gardenNoPhotoBadge => 'Tanpa foto';

  @override
  String get gardenRecordedLateBadge => 'Dicatat belakangan';

  @override
  String get gardenLocationUnavailableBadge => 'Lokasi tidak tersedia';

  @override
  String get gardenMockLocationBadge => 'Lokasi tiruan terdeteksi';

  @override
  String get gardenFieldWeightLabel => 'Berat (kg)';

  @override
  String get gardenUnitCountLabel => 'Jumlah keping atau tandan';

  @override
  String get gardenHarvestStateLabel => 'Keadaan panen';

  @override
  String get gardenStateAtPlot => 'Di kebun';

  @override
  String get gardenStateHeld => 'Ditahan';

  @override
  String get gardenStateSold => 'Terjual';

  @override
  String get gardenStateLost => 'Hilang';

  @override
  String get gardenLostCarrierLabel => 'Nama pengangkut dan ceritanya';

  @override
  String get gardenLostRequiresEvidence =>
      'Panen hilang wajib disertai foto atau catatan kejadian.';

  @override
  String get gardenHarvestNoteLabel => 'Catatan';

  @override
  String get gardenHarvestSaveButton => 'Simpan panen';

  @override
  String get gardenHarvestSaved => 'Panen berhasil dicatat.';

  @override
  String get gardenSaleScreenTitle => 'Catat penjualan';

  @override
  String get gardenSaleCameraPhotoButton => 'Foto notanya';

  @override
  String get gardenSaleGalleryPhotoButton => 'Pilih dari galeri';

  @override
  String get gardenSaleRequiredError =>
      'Isi nama pengepul dan berat bersih dulu.';

  @override
  String get gardenPhotoFromGalleryBadge => 'Dari galeri';

  @override
  String get gardenMultiPlotPhotoNotice =>
      'Foto nota menampilkan angka seluruh nota. Pastikan sebelum mengirim.';

  @override
  String get gardenCollectorNameLabel => 'Nama pengepul';

  @override
  String gardenLastDeductionOffer(String kg) {
    return 'Potongan terakhir pengepul ini: $kg';
  }

  @override
  String get gardenBrutoKgLabel => 'Berat kotor / bruto (kg)';

  @override
  String get gardenDeductionKgLabel => 'Potongan berat (kg)';

  @override
  String get gardenNettoKgLabel => 'Berat bersih (kg)';

  @override
  String get gardenPricePerKgLabel => 'Harga per kg';

  @override
  String get gardenPricePendingLabel => 'Menunggu harga';

  @override
  String get gardenAdjustmentRupiahLabel => 'Jumlahnya';

  @override
  String get gardenAdjustmentNoteLabel => 'Untuk apa?';

  @override
  String get gardenTotalOnReceiptLabel => 'Total di nota';

  @override
  String get gardenCalculationMismatchBadge => 'Hitungan tidak cocok';

  @override
  String get gardenBrondolanToggle => 'Penjualan brondolan sawit';

  @override
  String get gardenBrondolanBadge => 'Brondolan';

  @override
  String get gardenQualityReasonLabel => 'Harga dipotong karena mutu?';

  @override
  String get gardenQualityNone => 'Tidak dipotong';

  @override
  String get gardenQualityWet => 'Basah';

  @override
  String get gardenQualityContaminated => 'Tercampur tanah / kayu';

  @override
  String get gardenQualityOther => 'Lainnya';

  @override
  String get gardenLinkHarvestsTitle => 'Pilih panen yang terjual';

  @override
  String gardenRemainingKgLabel(String kg) {
    return 'Sisa $kg';
  }

  @override
  String get gardenMultiPlotSplitToggle => 'Nota ini dari beberapa kebun';

  @override
  String get gardenHasOtherUnregisteredPlotToggle =>
      'Sebagian dari kebun yang tidak ada di aplikasi';

  @override
  String get gardenOtherPlotRemainderBadge => 'Nota ini juga memuat kebun lain';

  @override
  String get gardenSuggestEstimatedKgButton => 'Bantu bagi beratnya';

  @override
  String get gardenEstimatedKgBadge => 'Kg perkiraan';

  @override
  String gardenSplitKgMismatchError(String expectedKg) {
    return 'Jumlah kg semua kebun harus sama dengan berat bersih di nota ($expectedKg).';
  }

  @override
  String get gardenDuplicateCollectorTitle => 'Ini penjualan yang sama?';

  @override
  String gardenDuplicateCollectorBody(String collector) {
    return 'Pengepul $collector sudah mencatat nota pada tanggal ini. Jika sama, tidak perlu mencatat ulang.';
  }

  @override
  String get gardenDuplicateUseExistingButton => 'Ya, penjualan yang sama';

  @override
  String get gardenDuplicateRecordNewButton => 'Bukan, catat baru';

  @override
  String get gardenSaleSubmitButton => 'Kirim laporan jual';

  @override
  String get gardenSaleSaved => 'Laporan penjualan tersimpan.';

  @override
  String get gardenHistoryTitle => 'Riwayat kebun';

  @override
  String get gardenFilterAllPlots => 'Semua kebun';

  @override
  String get gardenUnsyncedBadge => 'Belum terkirim';

  @override
  String get gardenSevenDayPrompt =>
      'Sudah lebih dari 7 hari belum terjual. Bagaimana keadaannya?';

  @override
  String get gardenWrongPlotCancelButton => 'Salah pilih kebun';

  @override
  String get gardenWrongPlotCancelTitle => 'Batalkan karena salah kebun';

  @override
  String get gardenWrongPlotReasonLabel => 'Alasan pembatalan';

  @override
  String get gardenNoHistoryEmpty => 'Belum ada catatan panen atau penjualan.';

  @override
  String get proofStatusNeedsInspection => 'Perlu diperiksa';

  @override
  String get proofStatusPricePending => 'Menunggu harga';

  @override
  String get proofStatusVerified => 'Terverifikasi';

  @override
  String get proofStatusSufficientProof => 'Cukup bukti';

  @override
  String get proofPhotoUploadingLabel => 'Foto sedang dikirim';

  @override
  String get proofWithoutReceiptBadge => 'Tanpa nota';

  @override
  String get proofNewCollectorBadge => 'Pengepul baru';

  @override
  String get proofRubberShrinkageInfo => 'Getah menyusut saat disimpan';

  @override
  String get proofWorkerEnteredPhoneNote =>
      'Nomor diisi penggarap. Disarankan mencari nomor pengepul sendiri.';

  @override
  String get proofCrossPlotDuplicateNote =>
      'Nota ini mungkin sudah dipakai di catatan lain';

  @override
  String get remitScreenTitle => 'Kirim bagian pemilik';

  @override
  String get remitBankAccountTitle => 'Rekening pemilik';

  @override
  String get remitBankAccountEmptyHint =>
      'Pemilik belum mengisi nomor rekening di aplikasi. Minta pemilik mengisinya terlebih dahulu.';

  @override
  String get remitBankRecentlyChangedBadge => 'Baru diganti';

  @override
  String get remitAmountLabel => 'Jumlah kirim (Rp)';

  @override
  String get remitForLoanLabel => 'Untuk cicilan pinjaman (Rp, opsional)';

  @override
  String get remitMethodTransfer => 'Transfer';

  @override
  String get remitMethodCash => 'Tunai';

  @override
  String get remitProofCameraButton => 'Foto bukti kirim (kamera)';

  @override
  String get remitProofGalleryButton => 'Pilih bukti dari galeri';

  @override
  String get remitSendButton => 'Kirim setoran';

  @override
  String get remitSentSuccess => 'Setoran dicatat sebagai dikirim.';

  @override
  String get remitDifferentOwnersError =>
      'Setoran untuk pemilik yang berbeda tidak dapat digabung.';

  @override
  String remitLateBadge(int days) {
    return 'Terlambat disetor $days hari';
  }

  @override
  String remitOverpaymentNotice(String amount) {
    return 'Kelebihan setor $amount tersedia untuk nota berikutnya.';
  }

  @override
  String get remitUnpaidByCollectorButton => 'Belum dibayar pengepul';

  @override
  String get remitCollectorPaidButton => 'Sudah dibayar pengepul';

  @override
  String get remitCallCollectorSuggestion =>
      'Sudah lebih dari 14 hari belum dibayar pengepul. Disarankan menelepon pengepulnya.';

  @override
  String get remitSuggestSeparatePayment =>
      'Terlambat disetor 3 kali. Pertimbangkan cara bayar terpisah bersama penggarap.';

  @override
  String get inspectScreenTitle => 'Periksa laporan';

  @override
  String get inspectVerifyBankReminder =>
      'Periksa rekening bank atau uang tunai terlebih dahulu sebelum menekan Uang diterima.';

  @override
  String get inspectConfirmReceivedButton => 'Uang diterima';

  @override
  String get inspectUndoConfirmButton => 'Batalkan konfirmasi';

  @override
  String get inspectUndoReasonLabel => 'Alasan pembatalan konfirmasi';

  @override
  String get inspectDisputeButton => 'Belum terima';

  @override
  String get inspectAskWorkerButton => 'Tanyakan';

  @override
  String get inspectRejectExplanationButton => 'Belum bisa diterima';

  @override
  String get inspectExplainButton => 'Kirim penjelasan';

  @override
  String get inspectExplainHint => 'Tulis penjelasan singkat...';

  @override
  String get inspectMarkDifferentSaleButton => 'Nyatakan penjualan berbeda';

  @override
  String get oversightScreenTitle => 'Cek acak & Ringkasan 3 bulan';

  @override
  String get oversightPriceRefTitle => 'Acuan harga (khusus pemilik)';

  @override
  String get oversightPriceRefFieldLabel => 'Harga acuan per kg (Rp)';

  @override
  String get oversightSavePriceRefButton => 'Simpan acuan harga';

  @override
  String get oversightRandomCheckTitle => 'Cek acak bulan ini';

  @override
  String get oversightCheckMatchButton => 'Cocok';

  @override
  String get oversightCheckDifferentButton => 'Beda';

  @override
  String get oversightCheckUnreachableButton => 'Tidak terhubung';

  @override
  String get oversightSummaryTitle => 'Ringkasan 3 bulan';

  @override
  String get oversightEscalationTitle => 'Saran langkah bertahap';

  @override
  String get oversightEscalationStep1 =>
      '1. Tanyakan langsung ke penggarap dengan santun.';

  @override
  String get oversightEscalationStep2 =>
      '2. Pertimbangkan bayar terpisah dan cek acak dua nota per bulan.';

  @override
  String get oversightEscalationStep3 =>
      '3. Kunjungi kebun dan bicarakan ulang kesepakatan bersama.';

  @override
  String get monitorNotProducingLabel => 'Belum menghasilkan';

  @override
  String monitorRestingUntilLabel(String date) {
    return 'Istirahat sampai $date';
  }

  @override
  String get monitorStatusTooHigh =>
      'Terlalu tinggi, periksa apakah hasil kebun lain ikut tercatat';

  @override
  String get monitorStatusOnTrack => 'Sesuai';

  @override
  String get monitorStatusNeedsAsking => 'Perlu ditanya';

  @override
  String get monitorStatusFarBelow => 'Jauh di bawah';

  @override
  String get monitorStatusWaitingSale => 'Menunggu dijual';

  @override
  String get monitorTotalRupiahLabel => 'Total rupiah semua kebun';

  @override
  String get monitorTotalRubberKgLabel => 'Total karet';

  @override
  String get monitorTotalPalmKgLabel => 'Total sawit';

  @override
  String monitorFairYieldLabel(String kg) {
    return 'Hasil wajar: $kg';
  }

  @override
  String monitorActualYieldLabel(String kg) {
    return 'Realita: $kg';
  }

  @override
  String monitorBenchmarkPerHaLabel(String kg) {
    return 'Patokan per ha: $kg/ha';
  }

  @override
  String monitorPlotAverageLabel(String kg) {
    return 'Rata-rata kebun: $kg';
  }

  @override
  String monitorUnverifiedKgNote(String kg) {
    return '$kg masih perlu diperiksa';
  }

  @override
  String monitorUnsoldKgNote(String kg) {
    return 'Menunggu dijual: $kg';
  }

  @override
  String monitorUnsoldCountNote(int count) {
    return '$count panen belum dijual';
  }

  @override
  String get monitorCrossPlotShiftNote => 'Periksa pembagian kg antar kebun';

  @override
  String get monitorPlotDetailTitle => 'Rincian kebun';

  @override
  String get monitorMonthlyChartTitle => 'Perbandingan hasil wajar dan realita';

  @override
  String get monitorEditFairYieldButton => 'Ubah hasil wajar';

  @override
  String get monitorEditFairYieldLabel => 'Hasil wajar sebulan (kg)';

  @override
  String get monitorSaveFairYieldButton => 'Simpan hasil wajar';

  @override
  String get monitorAskWorkerButton => 'Tanya penggarap';

  @override
  String monitorAskWorkerWaMessage(String workerName, String plotName) {
    return 'Halo $workerName, izin bertanya kabar hasil $plotName bulan ini. Apakah ada kendala di kebun?';
  }

  @override
  String get monitorLowYieldReasonTitle => 'Alasan hasil rendah';

  @override
  String get monitorReasonRain => 'Hujan';

  @override
  String get monitorReasonLeafFall => 'Gugur daun';

  @override
  String get monitorReasonDisease => 'Sakit tanaman';

  @override
  String get monitorReasonPest => 'Hama';

  @override
  String get monitorReasonDamage => 'Rusak';

  @override
  String get monitorReasonFertilizing => 'Pemupukan';

  @override
  String get monitorReasonReplanting => 'Peremajaan';

  @override
  String get monitorReasonOther => 'Lainnya';

  @override
  String get monitorReasonCameraRequired =>
      'Alasan sakit, hama, atau rusak wajib disertai foto dari kamera aplikasi.';

  @override
  String get monitorTakeReasonPhotoButton => 'Ambil foto bukti (kamera)';

  @override
  String get monitorSubmitReasonButton => 'Kirim alasan';

  @override
  String get monitorAcceptReasonButton => 'Terima alasan';

  @override
  String get monitorRejectReasonButton => 'Tolak alasan';

  @override
  String get monitorMarkerFertilizer => 'Pemupukan';

  @override
  String get monitorMarkerWorkerChange => 'Ganti penggarap';

  @override
  String get monitorPerTenancyTitle => 'Capaian per garapan';

  @override
  String get monitorOpenOversightButton => 'Cek acak & Ringkasan 3 bulan';

  @override
  String get notifScreenTitle => 'Kabar';

  @override
  String get notifEmptyTitle => 'Belum ada kabar baru';

  @override
  String get notifEmptyBody =>
      'Semua kabar nota, setoran, dan pengingat kebun akan muncul di sini, termasuk saat pemberitahuan HP dimatikan.';

  @override
  String get notifMarkAllReadButton => 'Tandai semua dibaca';

  @override
  String get notifUnreadBadge => 'Baru';

  @override
  String get notifAnswerIdleTitle => 'Jawab jadwal kosong';

  @override
  String notifAnswerIdlePrompt(String plotName, int days) {
    return '$plotName belum ada penjualan selama $days hari. Bagaimana keadaannya?';
  }

  @override
  String get notifIdleOptionNotHarvested => 'Belum panen';

  @override
  String get notifIdleOptionHeld => 'Panen ditahan (menunggu harga / simpan)';

  @override
  String get notifIdleOptionAlreadySold => 'Sudah dijual';

  @override
  String get notifIdleNewTargetDateLabel => 'Perkiraan tanggal jual';

  @override
  String get notifIdleNoteLabel => 'Keterangan (opsional)';

  @override
  String get notifIdleSubmitButton => 'Kirim jawaban';

  @override
  String get notifIdleSavedMessage =>
      'Jawaban tersimpan. Pengingat untuk pemilik dihentikan.';

  @override
  String get calendarScreenTitle => 'Kalender kebun';

  @override
  String get calendarSettingsTitle => 'Atur jadwal kebun';

  @override
  String get calendarTaskDetailTitle => 'Rincian pekerjaan';

  @override
  String get calendarAddAdHocButton => 'Tambah pekerjaan di luar jadwal';

  @override
  String get calendarFilterAllPlots => 'Semua kebun';

  @override
  String get calendarStatusScheduled => 'Terjadwal';

  @override
  String get calendarStatusApproved => 'Disetujui';

  @override
  String get calendarStatusUnapproved => 'Belum disetujui';

  @override
  String get calendarStatusPostponed => 'Ditunda';

  @override
  String get calendarStatusSkipped => 'Dilewati';

  @override
  String get calendarStatusDone => 'Selesai';

  @override
  String get calendarStatusOverdue => 'Terlambat';

  @override
  String get calendarIntervalDaysLabel => 'Jarak ulang (hari)';

  @override
  String get calendarNextDateLabel => 'Tanggal berikutnya';

  @override
  String get calendarEstimatedCostLabel => 'Perkiraan biaya (Rp, opsional)';

  @override
  String get calendarActiveToggle => 'Jadwal aktif';

  @override
  String get calendarSaveScheduleButton => 'Simpan jadwal';

  @override
  String get calendarOwnerOnlyIntervalNote =>
      'Hanya pemilik yang dapat mengubah jarak ulang dan aturan jadwal.';

  @override
  String get calendarApproveButton => 'Setujui jadwal';

  @override
  String get calendarPostponeButton => 'Tunda';

  @override
  String get calendarSkipButton => 'Lewati';

  @override
  String get calendarPostponeReasonLabel =>
      'Alasan penundaan (misalnya hujan / kemarau)';

  @override
  String get calendarPostponeReasonRequired => 'Isi alasan penundaan dulu.';

  @override
  String get calendarPostponeNewDateLabel => 'Tanggal baru (YYYY-MM-DD)';

  @override
  String get calendarCompleteButton => 'Selesai';

  @override
  String get calendarPhotoCameraButton => 'Ambil foto pekerjaan (kamera)';

  @override
  String get calendarPhotoCapturedBadge => 'Foto kamera terlampir';

  @override
  String get calendarCannotPhotographToggle => 'Tidak bisa memotret';

  @override
  String get calendarCannotPhotographReasonLabel =>
      'Alasan tidak bisa memotret';

  @override
  String get calendarPhotoOrReasonRequired =>
      'Foto pekerjaan dari kamera wajib dilampirkan, kecuali memilih tidak bisa memotret dan mengisi alasan.';

  @override
  String get calendarOutsidePlotBadge => 'Foto di luar kebun';

  @override
  String get calendarFertilizerAmountLabel =>
      'Jumlah pupuk yang ditebar (isi sendiri)';

  @override
  String get calendarFertilizerUnitLabel => 'Satuan (misalnya karung / kg)';

  @override
  String get calendarFertilizerAmountRequired =>
      'Isi jumlah pupuk yang ditebar (tidak diisi otomatis).';

  @override
  String get calendarRubberTappingPanelHint =>
      'Potret juga bidang sadap beberapa pohon agar sadapan yang terlalu dalam atau terlalu sering cepat terlihat.';

  @override
  String get calendarFertilizerPhotoHint =>
      'Potret karung pupuk dan hasil penebarannya di kebun.';

  @override
  String get calendarTaskSavedMessage => 'Pekerjaan berhasil ditandai selesai.';

  @override
  String get calendarNoTasksEmpty => 'Belum ada pekerjaan kebun terjadwal.';

  @override
  String get calendarFirstDatePendingLabel => 'Pilih tanggal pertama';

  @override
  String get calendarAdHocTaskNameLabel => 'Nama pekerjaan';

  @override
  String get calendarAdHocTaskDateLabel => 'Tanggal rencana';

  @override
  String get calendarReminderUnapprovedPrefix => 'Belum disetujui pemilik';

  @override
  String get expenseScreenTitle => 'Biaya kebun';

  @override
  String get expenseAddScreenTitle => 'Tambah biaya kebun';

  @override
  String get expenseBudgetScreenTitle => 'Anggaran dan realisasi';

  @override
  String get expensePayReimbursementTitle => 'Bayar penggantian';

  @override
  String get expenseCategoryLabel => 'Jenis biaya';

  @override
  String get expenseCategoryFertilizer => 'Pupuk';

  @override
  String get expenseCategoryHerbicide => 'Obat / herbisida';

  @override
  String get expenseCategoryTools => 'Alat dan jalan';

  @override
  String get expenseCategoryWage => 'Upah';

  @override
  String get expenseCategoryBonus => 'Bonus';

  @override
  String get expenseCategoryOther => 'Lainnya';

  @override
  String get expenseAmountLabel => 'Jumlah biaya (Rp)';

  @override
  String get expensePayDateLabel => 'Tanggal bayar (YYYY-MM-DD)';

  @override
  String get expenseUseDateLabel => 'Tanggal pakai (kosongkan jika masih stok)';

  @override
  String get expensePayerOwner => 'Dibayar pemilik';

  @override
  String get expensePayerWorker => 'Ditalangi penggarap';

  @override
  String get expenseGroupOperational => 'Operasional';

  @override
  String get expenseGroupInvestment => 'Investasi (peremajaan / alat mahal)';

  @override
  String get expenseShareOwnerAll => 'Ditanggung pemilik (100%)';

  @override
  String get expenseShareWorkerAll => 'Ditanggung penggarap (100%)';

  @override
  String get expenseShareSplit => 'Dibagi sesuai aturan';

  @override
  String get expenseShareBeforeSplit => 'Dipotong sebelum bagi hasil';

  @override
  String get expenseQuantityBoughtLabel => 'Jumlah dibeli (pupuk / obat)';

  @override
  String get expenseUnitLabel => 'Satuan (karung / liter / kg)';

  @override
  String get expenseRequiredError =>
      'Isi jenis biaya dan jumlahnya dulu. Jumlah harus lebih dari Rp0.';

  @override
  String get dateFormatError => 'Tanggal belum benar. Contoh: 2026-12-31.';

  @override
  String get photoAttachedLabel => 'Foto sudah terlampir';

  @override
  String get photoCaptureFailedMessage =>
      'Foto belum terambil. Periksa izin kamera BukuTimbang di pengaturan HP, lalu coba lagi.';

  @override
  String get expensePhotoButton => 'Lampirkan foto nota belanja';

  @override
  String get expensePhotoAttachedBadge => 'Foto nota terlampir';

  @override
  String get expenseSaveButton => 'Simpan biaya';

  @override
  String get expenseSavedMessage => 'Biaya kebun tersimpan.';

  @override
  String get expenseStatusApproved => 'Disetujui';

  @override
  String get expenseStatusPending => 'Menunggu persetujuan pemilik';

  @override
  String get expenseStatusRejected => 'Ditolak';

  @override
  String get expenseApproveButton => 'Setujui';

  @override
  String get expenseRejectButton => 'Tolak';

  @override
  String get expenseRejectReasonLabel => 'Alasan penolakan';

  @override
  String get expenseDuplicatePhotoBadge => 'Foto nota sama dengan biaya lain';

  @override
  String get expenseHighUnitPriceBadge =>
      'Harga satuan >20% di atas pembelian sebelumnya';

  @override
  String get expenseStockSectionTitle => 'Stok pupuk & obat';

  @override
  String expenseStockRemainingAlert(String remaining, String unit) {
    return 'Sisa $remaining $unit belum dijelaskan lebih dari 30 hari setelah pemupukan.';
  }

  @override
  String get expenseBudgetLabel => 'Anggaran';

  @override
  String get expenseActualLabel => 'Realisasi';

  @override
  String get expenseVarianceLabel => 'Selisih';

  @override
  String get expenseCostPerHaLabel => 'Biaya per hektare';

  @override
  String get expenseCostPerKgLabel => 'Biaya per kg';

  @override
  String expenseCompletedTasksCount(int count) {
    return '$count pekerjaan selesai';
  }

  @override
  String get expenseReimbursementBalanceLabel =>
      'Sisa penggantian ke penggarap';

  @override
  String get expensePayReimbursementButton => 'Catat bayar penggantian';

  @override
  String get expensePayReimbursementAmountLabel =>
      'Jumlah bayar penggantian (Rp)';

  @override
  String get expensePayReimbursementSuccess =>
      'Pembayaran penggantian tercatat.';

  @override
  String get expenseEmptyList => 'Belum ada biaya kebun tercatat.';

  @override
  String get expenseWorkerCannotApproveNote =>
      'Hanya pemilik yang dapat menyetujui biaya kebun.';

  @override
  String get ownerReportScreenTitle => 'Laporan penghasilan bersih';

  @override
  String get ownerReportAllPlotsOption => 'Semua kebun';

  @override
  String get ownerReportIncomeLabel => 'Pemasukan pemilik';

  @override
  String get ownerReportExpenseLabel => 'Pengeluaran operasional';

  @override
  String get ownerReportNetLabel => 'Penghasilan bersih';

  @override
  String get ownerReportCashInHandLabel => 'Sudah di tangan';

  @override
  String get ownerReportInvestmentLabel => 'Investasi (di luar bersih)';

  @override
  String get ownerReportCashModeLabel => 'Menurut tanggal bayar';

  @override
  String get ownerReportSpreadModeLabel => 'Beban merata (12 bulan)';

  @override
  String ownerReportStockDiffNote(String diff) {
    return 'Total tahun ini berbeda $diff antara tanggal bayar dan beban merata karena ada stok pupuk/obat yang belum dipakai.';
  }

  @override
  String ownerReportPricePendingNote(int count, String kg) {
    return '$count nota ($kg) menunggu harga, belum dihitung.';
  }

  @override
  String ownerReportUnverifiedNote(String amount) {
    return 'Termasuk $amount yang masih perlu diperiksa.';
  }

  @override
  String get ownerReportMonthlyChartTitle =>
      'Grafik 12 bulan (ketuk bulan untuk rincian)';

  @override
  String get ownerReportMonthUpdatedBadge => 'Diperbarui';

  @override
  String get ownerReportPlotComparisonTitle =>
      'Perbandingan kebun (urut bersih/ha)';

  @override
  String ownerReportNetPerHaLabel(String amount) {
    return 'Bersih/ha: $amount';
  }

  @override
  String ownerReportDrilldownTitle(String month) {
    return 'Rincian bulan $month';
  }

  @override
  String get ownerReportReceiptsSection => 'Nota penjualan';

  @override
  String get ownerReportExpensesSection => 'Biaya operasional';

  @override
  String get ownerReportNoEntriesMonth =>
      'Belum ada penjualan atau biaya di bulan ini.';

  @override
  String get settlementStopScreenTitle => 'Berhentikan penggarap';

  @override
  String get settlementRequestStopTitle => 'Ajukan berhenti';

  @override
  String get settlementScreenTitle => 'Penyelesaian akhir';

  @override
  String get settlementPlotStatusTitle => 'Status kebun & penggarap';

  @override
  String get settlementStopTypeTerminate => 'Berhentikan';

  @override
  String get settlementStopTypeResign => 'Mengundurkan diri';

  @override
  String get settlementStopTypeDeceased => 'Meninggal';

  @override
  String get settlementStopDateLabel => 'Tanggal berhenti (YYYY-MM-DD)';

  @override
  String get settlementStopReasonLabel => 'Alasan (opsional)';

  @override
  String get settlementStartStopButton => 'Mulai penyelesaian & matikan kode';

  @override
  String get settlementSubmitRequestButton => 'Ajukan berhenti';

  @override
  String get settlementCancelRequestButton => 'Batalkan pengajuan berhenti';

  @override
  String get settlementFinalizeUnansweredButton =>
      'Hentikan garapan (lewat 14 hari)';

  @override
  String get settlementRemainingShareLabel => 'Sisa bagian';

  @override
  String get settlementReimbursementLabel => 'Penggantian biaya';

  @override
  String get settlementLoanTotalLabel => 'Sisa pinjaman';

  @override
  String get settlementLoanDeductionLabel => 'Pinjaman dipotong';

  @override
  String get settlementOwnerPaysLabel => 'Dibayar pemilik ke penggarap';

  @override
  String get settlementWorkerPaysLabel => 'Dibayar penggarap ke pemilik';

  @override
  String get settlementBothMustApproveNote =>
      'Garapan menjadi selesai setelah pemilik dan penggarap menyetujui.';

  @override
  String get settlementApproveButton => 'Setuju penyelesaian';

  @override
  String get settlementPaperApproveButton => 'Catat penggarap setuju di kertas';

  @override
  String get settlementPaperBadge => 'Di kertas';

  @override
  String get settlementRepresentativeLabel => 'Nama wakil / keluarga';

  @override
  String get settlementPaperPhotoButton => 'Foto persetujuan kertas';

  @override
  String get settlementDisputeButton => 'Belum sepakat';

  @override
  String get settlementObjectionLabel => 'Catatan keberatan';

  @override
  String get settlementStatusDisputed => 'Belum sepakat';

  @override
  String get settlementStatusSettling => 'Dalam penyelesaian';

  @override
  String get settlementStatusFinished => 'Selesai';

  @override
  String get settlementRecordPaymentButton => 'Catat pembayaran akhir';

  @override
  String get settlementPlotItemsTitle => 'Barang kebun';

  @override
  String get settlementAddItemLabel => 'Nama barang kebun';

  @override
  String get settlementAddItemButton => 'Tambah barang';

  @override
  String get settlementItemReturnedBadge => 'Sudah kembali';

  @override
  String get settlementMarkReturnedButton => 'Tandai kembali';

  @override
  String get settlementLateSyncBadge => 'Terkirim setelah berhenti';

  @override
  String get settlementUnansweredWarning =>
      'Pengajuan berhenti menunggu jawaban. Pengingat dikirim hari ke-3 & ke-7; dapat dihentikan setelah 14 hari.';

  @override
  String get plotLifecycleActive => 'Aktif';

  @override
  String get plotLifecycleResting => 'Istirahat';

  @override
  String get plotLifecycleClosed => 'Berhenti';

  @override
  String get plotLifecycleTransferred => 'Pindah pemilik';

  @override
  String get plotRestingUntilLabel => 'Istirahat sampai tanggal';

  @override
  String get plotTransferConsentLabel =>
      'Izinkan riwayat lama ikut ke pemilik baru';

  @override
  String get plotTempReplacementTitle => 'Penggarap pengganti sementara';

  @override
  String get plotTempReplacementNameLabel => 'Nama penggarap pengganti';

  @override
  String get plotTempReplacementEndDateLabel => 'Berakhir pada';

  @override
  String get plotTempReplacementSaveButton => 'Aktifkan penggarap pengganti';

  @override
  String get plotNewWorkerButton => 'Undang penggarap baru';

  @override
  String get plotSaveStatusButton => 'Simpan status kebun';

  @override
  String get staffScreenTitle => 'Petugas timbang';

  @override
  String get staffInviteButton => 'Undang petugas lewat WA';

  @override
  String get staffInviteDialogTitle => 'Undang petugas baru';

  @override
  String get staffNameLabel => 'Nama petugas';

  @override
  String get staffWaLabel => 'Nomor WhatsApp (opsional)';

  @override
  String staffInviteWaMessage(String name, String businessName, String url) {
    return 'Halo $name, Anda diundang sebagai petugas timbang di $businessName. Buka tautan ini untuk bergabung: $url';
  }

  @override
  String get staffActiveSectionTitle => 'Petugas aktif';

  @override
  String get staffPendingSectionTitle => 'Menunggu bergabung';

  @override
  String get staffEmptyActive => 'Belum ada petugas timbang aktif.';

  @override
  String get staffRevokeButton => 'Hentikan';

  @override
  String get staffRevokeConfirmTitle => 'Hentikan petugas?';

  @override
  String staffRevokeConfirmBody(String name) {
    return '$name akan kehilangan akses saat HP-nya tersambung. Lanjutkan?';
  }

  @override
  String get staffRevokedMessage => 'Akses petugas telah dihentikan.';

  @override
  String staffReceiptOfficerLabel(String name) {
    return 'Petugas: $name';
  }

  @override
  String get staffOfflineLimitBlockedTitle => 'Perlu tersambung dulu';

  @override
  String get staffOfflineLimitBlockedBody =>
      'HP petugas sudah lebih dari 7 hari tanpa tersambung. Sambungkan internet dulu sebelum menimbang.';

  @override
  String staffOfflineDaysAgoLabel(int days) {
    return 'Terakhir tersambung $days hari lalu';
  }

  @override
  String get staffPinScreenTitle => 'PIN pengguna HP ini';

  @override
  String get staffPinSubtitle =>
      'Satu HP dipakai bergantian? Pakai PIN masing-masing agar setiap nota tercatat atas nama petugas yang benar.';

  @override
  String get staffPinSetButton => 'Atur PIN';

  @override
  String get staffPinVerifyButton => 'Masuk dengan PIN';

  @override
  String get staffPinFieldLabel => 'Masukkan PIN (4–6 angka)';

  @override
  String get staffPinInvalidFormat => 'PIN harus 4 sampai 6 angka.';

  @override
  String get staffPinWrongError => 'PIN salah. Coba lagi.';

  @override
  String get staffPinSavedMessage => 'PIN tersimpan di HP ini.';

  @override
  String staffPinVerifiedMessage(String name) {
    return 'Pengguna aktif berpindah ke $name.';
  }

  @override
  String get staffCorrectionReportTitle => 'Laporan koreksi per petugas';

  @override
  String get staffCorrectionReportEmpty => 'Belum ada nota untuk dihitung.';

  @override
  String staffCorrectionTotalLabel(int count) {
    return 'Total nota: $count';
  }

  @override
  String staffCorrectionCorrectedLabel(int count) {
    return 'Dikoreksi: $count';
  }

  @override
  String staffCorrectionCancelledLabel(int count) {
    return 'Dibatalkan: $count';
  }

  @override
  String get staffCalibrationScreenTitle => 'Tera timbangan';

  @override
  String get staffCalibrationDateLabel => 'Tanggal tera terakhir';

  @override
  String get staffCalibrationValidUntilLabel => 'Masa berlaku tera sampai';

  @override
  String get staffCalibrationValidUntilHint =>
      'Isi tanggal habis tera sesuai surat tera Anda.';

  @override
  String get staffCalibrationReminderDaysLabel =>
      'Ingatkan sebelum habis (hari)';

  @override
  String get staffCalibrationNoteLabel => 'Catatan tera (opsional)';

  @override
  String get staffCalibrationSaveButton => 'Simpan tanggal tera';

  @override
  String get staffCalibrationSavedMessage =>
      'Tanggal tera timbangan tersimpan.';

  @override
  String get staffCalibrationStatusNotSet => 'Belum diisi';

  @override
  String staffCalibrationStatusValid(int days) {
    return 'Tera masih berlaku ($days hari lagi)';
  }

  @override
  String staffCalibrationStatusExpiringSoon(int days) {
    return 'Tera segera habis ($days hari lagi)';
  }

  @override
  String staffCalibrationStatusExpired(int days) {
    return 'Masa tera sudah lewat $days hari';
  }

  @override
  String get factorySalesScreenTitle => 'Penjualan pabrik & Laba';

  @override
  String get factorySalesRecordButton => 'Catat penjualan ke pabrik';

  @override
  String get factorySalesTotalProfitLabel => 'Total laba';

  @override
  String get factorySalesTotalLossLabel => 'Total rugi';

  @override
  String get factorySalesStockSectionTitle => 'Sisa stok per sesi';

  @override
  String factorySalesStockRemainingLabel(String kg) {
    return 'Sisa stok: $kg';
  }

  @override
  String get factorySalesStockEmpty => 'Belum ada stok dari nota terkunci.';

  @override
  String get factorySalesHistoryTitle => 'Riwayat penjualan pabrik';

  @override
  String get factorySalesHistoryEmpty => 'Belum ada penjualan ke pabrik.';

  @override
  String get factorySalesProvisionalBadge =>
      'Sementara (ada nota menunggu harga)';

  @override
  String factorySalesShrinkageLabel(String kg) {
    return 'Susut: $kg';
  }

  @override
  String factorySalesBuyCostLabel(String amount) {
    return 'Nilai beli: $amount';
  }

  @override
  String factorySalesExpenseLabel(String amount) {
    return 'Biaya: $amount';
  }

  @override
  String factorySalesProfitLabel(String amount) {
    return 'Laba: $amount';
  }

  @override
  String get factorySalesRecordTitle => 'Catat penjualan pabrik';

  @override
  String get factorySalesFactoryNameLabel => 'Nama pabrik';

  @override
  String get factorySalesDateLabel => 'Tanggal jual';

  @override
  String get factorySalesAcceptedKgLabel => 'Berat diterima pabrik (kg)';

  @override
  String get factorySalesSellPriceLabel => 'Harga jual per kg (Rp)';

  @override
  String get factorySalesSelectSessionsTitle =>
      'Pilih sesi yang dijual (isi kg)';

  @override
  String get factorySalesSessionKgLabel => 'Kg dijual dari sesi ini';

  @override
  String get factorySalesExpenseTypeLabel =>
      'Jenis biaya (misal angkut / upah)';

  @override
  String get factorySalesExpenseAmountLabel => 'Biaya usaha (Rp, opsional)';

  @override
  String get factorySalesSaveButton => 'Simpan penjualan';

  @override
  String get factorySalesSavedMessage => 'Penjualan pabrik tersimpan.';

  @override
  String get activityScreenTitle => 'Keaktifan anggota';

  @override
  String get activityPeriodOneYearLabel => '1 tahun terakhir';

  @override
  String activityRatioLabel(int attended, int total) {
    return '$attended dari $total kali timbang';
  }

  @override
  String get activityEmpty =>
      'Belum ada sesi timbang yang ditutup pada periode ini.';

  @override
  String get dueDebtsScreenTitle => 'Utang jatuh tempo';

  @override
  String get dueDebtsEmpty =>
      'Tidak ada utang yang jatuh tempo dalam 7 hari ke depan.';

  @override
  String dueDebtsOverdueBadge(int days) {
    return 'Lewat $days hari';
  }

  @override
  String get dueDebtsTodayBadge => 'Jatuh tempo hari ini';

  @override
  String dueDebtsSoonBadge(int days) {
    return 'Jatuh tempo $days hari lagi';
  }

  @override
  String get dueDebtsDisputedNote => 'Utang sedang dipersoalkan';

  @override
  String get dueDebtsRemindButton => 'Ingatkan';

  @override
  String dueDebtsWaMessage(String memberName, String amount, String dueDate) {
    return 'Halo $memberName, izin mengingatkan utang sebesar $amount yang jatuh tempo pada $dueDate. Terima kasih.';
  }

  @override
  String get verifyExtScreenTitle => 'Pembenaran nota pengepul luar';

  @override
  String get verifyExtOpenButton => 'Pembenaran nota luar';

  @override
  String get verifyExtOwnerDisclaimer =>
      'Aplikasi tidak bisa memastikan siapa yang menekan tombol di tautan. Pastikan Anda sudah menghubungi nomor pengepulnya terlebih dahulu.';

  @override
  String verifyExtCollectorPhoneLabel(String phone) {
    return 'Nomor pengepul: $phone';
  }

  @override
  String get verifyExtNoPhoneLabel => 'Nomor WA pengepul belum diisi';

  @override
  String get verifyExtMarkContactedButton => 'Sudah saya hubungi';

  @override
  String get verifyExtContactedBadge => 'Sudah dihubungi pemilik';

  @override
  String get verifyExtRequestButton => 'Minta pembenaran';

  @override
  String get verifyExtMustContactHint =>
      'Hubungi nomor pengepul sekali dan tekan \"Sudah saya hubungi\" agar tombol aktif.';

  @override
  String get verifyExtLabelConfirmed => 'Dibenarkan pengepul';

  @override
  String get verifyExtLabelSelfRecorded => 'Dicatat sendiri';

  @override
  String get verifyExtWorkerUnavailable =>
      'Tautan pembenaran hanya tersedia untuk pemilik kebun.';

  @override
  String get verifyExtEmpty =>
      'Belum ada nota dari pengepul luar pada kebun ini.';

  @override
  String get verifyExtLinkValidityNote =>
      'Tautan berlaku 7 hari dan hanya bisa dipakai sekali.';

  @override
  String verifyExtWaMessage(
    String collectorName,
    String date,
    String netto,
    String total,
    String url,
  ) {
    return 'Halo $collectorName, mohon periksa nota tanggal $date ($netto, $total). Silakan buka tautan ini untuk konfirmasi (berlaku 7 hari, sekali pakai): $url';
  }

  @override
  String get verifyExtApprovedSuccess =>
      'Nomor pengepul ditandai sudah dihubungi.';

  @override
  String get exportShareButton => 'Bagikan';

  @override
  String get exportFormatTitle => 'Pilih format laporan';

  @override
  String get exportFormatSubtitle =>
      'File dibuat langsung di HP dan bisa dibagikan walau tanpa sinyal.';

  @override
  String get exportPdfButton => 'Simpan & bagikan PDF';

  @override
  String get exportExcelButton => 'Simpan & bagikan Excel (.xlsx)';

  @override
  String exportProgressLabel(int processed, int total) {
    return 'Menyiapkan laporan ($processed dari $total)...';
  }

  @override
  String get exportCancelButton => 'Batal';

  @override
  String get exportCancelledMessage => 'Ekspor laporan dibatalkan.';

  @override
  String get exportSuccessMessage => 'Laporan siap dibagikan.';

  @override
  String get pointsWorkerTitle => 'Poin saya';

  @override
  String get pointsOwnerTitle => 'Poin penggarap';

  @override
  String get pointsOwnerDisclaimer =>
      'Poin menilai kerajinan melapor. Poin tidak membuktikan semua hasil sudah dilaporkan.';

  @override
  String get pointsNotAvailable =>
      'Poin hanya tampil untuk garapan dengan penggarap berakun.';

  @override
  String get pointsInsufficientData => 'Belum cukup data';

  @override
  String get pointsTierVeryDiligent => 'Sangat rajin';

  @override
  String get pointsTierDiligent => 'Rajin';

  @override
  String get pointsTierFair => 'Cukup';

  @override
  String get pointsTierNeedsHelp => 'Perlu dibantu';

  @override
  String get pointsHabitKabar => 'Kabar mingguan';

  @override
  String get pointsHabitPanen => 'Panen langsung dicatat';

  @override
  String get pointsHabitJual => 'Penjualan langsung dilaporkan';

  @override
  String get pointsHabitSetor => 'Setor tepat waktu';

  @override
  String get pointsHabitKerja => 'Pekerjaan kebun';

  @override
  String get pointsHabitJawab => 'Menjawab pertanyaan';

  @override
  String pointsHabitTallyLabel(int onTime, int required) {
    return '$onTime dari $required tepat';
  }

  @override
  String get pointsHabitNoObligation => 'Tidak ada kewajiban bulan ini';

  @override
  String get pointsMissedItemsTitle =>
      'Catatan yang belum tepat (ketuk untuk rincian)';

  @override
  String get pointsRecordDetailTitle => 'Rincian catatan';

  @override
  String pointsAchievementSideBySide(int percent) {
    return 'Capaian hasil bulan ini: $percent%';
  }

  @override
  String get pointsOwnerPromiseTitle => 'Janji pemilik (dalam 3 hari)';

  @override
  String pointsOwnerPromiseRemits(int fast, int total) {
    return 'Uang dikonfirmasi cepat: $fast dari $total setoran';
  }

  @override
  String pointsOwnerPromiseQuestions(int fast, int total) {
    return 'Pertanyaan dijawab cepat: $fast dari $total';
  }

  @override
  String get pointsRelaxationSuggestion =>
      'Sudah 3 bulan berturut-turut bernilai 90 ke atas tanpa pertanyaan terbuka. Pertimbangkan memberi kelonggaran batas hari setor, bonus, atau batas kasbon.';

  @override
  String get pointsBonusSectionTitle => 'Bonus bulanan';

  @override
  String pointsBonusMaxLabel(String amount) {
    return 'Batas bonus sebulan: $amount';
  }

  @override
  String pointsBonusAmountLabel(String amount) {
    return 'Perkiraan / nilai bonus: $amount';
  }

  @override
  String get pointsBonusStatusPending => 'Menunggu dibayar pemilik';

  @override
  String get pointsBonusStatusHeld =>
      'Ditahan sampai pertanyaan/alasan hasil selesai';

  @override
  String get pointsBonusStatusPaid => 'Sudah dibayar';

  @override
  String get pointsBonusStatusDeclined => 'Tidak diberikan';

  @override
  String get pointsBonusSetRuleButton => 'Atur batas bonus';

  @override
  String get pointsBonusRuleDialogTitle => 'Atur batas bonus sebulan';

  @override
  String get pointsBonusRuleInputLabel =>
      'Batas bonus sebulan (Rp, 0 berarti tanpa bonus)';

  @override
  String get pointsBonusRuleNextMonthNote =>
      'Perubahan di tengah bulan berlaku mulai bulan berikutnya.';

  @override
  String get pointsBonusPayButton => 'Bayar bonus';

  @override
  String get pointsBonusDeclineButton => 'Tidak diberikan';

  @override
  String get pointsBonusDeclineReasonLabel => 'Alasan tidak memberikan bonus';

  @override
  String get pointsBonusPaidSuccess =>
      'Bonus dicatat sebagai biaya kebun (100% tanggungan pemilik).';

  @override
  String get pointsWeeklyCheckinTitle => 'Kabar mingguan';

  @override
  String get pointsWeeklyCheckinEmpty =>
      'Semua kebun sudah punya kabar minggu lalu.';

  @override
  String get pointsWeeklyNoHarvestButton => 'Tidak panen';

  @override
  String get pointsWeeklyPickReasonTitle => 'Pilih alasan tidak panen';

  @override
  String get pointsReasonRain => 'Hujan';

  @override
  String get pointsReasonSick => 'Sakit';

  @override
  String get pointsReasonHoliday => 'Libur';

  @override
  String get pointsReasonLeafFall => 'Gugur daun';

  @override
  String get pointsReasonNotRipe => 'Belum matang';

  @override
  String get pointsReasonOther => 'Lainnya';

  @override
  String get pointsWeeklySavedMessage => 'Kabar mingguan tersimpan.';

  @override
  String get pointsDialogCloseButton => 'Tutup';

  @override
  String get pointsDialogSaveButton => 'Simpan';

  @override
  String get kasbonTitle => 'Kasbon';

  @override
  String get kasbonPlotTitle => 'Kasbon kebun';

  @override
  String get kasbonBalanceLabel => 'Uang yang masih dipinjam';

  @override
  String kasbonLimitLabel(String amount) {
    return 'Batas kasbon: $amount';
  }

  @override
  String get kasbonNoLimitLabel => 'Batas kasbon: tanpa batas';

  @override
  String kasbonAvgShare3mLabel(String amount) {
    return 'Rata-rata bagian penggarap 3 bulan terakhir: $amount';
  }

  @override
  String get kasbonOverLimitBadge => 'Melewati batas';

  @override
  String get kasbonRequestButton => 'Ajukan kasbon';

  @override
  String get kasbonAmountLabel => 'Jumlah kasbon (Rp)';

  @override
  String get kasbonPurposeLabel => 'Keperluan';

  @override
  String get kasbonInstallmentLabel =>
      'Rencana cicilan per setoran (Rp, opsional)';

  @override
  String get kasbonDueDateLabel => 'Rencana lunas (YYYY-MM-DD, opsional)';

  @override
  String get kasbonStatusRequested => 'Menunggu jawaban';

  @override
  String get kasbonStatusApproved => 'Disetujui — menunggu diserahkan';

  @override
  String get kasbonStatusRejected => 'Ditolak';

  @override
  String get kasbonStatusCancelled => 'Dibatalkan';

  @override
  String get kasbonStatusExpired => 'Kedaluwarsa (7 hari)';

  @override
  String get kasbonStatusHandedOver =>
      'Sudah diserahkan — tunggu konfirmasi penerima';

  @override
  String get kasbonStatusDisputed => 'Berselisih';

  @override
  String get kasbonStatusReceived => 'Uang diterima';

  @override
  String get kasbonPaperBadge => 'Di kertas';

  @override
  String get kasbonOpeningBalanceBadge => 'Saldo awal';

  @override
  String get kasbonApproveButton => 'Setujui';

  @override
  String get kasbonApprovePartialButton => 'Setujui sebagian';

  @override
  String get kasbonApproveAmountLabel => 'Jumlah disetujui (Rp)';

  @override
  String get kasbonRejectButton => 'Tolak';

  @override
  String get kasbonRejectReasonLabel => 'Alasan penolakan';

  @override
  String get kasbonMarkHandedOverButton => 'Sudah diserahkan';

  @override
  String get kasbonConfirmReceivedButton => 'Uang diterima';

  @override
  String get kasbonDisputeButton => 'Belum diterima';

  @override
  String get kasbonDisputeReasonLabel => 'Keterangan belum diterima';

  @override
  String get kasbonForgiveButton => 'Anggap lunas';

  @override
  String get kasbonForgiveReasonLabel => 'Alasan anggap lunas';

  @override
  String get kasbonEmptyList => 'Belum ada permintaan kasbon.';

  @override
  String get kasbonPhotosSectionTitle => 'Foto kesepakatan';

  @override
  String get kasbonNoAgreementPhotoNote => 'Tanpa foto kesepakatan';

  @override
  String get kasbonKtpReminder =>
      'Ingat: jangan menyertakan KTP bila tidak perlu.';

  @override
  String get kasbonAddPhotoCameraButton => 'Tambah foto (kamera)';

  @override
  String get kasbonAddPhotoGalleryButton => 'Tambah foto (galeri)';

  @override
  String get kasbonPhotoPendingUpload => 'Belum terkirim ke server';

  @override
  String get kasbonPhotoOriginCamera => 'Kamera';

  @override
  String get kasbonPhotoOriginGallery => 'Galeri';

  @override
  String kasbonInstallmentOfferHint(String amount) {
    return 'Tawaran cicilan kasbon: $amount (boleh diubah sampai Rp0)';
  }

  @override
  String get kasbonZeroInstallmentReasonLabel =>
      'Alasan cicilan Rp0 (opsional)';

  @override
  String kasbonInstallmentExceedsBalanceError(String max) {
    return 'Cicilan tidak boleh melebihi sisa kasbon ($max).';
  }

  @override
  String get kasbonSavedMessage => 'Permintaan kasbon tersimpan.';

  @override
  String get kasbonConfirmedMessage =>
      'Uang diterima. Saldo kasbon diperbarui.';

  @override
  String get collectorKasbonTitle => 'Permintaan kasbon anggota';

  @override
  String get collectorKasbonEmpty =>
      'Belum ada permintaan kasbon dari anggota.';

  @override
  String collectorKasbonMemberDebtLabel(String amount) {
    return 'Sisa utang saat ini: $amount';
  }

  @override
  String collectorKasbonMemberSales3mLabel(String amount) {
    return 'Nilai nota 3 bulan terakhir: $amount';
  }

  @override
  String collectorKasbonNearestDueLabel(String date) {
    return 'Jatuh tempo terdekat: $date';
  }

  @override
  String get collectorKasbonBlockedDebtState =>
      'Permintaan kasbon baru tidak dapat diajukan karena utang sedang dipersoalkan atau dibekukan.';

  @override
  String get friendlyErrorMessage =>
      'Terjadi kendala tampilan. Silakan kembali atau buka ulang halaman ini.';

  @override
  String get routerPageNotFoundTitle => 'Halaman tidak ditemukan';

  @override
  String get routerPageNotFoundBody =>
      'Tautan atau halaman yang Anda buka tidak tersedia. Kembali ke beranda untuk melanjutkan.';

  @override
  String get routerBackHomeButton => 'Kembali ke beranda';

  @override
  String get routerLoadingPage => 'Memuat halaman...';

  @override
  String get defaultLocationName => 'Umum';

  @override
  String get defaultExpenseFertilizer => 'Pupuk';

  @override
  String get defaultUnitSack => 'karung';

  @override
  String calendarIntervalDaysShort(int days) {
    return '$days hr';
  }

  @override
  String get gardenPickTenancyTitle => 'Pilih penggarap';

  @override
  String get workerNoPendingRemittance =>
      'Belum ada nota kebun yang perlu disetor.';

  @override
  String get plotNoReportToInspect =>
      'Belum ada laporan penjualan untuk diperiksa.';

  @override
  String get evidencePhotoLoading => 'Membuka foto…';

  @override
  String get evidencePhotoNeedsSignal =>
      'Foto belum bisa dibuka. Coba lagi saat ada sinyal.';

  @override
  String get evidencePhotoNotSent =>
      'Foto masih di HP pengirim dan belum terkirim.';

  @override
  String get inspectReceiptPhotoLabel => 'Foto nota';

  @override
  String get checkRemitTitle => 'Cek uang masuk';

  @override
  String checkRemitFrom(String worker, String plot) {
    return 'Dari $worker, $plot';
  }

  @override
  String checkRemitSentTransfer(String date) {
    return 'Ditransfer $date';
  }

  @override
  String checkRemitSentCash(String date) {
    return 'Dibayar tunai $date';
  }

  @override
  String checkRemitLoanPart(String amount) {
    return 'Termasuk cicilan pinjaman $amount';
  }

  @override
  String get checkRemitSalesTitle => 'Untuk penjualan';

  @override
  String get checkRemitProofLabel => 'Bukti kirim';

  @override
  String get checkRemitNoProof => 'Tidak ada foto bukti kirim.';

  @override
  String get checkRemitBankReminder =>
      'Buka rekening Anda dulu. Apakah uangnya sudah masuk?';

  @override
  String get checkRemitCashReminder =>
      'Apakah uang tunainya sudah Anda pegang?';

  @override
  String get checkRemitQuestionButton => 'Belum masuk, tanyakan';

  @override
  String get checkRemitQuestionTitle => 'Tanyakan ke penggarap';

  @override
  String get checkRemitQuestionHint => 'Misalnya: belum masuk sampai hari ini';

  @override
  String get checkRemitReasonMissing => 'Tulis dulu keterangannya.';

  @override
  String get checkRemitReasonSave => 'Simpan';

  @override
  String get checkRemitStatusSent => 'Menunggu pemilik memeriksa uangnya';

  @override
  String get checkRemitStatusReceived => 'Uang sudah diterima pemilik';

  @override
  String get checkRemitStatusDisputed => 'Pemilik bilang uangnya belum masuk';

  @override
  String get checkRemitStatusCancelled => 'Setoran ini dibatalkan';

  @override
  String get checkRemitCancelExplain => 'Salah isi? Batalkan lalu catat lagi.';

  @override
  String get checkRemitCancelButton => 'Batalkan setoran';

  @override
  String get checkRemitFailed => 'Belum tersimpan. Coba sekali lagi.';

  @override
  String get checkRemitNotFound =>
      'Setoran ini belum ada di HP Anda. Coba lagi saat ada sinyal.';

  @override
  String checkRemitCardTitle(String amount) {
    return 'Cek uang masuk $amount';
  }

  @override
  String checkRemitCardCount(int count) {
    return '$count setoran menunggu Anda periksa';
  }

  @override
  String get photoTakenRetake => 'Foto sudah diambil. Tekan untuk ganti';

  @override
  String get costAddWorker => 'Tambah nama';

  @override
  String get costAllTitle => 'Semua biaya';

  @override
  String get costAllowButton => 'Izinkan';

  @override
  String get costAmountLabel => 'Jumlah rupiah';

  @override
  String get costAmountMissing => 'Jumlah rupiah belum diisi.';

  @override
  String get costAmountQuestion => 'Berapa rupiah?';

  @override
  String get costApproveOtherShare => 'Setujui dengan pembagian lain';

  @override
  String get costArrivalButton => 'Barang sudah datang';

  @override
  String get costArrivalPhotoButton => 'Foto barang yang datang';

  @override
  String get costArrivalPhotoHint =>
      'Jajarkan barangnya supaya bisa dihitung di foto.';

  @override
  String get costArrivalPhotoLabel => 'Foto barang datang';

  @override
  String get costArrivalPhotoMissing => 'Foto barang belum diambil.';

  @override
  String costArrivalQuestion(String barang) {
    return 'Apakah $barang datang semua?';
  }

  @override
  String get costArrivalSave => 'Semua datang';

  @override
  String get costArrivalSaved => 'Barang datang sudah dicatat.';

  @override
  String get costArrivedQuantityLabel => 'Jumlah yang datang';

  @override
  String get costArrivedQuantityMissing => 'Jumlah yang datang belum diisi.';

  @override
  String get costAskPermissionButton => 'Minta izin belanja';

  @override
  String get costBearOwner => 'Saya semua';

  @override
  String get costBearSplit => 'Dibagi seperti hasil kebun';

  @override
  String get costBearWorker => 'Penggarap semua';

  @override
  String get costBilledAbove =>
      'Tagihan lebih besar dari hitungan. Pemilik akan ditanya soal ini.';

  @override
  String get costBilledLabel => 'Jumlah yang ditagih';

  @override
  String get costBilledQuestion => 'Berapa yang ditagih?';

  @override
  String get costBudgetTitle => 'Anggaran tahun ini';

  @override
  String costCalculated(String jumlah) {
    return 'Menurut hasil kerja: $jumlah';
  }

  @override
  String get costCancelButton => 'Batalkan biaya';

  @override
  String get costCancelQuestion => 'Batalkan biaya ini?';

  @override
  String get costCancelReasonLabel => 'Alasan dibatalkan';

  @override
  String get costCategoryChemical => 'Obat';

  @override
  String get costCategoryTool => 'Alat';

  @override
  String get costCategoryTransport => 'Ongkos angkut';

  @override
  String get costCategoryWage => 'Upah kerja';

  @override
  String get costCompleteButton => 'Isi nota belanja';

  @override
  String get costCompleteQuestion => 'Berapa harga sebenarnya?';

  @override
  String get costDenyButton => 'Jangan dulu';

  @override
  String get costDenyQuestion => 'Kenapa jangan dulu?';

  @override
  String get costDenyReasonLabel => 'Alasan untuk penggarap';

  @override
  String get costDetailButton => 'Lihat foto dan rincian';

  @override
  String get costDuplicatePhotoQuestion =>
      'Foto notanya sama dengan biaya lain. Apakah tercatat dua kali?';

  @override
  String get costEmptyHint => 'Belum ada biaya. Tekan Catat biaya untuk mulai.';

  @override
  String get costEstimateLabel => 'Perkiraan harga';

  @override
  String costEstimateWas(String jumlah) {
    return 'Perkiraan $jumlah';
  }

  @override
  String get costHighPriceQuestion =>
      'Harganya naik lebih dari 20% dari pembelian lalu. Apakah harganya memang naik?';

  @override
  String get costHowMuchWork => 'Berapa banyak hasil kerjanya?';

  @override
  String get costInvestmentSwitch => 'Untuk tanam ulang atau alat mahal';

  @override
  String get costLimitChange => 'Ubah batas';

  @override
  String costLimitForWorker(String jumlah) {
    return 'Belanja di atas $jumlah perlu izin dulu.';
  }

  @override
  String get costLimitNone =>
      'Semua belanja boleh tanpa izin dulu. Pemilik tetap harus menyetujui.';

  @override
  String costLimitNotice(String jumlah) {
    return 'Belanja di atas $jumlah perlu izin pemilik dulu.';
  }

  @override
  String get costLimitQuestion => 'Belanja di atas berapa perlu izin?';

  @override
  String get costLimitRemove => 'Hapus batas';

  @override
  String get costLimitSave => 'Simpan batas';

  @override
  String get costLimitTitle => 'Batas belanja';

  @override
  String get costMismatchNoteLabel => 'Apa yang berbeda?';

  @override
  String get costMismatchNoteMissing => 'Tulis apa yang berbeda.';

  @override
  String get costMismatchSave => 'Simpan, tidak sesuai';

  @override
  String get costMismatchSwitch => 'Tidak sesuai';

  @override
  String get costMoreButton => 'Tambah rincian lain';

  @override
  String get costMoreTitle => 'Lainnya';

  @override
  String get costNeedsAnswerTitle => 'Menunggu jawaban Anda';

  @override
  String get costNeedsReceiptTitle => 'Sudah diizinkan, isi notanya';

  @override
  String get costNextButton => 'Lanjut';

  @override
  String get costNoIdCard => 'Cukup nama. Tidak perlu KTP.';

  @override
  String get costNoPhotoAtAll => 'Tidak ada foto.';

  @override
  String get costNoPhotoNote => 'Tanpa nota juga bisa disimpan.';

  @override
  String get costOtherButton => 'Pakai yang saya tulis';

  @override
  String get costOtherLabel => 'Tulis barang atau keperluannya';

  @override
  String get costOtherMissing => 'Tulis dulu barang atau keperluannya.';

  @override
  String get costOwnerMayChange =>
      'Pemilik bisa mengubah pembagian ini saat menyetujui.';

  @override
  String get costPaidPer => 'Dibayar per apa?';

  @override
  String get costPayDateLabel => 'Tanggal bayar';

  @override
  String get costPayerStoreDirect => 'Saya bayar toko langsung';

  @override
  String costPriceLabel(String satuan) {
    return 'Harga per $satuan';
  }

  @override
  String get costPriceMissing => 'Harganya belum diisi.';

  @override
  String get costProofQuestion => 'Ada nota belanjanya?';

  @override
  String get costQuantityInvalid =>
      'Jumlah barang belum benar. Contoh: 10 atau 2,5.';

  @override
  String get costQuantityLabel => 'Jumlah barang';

  @override
  String costQuantityLine(String barang) {
    return 'Jumlah barang: $barang';
  }

  @override
  String get costRateAdd => 'Tambah tarif';

  @override
  String get costRateAgreeButton => 'Saya setuju tarif ini';

  @override
  String get costRateAgreed => 'Penggarap sudah setuju.';

  @override
  String costRateFrom(String tanggal) {
    return 'Berlaku mulai $tanggal';
  }

  @override
  String get costRateFromLabel => 'Berlaku mulai';

  @override
  String get costRateNotAgreed => 'Menunggu persetujuan penggarap.';

  @override
  String costRatePer(String harga, String satuan) {
    return '$harga per $satuan';
  }

  @override
  String get costRateQuestion => 'Berapa tarif yang disepakati?';

  @override
  String get costRateSave => 'Simpan tarif';

  @override
  String get costRateSaved => 'Tarif tersimpan.';

  @override
  String get costRatesEmpty => 'Pemilik belum mengisi tarif.';

  @override
  String get costRatesEmptyOwner =>
      'Belum ada tarif. Tanyakan harga setempat, lalu isi di sini.';

  @override
  String get costRatesListTitle => 'Tarif kerja';

  @override
  String get costRatesTitle => 'Tarif kerja dan batas belanja';

  @override
  String costReasonGiven(String alasan) {
    return 'Alasan: $alasan';
  }

  @override
  String get costReasonMissing => 'Alasannya belum diisi.';

  @override
  String get costReceiptPhotoButton => 'Foto nota belanja';

  @override
  String get costReceiptPhotoLabel => 'Foto nota';

  @override
  String get costReceiptPhotoMissing => 'Foto nota belum diambil.';

  @override
  String get costRecordButton => 'Catat biaya';

  @override
  String get costRejectQuestion => 'Tolak biaya ini?';

  @override
  String get costRemoveWorker => 'Hapus nama';

  @override
  String get costRequestQuestion => 'Mau belanja apa?';

  @override
  String get costRequestSend => 'Kirim permintaan izin';

  @override
  String get costRequestSent =>
      'Permintaan izin tersimpan. Dikirim saat ada sinyal.';

  @override
  String get costSaveFailed => 'Belum tersimpan. Coba sekali lagi.';

  @override
  String get costSavedMessage =>
      'Biaya tersimpan di HP. Dikirim saat ada sinyal.';

  @override
  String costShareForOwner(String pemilik, String penggarap) {
    return 'Anda menanggung $pemilik, penggarap $penggarap.';
  }

  @override
  String costShareForWorker(String pemilik, String penggarap) {
    return 'Pemilik menanggung $pemilik, Anda $penggarap.';
  }

  @override
  String get costSplitButton => 'Nota ini untuk beberapa kebun';

  @override
  String costSplitMismatch(String jumlah) {
    return 'Jumlah semua kebun harus $jumlah.';
  }

  @override
  String get costSplitOnlyOne => 'Anda baru punya satu kebun di aplikasi ini.';

  @override
  String get costSplitTitle => 'Untuk kebun mana saja?';

  @override
  String get costStageAsking => 'Menunggu izin pemilik';

  @override
  String get costStageCancelled => 'Dibatalkan';

  @override
  String get costStageDenied => 'Belum diizinkan';

  @override
  String get costStageGranted => 'Boleh dibeli';

  @override
  String get costStatePhotoButton => 'Foto keadaannya';

  @override
  String get costStatePhotoLabel => 'Foto keadaan';

  @override
  String get costStatePhotoMissing => 'Foto keadaannya belum diambil.';

  @override
  String get costUnitHectare => 'hektare';

  @override
  String get costUnitKg => 'kg';

  @override
  String get costUnitLabel => 'Satuan';

  @override
  String get costUnitPersonDay => 'orang per hari';

  @override
  String get costUnitTree => 'pohon';

  @override
  String get costUrgentReasonLabel => 'Kalau mendesak, tulis alasannya';

  @override
  String get costUrgentReasonMissing =>
      'Minta izin dulu, atau tulis alasan mendesaknya.';

  @override
  String get costUseDateHelper => 'Kosongkan bila barangnya belum dipakai.';

  @override
  String get costUseDateLabel => 'Tanggal dipakai';

  @override
  String get costWageSave => 'Simpan upah';

  @override
  String get costWhatQuestion => 'Beli apa?';

  @override
  String get costWhoBears => 'Siapa yang menanggung?';

  @override
  String get costWhoWorked => 'Siapa yang bekerja?';

  @override
  String get costWorkAmountLabel => 'Jumlah hasil kerja';

  @override
  String get costWorkAmountMissing => 'Jumlah hasil kerja belum diisi.';

  @override
  String get costWorkDate => 'Tanggal kerja';

  @override
  String get costWorkNameLabel => 'Nama pekerjaan, misalnya semprot';

  @override
  String get costWorkNameMissing => 'Nama pekerjaan belum diisi.';

  @override
  String get costWorkPhotoButton => 'Foto saat bekerja';

  @override
  String get costWorkPhotoMissing => 'Foto saat bekerja belum diambil.';

  @override
  String get costWorkQuestion => 'Upah untuk kerja apa?';

  @override
  String get costWorkerDays => 'Hari';

  @override
  String costWorkerLine(String nama, int hari) {
    return '$nama, $hari hari';
  }

  @override
  String get costWorkerName => 'Nama';

  @override
  String get costWorkersMissing => 'Isi nama dan jumlah hari tiap orang.';

  @override
  String get costWorkersTitle => 'Yang bekerja';

  @override
  String budgetUsedSentence(String terpakai, String rencana) {
    return 'Sudah terpakai $terpakai dari $rencana.';
  }

  @override
  String budgetNotSetSentence(String terpakai) {
    return 'Sudah terpakai $terpakai. Anggaran belum diisi.';
  }

  @override
  String get budgetSetButton => 'Atur anggaran';

  @override
  String get budgetSetQuestion => 'Berapa anggaran setahun?';

  @override
  String get budgetCategoryLabel => 'Untuk apa?';

  @override
  String get budgetAmountLabel => 'Anggaran setahun';

  @override
  String get budgetSave => 'Simpan anggaran';

  @override
  String get budgetSaved => 'Anggaran tersimpan.';

  @override
  String get pointAdd => 'Tambah titik';

  @override
  String get pointAddHint =>
      'Pasang papan nomor di pohon, lalu tekan simpan di sebelahnya.';

  @override
  String get pointAddQuestion => 'Nomor berapa di papannya?';

  @override
  String get pointAnswerSaved => 'Tersimpan di HP. Dikirim saat ada sinyal.';

  @override
  String get pointAskButton => 'Tanyakan';

  @override
  String get pointAskLabel => 'Pertanyaan Anda';

  @override
  String get pointAskMissing => 'Tulis dulu pertanyaannya.';

  @override
  String get pointAskSend => 'Kirim pertanyaan';

  @override
  String get pointAskTitle => 'Apa yang ingin ditanyakan?';

  @override
  String get pointBoardMissing => 'Papan tidak ada atau tidak terbaca';

  @override
  String get pointCannotReachButton => 'Tidak bisa ke titik ini';

  @override
  String get pointCannotReachQuestion => 'Kenapa tidak bisa ke sana?';

  @override
  String get pointDangerous => 'Berbahaya';

  @override
  String pointDeadline(String tanggal) {
    return 'Paling lambat $tanggal';
  }

  @override
  String get pointFirstPhoto => 'Ini foto pertama dari titik ini.';

  @override
  String get pointFlooded => 'Terendam air';

  @override
  String get pointGoodButton => 'Baik';

  @override
  String get pointLocationFound => 'Lokasi titik ikut disimpan.';

  @override
  String get pointLocationNone =>
      'Lokasi tidak terbaca. Nomornya tetap bisa disimpan.';

  @override
  String pointMissedLine(int nomor, String tanggal) {
    return 'Titik $nomor belum difoto sampai $tanggal. Ada kendala apa?';
  }

  @override
  String get pointNeedsBoard => 'Papannya perlu dipasang lagi.';

  @override
  String pointNewPhoto(String tanggal) {
    return 'Foto baru, $tanggal';
  }

  @override
  String get pointNoLocation => 'Lokasinya belum tersimpan.';

  @override
  String get pointNotProof =>
      'Foto ini menunjukkan keadaan kebun. Foto tidak bisa memastikan jumlah pupuk.';

  @override
  String get pointNotReviewed => 'Belum dilihat';

  @override
  String pointNumber(int nomor) {
    return 'Titik nomor $nomor';
  }

  @override
  String get pointNumberLabel => 'Nomor papan';

  @override
  String get pointNumberMissing => 'Nomor papan belum diisi.';

  @override
  String pointNumberUsed(int nomor) {
    return 'Nomor $nomor sudah dipakai. Pilih nomor lain.';
  }

  @override
  String get pointOldPhoto => 'Foto sebelumnya';

  @override
  String pointOldPhotoOn(String tanggal) {
    return 'Foto sebelumnya, $tanggal';
  }

  @override
  String get pointPhotoButton => 'Ambil foto titik';

  @override
  String get pointPhotoHint => 'Nomor papannya harus terlihat di foto.';

  @override
  String get pointPhotoMissing => 'Foto titik belum diambil.';

  @override
  String get pointPhotoQuestion => 'Pergi ke papan nomor ini';

  @override
  String get pointPhotoSave => 'Simpan foto titik';

  @override
  String get pointPhotoTitle => 'Foto titik';

  @override
  String get pointRemoveBody =>
      'Titik ini tidak akan diminta lagi. Foto lamanya tetap ada.';

  @override
  String get pointRemoveButton => 'Berhenti pakai titik ini';

  @override
  String pointRemoveQuestion(int nomor) {
    return 'Berhenti pakai titik nomor $nomor?';
  }

  @override
  String get pointReviewSaved => 'Jawaban Anda tersimpan.';

  @override
  String get pointReviewed => 'Sudah dilihat';

  @override
  String get pointSave => 'Simpan titik';

  @override
  String pointSaved(int nomor) {
    return 'Titik nomor $nomor tersimpan.';
  }

  @override
  String get pointTreeHint =>
      'Foto pohonnya saja. Pemilik akan tahu papannya hilang.';

  @override
  String get pointTreePhotoMissing => 'Foto pohonnya belum diambil.';

  @override
  String pointsBoards(int jumlah) {
    return 'Papan nomor: $jumlah';
  }

  @override
  String get pointsMissed => 'Terlewat';

  @override
  String get pointsNothingToDo => 'Belum ada titik yang perlu difoto.';

  @override
  String get pointsPhotos => 'Foto dari titik';

  @override
  String pointsSuggestion(int jumlah) {
    return 'Sebaiknya ada $jumlah titik: 3 di dalam, 2 di batas, 1 di tempat kumpul hasil.';
  }

  @override
  String get pointsTitle => 'Titik kebun';

  @override
  String get pointsToPhotograph => 'Perlu difoto';

  @override
  String get pointsUnreachable => 'Tidak bisa didatangi';

  @override
  String get pointsWaiting => 'Menunggu foto';

  @override
  String get toolAdd => 'Tambah alat';

  @override
  String get toolAddQuestion => 'Alat apa yang dititipkan?';

  @override
  String get toolBroken => 'Rusak';

  @override
  String get toolCheckButton => 'Cek alat ini';

  @override
  String get toolCheckQuestion => 'Bagaimana keadaan alat ini?';

  @override
  String get toolCheckSave => 'Simpan keadaan alat';

  @override
  String toolLastChecked(String tanggal) {
    return 'Terakhir dicek $tanggal';
  }

  @override
  String get toolLost => 'Hilang';

  @override
  String get toolNameLabel => 'Nama alat, misalnya mesin potong rumput';

  @override
  String get toolNameMissing => 'Nama alat belum diisi.';

  @override
  String get toolNeverChecked => 'Belum pernah dicek';

  @override
  String get toolPhotoButton => 'Foto alat';

  @override
  String get toolPhotoMissing => 'Foto alat belum diambil.';

  @override
  String get toolPresent => 'Ada dan bisa dipakai';

  @override
  String get toolPurchaseTitle => 'Dibeli dengan biaya yang mana?';

  @override
  String get toolReplaceButton => 'Catat alat pengganti';

  @override
  String toolReplaceQuestion(String alat) {
    return 'Apa pengganti $alat?';
  }

  @override
  String toolReplaces(String alat) {
    return 'Pengganti $alat yang lama';
  }

  @override
  String get toolReturned => 'Sudah dikembalikan';

  @override
  String get toolSave => 'Simpan alat';

  @override
  String get toolSaved => 'Alat tersimpan.';

  @override
  String toolsDue(int jumlah) {
    return '$jumlah alat perlu dicek dan difoto lagi.';
  }

  @override
  String get toolsEmptyOwner =>
      'Belum ada alat. Catat alat milik Anda yang dititipkan.';

  @override
  String get toolsEmptyWorker => 'Belum ada alat yang dititipkan.';

  @override
  String get toolsTitle => 'Daftar alat';

  @override
  String get gardenHarvestPhotoTitle => 'Foto hasil panennya';

  @override
  String get gardenHarvestPhotoTimeHint =>
      'Jam ikut tersimpan. Pemilik kebun bisa melihatnya.';

  @override
  String get gardenHarvestReadyTitle => 'Fotonya sudah jelas?';

  @override
  String get gardenHarvestMoreTitle => 'Isi beratnya juga';

  @override
  String get gardenOptionalHint => 'Boleh dilewati';

  @override
  String get gardenHarvestHeldToggle => 'Belum mau dijual dulu';

  @override
  String get gardenHarvestLostButton => 'Hasilnya hilang di jalan?';

  @override
  String get gardenHarvestLostTitle => 'Apa yang terjadi?';

  @override
  String get gardenHarvestLostHint =>
      'Foto atau ceritanya wajib diisi. Pemilik kebun akan melihatnya.';

  @override
  String get gardenHarvestUseCameraButton => 'Kembali ke foto';

  @override
  String get gardenWeightUnreadableError =>
      'Beratnya belum terbaca. Contoh: 52,4';

  @override
  String get gardenUnitsUnreadableError =>
      'Jumlah keping atau tandan harus angka.';

  @override
  String get gardenSaleNumbersTitle => 'Berapa angka di nota?';

  @override
  String get gardenSalePhotoOptionalHint =>
      'Tidak ada nota? Lewati saja, nanti pemilik memeriksanya.';

  @override
  String get gardenSaleDateLabel => 'Tanggal jual';

  @override
  String get gardenPriceEmptyHint => 'Kosongkan bila harganya belum keluar';

  @override
  String get gardenSaleCollectorMissingError => 'Isi nama pengepulnya dulu.';

  @override
  String get gardenSaleWeightMissingError =>
      'Isi berat bersihnya dulu. Contoh: 52,4';

  @override
  String get gardenSaleDeductionUnreadableError =>
      'Potongan beratnya belum terbaca. Contoh: 2,5';

  @override
  String get gardenSaleOtherTitle => 'Ada yang lain di nota?';

  @override
  String get gardenSaleOtherHint => 'Ongkos, bonus, potongan, atau mutu';

  @override
  String get gardenAdjustmentCostOption => 'Ongkos';

  @override
  String get gardenAdjustmentBonusOption => 'Bonus';

  @override
  String get gardenCalculationMatchLabel => 'Hitungan di nota ini cocok.';

  @override
  String get gardenSaleNextButton => 'Lanjut';

  @override
  String get gardenSaleSplitTitle => 'Berapa kilo dari tiap kebun?';

  @override
  String get gardenSaleConfirmTitle => 'Sudah benar?';

  @override
  String get gardenSaleWorkerShareLabel => 'Untuk Anda';

  @override
  String gardenSaleOwnerShareLabel(String plot) {
    return 'Untuk pemilik $plot';
  }

  @override
  String gardenSplitShortLabel(String kg) {
    return 'Masih kurang $kg';
  }

  @override
  String gardenSplitOverLabel(String kg) {
    return 'Kelebihan $kg';
  }

  @override
  String gardenSplitRestLabel(String kg) {
    return 'Sisanya $kg dari kebun lain';
  }

  @override
  String gardenSplitExactLabel(String kg) {
    return 'Pas $kg';
  }

  @override
  String get gardenCalculationMismatchHint =>
      'Hitungan tidak cocok. Periksa lagi berat, harga, dan totalnya.';

  @override
  String get correctionWeightSectionTitle => 'Berat tiap timbangan';

  @override
  String correctionWeightFieldLabel(int number, String quality) {
    return 'Timbangan $number, $quality (kg kotor)';
  }

  @override
  String correctionMemberChangedNote(String member) {
    return 'Uang yang sudah dibayar untuk nota ini menjadi titipan $member. Bila nota ini terhubung ke kebun, hubungkan lagi dari nota yang baru.';
  }

  @override
  String get correctionNothingChangedError =>
      'Belum ada yang diubah. Ubah anggota, berat, atau harganya dulu.';

  @override
  String get correctionFailedError =>
      'Koreksi belum bisa disimpan. Periksa lagi berat, tara, dan harganya.';

  @override
  String get correctionAlreadyCorrectedError =>
      'Nota ini sudah dikoreksi atau dibatalkan dari HP lain.';

  @override
  String orphanPaymentBanner(String amount, String device) {
    return 'Nota ini sudah dibatalkan, tetapi $amount terlanjur dibayar dari HP $device.';
  }

  @override
  String get orphanPaymentToDepositButton => 'Jadikan titipan anggota';

  @override
  String get orphanPaymentReason => 'Dibayar setelah nota dibatalkan';

  @override
  String get gardenQualityUnripe => 'Buah mentah';

  @override
  String get gardenScalePhotoButton => 'Foto layar timbangan';

  @override
  String get gardenScalePhotoHint =>
      'Tidak wajib. Pemilik kebun lebih mudah percaya bila angkanya terlihat.';

  @override
  String get gardenScalePhotoAttached => 'Foto timbangan sudah ada';

  @override
  String get gardenHarvestStateHeldLabel => 'Ditahan, belum mau dijual';

  @override
  String get gardenHarvestStateLostLabel => 'Dilaporkan hilang';

  @override
  String get gardenHarvestStateSaveButton => 'Simpan';

  @override
  String get gardenHarvestHoldButton => 'Ditahan dulu';

  @override
  String get gardenHarvestReleaseButton => 'Siap dijual lagi';

  @override
  String get gardenHarvestMarkLostButton => 'Hilang';

  @override
  String get gardenHarvestHoldNoteLabel => 'Kenapa ditahan?';

  @override
  String get gardenHarvestLostNoteLabel =>
      'Ceritakan kejadiannya dan siapa yang mengangkut';

  @override
  String get gardenHarvestStateNoteMissing => 'Isi keterangannya dulu.';

  @override
  String get gardenHarvestStateSaved => 'Keadaan panen sudah diperbarui.';

  @override
  String get gardenAddLossPhotoTitle => 'Ada foto buktinya?';

  @override
  String get gardenAddLossPhotoBody =>
      'Foto lokasi atau surat laporan membantu pemilik kebun memahami kejadiannya.';

  @override
  String get gardenAddLossPhotoSkip => 'Tidak ada foto';

  @override
  String get gardenOwnerRecordedSaleNote =>
      'Penjualan ini dicatat pemilik kebun. Apakah sudah benar?';

  @override
  String get gardenOwnerRecordedApproveButton => 'Ya, benar';

  @override
  String get gardenOwnerRecordedApproved =>
      'Terima kasih, penjualan ini sudah kamu setujui.';

  @override
  String get ownerRecordSaleButton => 'Catat penjualan';

  @override
  String get remitCollectorPaidDateLabel => 'Tanggal pengepul membayar kamu';

  @override
  String get remitCollectorPaidDateHint =>
      'Isi bila pengepul membayar belakangan. Batas hari setor dihitung dari tanggal ini.';

  @override
  String get remitCollectorPaidDateSaved =>
      'Tanggal pembayaran pengepul sudah disimpan.';

  @override
  String get remitCollectorPaidBeforeSaleError =>
      'Tanggalnya tidak boleh sebelum hari penjualan.';

  @override
  String get settlementNotFoundText =>
      'Belum ada penyelesaian untuk penggarap ini. Penyelesaian dibuat saat penggarap berhenti.';

  @override
  String get settlementEditLoanDeductionButton => 'Ubah potongan pinjaman';

  @override
  String get settlementLoanDeductionFieldLabel => 'Pinjaman yang dipotong (Rp)';

  @override
  String get settlementLoanDeductionMissing =>
      'Isi jumlahnya. Isi 0 bila tidak dipotong.';

  @override
  String get settlementLoanDeductionTooMuch =>
      'Potongan tidak boleh lebih dari sisa pinjaman.';

  @override
  String get settlementLoanDeductionSaved =>
      'Potongan diubah. Kedua pihak perlu menyetujui lagi.';

  @override
  String get settlementOldHarvestTitle => 'Panen lama yang belum dijual';

  @override
  String get settlementOldHarvestNote =>
      'Hanya panen sampai tanggal berhenti. Bagi hasilnya memakai aturan pada hari panen.';

  @override
  String settlementOldHarvestRow(String date, String weight) {
    return 'Panen $date, sisa $weight';
  }

  @override
  String settlementOldHarvestRowNoWeight(String date) {
    return 'Panen $date, belum ditimbang';
  }

  @override
  String get settlementOldHarvestSellButton => 'Catat penjualan';

  @override
  String settlementOldHarvestSaved(String owner, String worker) {
    return 'Penjualan disimpan. Bagian pemilik $owner, bagian penggarap $worker.';
  }

  @override
  String get settlementOldHarvestCollectorLabel => 'Nama pengepul';

  @override
  String get settlementOldHarvestDateLabel => 'Tanggal jual';

  @override
  String get settlementOldHarvestWeightLabel => 'Berat bersih (kg)';

  @override
  String get settlementOldHarvestPriceLabel => 'Harga per kg (Rp)';

  @override
  String get settlementOldHarvestIncomplete =>
      'Isi nama pengepul, berat, dan harga dengan benar.';

  @override
  String get settlementOldHarvestTooEarly =>
      'Tanggal jual tidak boleh sebelum hari panen.';

  @override
  String get settlementPaymentHowTitle => 'Dibayar dengan apa?';

  @override
  String get settlementPaymentCash => 'Uang tunai';

  @override
  String get settlementPaymentTransfer => 'Transfer';

  @override
  String get settlementPaymentRecorded => 'Pembayaran akhir sudah dicatat.';

  @override
  String get pointsExcuseWriteButton => 'Tulis alasan';

  @override
  String get pointsExcuseDialogTitle => 'Kenapa terlambat?';

  @override
  String get pointsExcuseFieldLabel => 'Alasan';

  @override
  String get pointsExcuseMissing => 'Tulis alasannya dulu.';

  @override
  String pointsExcuseWaiting(String reason) {
    return 'Menunggu jawaban pemilik: $reason';
  }

  @override
  String pointsExcuseRejected(String reason) {
    return 'Alasan belum diterima pemilik: $reason';
  }

  @override
  String get pointsExcuseOwnerTitle => 'Alasan dari penggarap';

  @override
  String get pointsExcuseOwnerNote =>
      'Bila diterima, catatan itu tidak ikut dinilai.';

  @override
  String get pointsExcuseAcceptButton => 'Terima';

  @override
  String get pointsExcuseRejectButton => 'Tidak diterima';

  @override
  String get kasbonOwnerRecordButton => 'Catat uang yang dipinjam';

  @override
  String get kasbonOwnerKindNew => 'Uang baru diserahkan';

  @override
  String get kasbonOwnerKindOpening => 'Kasbon lama, sebelum pakai aplikasi';

  @override
  String get kasbonOwnerWaitNote =>
      'Sisa kasbon baru bertambah setelah penggarap menekan Uang diterima.';

  @override
  String get kasbonOwnerPaperNote =>
      'Penggarap ini belum punya akun. Foto tanda terima yang ditandatangani wajib dilampirkan.';

  @override
  String get kasbonOwnerOldNotePhotoLabel => 'Foto catatan lama';

  @override
  String get kasbonOwnerPaperPhotoLabel => 'Foto tanda terima';

  @override
  String get kasbonOwnerPhotoMissing => 'Fotonya belum ada.';

  @override
  String get kasbonOwnerAmountMissing => 'Isi jumlah uangnya.';

  @override
  String get kasbonOwnerPurposeMissing => 'Isi keperluannya.';

  @override
  String get kasbonOwnerInstallmentLabel =>
      'Cicilan yang disepakati (Rp, boleh kosong)';

  @override
  String get kasbonOwnerRecordedMessage => 'Kasbon sudah dicatat.';

  @override
  String get kasbonCancelReceivedButton => 'Salah catat, batalkan';

  @override
  String get kasbonCancelReceivedReasonLabel => 'Apa yang salah?';

  @override
  String get kasbonCancelReceivedMissing => 'Isi alasannya dulu.';

  @override
  String get kasbonCancelReceivedMessage =>
      'Kasbon dibatalkan. Sisa kasbon sudah dihitung ulang.';
}
