import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_id.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('id')];

  /// No description provided for @appName.
  ///
  /// In id, this message translates to:
  /// **'BukuTimbang'**
  String get appName;

  /// No description provided for @homeTitle.
  ///
  /// In id, this message translates to:
  /// **'BukuTimbang'**
  String get homeTitle;

  /// No description provided for @homeSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Catat timbangan karet dan sawit tanpa sinyal.'**
  String get homeSubtitle;

  /// No description provided for @homeSampleWeightLabel.
  ///
  /// In id, this message translates to:
  /// **'Contoh berat bersih'**
  String get homeSampleWeightLabel;

  /// No description provided for @homeSampleWeightValue.
  ///
  /// In id, this message translates to:
  /// **'125,5 kg'**
  String get homeSampleWeightValue;

  /// No description provided for @homeStartButton.
  ///
  /// In id, this message translates to:
  /// **'Mulai timbang'**
  String get homeStartButton;

  /// No description provided for @homeOfflineReadyStatus.
  ///
  /// In id, this message translates to:
  /// **'Siap dipakai tanpa sinyal'**
  String get homeOfflineReadyStatus;

  /// No description provided for @signInTitle.
  ///
  /// In id, this message translates to:
  /// **'Masuk ke BukuTimbang'**
  String get signInTitle;

  /// No description provided for @signInSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Catat timbangan karet dan sawit sekali saja, angka sama untuk semua pihak.'**
  String get signInSubtitle;

  /// No description provided for @signInWithGoogleButton.
  ///
  /// In id, this message translates to:
  /// **'Masuk dengan Google'**
  String get signInWithGoogleButton;

  /// No description provided for @signInCancelledMessage.
  ///
  /// In id, this message translates to:
  /// **'Masuk dibatalkan. Silakan coba lagi.'**
  String get signInCancelledMessage;

  /// No description provided for @signInFailedMessage.
  ///
  /// In id, this message translates to:
  /// **'Gagal masuk. Periksa jaringan lalu coba lagi.'**
  String get signInFailedMessage;

  /// No description provided for @signInRetryButton.
  ///
  /// In id, this message translates to:
  /// **'Coba lagi'**
  String get signInRetryButton;

  /// No description provided for @rolePickerTitle.
  ///
  /// In id, this message translates to:
  /// **'Apa pekerjaan Anda?'**
  String get rolePickerTitle;

  /// No description provided for @rolePickerSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih satu dulu. Nanti bisa ditambah.'**
  String get rolePickerSubtitle;

  /// No description provided for @roleCollectorTitle.
  ///
  /// In id, this message translates to:
  /// **'Saya beli hasil kebun'**
  String get roleCollectorTitle;

  /// No description provided for @roleCollectorSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Pengepul atau toke'**
  String get roleCollectorSubtitle;

  /// No description provided for @roleOwnerTitle.
  ///
  /// In id, this message translates to:
  /// **'Saya punya kebun'**
  String get roleOwnerTitle;

  /// No description provided for @roleOwnerSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Dikerjakan orang lain'**
  String get roleOwnerSubtitle;

  /// No description provided for @roleWorkerTitle.
  ///
  /// In id, this message translates to:
  /// **'Saya menggarap kebun'**
  String get roleWorkerTitle;

  /// No description provided for @roleWorkerSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Menyadap atau memanen'**
  String get roleWorkerSubtitle;

  /// No description provided for @modeCollectorTitle.
  ///
  /// In id, this message translates to:
  /// **'Mode Pengepul'**
  String get modeCollectorTitle;

  /// No description provided for @modeOwnerTitle.
  ///
  /// In id, this message translates to:
  /// **'Mode Pemilik Lahan'**
  String get modeOwnerTitle;

  /// No description provided for @modeWorkerTitle.
  ///
  /// In id, this message translates to:
  /// **'Mode Penggarap'**
  String get modeWorkerTitle;

  /// No description provided for @collectorSetupHint.
  ///
  /// In id, this message translates to:
  /// **'Siapkan bisnis pertama Anda untuk mulai menimbang.'**
  String get collectorSetupHint;

  /// No description provided for @ownerPlotsHint.
  ///
  /// In id, this message translates to:
  /// **'Daftarkan lahan pertama Anda untuk mulai memantau hasil kebun.'**
  String get ownerPlotsHint;

  /// No description provided for @workerWaitingHint.
  ///
  /// In id, this message translates to:
  /// **'Menunggu undangan dari pemilik lahan untuk mulai mencatat panen.'**
  String get workerWaitingHint;

  /// No description provided for @profileTitle.
  ///
  /// In id, this message translates to:
  /// **'Profil'**
  String get profileTitle;

  /// No description provided for @profileSwitchModeSection.
  ///
  /// In id, this message translates to:
  /// **'Ganti mode'**
  String get profileSwitchModeSection;

  /// No description provided for @profileDevicesTile.
  ///
  /// In id, this message translates to:
  /// **'HP yang dipakai'**
  String get profileDevicesTile;

  /// No description provided for @profileDevicesSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Lihat atau keluarkan HP yang terhubung ke akun ini.'**
  String get profileDevicesSubtitle;

  /// No description provided for @profileBackupAccountTitle.
  ///
  /// In id, this message translates to:
  /// **'Akun Google cadangan'**
  String get profileBackupAccountTitle;

  /// No description provided for @profileBackupAccountLinked.
  ///
  /// In id, this message translates to:
  /// **'Terhubung: {email}'**
  String profileBackupAccountLinked(String email);

  /// No description provided for @profileBackupAccountNotLinked.
  ///
  /// In id, this message translates to:
  /// **'Belum ditautkan. Tautkan agar akun tetap bisa dibuka jika HP atau akun utama bermasalah.'**
  String get profileBackupAccountNotLinked;

  /// No description provided for @profileBackupAccountLinkButton.
  ///
  /// In id, this message translates to:
  /// **'Tautkan akun Google cadangan'**
  String get profileBackupAccountLinkButton;

  /// No description provided for @profileBackupAccountSuccess.
  ///
  /// In id, this message translates to:
  /// **'Akun Google cadangan berhasil ditautkan.'**
  String get profileBackupAccountSuccess;

  /// No description provided for @profileBackupAccountHasDataError.
  ///
  /// In id, this message translates to:
  /// **'Akun cadangan ini sudah punya data sendiri dan tidak bisa ditautkan.'**
  String get profileBackupAccountHasDataError;

  /// No description provided for @profileBackupAccountFailed.
  ///
  /// In id, this message translates to:
  /// **'Gagal menautkan akun cadangan. Silakan coba lagi.'**
  String get profileBackupAccountFailed;

  /// No description provided for @profileBackupReminderTitle.
  ///
  /// In id, this message translates to:
  /// **'Amankan akun Anda'**
  String get profileBackupReminderTitle;

  /// No description provided for @profileBackupReminderBody.
  ///
  /// In id, this message translates to:
  /// **'Sudah lebih dari 7 hari memakai BukuTimbang. Tautkan akun Google cadangan di Profil.'**
  String get profileBackupReminderBody;

  /// No description provided for @profileSignOutButton.
  ///
  /// In id, this message translates to:
  /// **'Keluar'**
  String get profileSignOutButton;

  /// No description provided for @signOutUnsyncedTitle.
  ///
  /// In id, this message translates to:
  /// **'Masih ada catatan belum terkirim'**
  String get signOutUnsyncedTitle;

  /// No description provided for @signOutUnsyncedMessage.
  ///
  /// In id, this message translates to:
  /// **'Masih ada {count} catatan belum terkirim. Jika keluar sekarang, catatan di HP ini berisiko tidak terkirim.'**
  String signOutUnsyncedMessage(int count);

  /// No description provided for @actionCancel.
  ///
  /// In id, this message translates to:
  /// **'Batal'**
  String get actionCancel;

  /// No description provided for @datePickerUseButton.
  ///
  /// In id, this message translates to:
  /// **'Pakai'**
  String get datePickerUseButton;

  /// No description provided for @datePickerClearTooltip.
  ///
  /// In id, this message translates to:
  /// **'Kosongkan tanggal'**
  String get datePickerClearTooltip;

  /// No description provided for @datePickerEmptyHint.
  ///
  /// In id, this message translates to:
  /// **'Pilih tanggal'**
  String get datePickerEmptyHint;

  /// No description provided for @datePickerMissingError.
  ///
  /// In id, this message translates to:
  /// **'Pilih tanggalnya dulu.'**
  String get datePickerMissingError;

  /// No description provided for @actionForceSignOut.
  ///
  /// In id, this message translates to:
  /// **'Tetap keluar'**
  String get actionForceSignOut;

  /// No description provided for @devicesTitle.
  ///
  /// In id, this message translates to:
  /// **'HP yang dipakai'**
  String get devicesTitle;

  /// No description provided for @devicesLostPhoneAdvice.
  ///
  /// In id, this message translates to:
  /// **'Jika HP hilang atau dicuri, keluarkan dari daftar di bawah lalu kunci HP lewat layanan Temukan Perangkat Saya dari Google.'**
  String get devicesLostPhoneAdvice;

  /// No description provided for @devicesCurrentBadge.
  ///
  /// In id, this message translates to:
  /// **'HP ini'**
  String get devicesCurrentBadge;

  /// No description provided for @devicesRevokedBadge.
  ///
  /// In id, this message translates to:
  /// **'Sudah dikeluarkan'**
  String get devicesRevokedBadge;

  /// No description provided for @devicesRevokeButton.
  ///
  /// In id, this message translates to:
  /// **'Keluarkan'**
  String get devicesRevokeButton;

  /// No description provided for @devicesRevokedNotice.
  ///
  /// In id, this message translates to:
  /// **'HP ini sudah dikeluarkan dari akun. Silakan masuk ulang.'**
  String get devicesRevokedNotice;

  /// No description provided for @devicesDefaultName.
  ///
  /// In id, this message translates to:
  /// **'Perangkat {code}'**
  String devicesDefaultName(String code);

  /// No description provided for @syncAllSynced.
  ///
  /// In id, this message translates to:
  /// **'Semua catatan sudah terkirim'**
  String get syncAllSynced;

  /// No description provided for @syncPendingCount.
  ///
  /// In id, this message translates to:
  /// **'{count} catatan belum terkirim'**
  String syncPendingCount(int count);

  /// No description provided for @syncServerDegradedMessage.
  ///
  /// In id, this message translates to:
  /// **'Server sedang bermasalah, catatan aman di HP ini'**
  String get syncServerDegradedMessage;

  /// No description provided for @syncPendingOverOneDayMessage.
  ///
  /// In id, this message translates to:
  /// **'Ada catatan yang lebih dari sehari belum terkirim. Sambungkan HP ke internet.'**
  String get syncPendingOverOneDayMessage;

  /// No description provided for @syncClockSkewedMessage.
  ///
  /// In id, this message translates to:
  /// **'Jam HP ini tidak tepat. Perbaiki di pengaturan tanggal dan waktu HP.'**
  String get syncClockSkewedMessage;

  /// No description provided for @syncActionRequiredCount.
  ///
  /// In id, this message translates to:
  /// **'Perlu tindakan ({count})'**
  String syncActionRequiredCount(int count);

  /// No description provided for @actionRequiredTitle.
  ///
  /// In id, this message translates to:
  /// **'Perlu tindakan'**
  String get actionRequiredTitle;

  /// No description provided for @actionRequiredEmpty.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada kiriman yang ditolak server.'**
  String get actionRequiredEmpty;

  /// No description provided for @actionRequiredMarkDone.
  ///
  /// In id, this message translates to:
  /// **'Tandai selesai'**
  String get actionRequiredMarkDone;

  /// No description provided for @photoUploadingLabel.
  ///
  /// In id, this message translates to:
  /// **'Foto sedang dikirim'**
  String get photoUploadingLabel;

  /// No description provided for @consentTitle.
  ///
  /// In id, this message translates to:
  /// **'Persetujuan pemakaian data'**
  String get consentTitle;

  /// No description provided for @consentIntro.
  ///
  /// In id, this message translates to:
  /// **'Sebelum memakai BukuTimbang, pahami data apa saja yang disimpan:'**
  String get consentIntro;

  /// No description provided for @consentItemNamePhone.
  ///
  /// In id, this message translates to:
  /// **'Nama dan nomor WhatsApp untuk mencatat anggota, penggarap, dan pemilik lahan.'**
  String get consentItemNamePhone;

  /// No description provided for @consentItemPhoto.
  ///
  /// In id, this message translates to:
  /// **'Foto timbangan, nota, panen, dan kesepakatan sebagai bukti bagi pihak terkait.'**
  String get consentItemPhoto;

  /// No description provided for @consentItemLocation.
  ///
  /// In id, this message translates to:
  /// **'Lokasi HP hanya dicatat saat Anda mengambil foto panen atau kegiatan kebun.'**
  String get consentItemLocation;

  /// No description provided for @consentItemContact.
  ///
  /// In id, this message translates to:
  /// **'Kontak hanya dibaca satu per satu jika Anda memilihnya, bukan seluruh buku telepon.'**
  String get consentItemContact;

  /// No description provided for @consentAgreeButton.
  ///
  /// In id, this message translates to:
  /// **'Setuju'**
  String get consentAgreeButton;

  /// No description provided for @consentDeclineButton.
  ///
  /// In id, this message translates to:
  /// **'Tidak setuju'**
  String get consentDeclineButton;

  /// No description provided for @consentDeclinedNotice.
  ///
  /// In id, this message translates to:
  /// **'Aplikasi tidak bisa dipakai tanpa persetujuan pemakaian data. Anda dapat keluar dari akun ini.'**
  String get consentDeclinedNotice;

  /// No description provided for @profileDeleteAccountTile.
  ///
  /// In id, this message translates to:
  /// **'Hapus akun'**
  String get profileDeleteAccountTile;

  /// No description provided for @profileDeleteAccountSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Tutup akun dan hapus data pribadi Anda.'**
  String get profileDeleteAccountSubtitle;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In id, this message translates to:
  /// **'Hapus akun'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountWhatRemovedTitle.
  ///
  /// In id, this message translates to:
  /// **'Yang akan dihapus'**
  String get deleteAccountWhatRemovedTitle;

  /// No description provided for @deleteAccountWhatRemovedBody.
  ///
  /// In id, this message translates to:
  /// **'Nama, nomor WhatsApp, kontak pemulihan, dan akses masuk akun Anda akan dihapus.'**
  String get deleteAccountWhatRemovedBody;

  /// No description provided for @deleteAccountWhatKeptTitle.
  ///
  /// In id, this message translates to:
  /// **'Yang tetap disimpan'**
  String get deleteAccountWhatKeptTitle;

  /// No description provided for @deleteAccountWhatKeptBody.
  ///
  /// In id, this message translates to:
  /// **'Nota dan catatan timbangan yang menjadi bukti pihak lain tetap disimpan tanpa nomor telepon Anda.'**
  String get deleteAccountWhatKeptBody;

  /// No description provided for @deleteAccountObligationsWarning.
  ///
  /// In id, this message translates to:
  /// **'Akun ini masih memiliki {tenancies} garapan aktif dan {debts} catatan utang aktif. Penghapusan tetap bisa dilanjutkan setelah Anda menegaskan.'**
  String deleteAccountObligationsWarning(int tenancies, int debts);

  /// No description provided for @deleteAccountOfflineError.
  ///
  /// In id, this message translates to:
  /// **'Hapus akun membutuhkan koneksi internet. Sambungkan jaringan lalu coba lagi.'**
  String get deleteAccountOfflineError;

  /// No description provided for @deleteAccountTypePrompt.
  ///
  /// In id, this message translates to:
  /// **'Ketik HAPUS untuk menegaskan penghapusan akun:'**
  String get deleteAccountTypePrompt;

  /// No description provided for @deleteAccountInputHint.
  ///
  /// In id, this message translates to:
  /// **'Ketik HAPUS'**
  String get deleteAccountInputHint;

  /// No description provided for @deleteAccountConfirmButton.
  ///
  /// In id, this message translates to:
  /// **'Hapus akun permanen'**
  String get deleteAccountConfirmButton;

  /// No description provided for @createBusinessTitle.
  ///
  /// In id, this message translates to:
  /// **'Buat bisnis'**
  String get createBusinessTitle;

  /// No description provided for @createBusinessQuestion.
  ///
  /// In id, this message translates to:
  /// **'Apa nama bisnis Anda?'**
  String get createBusinessQuestion;

  /// No description provided for @createBusinessNameLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama bisnis'**
  String get createBusinessNameLabel;

  /// No description provided for @createBusinessNameHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: Timbangan Karet'**
  String get createBusinessNameHint;

  /// No description provided for @createBusinessNameRequired.
  ///
  /// In id, this message translates to:
  /// **'Nama bisnis wajib diisi'**
  String get createBusinessNameRequired;

  /// No description provided for @createBusinessCommodityLabel.
  ///
  /// In id, this message translates to:
  /// **'Komoditas'**
  String get createBusinessCommodityLabel;

  /// No description provided for @commodityRubber.
  ///
  /// In id, this message translates to:
  /// **'Karet'**
  String get commodityRubber;

  /// No description provided for @commodityOilPalm.
  ///
  /// In id, this message translates to:
  /// **'Sawit'**
  String get commodityOilPalm;

  /// No description provided for @commodityPalmOilComingSoon.
  ///
  /// In id, this message translates to:
  /// **'Sawit (menyusul)'**
  String get commodityPalmOilComingSoon;

  /// No description provided for @createBusinessLocationLabel.
  ///
  /// In id, this message translates to:
  /// **'Tempat timbang pertama'**
  String get createBusinessLocationLabel;

  /// No description provided for @createBusinessLocationHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: Rumah Yu Sri'**
  String get createBusinessLocationHint;

  /// No description provided for @createBusinessLocationRequired.
  ///
  /// In id, this message translates to:
  /// **'Tempat timbang wajib diisi'**
  String get createBusinessLocationRequired;

  /// No description provided for @createBusinessQualityLabel.
  ///
  /// In id, this message translates to:
  /// **'Kualitas bawaan'**
  String get createBusinessQualityLabel;

  /// No description provided for @createBusinessQualityDefault.
  ///
  /// In id, this message translates to:
  /// **'Umum'**
  String get createBusinessQualityDefault;

  /// No description provided for @createBusinessQualityRequired.
  ///
  /// In id, this message translates to:
  /// **'Kualitas wajib diisi'**
  String get createBusinessQualityRequired;

  /// No description provided for @createBusinessSaveButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan bisnis'**
  String get createBusinessSaveButton;

  /// No description provided for @collectorHomeTodayLabel.
  ///
  /// In id, this message translates to:
  /// **'Getah dibeli hari ini'**
  String get collectorHomeTodayLabel;

  /// No description provided for @collectorHomeTodayReceipts.
  ///
  /// In id, this message translates to:
  /// **'{count} nota'**
  String collectorHomeTodayReceipts(int count);

  /// No description provided for @collectorHomeWeighNowButton.
  ///
  /// In id, this message translates to:
  /// **'Timbang sekarang'**
  String get collectorHomeWeighNowButton;

  /// No description provided for @collectorHomeUnpaidTitle.
  ///
  /// In id, this message translates to:
  /// **'Belum dibayar'**
  String get collectorHomeUnpaidTitle;

  /// No description provided for @collectorHomeUnpaidNone.
  ///
  /// In id, this message translates to:
  /// **'Semua nota sudah dibayar.'**
  String get collectorHomeUnpaidNone;

  /// No description provided for @collectorHomeUnpaidSummary.
  ///
  /// In id, this message translates to:
  /// **'{count} nota belum dibayar'**
  String collectorHomeUnpaidSummary(int count);

  /// No description provided for @collectorHomeSetupButton.
  ///
  /// In id, this message translates to:
  /// **'Buat bisnis pertama'**
  String get collectorHomeSetupButton;

  /// No description provided for @workerGreetingNoName.
  ///
  /// In id, this message translates to:
  /// **'Halo'**
  String get workerGreetingNoName;

  /// No description provided for @workerGreeting.
  ///
  /// In id, this message translates to:
  /// **'Halo, {name}'**
  String workerGreeting(String name);

  /// No description provided for @workerHarvestCardTitle.
  ///
  /// In id, this message translates to:
  /// **'Saya baru panen'**
  String get workerHarvestCardTitle;

  /// No description provided for @workerHarvestCardHint.
  ///
  /// In id, this message translates to:
  /// **'Foto hasilnya'**
  String get workerHarvestCardHint;

  /// No description provided for @workerSaleCardTitle.
  ///
  /// In id, this message translates to:
  /// **'Saya sudah jual'**
  String get workerSaleCardTitle;

  /// No description provided for @workerSaleCardHint.
  ///
  /// In id, this message translates to:
  /// **'Foto notanya'**
  String get workerSaleCardHint;

  /// No description provided for @workerTodoTitle.
  ///
  /// In id, this message translates to:
  /// **'Yang harus dikerjakan'**
  String get workerTodoTitle;

  /// No description provided for @workerListUnreadable.
  ///
  /// In id, this message translates to:
  /// **'Belum bisa dibaca. Tutup lalu buka lagi aplikasinya.'**
  String get workerListUnreadable;

  /// No description provided for @workerTodoEmpty.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada. Semua sudah beres.'**
  String get workerTodoEmpty;

  /// No description provided for @workerTodoSend.
  ///
  /// In id, this message translates to:
  /// **'Kirim {amount} ke {owner}'**
  String workerTodoSend(String amount, String owner);

  /// No description provided for @workerOwnerOfPlot.
  ///
  /// In id, this message translates to:
  /// **'pemilik {plot}'**
  String workerOwnerOfPlot(String plot);

  /// No description provided for @workerSaleOn.
  ///
  /// In id, this message translates to:
  /// **'{plot}, dijual {date}'**
  String workerSaleOn(String plot, String date);

  /// No description provided for @workerLateDays.
  ///
  /// In id, this message translates to:
  /// **'{plot}, terlambat {days} hari'**
  String workerLateDays(String plot, int days);

  /// No description provided for @workerDueToday.
  ///
  /// In id, this message translates to:
  /// **'{plot}, hari ini'**
  String workerDueToday(String plot);

  /// No description provided for @workerDueTomorrow.
  ///
  /// In id, this message translates to:
  /// **'{plot}, besok'**
  String workerDueTomorrow(String plot);

  /// No description provided for @workerDueOn.
  ///
  /// In id, this message translates to:
  /// **'{plot}, {date}'**
  String workerDueOn(String plot, String date);

  /// No description provided for @workerTodoWeekly.
  ///
  /// In id, this message translates to:
  /// **'Kabari hasil minggu lalu'**
  String get workerTodoWeekly;

  /// No description provided for @workerTodoAgreement.
  ///
  /// In id, this message translates to:
  /// **'Lihat aturan {plot}'**
  String workerTodoAgreement(String plot);

  /// No description provided for @workerTodoAgreementHint.
  ///
  /// In id, this message translates to:
  /// **'Pemilik menunggu jawaban Anda'**
  String get workerTodoAgreementHint;

  /// No description provided for @workerNavMoney.
  ///
  /// In id, this message translates to:
  /// **'Uang'**
  String get workerNavMoney;

  /// No description provided for @workerNavPlots.
  ///
  /// In id, this message translates to:
  /// **'Kebun'**
  String get workerNavPlots;

  /// No description provided for @workerMoneyShareTitle.
  ///
  /// In id, this message translates to:
  /// **'Bagian Anda dari semua penjualan'**
  String get workerMoneyShareTitle;

  /// No description provided for @workerMoneyOwedTitle.
  ///
  /// In id, this message translates to:
  /// **'Belum dikirim ke pemilik'**
  String get workerMoneyOwedTitle;

  /// No description provided for @workerMoneyOwedEmpty.
  ///
  /// In id, this message translates to:
  /// **'Semua uang pemilik sudah dikirim.'**
  String get workerMoneyOwedEmpty;

  /// No description provided for @workerMoneyMoreTitle.
  ///
  /// In id, this message translates to:
  /// **'Lainnya'**
  String get workerMoneyMoreTitle;

  /// No description provided for @workerPlotsMoreTitle.
  ///
  /// In id, this message translates to:
  /// **'Pekerjaan dan catatan'**
  String get workerPlotsMoreTitle;

  /// No description provided for @navHome.
  ///
  /// In id, this message translates to:
  /// **'Beranda'**
  String get navHome;

  /// No description provided for @navMembers.
  ///
  /// In id, this message translates to:
  /// **'Orang'**
  String get navMembers;

  /// No description provided for @navReports.
  ///
  /// In id, this message translates to:
  /// **'Laporan'**
  String get navReports;

  /// No description provided for @navSettings.
  ///
  /// In id, this message translates to:
  /// **'Atur'**
  String get navSettings;

  /// No description provided for @businessSettingsTitle.
  ///
  /// In id, this message translates to:
  /// **'Pengaturan bisnis'**
  String get businessSettingsTitle;

  /// No description provided for @businessSettingsRenameButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan nama'**
  String get businessSettingsRenameButton;

  /// No description provided for @businessSettingsLocationsTitle.
  ///
  /// In id, this message translates to:
  /// **'Tempat timbang'**
  String get businessSettingsLocationsTitle;

  /// No description provided for @businessSettingsQualitiesTitle.
  ///
  /// In id, this message translates to:
  /// **'Kualitas'**
  String get businessSettingsQualitiesTitle;

  /// No description provided for @businessSettingsAddLocationHint.
  ///
  /// In id, this message translates to:
  /// **'Tambah tempat baru'**
  String get businessSettingsAddLocationHint;

  /// No description provided for @businessSettingsAddQualityHint.
  ///
  /// In id, this message translates to:
  /// **'Tambah kualitas baru'**
  String get businessSettingsAddQualityHint;

  /// No description provided for @businessSettingsAddButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah'**
  String get businessSettingsAddButton;

  /// No description provided for @businessSettingsDeleteButton.
  ///
  /// In id, this message translates to:
  /// **'Hapus'**
  String get businessSettingsDeleteButton;

  /// No description provided for @businessSettingsDeactivateButton.
  ///
  /// In id, this message translates to:
  /// **'Nonaktifkan'**
  String get businessSettingsDeactivateButton;

  /// No description provided for @businessSettingsInactiveBadge.
  ///
  /// In id, this message translates to:
  /// **'Nonaktif'**
  String get businessSettingsInactiveBadge;

  /// No description provided for @businessSettingsHistoryTitle.
  ///
  /// In id, this message translates to:
  /// **'Riwayat perubahan'**
  String get businessSettingsHistoryTitle;

  /// No description provided for @businessSettingsHistoryEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada perubahan tercatat.'**
  String get businessSettingsHistoryEmpty;

  /// No description provided for @membersTitle.
  ///
  /// In id, this message translates to:
  /// **'Anggota'**
  String get membersTitle;

  /// No description provided for @membersSearchHint.
  ///
  /// In id, this message translates to:
  /// **'Cari nama, julukan, atau nomor'**
  String get membersSearchHint;

  /// No description provided for @membersAddButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah anggota'**
  String get membersAddButton;

  /// No description provided for @membersEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada anggota. Tambah anggota pertama untuk mulai menimbang.'**
  String get membersEmpty;

  /// No description provided for @membersSearchEmpty.
  ///
  /// In id, this message translates to:
  /// **'Anggota tidak ditemukan.'**
  String get membersSearchEmpty;

  /// No description provided for @membersNoWhatsapp.
  ///
  /// In id, this message translates to:
  /// **'Tanpa nomor WA'**
  String get membersNoWhatsapp;

  /// No description provided for @memberStatusActive.
  ///
  /// In id, this message translates to:
  /// **'Aktif'**
  String get memberStatusActive;

  /// No description provided for @memberStatusInvited.
  ///
  /// In id, this message translates to:
  /// **'Diundang'**
  String get memberStatusInvited;

  /// No description provided for @memberStatusNotInvited.
  ///
  /// In id, this message translates to:
  /// **'Belum diundang'**
  String get memberStatusNotInvited;

  /// No description provided for @memberStatusInactive.
  ///
  /// In id, this message translates to:
  /// **'Nonaktif'**
  String get memberStatusInactive;

  /// No description provided for @addMemberTitle.
  ///
  /// In id, this message translates to:
  /// **'Tambah anggota'**
  String get addMemberTitle;

  /// No description provided for @addMemberPickContactButton.
  ///
  /// In id, this message translates to:
  /// **'Pilih satu kontak HP'**
  String get addMemberPickContactButton;

  /// No description provided for @addMemberPickContactHint.
  ///
  /// In id, this message translates to:
  /// **'Hanya membaca satu kontak yang Anda pilih, bukan semua kontak.'**
  String get addMemberPickContactHint;

  /// No description provided for @addMemberNameLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama anggota'**
  String get addMemberNameLabel;

  /// No description provided for @addMemberNameHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: Pak Slamet'**
  String get addMemberNameHint;

  /// No description provided for @addMemberNameRequired.
  ///
  /// In id, this message translates to:
  /// **'Nama anggota wajib diisi'**
  String get addMemberNameRequired;

  /// No description provided for @addMemberNicknameLabel.
  ///
  /// In id, this message translates to:
  /// **'Julukan (opsional)'**
  String get addMemberNicknameLabel;

  /// No description provided for @addMemberNicknameHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: Budi Pasar atau RT 02'**
  String get addMemberNicknameHint;

  /// No description provided for @addMemberDuplicateWarning.
  ///
  /// In id, this message translates to:
  /// **'Nama ini sudah ada. Isi julukan agar mudah dibedakan saat menimbang.'**
  String get addMemberDuplicateWarning;

  /// No description provided for @addMemberWhatsappLabel.
  ///
  /// In id, this message translates to:
  /// **'Nomor WhatsApp (opsional)'**
  String get addMemberWhatsappLabel;

  /// No description provided for @addMemberWhatsappHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: 081234567890'**
  String get addMemberWhatsappHint;

  /// No description provided for @addMemberSaveButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan anggota'**
  String get addMemberSaveButton;

  /// No description provided for @memberDetailTitle.
  ///
  /// In id, this message translates to:
  /// **'Rincian anggota'**
  String get memberDetailTitle;

  /// No description provided for @memberDetailStatusLabel.
  ///
  /// In id, this message translates to:
  /// **'Status'**
  String get memberDetailStatusLabel;

  /// No description provided for @memberDetailEditTitle.
  ///
  /// In id, this message translates to:
  /// **'Ubah data anggota'**
  String get memberDetailEditTitle;

  /// No description provided for @memberDetailPhoneChangeHint.
  ///
  /// In id, this message translates to:
  /// **'Jika nomor WA diubah, undangan lama yang belum dipakai otomatis dimatikan.'**
  String get memberDetailPhoneChangeHint;

  /// No description provided for @memberDetailSaveButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan perubahan'**
  String get memberDetailSaveButton;

  /// No description provided for @memberDetailSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Perubahan anggota disimpan.'**
  String get memberDetailSavedMessage;

  /// No description provided for @memberDetailNotFound.
  ///
  /// In id, this message translates to:
  /// **'Data anggota tidak ditemukan.'**
  String get memberDetailNotFound;

  /// No description provided for @memberDetailInviteButton.
  ///
  /// In id, this message translates to:
  /// **'Undang lewat WhatsApp'**
  String get memberDetailInviteButton;

  /// No description provided for @memberDetailResendInviteButton.
  ///
  /// In id, this message translates to:
  /// **'Kirim ulang undangan WA'**
  String get memberDetailResendInviteButton;

  /// No description provided for @memberDetailInviteMessage.
  ///
  /// In id, this message translates to:
  /// **'Halo {name}, buka tautan ini untuk konfirmasi anggota BukuTimbang (berlaku 7 hari): {url}'**
  String memberDetailInviteMessage(String name, String url);

  /// No description provided for @memberDetailInviteCreated.
  ///
  /// In id, this message translates to:
  /// **'Undangan dibuat. Jika sedang tanpa sinyal, tautan baru bisa dibuka setelah data terkirim.'**
  String get memberDetailInviteCreated;

  /// No description provided for @memberDetailLinkedAccountLabel.
  ///
  /// In id, this message translates to:
  /// **'Akun terhubung: {account}'**
  String memberDetailLinkedAccountLabel(String account);

  /// No description provided for @memberDetailUnlinkButton.
  ///
  /// In id, this message translates to:
  /// **'Lepaskan akun'**
  String get memberDetailUnlinkButton;

  /// No description provided for @memberDetailUnlinkTitle.
  ///
  /// In id, this message translates to:
  /// **'Lepaskan akun anggota?'**
  String get memberDetailUnlinkTitle;

  /// No description provided for @memberDetailUnlinkBody.
  ///
  /// In id, this message translates to:
  /// **'Akun lama tidak lagi bisa melihat data anggota ini. Nota dan utang tetap aman, dan Anda bisa mengundang ulang.'**
  String get memberDetailUnlinkBody;

  /// No description provided for @memberDetailUnlinkConfirm.
  ///
  /// In id, this message translates to:
  /// **'Lepaskan'**
  String get memberDetailUnlinkConfirm;

  /// No description provided for @memberDetailUnlinkedMessage.
  ///
  /// In id, this message translates to:
  /// **'Akun berhasil dilepaskan. Anda bisa mengirim undangan baru.'**
  String get memberDetailUnlinkedMessage;

  /// No description provided for @memberDetailDeactivateButton.
  ///
  /// In id, this message translates to:
  /// **'Nonaktifkan anggota'**
  String get memberDetailDeactivateButton;

  /// No description provided for @memberDetailDeactivateTitle.
  ///
  /// In id, this message translates to:
  /// **'Nonaktifkan anggota?'**
  String get memberDetailDeactivateTitle;

  /// No description provided for @memberDetailDeactivateBody.
  ///
  /// In id, this message translates to:
  /// **'Anggota tidak akan muncul di pilihan menimbang, tetapi riwayat nota tetap tersimpan.'**
  String get memberDetailDeactivateBody;

  /// No description provided for @memberDetailDeactivateBalanceWarning.
  ///
  /// In id, this message translates to:
  /// **'Anggota ini masih memiliki saldo belum beres. Ia akan hilang dari pilihan menimbang, tetapi tetap tampil di Belum dibayar dan daftar utang:'**
  String get memberDetailDeactivateBalanceWarning;

  /// No description provided for @memberDetailBalanceDebt.
  ///
  /// In id, this message translates to:
  /// **'Sisa utang: {amount}'**
  String memberDetailBalanceDebt(String amount);

  /// No description provided for @memberDetailBalanceDeposit.
  ///
  /// In id, this message translates to:
  /// **'Titipan: {amount}'**
  String memberDetailBalanceDeposit(String amount);

  /// No description provided for @memberDetailBalanceUnpaid.
  ///
  /// In id, this message translates to:
  /// **'Belum dibayar ({count} nota): {amount}'**
  String memberDetailBalanceUnpaid(int count, String amount);

  /// No description provided for @memberDetailDeactivateConfirm.
  ///
  /// In id, this message translates to:
  /// **'Tetap nonaktifkan'**
  String get memberDetailDeactivateConfirm;

  /// No description provided for @memberDetailDeactivatedMessage.
  ///
  /// In id, this message translates to:
  /// **'Anggota dinonaktifkan.'**
  String get memberDetailDeactivatedMessage;

  /// No description provided for @businessSettingsPricesTile.
  ///
  /// In id, this message translates to:
  /// **'Rencana harga'**
  String get businessSettingsPricesTile;

  /// No description provided for @businessSettingsPricesSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Atur harga per kg untuk hari ini atau minimal 7 hari.'**
  String get businessSettingsPricesSubtitle;

  /// No description provided for @pricesTitle.
  ///
  /// In id, this message translates to:
  /// **'Harga'**
  String get pricesTitle;

  /// No description provided for @pricesTodayCardTitle.
  ///
  /// In id, this message translates to:
  /// **'Harga berlaku hari ini'**
  String get pricesTodayCardTitle;

  /// No description provided for @pricesAllLocations.
  ///
  /// In id, this message translates to:
  /// **'Semua tempat'**
  String get pricesAllLocations;

  /// No description provided for @pricesNotSetYet.
  ///
  /// In id, this message translates to:
  /// **'Belum diatur'**
  String get pricesNotSetYet;

  /// No description provided for @pricesCalendarEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada rencana harga pada bulan ini.'**
  String get pricesCalendarEmpty;

  /// No description provided for @pricesAddButton.
  ///
  /// In id, this message translates to:
  /// **'Atur harga'**
  String get pricesAddButton;

  /// No description provided for @pricesPerKgUnit.
  ///
  /// In id, this message translates to:
  /// **'/kg'**
  String get pricesPerKgUnit;

  /// No description provided for @pricesRangeLabel.
  ///
  /// In id, this message translates to:
  /// **'{start} s/d {end}'**
  String pricesRangeLabel(String start, String end);

  /// No description provided for @priceFormTitle.
  ///
  /// In id, this message translates to:
  /// **'Isi harga'**
  String get priceFormTitle;

  /// No description provided for @priceFormPeriodLabel.
  ///
  /// In id, this message translates to:
  /// **'Masa berlaku'**
  String get priceFormPeriodLabel;

  /// No description provided for @priceFormTodayOption.
  ///
  /// In id, this message translates to:
  /// **'Hari ini'**
  String get priceFormTodayOption;

  /// No description provided for @priceFormRangeOption.
  ///
  /// In id, this message translates to:
  /// **'Minimal 7 hari'**
  String get priceFormRangeOption;

  /// No description provided for @priceFormStartDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Mulai'**
  String get priceFormStartDateLabel;

  /// No description provided for @priceFormEndDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Sampai'**
  String get priceFormEndDateLabel;

  /// No description provided for @priceFormLocationLabel.
  ///
  /// In id, this message translates to:
  /// **'Tempat timbang'**
  String get priceFormLocationLabel;

  /// No description provided for @priceFormQualitiesLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga per kg'**
  String get priceFormQualitiesLabel;

  /// No description provided for @priceFormLastPriceHint.
  ///
  /// In id, this message translates to:
  /// **'Harga terakhir: {price}/kg'**
  String priceFormLastPriceHint(String price);

  /// No description provided for @priceFormPriceHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: 14000'**
  String get priceFormPriceHint;

  /// No description provided for @priceFormSaveButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan harga'**
  String get priceFormSaveButton;

  /// No description provided for @priceRangeShortError.
  ///
  /// In id, this message translates to:
  /// **'Rentang 2 sampai 6 hari tidak diperbolehkan. Pilih 1 hari (Hari ini) atau minimal 7 hari.'**
  String get priceRangeShortError;

  /// No description provided for @priceRangeOrderError.
  ///
  /// In id, this message translates to:
  /// **'Tanggal selesai harus sama atau setelah tanggal mulai.'**
  String get priceRangeOrderError;

  /// No description provided for @priceRangeInvalidDateError.
  ///
  /// In id, this message translates to:
  /// **'Pilih tanggalnya dulu.'**
  String get priceRangeInvalidDateError;

  /// No description provided for @priceValueRequiredError.
  ///
  /// In id, this message translates to:
  /// **'Isi minimal satu harga per kg lebih dari Rp0.'**
  String get priceValueRequiredError;

  /// No description provided for @priceValueInvalidError.
  ///
  /// In id, this message translates to:
  /// **'Harga harus berupa angka rupiah bulat lebih dari 0.'**
  String get priceValueInvalidError;

  /// No description provided for @priceOverlapWarningTitle.
  ///
  /// In id, this message translates to:
  /// **'Rentang tanggal bertabrakan'**
  String get priceOverlapWarningTitle;

  /// No description provided for @priceOverlapWarningBody.
  ///
  /// In id, this message translates to:
  /// **'Sudah ada {count} rencana harga di tanggal yang sama. Harga yang disimpan terakhir akan dipakai untuk tanggal tersebut.'**
  String priceOverlapWarningBody(int count);

  /// No description provided for @priceOutlierDialogTitle.
  ///
  /// In id, this message translates to:
  /// **'Periksa harga lagi'**
  String get priceOutlierDialogTitle;

  /// No description provided for @priceOutlierDialogBody.
  ///
  /// In id, this message translates to:
  /// **'Harga baru berbeda lebih dari 20% dari harga terakhir. Pastikan tidak kelebihan atau kekurangan angka nol.'**
  String get priceOutlierDialogBody;

  /// No description provided for @priceOutlierOldLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga lama'**
  String get priceOutlierOldLabel;

  /// No description provided for @priceOutlierNewLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga baru'**
  String get priceOutlierNewLabel;

  /// No description provided for @priceOutlierConfirmButton.
  ///
  /// In id, this message translates to:
  /// **'Tetap simpan'**
  String get priceOutlierConfirmButton;

  /// No description provided for @priceSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Rencana harga disimpan.'**
  String get priceSavedMessage;

  /// No description provided for @businessSettingsDeductionsTile.
  ///
  /// In id, this message translates to:
  /// **'Aturan potongan'**
  String get businessSettingsDeductionsTile;

  /// No description provided for @businessSettingsDeductionsSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Atur potongan air, karung, pembulatan, dan izin ubah saat timbang.'**
  String get businessSettingsDeductionsSubtitle;

  /// No description provided for @deductionsTitle.
  ///
  /// In id, this message translates to:
  /// **'Potongan'**
  String get deductionsTitle;

  /// No description provided for @deductionsEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada aturan potongan. Nota akan menampilkan Tanpa potongan.'**
  String get deductionsEmpty;

  /// No description provided for @deductionsAddButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah potongan'**
  String get deductionsAddButton;

  /// No description provided for @deductionsSettingsTitle.
  ///
  /// In id, this message translates to:
  /// **'Pembulatan dan izin ubah'**
  String get deductionsSettingsTitle;

  /// No description provided for @deductionsRoundingLabel.
  ///
  /// In id, this message translates to:
  /// **'Pembulatan potongan'**
  String get deductionsRoundingLabel;

  /// No description provided for @deductionsRoundingNone.
  ///
  /// In id, this message translates to:
  /// **'Tanpa pembulatan'**
  String get deductionsRoundingNone;

  /// No description provided for @deductionsRounding100g.
  ///
  /// In id, this message translates to:
  /// **'Ke 0,1 kg'**
  String get deductionsRounding100g;

  /// No description provided for @deductionsRounding1000g.
  ///
  /// In id, this message translates to:
  /// **'Ke 1 kg'**
  String get deductionsRounding1000g;

  /// No description provided for @deductionsAllowOverrideLabel.
  ///
  /// In id, this message translates to:
  /// **'Boleh ubah potongan saat menimbang'**
  String get deductionsAllowOverrideLabel;

  /// No description provided for @deductionsAllowOverrideSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Jika mati, kolom potongan di layar Timbang hanya bisa dibaca.'**
  String get deductionsAllowOverrideSubtitle;

  /// No description provided for @deductionsMaxLimitLabel.
  ///
  /// In id, this message translates to:
  /// **'Batas maksimal potongan (%)'**
  String get deductionsMaxLimitLabel;

  /// No description provided for @deductionsMaxLimitHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: 15 (opsional)'**
  String get deductionsMaxLimitHint;

  /// No description provided for @deductionsSaveSettingsButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan pengaturan potongan'**
  String get deductionsSaveSettingsButton;

  /// No description provided for @deductionsSettingsSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Pengaturan potongan disimpan.'**
  String get deductionsSettingsSavedMessage;

  /// No description provided for @deductionFormTitle.
  ///
  /// In id, this message translates to:
  /// **'Isi potongan'**
  String get deductionFormTitle;

  /// No description provided for @deductionFormNameLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama potongan'**
  String get deductionFormNameLabel;

  /// No description provided for @deductionFormNameHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: Air atau Karung'**
  String get deductionFormNameHint;

  /// No description provided for @deductionFormMethodLabel.
  ///
  /// In id, this message translates to:
  /// **'Cara hitung'**
  String get deductionFormMethodLabel;

  /// No description provided for @deductionMethodPercent.
  ///
  /// In id, this message translates to:
  /// **'Persen (%)'**
  String get deductionMethodPercent;

  /// No description provided for @deductionMethodPerWeighing.
  ///
  /// In id, this message translates to:
  /// **'Kg per timbangan'**
  String get deductionMethodPerWeighing;

  /// No description provided for @deductionMethodPerSack.
  ///
  /// In id, this message translates to:
  /// **'Kg per karung'**
  String get deductionMethodPerSack;

  /// No description provided for @deductionFormValuePercentLabel.
  ///
  /// In id, this message translates to:
  /// **'Besarnya (%)'**
  String get deductionFormValuePercentLabel;

  /// No description provided for @deductionFormValueKgLabel.
  ///
  /// In id, this message translates to:
  /// **'Besarnya (kg)'**
  String get deductionFormValueKgLabel;

  /// No description provided for @deductionFormScopeLabel.
  ///
  /// In id, this message translates to:
  /// **'Berlaku untuk'**
  String get deductionFormScopeLabel;

  /// No description provided for @deductionScopeBusiness.
  ///
  /// In id, this message translates to:
  /// **'Semua bisnis'**
  String get deductionScopeBusiness;

  /// No description provided for @deductionScopeLocation.
  ///
  /// In id, this message translates to:
  /// **'Tempat'**
  String get deductionScopeLocation;

  /// No description provided for @deductionScopeQuality.
  ///
  /// In id, this message translates to:
  /// **'Kualitas'**
  String get deductionScopeQuality;

  /// No description provided for @deductionScopeMember.
  ///
  /// In id, this message translates to:
  /// **'Anggota'**
  String get deductionScopeMember;

  /// No description provided for @deductionFormValidFromLabel.
  ///
  /// In id, this message translates to:
  /// **'Mulai berlaku'**
  String get deductionFormValidFromLabel;

  /// No description provided for @deductionFormExampleTitle.
  ///
  /// In id, this message translates to:
  /// **'Contoh untuk 100 kg (2 karung)'**
  String get deductionFormExampleTitle;

  /// No description provided for @deductionFormExampleLine.
  ///
  /// In id, this message translates to:
  /// **'Potongan {deduction}, bersih {netto}'**
  String deductionFormExampleLine(String deduction, String netto);

  /// No description provided for @deductionFormSaveButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan potongan'**
  String get deductionFormSaveButton;

  /// No description provided for @deductionFormSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Aturan potongan disimpan.'**
  String get deductionFormSavedMessage;

  /// No description provided for @deductionFormInvalidError.
  ///
  /// In id, this message translates to:
  /// **'Periksa nama, angka potongan, dan tanggal mulai.'**
  String get deductionFormInvalidError;

  /// No description provided for @weighingTitle.
  ///
  /// In id, this message translates to:
  /// **'Catat timbang'**
  String get weighingTitle;

  /// No description provided for @weighingPickMemberTitle.
  ///
  /// In id, this message translates to:
  /// **'Siapa yang setor?'**
  String get weighingPickMemberTitle;

  /// No description provided for @weighingSessionsTitle.
  ///
  /// In id, this message translates to:
  /// **'Daftar sesi timbang'**
  String get weighingSessionsTitle;

  /// No description provided for @weighingSessionsEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada sesi timbang.'**
  String get weighingSessionsEmpty;

  /// No description provided for @weighingSessionOpenBadge.
  ///
  /// In id, this message translates to:
  /// **'Buka'**
  String get weighingSessionOpenBadge;

  /// No description provided for @weighingSessionClosedBadge.
  ///
  /// In id, this message translates to:
  /// **'Tutup'**
  String get weighingSessionClosedBadge;

  /// No description provided for @weighingSessionSummary.
  ///
  /// In id, this message translates to:
  /// **'{receipts} nota • {kg} • {total}'**
  String weighingSessionSummary(int receipts, String kg, String total);

  /// No description provided for @weighingQualityLabel.
  ///
  /// In id, this message translates to:
  /// **'Kualitas'**
  String get weighingQualityLabel;

  /// No description provided for @weighingBrutoLabel.
  ///
  /// In id, this message translates to:
  /// **'Berat kotor (kg)'**
  String get weighingBrutoLabel;

  /// No description provided for @weighingParsedPreview.
  ///
  /// In id, this message translates to:
  /// **'Terbaca: {kg}'**
  String weighingParsedPreview(String kg);

  /// No description provided for @weighingTaraLabel.
  ///
  /// In id, this message translates to:
  /// **'Tara / wadah (kg)'**
  String get weighingTaraLabel;

  /// No description provided for @weighingSackCountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah karung'**
  String get weighingSackCountLabel;

  /// No description provided for @weighingDelivererLabel.
  ///
  /// In id, this message translates to:
  /// **'Diantar oleh (opsional)'**
  String get weighingDelivererLabel;

  /// No description provided for @weighingSpecialPriceLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga khusus (Rp/kg)'**
  String get weighingSpecialPriceLabel;

  /// No description provided for @weighingSpecialPriceReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan harga khusus'**
  String get weighingSpecialPriceReasonLabel;

  /// No description provided for @weighingSpecialPriceBadge.
  ///
  /// In id, this message translates to:
  /// **'Harga khusus'**
  String get weighingSpecialPriceBadge;

  /// No description provided for @weighingAdjustmentLabel.
  ///
  /// In id, this message translates to:
  /// **'Penyesuaian rupiah (+/-)'**
  String get weighingAdjustmentLabel;

  /// No description provided for @weighingAdjustmentNoteLabel.
  ///
  /// In id, this message translates to:
  /// **'Keterangan penyesuaian'**
  String get weighingAdjustmentNoteLabel;

  /// No description provided for @weighingAdjustmentNoteRequired.
  ///
  /// In id, this message translates to:
  /// **'Keterangan penyesuaian wajib diisi.'**
  String get weighingAdjustmentNoteRequired;

  /// No description provided for @weighingDeductionReadOnlyHint.
  ///
  /// In id, this message translates to:
  /// **'Potongan otomatis (ubah potongan saat menimbang dimatikan).'**
  String get weighingDeductionReadOnlyHint;

  /// No description provided for @weighingNoDeductionLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanpa potongan'**
  String get weighingNoDeductionLabel;

  /// No description provided for @weighingAddItemButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah timbangan'**
  String get weighingAddItemButton;

  /// No description provided for @weighingFinishButton.
  ///
  /// In id, this message translates to:
  /// **'Selesai & cek nota'**
  String get weighingFinishButton;

  /// No description provided for @weighingTotalBarLabel.
  ///
  /// In id, this message translates to:
  /// **'Total: {kg} • {total}'**
  String weighingTotalBarLabel(String kg, String total);

  /// No description provided for @weighingTaraExceedsBrutoError.
  ///
  /// In id, this message translates to:
  /// **'Tara tidak boleh sama atau melebihi berat kotor.'**
  String get weighingTaraExceedsBrutoError;

  /// No description provided for @weighingInvalidWeightError.
  ///
  /// In id, this message translates to:
  /// **'Masukkan berat kotor lebih dari 0 kg.'**
  String get weighingInvalidWeightError;

  /// No description provided for @weighingUnusualWeightTitle.
  ///
  /// In id, this message translates to:
  /// **'Berat terlihat sangat besar'**
  String get weighingUnusualWeightTitle;

  /// No description provided for @weighingUnusualWeightBody.
  ///
  /// In id, this message translates to:
  /// **'Berat {kg} lebih dari 3 kali kebiasaan anggota ini. Yakin angkanya sudah benar?'**
  String weighingUnusualWeightBody(String kg);

  /// No description provided for @weighingUnusualWeightConfirm.
  ///
  /// In id, this message translates to:
  /// **'Ya, sudah benar'**
  String get weighingUnusualWeightConfirm;

  /// No description provided for @weighingDuplicateRapidTitle.
  ///
  /// In id, this message translates to:
  /// **'Ini karung yang berbeda?'**
  String get weighingDuplicateRapidTitle;

  /// No description provided for @weighingDuplicateRapidBody.
  ///
  /// In id, this message translates to:
  /// **'Berat {kg} baru saja dimasukkan kurang dari 1 menit lalu.'**
  String weighingDuplicateRapidBody(String kg);

  /// No description provided for @weighingBackdatedBadge.
  ///
  /// In id, this message translates to:
  /// **'Dicatat belakangan'**
  String get weighingBackdatedBadge;

  /// No description provided for @weighingDuplicateDeviceBadge.
  ///
  /// In id, this message translates to:
  /// **'Mungkin tercatat dua kali'**
  String get weighingDuplicateDeviceBadge;

  /// No description provided for @weighingAttachPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah foto timbangan'**
  String get weighingAttachPhotoButton;

  /// No description provided for @weighingPhotoAttached.
  ///
  /// In id, this message translates to:
  /// **'Foto tersimpan di HP'**
  String get weighingPhotoAttached;

  /// No description provided for @actionFailedMessage.
  ///
  /// In id, this message translates to:
  /// **'Tindakan belum berhasil. Periksa isian, lalu coba lagi.'**
  String get actionFailedMessage;

  /// No description provided for @weighingStartButton.
  ///
  /// In id, this message translates to:
  /// **'Mulai timbang'**
  String get weighingStartButton;

  /// No description provided for @weighingPickLocationTitle.
  ///
  /// In id, this message translates to:
  /// **'Timbang di mana?'**
  String get weighingPickLocationTitle;

  /// No description provided for @weighingNoLocation.
  ///
  /// In id, this message translates to:
  /// **'Belum ada tempat timbang. Tambahkan dulu di pengaturan usaha.'**
  String get weighingNoLocation;

  /// No description provided for @weighingPreviousSessionTitle.
  ///
  /// In id, this message translates to:
  /// **'Sesi {date} belum ditutup'**
  String weighingPreviousSessionTitle(String date);

  /// No description provided for @weighingPreviousSessionBody.
  ///
  /// In id, this message translates to:
  /// **'Lanjutkan sesi itu, atau buka sesi baru untuk hari ini?'**
  String get weighingPreviousSessionBody;

  /// No description provided for @weighingNewSessionButton.
  ///
  /// In id, this message translates to:
  /// **'Sesi baru'**
  String get weighingNewSessionButton;

  /// No description provided for @weighingDraftsSectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Belum selesai'**
  String get weighingDraftsSectionTitle;

  /// No description provided for @weighingDraftCount.
  ///
  /// In id, this message translates to:
  /// **'{count} draf belum selesai'**
  String weighingDraftCount(int count);

  /// No description provided for @weighingDiscardDraftBody.
  ///
  /// In id, this message translates to:
  /// **'Timbangan di draf ini akan dihapus.'**
  String get weighingDiscardDraftBody;

  /// No description provided for @weighingCloseSessionButton.
  ///
  /// In id, this message translates to:
  /// **'Tutup sesi'**
  String get weighingCloseSessionButton;

  /// No description provided for @weighingCloseSessionHasDrafts.
  ///
  /// In id, this message translates to:
  /// **'Selesaikan atau buang draf dulu sebelum menutup sesi.'**
  String get weighingCloseSessionHasDrafts;

  /// No description provided for @weighingSackCountInvalidError.
  ///
  /// In id, this message translates to:
  /// **'Jumlah karung harus angka bulat.'**
  String get weighingSackCountInvalidError;

  /// No description provided for @weighingAdjustmentInvalidError.
  ///
  /// In id, this message translates to:
  /// **'Penyesuaian harus angka rupiah, misalnya 5000 atau -5000.'**
  String get weighingAdjustmentInvalidError;

  /// No description provided for @correctionNewPriceForQualityLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga baru {quality} (Rp/kg)'**
  String correctionNewPriceForQualityLabel(String quality);

  /// No description provided for @weighingPendingTitle.
  ///
  /// In id, this message translates to:
  /// **'{weight} belum ditambahkan'**
  String weighingPendingTitle(String weight);

  /// No description provided for @weighingPendingBody.
  ///
  /// In id, this message translates to:
  /// **'Berat ini sudah diketik, tetapi belum masuk nota. Tambahkan dulu? Kalau salah ketik, pilih Batal lalu hapus angkanya.'**
  String get weighingPendingBody;

  /// No description provided for @weighingPendingConfirm.
  ///
  /// In id, this message translates to:
  /// **'Tambahkan dan lanjut'**
  String get weighingPendingConfirm;

  /// No description provided for @weighingPendingTaraError.
  ///
  /// In id, this message translates to:
  /// **'Tara atau jumlah karung belum masuk nota. Isi beratnya lalu tekan Tambah timbangan, atau kosongkan kolomnya.'**
  String get weighingPendingTaraError;

  /// No description provided for @weighingTaraCheckHint.
  ///
  /// In id, this message translates to:
  /// **'Periksa tara'**
  String get weighingTaraCheckHint;

  /// No description provided for @weighingPhotoRequiredError.
  ///
  /// In id, this message translates to:
  /// **'Berat melewati batas wajib foto. Ambil foto dulu sebelum selesai.'**
  String get weighingPhotoRequiredError;

  /// No description provided for @weighingResumeDraftTitle.
  ///
  /// In id, this message translates to:
  /// **'Lanjutkan draf timbangan?'**
  String get weighingResumeDraftTitle;

  /// No description provided for @weighingResumeDraftBody.
  ///
  /// In id, this message translates to:
  /// **'Ada draf timbangan yang belum selesai ({kg}). Lanjutkan atau mulai baru?'**
  String weighingResumeDraftBody(String kg);

  /// No description provided for @weighingResumeDraftButton.
  ///
  /// In id, this message translates to:
  /// **'Lanjutkan'**
  String get weighingResumeDraftButton;

  /// No description provided for @weighingDiscardDraftButton.
  ///
  /// In id, this message translates to:
  /// **'Buang draf'**
  String get weighingDiscardDraftButton;

  /// No description provided for @receiptReviewTitle.
  ///
  /// In id, this message translates to:
  /// **'Periksa nota'**
  String get receiptReviewTitle;

  /// No description provided for @receiptLockedTitle.
  ///
  /// In id, this message translates to:
  /// **'Nota terkunci'**
  String get receiptLockedTitle;

  /// No description provided for @receiptNotFound.
  ///
  /// In id, this message translates to:
  /// **'Nota tidak ditemukan.'**
  String get receiptNotFound;

  /// No description provided for @receiptNumberLabel.
  ///
  /// In id, this message translates to:
  /// **'Nomor nota'**
  String get receiptNumberLabel;

  /// No description provided for @receiptDraftBadge.
  ///
  /// In id, this message translates to:
  /// **'Draf'**
  String get receiptDraftBadge;

  /// No description provided for @receiptLockedBadge.
  ///
  /// In id, this message translates to:
  /// **'Terkunci'**
  String get receiptLockedBadge;

  /// No description provided for @receiptPricePendingBadge.
  ///
  /// In id, this message translates to:
  /// **'Menunggu harga'**
  String get receiptPricePendingBadge;

  /// No description provided for @receiptCancelledBadge.
  ///
  /// In id, this message translates to:
  /// **'Dibatalkan'**
  String get receiptCancelledBadge;

  /// No description provided for @receiptReplacedBanner.
  ///
  /// In id, this message translates to:
  /// **'Nota ini sudah diganti oleh nota {number}.'**
  String receiptReplacedBanner(String number);

  /// No description provided for @receiptMemberLabel.
  ///
  /// In id, this message translates to:
  /// **'Anggota'**
  String get receiptMemberLabel;

  /// No description provided for @receiptDelivererLabel.
  ///
  /// In id, this message translates to:
  /// **'Diantar oleh'**
  String get receiptDelivererLabel;

  /// No description provided for @receiptDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal'**
  String get receiptDateLabel;

  /// No description provided for @receiptLocationLabel.
  ///
  /// In id, this message translates to:
  /// **'Tempat'**
  String get receiptLocationLabel;

  /// No description provided for @receiptWeighingsTitle.
  ///
  /// In id, this message translates to:
  /// **'Rincian timbangan'**
  String get receiptWeighingsTitle;

  /// No description provided for @receiptBrutoLabel.
  ///
  /// In id, this message translates to:
  /// **'Berat kotor'**
  String get receiptBrutoLabel;

  /// No description provided for @receiptTaraLabel.
  ///
  /// In id, this message translates to:
  /// **'Tara'**
  String get receiptTaraLabel;

  /// No description provided for @receiptDeductionLine.
  ///
  /// In id, this message translates to:
  /// **'Potongan {name}'**
  String receiptDeductionLine(String name);

  /// No description provided for @receiptNettoLabel.
  ///
  /// In id, this message translates to:
  /// **'Netto'**
  String get receiptNettoLabel;

  /// No description provided for @receiptPricePerKgLabel.
  ///
  /// In id, this message translates to:
  /// **'{price}/kg'**
  String receiptPricePerKgLabel(String price);

  /// No description provided for @receiptPricePendingText.
  ///
  /// In id, this message translates to:
  /// **'Menunggu harga'**
  String get receiptPricePendingText;

  /// No description provided for @receiptAdjustmentLabel.
  ///
  /// In id, this message translates to:
  /// **'Penyesuaian'**
  String get receiptAdjustmentLabel;

  /// No description provided for @receiptTotalNettoLabel.
  ///
  /// In id, this message translates to:
  /// **'Total netto'**
  String get receiptTotalNettoLabel;

  /// No description provided for @receiptTotalValueLabel.
  ///
  /// In id, this message translates to:
  /// **'Total nilai'**
  String get receiptTotalValueLabel;

  /// No description provided for @receiptPaymentPaidLabel.
  ///
  /// In id, this message translates to:
  /// **'Sudah dibayar'**
  String get receiptPaymentPaidLabel;

  /// No description provided for @receiptPaymentRemainingLabel.
  ///
  /// In id, this message translates to:
  /// **'Sisa tagihan'**
  String get receiptPaymentRemainingLabel;

  /// No description provided for @receiptLockButton.
  ///
  /// In id, this message translates to:
  /// **'Kunci nota'**
  String get receiptLockButton;

  /// No description provided for @receiptLockedSuccess.
  ///
  /// In id, this message translates to:
  /// **'Nota {number} berhasil dikunci.'**
  String receiptLockedSuccess(String number);

  /// No description provided for @receiptShareButton.
  ///
  /// In id, this message translates to:
  /// **'Bagikan nota'**
  String get receiptShareButton;

  /// No description provided for @receiptShareOtherNumberButton.
  ///
  /// In id, this message translates to:
  /// **'Kirim ke nomor lain'**
  String get receiptShareOtherNumberButton;

  /// No description provided for @receiptShareWhatsappOpened.
  ///
  /// In id, this message translates to:
  /// **'WhatsApp dibuka untuk membagikan nota.'**
  String get receiptShareWhatsappOpened;

  /// No description provided for @receiptShareFallbackUsed.
  ///
  /// In id, this message translates to:
  /// **'WhatsApp tidak tersedia. Tautan nota disalin ke menu berbagi.'**
  String get receiptShareFallbackUsed;

  /// No description provided for @receiptShareFailed.
  ///
  /// In id, this message translates to:
  /// **'Gagal membuka aplikasi berbagi.'**
  String get receiptShareFailed;

  /// No description provided for @receiptShareOtherNumberTitle.
  ///
  /// In id, this message translates to:
  /// **'Kirim ke nomor WhatsApp lain'**
  String get receiptShareOtherNumberTitle;

  /// No description provided for @receiptShareOtherNumberHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: 081234567890'**
  String get receiptShareOtherNumberHint;

  /// No description provided for @receiptShareSendButton.
  ///
  /// In id, this message translates to:
  /// **'Kirim'**
  String get receiptShareSendButton;

  /// No description provided for @receiptFeedbackSectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Tanggapan anggota'**
  String get receiptFeedbackSectionTitle;

  /// No description provided for @receiptFeedbackNone.
  ///
  /// In id, this message translates to:
  /// **'Belum ditanggapi'**
  String get receiptFeedbackNone;

  /// No description provided for @receiptFeedbackMatched.
  ///
  /// In id, this message translates to:
  /// **'Cocok'**
  String get receiptFeedbackMatched;

  /// No description provided for @receiptFeedbackDisputed.
  ///
  /// In id, this message translates to:
  /// **'Disanggah'**
  String get receiptFeedbackDisputed;

  /// No description provided for @receiptFeedbackDisputedReplied.
  ///
  /// In id, this message translates to:
  /// **'Disanggah, sudah dijawab'**
  String get receiptFeedbackDisputedReplied;

  /// No description provided for @receiptFeedbackMemberReason.
  ///
  /// In id, this message translates to:
  /// **'Alasan anggota: {reason}'**
  String receiptFeedbackMemberReason(String reason);

  /// No description provided for @receiptFeedbackCollectorReply.
  ///
  /// In id, this message translates to:
  /// **'Penjelasan Anda: {reply}'**
  String receiptFeedbackCollectorReply(String reply);

  /// No description provided for @receiptReplyFieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Tulis penjelasan Anda'**
  String get receiptReplyFieldLabel;

  /// No description provided for @receiptReplyFieldHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: Potongan 5% sudah sesuai kadar air saat ditimbang'**
  String get receiptReplyFieldHint;

  /// No description provided for @receiptReplyButton.
  ///
  /// In id, this message translates to:
  /// **'Kirim penjelasan'**
  String get receiptReplyButton;

  /// No description provided for @receiptReplySaved.
  ///
  /// In id, this message translates to:
  /// **'Penjelasan tersimpan. Angka nota tetap tidak berubah.'**
  String get receiptReplySaved;

  /// No description provided for @collectorHomeRecentReceiptsTitle.
  ///
  /// In id, this message translates to:
  /// **'Nota terbaru & tanggapan'**
  String get collectorHomeRecentReceiptsTitle;

  /// No description provided for @debtSectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Utang anggota'**
  String get debtSectionTitle;

  /// No description provided for @debtOpenHistoryButton.
  ///
  /// In id, this message translates to:
  /// **'Lihat utang & riwayat'**
  String get debtOpenHistoryButton;

  /// No description provided for @debtScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Utang • {memberName}'**
  String debtScreenTitle(String memberName);

  /// No description provided for @debtBalanceLabel.
  ///
  /// In id, this message translates to:
  /// **'Saldo utang saat ini'**
  String get debtBalanceLabel;

  /// No description provided for @debtDepositBalanceLabel.
  ///
  /// In id, this message translates to:
  /// **'Titipan anggota: {amount}'**
  String debtDepositBalanceLabel(String amount);

  /// No description provided for @debtStateNormal.
  ///
  /// In id, this message translates to:
  /// **'Normal'**
  String get debtStateNormal;

  /// No description provided for @debtStateDisputed.
  ///
  /// In id, this message translates to:
  /// **'Dipersoalkan'**
  String get debtStateDisputed;

  /// No description provided for @debtStateFrozen.
  ///
  /// In id, this message translates to:
  /// **'Dibekukan'**
  String get debtStateFrozen;

  /// No description provided for @debtStateAutoDeductionOffHint.
  ///
  /// In id, this message translates to:
  /// **'Potong utang otomatis dimatikan (terisi Rp0 saat bayar nota).'**
  String get debtStateAutoDeductionOffHint;

  /// No description provided for @debtHeirLabel.
  ///
  /// In id, this message translates to:
  /// **'Ahli waris: {heirName}'**
  String debtHeirLabel(String heirName);

  /// No description provided for @debtAddButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah utang'**
  String get debtAddButton;

  /// No description provided for @debtPayButton.
  ///
  /// In id, this message translates to:
  /// **'Bayar utang'**
  String get debtPayButton;

  /// No description provided for @debtManageStateButton.
  ///
  /// In id, this message translates to:
  /// **'Ubah keadaan utang'**
  String get debtManageStateButton;

  /// No description provided for @debtManageStateTitle.
  ///
  /// In id, this message translates to:
  /// **'Keadaan utang anggota'**
  String get debtManageStateTitle;

  /// No description provided for @debtHeirFieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama ahli waris (wajib saat dibekukan)'**
  String get debtHeirFieldLabel;

  /// No description provided for @debtStateReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Catatan perubahan (opsional)'**
  String get debtStateReasonLabel;

  /// No description provided for @debtStateSaveButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan keadaan'**
  String get debtStateSaveButton;

  /// No description provided for @debtStateSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Keadaan utang diperbarui.'**
  String get debtStateSavedMessage;

  /// No description provided for @debtHistoryTitle.
  ///
  /// In id, this message translates to:
  /// **'Riwayat utang'**
  String get debtHistoryTitle;

  /// No description provided for @debtHistoryEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada catatan utang atau cicilan.'**
  String get debtHistoryEmpty;

  /// No description provided for @debtTypeNewDebt.
  ///
  /// In id, this message translates to:
  /// **'Utang baru'**
  String get debtTypeNewDebt;

  /// No description provided for @debtTypeOpeningBalance.
  ///
  /// In id, this message translates to:
  /// **'Saldo awal utang'**
  String get debtTypeOpeningBalance;

  /// No description provided for @debtTypeCashInstallment.
  ///
  /// In id, this message translates to:
  /// **'Cicilan tunai'**
  String get debtTypeCashInstallment;

  /// No description provided for @debtTypeDebtDeduction.
  ///
  /// In id, this message translates to:
  /// **'Potong utang nota'**
  String get debtTypeDebtDeduction;

  /// No description provided for @debtTypeReversal.
  ///
  /// In id, this message translates to:
  /// **'Pembatalan (pembalik)'**
  String get debtTypeReversal;

  /// No description provided for @debtDueDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Jatuh tempo: {date}'**
  String debtDueDateLabel(String date);

  /// No description provided for @debtReversedBadge.
  ///
  /// In id, this message translates to:
  /// **'Sudah dibatalkan'**
  String get debtReversedBadge;

  /// No description provided for @debtReverseButton.
  ///
  /// In id, this message translates to:
  /// **'Batalkan'**
  String get debtReverseButton;

  /// No description provided for @debtReverseDialogTitle.
  ///
  /// In id, this message translates to:
  /// **'Batalkan catatan ini?'**
  String get debtReverseDialogTitle;

  /// No description provided for @debtReverseDialogBody.
  ///
  /// In id, this message translates to:
  /// **'Catatan lama tetap tersimpan dan baris pembalik akan dibuat agar saldo kembali.'**
  String get debtReverseDialogBody;

  /// No description provided for @debtReverseReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan pembatalan'**
  String get debtReverseReasonLabel;

  /// No description provided for @debtReverseReasonHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: Salah ketik angka'**
  String get debtReverseReasonHint;

  /// No description provided for @debtReverseConfirmButton.
  ///
  /// In id, this message translates to:
  /// **'Buat pembalik'**
  String get debtReverseConfirmButton;

  /// No description provided for @debtReverseSuccess.
  ///
  /// In id, this message translates to:
  /// **'Baris pembalik berhasil dibuat.'**
  String get debtReverseSuccess;

  /// No description provided for @debtAlreadyReversedError.
  ///
  /// In id, this message translates to:
  /// **'Baris ini sudah pernah dibatalkan.'**
  String get debtAlreadyReversedError;

  /// No description provided for @debtSendDetailWaButton.
  ///
  /// In id, this message translates to:
  /// **'Kirim rincian WA'**
  String get debtSendDetailWaButton;

  /// No description provided for @debtSendDetailWaOpened.
  ///
  /// In id, this message translates to:
  /// **'WhatsApp dibuka. Periksa pesan lalu tekan kirim sendiri.'**
  String get debtSendDetailWaOpened;

  /// No description provided for @debtSendDetailWaFallback.
  ///
  /// In id, this message translates to:
  /// **'WhatsApp tidak tersedia. Rincian utang disalin untuk dibagikan.'**
  String get debtSendDetailWaFallback;

  /// No description provided for @debtViewPhotosButton.
  ///
  /// In id, this message translates to:
  /// **'Foto kesepakatan ({count})'**
  String debtViewPhotosButton(int count);

  /// No description provided for @debtAddFollowUpPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah foto susulan'**
  String get debtAddFollowUpPhotoButton;

  /// No description provided for @debtPhotoSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Foto kesepakatan tersimpan di HP.'**
  String get debtPhotoSavedMessage;

  /// No description provided for @debtPhotosDialogTitle.
  ///
  /// In id, this message translates to:
  /// **'Foto kesepakatan'**
  String get debtPhotosDialogTitle;

  /// No description provided for @debtAddScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Tambah utang'**
  String get debtAddScreenTitle;

  /// No description provided for @debtOpeningBalanceToggle.
  ///
  /// In id, this message translates to:
  /// **'Utang lama sebelum pakai aplikasi (saldo awal)'**
  String get debtOpeningBalanceToggle;

  /// No description provided for @debtAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah (Rp)'**
  String get debtAmountLabel;

  /// No description provided for @debtAmountInvalidError.
  ///
  /// In id, this message translates to:
  /// **'Masukkan jumlah lebih dari Rp0.'**
  String get debtAmountInvalidError;

  /// No description provided for @debtDueDateFieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Jatuh tempo (boleh dikosongkan)'**
  String get debtDueDateFieldLabel;

  /// No description provided for @debtNoteFieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Catatan (opsional)'**
  String get debtNoteFieldLabel;

  /// No description provided for @debtAttachPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah foto kesepakatan (opsional)'**
  String get debtAttachPhotoButton;

  /// No description provided for @debtPhotoAttachedLabel.
  ///
  /// In id, this message translates to:
  /// **'Foto kesepakatan siap disimpan'**
  String get debtPhotoAttachedLabel;

  /// No description provided for @debtSaveNewButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan utang'**
  String get debtSaveNewButton;

  /// No description provided for @debtSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Utang berhasil dicatat.'**
  String get debtSavedMessage;

  /// No description provided for @debtPayScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Bayar utang'**
  String get debtPayScreenTitle;

  /// No description provided for @debtPayAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah pembayaran (Rp)'**
  String get debtPayAmountLabel;

  /// No description provided for @debtPaySourceCash.
  ///
  /// In id, this message translates to:
  /// **'Tunai'**
  String get debtPaySourceCash;

  /// No description provided for @debtPaySourceTransfer.
  ///
  /// In id, this message translates to:
  /// **'Transfer'**
  String get debtPaySourceTransfer;

  /// No description provided for @debtPayExceedsWarning.
  ///
  /// In id, this message translates to:
  /// **'Pembayaran melebihi saldo utang ({balance}).'**
  String debtPayExceedsWarning(String balance);

  /// No description provided for @debtPayRejectExcessOption.
  ///
  /// In id, this message translates to:
  /// **'Tolak kelebihan (perbaiki angka)'**
  String get debtPayRejectExcessOption;

  /// No description provided for @debtPayStoreAsDepositOption.
  ///
  /// In id, this message translates to:
  /// **'Jadikan kelebihannya titipan ({excess})'**
  String debtPayStoreAsDepositOption(String excess);

  /// No description provided for @debtPaySubmitButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan pembayaran'**
  String get debtPaySubmitButton;

  /// No description provided for @debtPaySuccessMessage.
  ///
  /// In id, this message translates to:
  /// **'Pembayaran utang berhasil dicatat.'**
  String get debtPaySuccessMessage;

  /// No description provided for @paymentScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Bayar {memberName}'**
  String paymentScreenTitle(String memberName);

  /// No description provided for @paymentReceiptMeta.
  ///
  /// In id, this message translates to:
  /// **'{weightText}, {totalText}'**
  String paymentReceiptMeta(String weightText, String totalText);

  /// No description provided for @paymentRemainingBillLabel.
  ///
  /// In id, this message translates to:
  /// **'Sisa tagihan'**
  String get paymentRemainingBillLabel;

  /// No description provided for @paymentMemberDebtLabel.
  ///
  /// In id, this message translates to:
  /// **'Saldo utang'**
  String get paymentMemberDebtLabel;

  /// No description provided for @paymentMemberDepositLabel.
  ///
  /// In id, this message translates to:
  /// **'Titipan tersedia'**
  String get paymentMemberDepositLabel;

  /// No description provided for @paymentDebtDeductionQuestion.
  ///
  /// In id, this message translates to:
  /// **'Potong utangnya berapa?'**
  String get paymentDebtDeductionQuestion;

  /// No description provided for @paymentDebtDeductionLimitHint.
  ///
  /// In id, this message translates to:
  /// **'Batas potong utang: {limit}'**
  String paymentDebtDeductionLimitHint(String limit);

  /// No description provided for @paymentDebtDeductionOwnerShareNote.
  ///
  /// In id, this message translates to:
  /// **'Bagian pemilik lahan tidak ikut dipotong utang.'**
  String get paymentDebtDeductionOwnerShareNote;

  /// No description provided for @paymentDebtDeductionNotOffered.
  ///
  /// In id, this message translates to:
  /// **'Utang sedang {state}, potong utang bawaan Rp0.'**
  String paymentDebtDeductionNotOffered(String state);

  /// No description provided for @paymentDebtDeductionNoneOption.
  ///
  /// In id, this message translates to:
  /// **'Tidak dipotong'**
  String get paymentDebtDeductionNoneOption;

  /// No description provided for @paymentDebtDeductionMaxOption.
  ///
  /// In id, this message translates to:
  /// **'Paling banyak'**
  String get paymentDebtDeductionMaxOption;

  /// No description provided for @paymentDebtDeductionFieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Potong utang (Rp)'**
  String get paymentDebtDeductionFieldLabel;

  /// No description provided for @paymentDebtDeductionExceedsError.
  ///
  /// In id, this message translates to:
  /// **'Potong utang tidak boleh melebihi batas {limit}.'**
  String paymentDebtDeductionExceedsError(String limit);

  /// No description provided for @paymentUseDepositLabel.
  ///
  /// In id, this message translates to:
  /// **'Pakai titipan (Rp)'**
  String get paymentUseDepositLabel;

  /// No description provided for @paymentUseDepositExceedsError.
  ///
  /// In id, this message translates to:
  /// **'Titipan yang dipakai melebihi batas yang tersedia.'**
  String get paymentUseDepositExceedsError;

  /// No description provided for @paymentCashAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Uang tunai / transfer (Rp)'**
  String get paymentCashAmountLabel;

  /// No description provided for @paymentRoundingSectionLabel.
  ///
  /// In id, this message translates to:
  /// **'Pembulatan uang tunai (maks Rp1.000)'**
  String get paymentRoundingSectionLabel;

  /// No description provided for @paymentRoundingNone.
  ///
  /// In id, this message translates to:
  /// **'Tanpa pembulatan'**
  String get paymentRoundingNone;

  /// No description provided for @paymentRoundingDown.
  ///
  /// In id, this message translates to:
  /// **'Bulatkan turun'**
  String get paymentRoundingDown;

  /// No description provided for @paymentRoundingUp.
  ///
  /// In id, this message translates to:
  /// **'Bulatkan naik'**
  String get paymentRoundingUp;

  /// No description provided for @paymentRoundingAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah pembulatan (Rp)'**
  String get paymentRoundingAmountLabel;

  /// No description provided for @paymentRoundingExceedsError.
  ///
  /// In id, this message translates to:
  /// **'Pembulatan tidak boleh melebihi Rp1.000.'**
  String get paymentRoundingExceedsError;

  /// No description provided for @paymentReceiverNoteLabel.
  ///
  /// In id, this message translates to:
  /// **'Diterima oleh / catatan (opsional)'**
  String get paymentReceiverNoteLabel;

  /// No description provided for @paymentReceiverNoteHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: Diterima istri atau nomor bukti transfer'**
  String get paymentReceiverNoteHint;

  /// No description provided for @paymentOverpaymentTitle.
  ///
  /// In id, this message translates to:
  /// **'Kelebihan bayar {excess}'**
  String paymentOverpaymentTitle(String excess);

  /// No description provided for @paymentOverpaymentToDeposit.
  ///
  /// In id, this message translates to:
  /// **'Jadikan titipan untuk nota berikutnya'**
  String get paymentOverpaymentToDeposit;

  /// No description provided for @paymentOverpaymentToDebt.
  ///
  /// In id, this message translates to:
  /// **'Jadikan utang anggota'**
  String get paymentOverpaymentToDebt;

  /// No description provided for @paymentHandoverHeroLabel.
  ///
  /// In id, this message translates to:
  /// **'Serahkan uang ke {memberName}'**
  String paymentHandoverHeroLabel(String memberName);

  /// No description provided for @paymentRemainingDebtAfter.
  ///
  /// In id, this message translates to:
  /// **'Utang setelah bayar: {amount}'**
  String paymentRemainingDebtAfter(String amount);

  /// No description provided for @paymentSubmitButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan pembayaran'**
  String get paymentSubmitButton;

  /// No description provided for @paymentSavedSuccess.
  ///
  /// In id, this message translates to:
  /// **'Pembayaran berhasil dicatat.'**
  String get paymentSavedSuccess;

  /// No description provided for @paymentStatusUnpaid.
  ///
  /// In id, this message translates to:
  /// **'Belum dibayar'**
  String get paymentStatusUnpaid;

  /// No description provided for @paymentStatusPartial.
  ///
  /// In id, this message translates to:
  /// **'Dibayar sebagian'**
  String get paymentStatusPartial;

  /// No description provided for @paymentStatusPaid.
  ///
  /// In id, this message translates to:
  /// **'Lunas'**
  String get paymentStatusPaid;

  /// No description provided for @paymentStatusOverpaid.
  ///
  /// In id, this message translates to:
  /// **'Lebih bayar'**
  String get paymentStatusOverpaid;

  /// No description provided for @paymentPayReceiptButton.
  ///
  /// In id, this message translates to:
  /// **'Bayar nota'**
  String get paymentPayReceiptButton;

  /// No description provided for @paymentHistorySectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Riwayat pembayaran'**
  String get paymentHistorySectionTitle;

  /// No description provided for @paymentHistoryEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada pembayaran untuk nota ini.'**
  String get paymentHistoryEmpty;

  /// No description provided for @paymentCancelledBadge.
  ///
  /// In id, this message translates to:
  /// **'Dibatalkan'**
  String get paymentCancelledBadge;

  /// No description provided for @paymentCancelButton.
  ///
  /// In id, this message translates to:
  /// **'Batalkan pembayaran'**
  String get paymentCancelButton;

  /// No description provided for @paymentCancelDialogTitle.
  ///
  /// In id, this message translates to:
  /// **'Batalkan pembayaran ini?'**
  String get paymentCancelDialogTitle;

  /// No description provided for @paymentCancelReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan pembatalan'**
  String get paymentCancelReasonLabel;

  /// No description provided for @paymentCancelReasonHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: Salah catat atau transfer gagal'**
  String get paymentCancelReasonHint;

  /// No description provided for @paymentCancelConfirmButton.
  ///
  /// In id, this message translates to:
  /// **'Batalkan sekarang'**
  String get paymentCancelConfirmButton;

  /// No description provided for @paymentCancelSuccess.
  ///
  /// In id, this message translates to:
  /// **'Pembayaran dibatalkan dengan baris pembalik.'**
  String get paymentCancelSuccess;

  /// No description provided for @paymentMultiScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Bayar beberapa nota'**
  String get paymentMultiScreenTitle;

  /// No description provided for @paymentMultiEmpty.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada nota belum dibayar untuk anggota ini.'**
  String get paymentMultiEmpty;

  /// No description provided for @paymentMultiAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah uang yang dibayarkan (Rp)'**
  String get paymentMultiAmountLabel;

  /// No description provided for @paymentMultiSubmitButton.
  ///
  /// In id, this message translates to:
  /// **'Bayar nota terpilih'**
  String get paymentMultiSubmitButton;

  /// No description provided for @paymentMultiAllocationPreviewTitle.
  ///
  /// In id, this message translates to:
  /// **'Pembagian dari nota terlama'**
  String get paymentMultiAllocationPreviewTitle;

  /// No description provided for @paymentDuplicateScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Mungkin dibayar dua kali'**
  String get paymentDuplicateScreenTitle;

  /// No description provided for @paymentDuplicateEmpty.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada nota yang diduga dibayar dua kali.'**
  String get paymentDuplicateEmpty;

  /// No description provided for @paymentDuplicateBanner.
  ///
  /// In id, this message translates to:
  /// **'Nota ini diduga dibayar dua kali dari dua HP ({devices}), lebih bayar {amount}.'**
  String paymentDuplicateBanner(String devices, String amount);

  /// No description provided for @paymentDuplicateChoiceBothPaid.
  ///
  /// In id, this message translates to:
  /// **'Memang dibayar dua kali (jadi titipan)'**
  String get paymentDuplicateChoiceBothPaid;

  /// No description provided for @paymentDuplicateChoiceRecordedTwice.
  ///
  /// In id, this message translates to:
  /// **'Tercatat dua kali (batalkan satu)'**
  String get paymentDuplicateChoiceRecordedTwice;

  /// No description provided for @paymentDuplicateResolvedSuccess.
  ///
  /// In id, this message translates to:
  /// **'Dugaan bayar ganda sudah diselesaikan.'**
  String get paymentDuplicateResolvedSuccess;

  /// No description provided for @pricePendingLockButton.
  ///
  /// In id, this message translates to:
  /// **'Harga menyusul'**
  String get pricePendingLockButton;

  /// No description provided for @pricePendingListTitle.
  ///
  /// In id, this message translates to:
  /// **'Daftar harga menyusul'**
  String get pricePendingListTitle;

  /// No description provided for @pricePendingEmpty.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada nota yang menunggu harga.'**
  String get pricePendingEmpty;

  /// No description provided for @pricePendingFillSectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Isi harga per kualitas'**
  String get pricePendingFillSectionTitle;

  /// No description provided for @pricePendingPriceFieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga {qualityName} (Rp/kg)'**
  String pricePendingPriceFieldLabel(String qualityName);

  /// No description provided for @pricePendingAdvancePaidLabel.
  ///
  /// In id, this message translates to:
  /// **'Uang muka: {amount}'**
  String pricePendingAdvancePaidLabel(String amount);

  /// No description provided for @pricePendingGiveAdvanceButton.
  ///
  /// In id, this message translates to:
  /// **'Beri uang muka'**
  String get pricePendingGiveAdvanceButton;

  /// No description provided for @pricePendingAdvanceDialogTitle.
  ///
  /// In id, this message translates to:
  /// **'Catat uang muka'**
  String get pricePendingAdvanceDialogTitle;

  /// No description provided for @pricePendingAdvanceAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah uang muka (Rp)'**
  String get pricePendingAdvanceAmountLabel;

  /// No description provided for @pricePendingAdvanceSaved.
  ///
  /// In id, this message translates to:
  /// **'Uang muka berhasil dicatat.'**
  String get pricePendingAdvanceSaved;

  /// No description provided for @pricePendingSubmitButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan harga dan kunci nota'**
  String get pricePendingSubmitButton;

  /// No description provided for @pricePendingFillSuccess.
  ///
  /// In id, this message translates to:
  /// **'{count} nota berhasil diisi harganya.'**
  String pricePendingFillSuccess(int count);

  /// No description provided for @pricePendingStillWaiting.
  ///
  /// In id, this message translates to:
  /// **'Masih menunggu harga kualitas lain'**
  String get pricePendingStillWaiting;

  /// No description provided for @pricePendingOverpaidPreview.
  ///
  /// In id, this message translates to:
  /// **'Lebih bayar {amount}'**
  String pricePendingOverpaidPreview(String amount);

  /// No description provided for @pricePendingRemainingPreview.
  ///
  /// In id, this message translates to:
  /// **'Sisa tagihan {amount}'**
  String pricePendingRemainingPreview(String amount);

  /// No description provided for @pricePendingSummaryCallout.
  ///
  /// In id, this message translates to:
  /// **'{count} nota ({weight}) masih menunggu harga'**
  String pricePendingSummaryCallout(int count, String weight);

  /// No description provided for @correctionScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Koreksi atau batalkan nota'**
  String get correctionScreenTitle;

  /// No description provided for @correctionButton.
  ///
  /// In id, this message translates to:
  /// **'Koreksi / Batalkan'**
  String get correctionButton;

  /// No description provided for @correctionModeFix.
  ///
  /// In id, this message translates to:
  /// **'Koreksi angka / anggota'**
  String get correctionModeFix;

  /// No description provided for @correctionModeCancelOnly.
  ///
  /// In id, this message translates to:
  /// **'Batalkan nota saja'**
  String get correctionModeCancelOnly;

  /// No description provided for @correctionReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan koreksi atau pembatalan (wajib)'**
  String get correctionReasonLabel;

  /// No description provided for @correctionReasonHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: Harga salah ketik atau salah pilih anggota'**
  String get correctionReasonHint;

  /// No description provided for @correctionReasonRequiredError.
  ///
  /// In id, this message translates to:
  /// **'Alasan wajib diisi sebelum melanjutkan.'**
  String get correctionReasonRequiredError;

  /// No description provided for @correctionNewPriceLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga per kg baru (Rp)'**
  String get correctionNewPriceLabel;

  /// No description provided for @correctionNewMemberLabel.
  ///
  /// In id, this message translates to:
  /// **'Anggota nota pengganti'**
  String get correctionNewMemberLabel;

  /// No description provided for @correctionSubmitFixButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan koreksi dan kunci'**
  String get correctionSubmitFixButton;

  /// No description provided for @correctionSubmitCancelButton.
  ///
  /// In id, this message translates to:
  /// **'Batalkan nota sekarang'**
  String get correctionSubmitCancelButton;

  /// No description provided for @correctionSuccess.
  ///
  /// In id, this message translates to:
  /// **'Nota berhasil dikoreksi.'**
  String get correctionSuccess;

  /// No description provided for @correctionCancelSuccess.
  ///
  /// In id, this message translates to:
  /// **'Nota dibatalkan. Pembayaran yang ada dipindahkan ke titipan.'**
  String get correctionCancelSuccess;

  /// No description provided for @correctionChainTitle.
  ///
  /// In id, this message translates to:
  /// **'Riwayat koreksi nota'**
  String get correctionChainTitle;

  /// No description provided for @correctionStatusCancelled.
  ///
  /// In id, this message translates to:
  /// **'Dibatalkan'**
  String get correctionStatusCancelled;

  /// No description provided for @correctionStatusActive.
  ///
  /// In id, this message translates to:
  /// **'Berlaku'**
  String get correctionStatusActive;

  /// No description provided for @correctionOldLabel.
  ///
  /// In id, this message translates to:
  /// **'Nota lama'**
  String get correctionOldLabel;

  /// No description provided for @correctionNewLabel.
  ///
  /// In id, this message translates to:
  /// **'Nota baru'**
  String get correctionNewLabel;

  /// No description provided for @correctionDeltaLabel.
  ///
  /// In id, this message translates to:
  /// **'Selisih: {delta}'**
  String correctionDeltaLabel(String delta);

  /// No description provided for @correctionBulkTitle.
  ///
  /// In id, this message translates to:
  /// **'Koreksi banyak nota'**
  String get correctionBulkTitle;

  /// No description provided for @correctionBulkSubmitButton.
  ///
  /// In id, this message translates to:
  /// **'Koreksi {count} nota sekaligus'**
  String correctionBulkSubmitButton(int count);

  /// No description provided for @reportsScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Laporan pengepul'**
  String get reportsScreenTitle;

  /// No description provided for @reportsTabSummary.
  ///
  /// In id, this message translates to:
  /// **'Rekap'**
  String get reportsTabSummary;

  /// No description provided for @reportsTabUnpaid.
  ///
  /// In id, this message translates to:
  /// **'Belum dibayar'**
  String get reportsTabUnpaid;

  /// No description provided for @reportsTabCharts.
  ///
  /// In id, this message translates to:
  /// **'Grafik'**
  String get reportsTabCharts;

  /// No description provided for @reportsPeriodSession.
  ///
  /// In id, this message translates to:
  /// **'Per sesi'**
  String get reportsPeriodSession;

  /// No description provided for @reportsPeriodMonth.
  ///
  /// In id, this message translates to:
  /// **'Per bulan'**
  String get reportsPeriodMonth;

  /// No description provided for @reportsPeriodRange.
  ///
  /// In id, this message translates to:
  /// **'Rentang'**
  String get reportsPeriodRange;

  /// No description provided for @reportsEmptyTitle.
  ///
  /// In id, this message translates to:
  /// **'Belum ada nota terkunci'**
  String get reportsEmptyTitle;

  /// No description provided for @reportsEmptyDescription.
  ///
  /// In id, this message translates to:
  /// **'Mulai timbang untuk melihat rekap kg, rupiah, dan belum dibayar.'**
  String get reportsEmptyDescription;

  /// No description provided for @reportsStartWeighingButton.
  ///
  /// In id, this message translates to:
  /// **'Timbang sekarang'**
  String get reportsStartWeighingButton;

  /// No description provided for @reportsTotalKgLabel.
  ///
  /// In id, this message translates to:
  /// **'Total berat bersih'**
  String get reportsTotalKgLabel;

  /// No description provided for @reportsTotalValueLabel.
  ///
  /// In id, this message translates to:
  /// **'Total rupiah'**
  String get reportsTotalValueLabel;

  /// No description provided for @reportsTotalPaidLabel.
  ///
  /// In id, this message translates to:
  /// **'Sudah dibayar'**
  String get reportsTotalPaidLabel;

  /// No description provided for @reportsTotalUnpaidLabel.
  ///
  /// In id, this message translates to:
  /// **'Belum dibayar'**
  String get reportsTotalUnpaidLabel;

  /// No description provided for @reportsShowCancelledToggle.
  ///
  /// In id, this message translates to:
  /// **'Tampilkan nota dibatalkan'**
  String get reportsShowCancelledToggle;

  /// No description provided for @reportsPerMemberTitle.
  ///
  /// In id, this message translates to:
  /// **'Rincian per anggota'**
  String get reportsPerMemberTitle;

  /// No description provided for @reportsMonthUpdatedBadge.
  ///
  /// In id, this message translates to:
  /// **'Diperbarui'**
  String get reportsMonthUpdatedBadge;

  /// No description provided for @reportsUnpaidEmpty.
  ///
  /// In id, this message translates to:
  /// **'Semua nota sudah lunas.'**
  String get reportsUnpaidEmpty;

  /// No description provided for @reportsUnpaidOldestHint.
  ///
  /// In id, this message translates to:
  /// **'Diurutkan dari nota paling lama.'**
  String get reportsUnpaidOldestHint;

  /// No description provided for @reportsChartKgTitle.
  ///
  /// In id, this message translates to:
  /// **'Berat bersih per bulan (kg)'**
  String get reportsChartKgTitle;

  /// No description provided for @reportsChartPriceTitle.
  ///
  /// In id, this message translates to:
  /// **'Harga rata-rata per bulan (Rp/kg)'**
  String get reportsChartPriceTitle;

  /// No description provided for @reportsChartNoData.
  ///
  /// In id, this message translates to:
  /// **'Belum ada data bulanan untuk ditampilkan.'**
  String get reportsChartNoData;

  /// No description provided for @reportsAveragePriceLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga rata-rata: {price}/kg'**
  String reportsAveragePriceLabel(String price);

  /// No description provided for @plotsOwnerHomeTitle.
  ///
  /// In id, this message translates to:
  /// **'Kebun saya'**
  String get plotsOwnerHomeTitle;

  /// No description provided for @plotsWorkerHomeTitle.
  ///
  /// In id, this message translates to:
  /// **'Garapan saya'**
  String get plotsWorkerHomeTitle;

  /// No description provided for @plotsEmptyOwnerHint.
  ///
  /// In id, this message translates to:
  /// **'Belum ada kebun terdaftar. Daftarkan kebun pertama Anda.'**
  String get plotsEmptyOwnerHint;

  /// No description provided for @plotsEmptyWorkerHint.
  ///
  /// In id, this message translates to:
  /// **'Belum ada kebun garapan. Tunggu undangan dari pemilik kebun.'**
  String get plotsEmptyWorkerHint;

  /// No description provided for @plotsAddButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah kebun'**
  String get plotsAddButton;

  /// No description provided for @plotsRegisterTitle.
  ///
  /// In id, this message translates to:
  /// **'Kebun baru'**
  String get plotsRegisterTitle;

  /// No description provided for @plotsStep1Question.
  ///
  /// In id, this message translates to:
  /// **'Kebunnya apa?'**
  String get plotsStep1Question;

  /// No description provided for @plotsStep2Question.
  ///
  /// In id, this message translates to:
  /// **'Siapa yang menggarap?'**
  String get plotsStep2Question;

  /// No description provided for @plotsStep3Question.
  ///
  /// In id, this message translates to:
  /// **'Berapa bagian Anda?'**
  String get plotsStep3Question;

  /// No description provided for @plotsNameLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama kebun'**
  String get plotsNameLabel;

  /// No description provided for @plotsNameHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: Kebun Simpang'**
  String get plotsNameHint;

  /// No description provided for @plotsAreaLabel.
  ///
  /// In id, this message translates to:
  /// **'Luas (hektare)'**
  String get plotsAreaLabel;

  /// No description provided for @plotsAreaHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: 2 atau 1,5'**
  String get plotsAreaHint;

  /// No description provided for @plotsPlantingYearLabel.
  ///
  /// In id, this message translates to:
  /// **'Tahun tanam (opsional)'**
  String get plotsPlantingYearLabel;

  /// No description provided for @plotsAlreadyProducingLabel.
  ///
  /// In id, this message translates to:
  /// **'Kebun sudah menghasilkan'**
  String get plotsAlreadyProducingLabel;

  /// No description provided for @plotsMaxIdleDaysLabel.
  ///
  /// In id, this message translates to:
  /// **'Batas hari kosong (hari)'**
  String get plotsMaxIdleDaysLabel;

  /// No description provided for @plotsMaxRemitDaysLabel.
  ///
  /// In id, this message translates to:
  /// **'Batas hari setor (hari)'**
  String get plotsMaxRemitDaysLabel;

  /// No description provided for @plotsCollectionPointTitle.
  ///
  /// In id, this message translates to:
  /// **'Titik tempat kumpul (opsional)'**
  String get plotsCollectionPointTitle;

  /// No description provided for @plotsCollectionLatLabel.
  ///
  /// In id, this message translates to:
  /// **'Garis lintang (lat)'**
  String get plotsCollectionLatLabel;

  /// No description provided for @plotsCollectionLngLabel.
  ///
  /// In id, this message translates to:
  /// **'Garis bujur (lng)'**
  String get plotsCollectionLngLabel;

  /// No description provided for @plotsWorkerModeSelf.
  ///
  /// In id, this message translates to:
  /// **'Saya garap sendiri'**
  String get plotsWorkerModeSelf;

  /// No description provided for @plotsWorkerModeWithApp.
  ///
  /// In id, this message translates to:
  /// **'Penggarap pakai aplikasi (undang WA)'**
  String get plotsWorkerModeWithApp;

  /// No description provided for @plotsWorkerModeNoPhone.
  ///
  /// In id, this message translates to:
  /// **'Penggarap tanpa smartphone'**
  String get plotsWorkerModeNoPhone;

  /// No description provided for @plotsKnownWorkersTitle.
  ///
  /// In id, this message translates to:
  /// **'Penggarap yang sudah dikenal'**
  String get plotsKnownWorkersTitle;

  /// No description provided for @plotsWorkerNameLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama penggarap'**
  String get plotsWorkerNameLabel;

  /// No description provided for @plotsWageModeShare.
  ///
  /// In id, this message translates to:
  /// **'Bagi hasil'**
  String get plotsWageModeShare;

  /// No description provided for @plotsWageModeWage.
  ///
  /// In id, this message translates to:
  /// **'Upah (bagian pemilik 100%)'**
  String get plotsWageModeWage;

  /// No description provided for @plotsPresetHalf.
  ///
  /// In id, this message translates to:
  /// **'Bagi dua (50%)'**
  String get plotsPresetHalf;

  /// No description provided for @plotsPresetThird.
  ///
  /// In id, this message translates to:
  /// **'Bagi tiga (1/3)'**
  String get plotsPresetThird;

  /// No description provided for @plotsPresetQuarter.
  ///
  /// In id, this message translates to:
  /// **'Bagi empat (25%)'**
  String get plotsPresetQuarter;

  /// No description provided for @plotsPresetTwoFifths.
  ///
  /// In id, this message translates to:
  /// **'Bagi lima (40%)'**
  String get plotsPresetTwoFifths;

  /// No description provided for @plotsCustomPercentLabel.
  ///
  /// In id, this message translates to:
  /// **'Persentase bagian pemilik (0–100%)'**
  String get plotsCustomPercentLabel;

  /// No description provided for @plotsPercentRequiredError.
  ///
  /// In id, this message translates to:
  /// **'Pilih atau isi persentase bagi hasil terlebih dahulu.'**
  String get plotsPercentRequiredError;

  /// No description provided for @plotsPayMethodViaWorker.
  ///
  /// In id, this message translates to:
  /// **'Uang lewat penggarap'**
  String get plotsPayMethodViaWorker;

  /// No description provided for @plotsPayMethodSeparate.
  ///
  /// In id, this message translates to:
  /// **'Dibayar terpisah'**
  String get plotsPayMethodSeparate;

  /// No description provided for @plotsPaperPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Lampirkan foto perjanjian kertas (opsional)'**
  String get plotsPaperPhotoButton;

  /// No description provided for @plotsPaperPhotoAttached.
  ///
  /// In id, this message translates to:
  /// **'Foto perjanjian kertas terlampir'**
  String get plotsPaperPhotoAttached;

  /// No description provided for @plotsNextButton.
  ///
  /// In id, this message translates to:
  /// **'Lanjut'**
  String get plotsNextButton;

  /// No description provided for @plotsBackButton.
  ///
  /// In id, this message translates to:
  /// **'Kembali'**
  String get plotsBackButton;

  /// No description provided for @plotsSaveAndInviteButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan dan kirim undangan'**
  String get plotsSaveAndInviteButton;

  /// No description provided for @plotsSavePlotButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan kebun'**
  String get plotsSavePlotButton;

  /// No description provided for @plotsSavedSuccess.
  ///
  /// In id, this message translates to:
  /// **'Kebun berhasil didaftarkan.'**
  String get plotsSavedSuccess;

  /// No description provided for @plotsStatusWaitingWorker.
  ///
  /// In id, this message translates to:
  /// **'Menunggu persetujuan penggarap'**
  String get plotsStatusWaitingWorker;

  /// No description provided for @plotsStatusActive.
  ///
  /// In id, this message translates to:
  /// **'Aktif'**
  String get plotsStatusActive;

  /// No description provided for @plotsCodeLabel.
  ///
  /// In id, this message translates to:
  /// **'Kode kebun: {code}'**
  String plotsCodeLabel(String code);

  /// No description provided for @plotsCodePendingLabel.
  ///
  /// In id, this message translates to:
  /// **'Kode terbit setelah penggarap setuju'**
  String get plotsCodePendingLabel;

  /// No description provided for @plotsAgreementTitle.
  ///
  /// In id, this message translates to:
  /// **'Persetujuan penggarap'**
  String get plotsAgreementTitle;

  /// No description provided for @plotsAgreementMonitoringTitle.
  ///
  /// In id, this message translates to:
  /// **'Aturan pemantauan dan setor'**
  String get plotsAgreementMonitoringTitle;

  /// No description provided for @plotsAgreementMonitoringBody.
  ///
  /// In id, this message translates to:
  /// **'Sebelum setuju, ketahui aturan kebun ini: batas hari setor {remitDays} hari, batas hari kosong {idleDays} hari, ada pemeriksaan otomatis, pengambilan lokasi saat memotret panen/kegiatan, dan kemungkinan cek acak oleh pemilik.'**
  String plotsAgreementMonitoringBody(int remitDays, int idleDays);

  /// No description provided for @plotsAgreementAcceptButton.
  ///
  /// In id, this message translates to:
  /// **'Setuju dan aktifkan'**
  String get plotsAgreementAcceptButton;

  /// No description provided for @plotsAgreementRejectButton.
  ///
  /// In id, this message translates to:
  /// **'Tolak'**
  String get plotsAgreementRejectButton;

  /// No description provided for @plotsAgreementAcceptedSuccess.
  ///
  /// In id, this message translates to:
  /// **'Garapan aktif dan kode kebun telah terbit.'**
  String get plotsAgreementAcceptedSuccess;

  /// No description provided for @plotsAgreementRejectedMessage.
  ///
  /// In id, this message translates to:
  /// **'Undangan ditolak. Pemilik kebun diberi kabar.'**
  String get plotsAgreementRejectedMessage;

  /// No description provided for @plotsShareRuleChangeButton.
  ///
  /// In id, this message translates to:
  /// **'Ubah bagi hasil'**
  String get plotsShareRuleChangeButton;

  /// No description provided for @plotsUpdateAreaButton.
  ///
  /// In id, this message translates to:
  /// **'Ubah luas'**
  String get plotsUpdateAreaButton;

  /// No description provided for @plotsDetachAccountButton.
  ///
  /// In id, this message translates to:
  /// **'Lepaskan akun & undang ulang'**
  String get plotsDetachAccountButton;

  /// No description provided for @plotsPaperAgreementBadge.
  ///
  /// In id, this message translates to:
  /// **'Disetujui di kertas'**
  String get plotsPaperAgreementBadge;

  /// No description provided for @plotSettingsTitle.
  ///
  /// In id, this message translates to:
  /// **'Atur kebun'**
  String get plotSettingsTitle;

  /// No description provided for @plotSettingsOpenButton.
  ///
  /// In id, this message translates to:
  /// **'Atur luas dan penggarap'**
  String get plotSettingsOpenButton;

  /// No description provided for @plotSettingsAreaTitle.
  ///
  /// In id, this message translates to:
  /// **'Luas kebun'**
  String get plotSettingsAreaTitle;

  /// No description provided for @plotSettingsAreaQuestion.
  ///
  /// In id, this message translates to:
  /// **'Berapa luas kebun sekarang?'**
  String get plotSettingsAreaQuestion;

  /// No description provided for @plotSettingsAreaExplain.
  ///
  /// In id, this message translates to:
  /// **'Sekarang tercatat {area}. Luas baru berlaku mulai bulan ini. Bulan yang lalu tidak berubah.'**
  String plotSettingsAreaExplain(String area);

  /// No description provided for @plotSettingsAreaReasonTypo.
  ///
  /// In id, this message translates to:
  /// **'Dulu salah isi'**
  String get plotSettingsAreaReasonTypo;

  /// No description provided for @plotSettingsAreaReasonAdded.
  ///
  /// In id, this message translates to:
  /// **'Kebun bertambah'**
  String get plotSettingsAreaReasonAdded;

  /// No description provided for @plotSettingsAreaReasonSold.
  ///
  /// In id, this message translates to:
  /// **'Sebagian kebun dijual'**
  String get plotSettingsAreaReasonSold;

  /// No description provided for @plotSettingsAreaMissing.
  ///
  /// In id, this message translates to:
  /// **'Luas belum diisi. Contoh: 2 atau 1,5.'**
  String get plotSettingsAreaMissing;

  /// No description provided for @plotSettingsAreaReasonMissing.
  ///
  /// In id, this message translates to:
  /// **'Pilih dulu kenapa luasnya berubah.'**
  String get plotSettingsAreaReasonMissing;

  /// No description provided for @plotSettingsAreaSave.
  ///
  /// In id, this message translates to:
  /// **'Simpan luas baru'**
  String get plotSettingsAreaSave;

  /// No description provided for @plotSettingsAreaSaved.
  ///
  /// In id, this message translates to:
  /// **'Luas kebun sudah diubah.'**
  String get plotSettingsAreaSaved;

  /// No description provided for @plotSettingsShareLine.
  ///
  /// In id, this message translates to:
  /// **'Bagian Anda sekarang {share}'**
  String plotSettingsShareLine(String share);

  /// No description provided for @plotSettingsShareWaiting.
  ///
  /// In id, this message translates to:
  /// **'Usulan {share} menunggu persetujuan {name}'**
  String plotSettingsShareWaiting(String share, String name);

  /// No description provided for @plotSettingsShareWorkerAsks.
  ///
  /// In id, this message translates to:
  /// **'Penggarap mengusulkan bagian Anda {share}'**
  String plotSettingsShareWorkerAsks(String share);

  /// No description provided for @plotSettingsApproveShare.
  ///
  /// In id, this message translates to:
  /// **'Setujui bagian Anda {share}'**
  String plotSettingsApproveShare(String share);

  /// No description provided for @plotSettingsShareExplain.
  ///
  /// In id, this message translates to:
  /// **'Bagian yang lama tetap berlaku sampai {name} setuju.'**
  String plotSettingsShareExplain(String name);

  /// No description provided for @plotSettingsPaperExplain.
  ///
  /// In id, this message translates to:
  /// **'{name} belum punya akun. Potret perjanjian baru yang sudah ditandatangani.'**
  String plotSettingsPaperExplain(String name);

  /// No description provided for @plotSettingsPaperPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Potret perjanjian'**
  String get plotSettingsPaperPhotoButton;

  /// No description provided for @plotSettingsPaperPhotoRequired.
  ///
  /// In id, this message translates to:
  /// **'Bagi hasil belum berubah, karena perjanjiannya belum dipotret.'**
  String get plotSettingsPaperPhotoRequired;

  /// No description provided for @plotSettingsShareSame.
  ///
  /// In id, this message translates to:
  /// **'Bagian ini sama dengan yang sekarang. Pilih yang lain.'**
  String get plotSettingsShareSame;

  /// No description provided for @plotSettingsShareSend.
  ///
  /// In id, this message translates to:
  /// **'Kirim usulan ke {name}'**
  String plotSettingsShareSend(String name);

  /// No description provided for @plotSettingsShareProposed.
  ///
  /// In id, this message translates to:
  /// **'Usulan dikirim. Bagian lama berlaku sampai {name} setuju.'**
  String plotSettingsShareProposed(String name);

  /// No description provided for @plotSettingsShareSaved.
  ///
  /// In id, this message translates to:
  /// **'Bagi hasil baru sudah berlaku.'**
  String get plotSettingsShareSaved;

  /// No description provided for @plotSettingsResendInviteButton.
  ///
  /// In id, this message translates to:
  /// **'Kirim ulang undangan WA'**
  String get plotSettingsResendInviteButton;

  /// No description provided for @plotSettingsInviteToAppButton.
  ///
  /// In id, this message translates to:
  /// **'Undang ke aplikasi lewat WA'**
  String get plotSettingsInviteToAppButton;

  /// No description provided for @plotSettingsDetachButton.
  ///
  /// In id, this message translates to:
  /// **'Ganti akun penggarap'**
  String get plotSettingsDetachButton;

  /// No description provided for @plotSettingsDetachTitle.
  ///
  /// In id, this message translates to:
  /// **'Ganti akun {name}?'**
  String plotSettingsDetachTitle(String name);

  /// No description provided for @plotSettingsDetachBody.
  ///
  /// In id, this message translates to:
  /// **'Akun yang lama tidak bisa membuka kebun ini lagi. Catatan dan uangnya tetap. Undangan baru dikirim lewat WA.'**
  String get plotSettingsDetachBody;

  /// No description provided for @plotSettingsDetachConfirm.
  ///
  /// In id, this message translates to:
  /// **'Ganti dan undang ulang'**
  String get plotSettingsDetachConfirm;

  /// No description provided for @plotSettingsReinviteReason.
  ///
  /// In id, this message translates to:
  /// **'Diundang ulang oleh pemilik'**
  String get plotSettingsReinviteReason;

  /// No description provided for @plotSettingsAddWorkerButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah penggarap'**
  String get plotSettingsAddWorkerButton;

  /// No description provided for @plotSettingsWorkerNameMissing.
  ///
  /// In id, this message translates to:
  /// **'Nama penggarap belum diisi.'**
  String get plotSettingsWorkerNameMissing;

  /// No description provided for @plotSettingsSaveWorkerButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan penggarap'**
  String get plotSettingsSaveWorkerButton;

  /// No description provided for @plotSettingsWorkerAdded.
  ///
  /// In id, this message translates to:
  /// **'{name} sudah ditambahkan.'**
  String plotSettingsWorkerAdded(String name);

  /// No description provided for @plotSettingsInviteWaMessage.
  ///
  /// In id, this message translates to:
  /// **'Halo {name}, Anda diundang menggarap {plotName} lewat BukuTimbang. Buka tautan ini untuk membaca pembagian hasil dan menyetujuinya: {url}'**
  String plotSettingsInviteWaMessage(String name, String plotName, String url);

  /// No description provided for @plotsShareChangeTitle.
  ///
  /// In id, this message translates to:
  /// **'Bagi hasil baru'**
  String get plotsShareChangeTitle;

  /// No description provided for @plotsShareChangeQuestion.
  ///
  /// In id, this message translates to:
  /// **'Pemilik mengusulkan bagi hasil baru'**
  String get plotsShareChangeQuestion;

  /// No description provided for @plotsShareChangeNow.
  ///
  /// In id, this message translates to:
  /// **'Sekarang: Anda {workerShare}, pemilik {ownerShare}'**
  String plotsShareChangeNow(String workerShare, String ownerShare);

  /// No description provided for @plotsShareChangeNew.
  ///
  /// In id, this message translates to:
  /// **'Usulan: Anda {workerShare}, pemilik {ownerShare}'**
  String plotsShareChangeNew(String workerShare, String ownerShare);

  /// No description provided for @plotsShareChangeAccept.
  ///
  /// In id, this message translates to:
  /// **'Setuju bagi hasil baru'**
  String get plotsShareChangeAccept;

  /// No description provided for @plotsShareChangeDecline.
  ///
  /// In id, this message translates to:
  /// **'Belum setuju'**
  String get plotsShareChangeDecline;

  /// No description provided for @plotsShareChangeAccepted.
  ///
  /// In id, this message translates to:
  /// **'Bagi hasil baru sudah berlaku.'**
  String get plotsShareChangeAccepted;

  /// No description provided for @plotsShareChangeDeclined.
  ///
  /// In id, this message translates to:
  /// **'Bagian lama tetap berlaku. Pemilik diberi kabar.'**
  String get plotsShareChangeDeclined;

  /// No description provided for @plotsWageBadge.
  ///
  /// In id, this message translates to:
  /// **'Upah (100% pemilik)'**
  String get plotsWageBadge;

  /// No description provided for @plotQrScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Kode QR kebun'**
  String get plotQrScreenTitle;

  /// No description provided for @plotQrShowToCollectorHint.
  ///
  /// In id, this message translates to:
  /// **'Tunjukkan kode ini ke pengepul saat menimbang.'**
  String get plotQrShowToCollectorHint;

  /// No description provided for @plotQrCopyCodeButton.
  ///
  /// In id, this message translates to:
  /// **'Salin kode'**
  String get plotQrCopyCodeButton;

  /// No description provided for @plotQrCodeCopied.
  ///
  /// In id, this message translates to:
  /// **'Kode kebun disalin.'**
  String get plotQrCodeCopied;

  /// No description provided for @plotScanTitle.
  ///
  /// In id, this message translates to:
  /// **'Hubungkan ke kebun'**
  String get plotScanTitle;

  /// No description provided for @plotScanCameraButton.
  ///
  /// In id, this message translates to:
  /// **'Pindai kode QR'**
  String get plotScanCameraButton;

  /// No description provided for @plotScanManualLabel.
  ///
  /// In id, this message translates to:
  /// **'Atau ketik kode kebun'**
  String get plotScanManualLabel;

  /// No description provided for @plotScanManualHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: K7Q2M9AB'**
  String get plotScanManualHint;

  /// No description provided for @plotScanAddCodeButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah kebun'**
  String get plotScanAddCodeButton;

  /// No description provided for @plotScanInvalidCodeError.
  ///
  /// In id, this message translates to:
  /// **'Kode kebun tidak valid atau sudah dimatikan.'**
  String get plotScanInvalidCodeError;

  /// No description provided for @plotScanCommodityMismatchError.
  ///
  /// In id, this message translates to:
  /// **'Komoditas kebun tidak cocok dengan bisnis Anda. Nota tetap bisa dikunci tanpa dihubungkan.'**
  String get plotScanCommodityMismatchError;

  /// No description provided for @plotScanSplitKgTitle.
  ///
  /// In id, this message translates to:
  /// **'Bagi kg per kebun'**
  String get plotScanSplitKgTitle;

  /// No description provided for @plotScanSplitKgMismatchError.
  ///
  /// In id, this message translates to:
  /// **'Jumlah kg kebun harus sama dengan total netto ({expectedKg}).'**
  String plotScanSplitKgMismatchError(String expectedKg);

  /// No description provided for @plotScanDebtCapLabel.
  ///
  /// In id, this message translates to:
  /// **'Batas potong utang: {cap}'**
  String plotScanDebtCapLabel(String cap);

  /// No description provided for @plotScanSamePartyBadge.
  ///
  /// In id, this message translates to:
  /// **'Pihak yang sama'**
  String get plotScanSamePartyBadge;

  /// No description provided for @plotScanRetroactiveBadge.
  ///
  /// In id, this message translates to:
  /// **'Dihubungkan susulan'**
  String get plotScanRetroactiveBadge;

  /// No description provided for @plotScanConfirmButton.
  ///
  /// In id, this message translates to:
  /// **'Pakai kebun ini'**
  String get plotScanConfirmButton;

  /// No description provided for @plotOriginPromptTitle.
  ///
  /// In id, this message translates to:
  /// **'Dari kebun mana?'**
  String get plotOriginPromptTitle;

  /// No description provided for @plotOriginPromptBody.
  ///
  /// In id, this message translates to:
  /// **'Anggota ini pernah menjual dari kebun bagi hasil. Apakah hasil ini dari kebun bagi hasil?'**
  String get plotOriginPromptBody;

  /// No description provided for @plotOriginScanOption.
  ///
  /// In id, this message translates to:
  /// **'Pindai kode kebun'**
  String get plotOriginScanOption;

  /// No description provided for @plotOriginNotSharePlotOption.
  ///
  /// In id, this message translates to:
  /// **'Bukan dari kebun bagi hasil'**
  String get plotOriginNotSharePlotOption;

  /// No description provided for @plotLinkRetroactiveButton.
  ///
  /// In id, this message translates to:
  /// **'Hubungkan ke kebun'**
  String get plotLinkRetroactiveButton;

  /// No description provided for @plotLinkRetroactiveSuccess.
  ///
  /// In id, this message translates to:
  /// **'Nota berhasil dihubungkan susulan ke kebun.'**
  String get plotLinkRetroactiveSuccess;

  /// No description provided for @plotLinkDebtExceededWarning.
  ///
  /// In id, this message translates to:
  /// **'Potongan utang sebelumnya melebihi bagian penggarap sebesar {excess}. Pembayaran lama tidak diubah dan bagian pemilik tetap penuh.'**
  String plotLinkDebtExceededWarning(String excess);

  /// No description provided for @plotLinkedSectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Terhubung ke kebun'**
  String get plotLinkedSectionTitle;

  /// No description provided for @plotRejectReceiptTitle.
  ///
  /// In id, this message translates to:
  /// **'Tolak nota kebun'**
  String get plotRejectReceiptTitle;

  /// No description provided for @plotRejectReceiptHint.
  ///
  /// In id, this message translates to:
  /// **'Jelaskan mengapa nota ini bukan panen dari kebun ini.'**
  String get plotRejectReceiptHint;

  /// No description provided for @plotRejectReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan penolakan'**
  String get plotRejectReasonLabel;

  /// No description provided for @plotRejectSubmitButton.
  ///
  /// In id, this message translates to:
  /// **'Tolak nota'**
  String get plotRejectSubmitButton;

  /// No description provided for @plotRejectSuccess.
  ///
  /// In id, this message translates to:
  /// **'Nota ditolak dan tidak masuk hitungan kebun.'**
  String get plotRejectSuccess;

  /// No description provided for @gardenHarvestButton.
  ///
  /// In id, this message translates to:
  /// **'Panen'**
  String get gardenHarvestButton;

  /// No description provided for @gardenSellButton.
  ///
  /// In id, this message translates to:
  /// **'Jual'**
  String get gardenSellButton;

  /// No description provided for @gardenHistoryButton.
  ///
  /// In id, this message translates to:
  /// **'Riwayat'**
  String get gardenHistoryButton;

  /// No description provided for @gardenNextTasksTitle.
  ///
  /// In id, this message translates to:
  /// **'Pekerjaan berikutnya'**
  String get gardenNextTasksTitle;

  /// No description provided for @gardenShareSummaryTitle.
  ///
  /// In id, this message translates to:
  /// **'Bagi hasil kebun'**
  String get gardenShareSummaryTitle;

  /// No description provided for @gardenSelectPlotTitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih kebun'**
  String get gardenSelectPlotTitle;

  /// No description provided for @gardenSelectPlotHint.
  ///
  /// In id, this message translates to:
  /// **'Pilih kebun yang dipanen sebelum memotret.'**
  String get gardenSelectPlotHint;

  /// No description provided for @gardenNearestPlotBadge.
  ///
  /// In id, this message translates to:
  /// **'Kebun terdekat'**
  String get gardenNearestPlotBadge;

  /// No description provided for @gardenHarvestScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Catat panen'**
  String get gardenHarvestScreenTitle;

  /// No description provided for @gardenCapturePhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Ambil foto'**
  String get gardenCapturePhotoButton;

  /// No description provided for @gardenPhotoBlurryWarning.
  ///
  /// In id, this message translates to:
  /// **'Foto terlihat buram. Potret ulang atau kirim dengan tanda buram?'**
  String get gardenPhotoBlurryWarning;

  /// No description provided for @gardenPhotoRetakeButton.
  ///
  /// In id, this message translates to:
  /// **'Foto ulang'**
  String get gardenPhotoRetakeButton;

  /// No description provided for @gardenPhotoKeepBlurryButton.
  ///
  /// In id, this message translates to:
  /// **'Tetap pakai foto ini'**
  String get gardenPhotoKeepBlurryButton;

  /// No description provided for @gardenRubberCloseUpHint.
  ///
  /// In id, this message translates to:
  /// **'Potret getah dari dekat agar kebersihan terlihat jelas.'**
  String get gardenRubberCloseUpHint;

  /// No description provided for @gardenNoPhotoToggle.
  ///
  /// In id, this message translates to:
  /// **'Kamera tidak bisa dipakai'**
  String get gardenNoPhotoToggle;

  /// No description provided for @gardenNoPhotoReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Kenapa tidak ada foto?'**
  String get gardenNoPhotoReasonLabel;

  /// No description provided for @gardenNoPhotoReasonRequired.
  ///
  /// In id, this message translates to:
  /// **'Isi alasan mengapa tidak ada foto panen.'**
  String get gardenNoPhotoReasonRequired;

  /// No description provided for @gardenNoPhotoBadge.
  ///
  /// In id, this message translates to:
  /// **'Tanpa foto'**
  String get gardenNoPhotoBadge;

  /// No description provided for @gardenRecordedLateBadge.
  ///
  /// In id, this message translates to:
  /// **'Dicatat belakangan'**
  String get gardenRecordedLateBadge;

  /// No description provided for @gardenLocationUnavailableBadge.
  ///
  /// In id, this message translates to:
  /// **'Lokasi tidak tersedia'**
  String get gardenLocationUnavailableBadge;

  /// No description provided for @gardenMockLocationBadge.
  ///
  /// In id, this message translates to:
  /// **'Lokasi tiruan terdeteksi'**
  String get gardenMockLocationBadge;

  /// No description provided for @gardenFieldWeightLabel.
  ///
  /// In id, this message translates to:
  /// **'Berat (kg)'**
  String get gardenFieldWeightLabel;

  /// No description provided for @gardenUnitCountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah keping atau tandan'**
  String get gardenUnitCountLabel;

  /// No description provided for @gardenHarvestStateLabel.
  ///
  /// In id, this message translates to:
  /// **'Keadaan panen'**
  String get gardenHarvestStateLabel;

  /// No description provided for @gardenStateAtPlot.
  ///
  /// In id, this message translates to:
  /// **'Di kebun'**
  String get gardenStateAtPlot;

  /// No description provided for @gardenStateHeld.
  ///
  /// In id, this message translates to:
  /// **'Ditahan'**
  String get gardenStateHeld;

  /// No description provided for @gardenStateSold.
  ///
  /// In id, this message translates to:
  /// **'Terjual'**
  String get gardenStateSold;

  /// No description provided for @gardenStateLost.
  ///
  /// In id, this message translates to:
  /// **'Hilang'**
  String get gardenStateLost;

  /// No description provided for @gardenLostCarrierLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama pengangkut dan ceritanya'**
  String get gardenLostCarrierLabel;

  /// No description provided for @gardenLostRequiresEvidence.
  ///
  /// In id, this message translates to:
  /// **'Panen hilang wajib disertai foto atau catatan kejadian.'**
  String get gardenLostRequiresEvidence;

  /// No description provided for @gardenHarvestNoteLabel.
  ///
  /// In id, this message translates to:
  /// **'Catatan'**
  String get gardenHarvestNoteLabel;

  /// No description provided for @gardenHarvestSaveButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan panen'**
  String get gardenHarvestSaveButton;

  /// No description provided for @gardenHarvestSaved.
  ///
  /// In id, this message translates to:
  /// **'Panen berhasil dicatat.'**
  String get gardenHarvestSaved;

  /// No description provided for @gardenSaleScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Catat penjualan'**
  String get gardenSaleScreenTitle;

  /// No description provided for @gardenSaleCameraPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Foto notanya'**
  String get gardenSaleCameraPhotoButton;

  /// No description provided for @gardenSaleGalleryPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Pilih dari galeri'**
  String get gardenSaleGalleryPhotoButton;

  /// No description provided for @gardenSaleRequiredError.
  ///
  /// In id, this message translates to:
  /// **'Isi nama pengepul dan berat bersih dulu.'**
  String get gardenSaleRequiredError;

  /// No description provided for @gardenPhotoFromGalleryBadge.
  ///
  /// In id, this message translates to:
  /// **'Dari galeri'**
  String get gardenPhotoFromGalleryBadge;

  /// No description provided for @gardenMultiPlotPhotoNotice.
  ///
  /// In id, this message translates to:
  /// **'Foto nota menampilkan angka seluruh nota. Pastikan sebelum mengirim.'**
  String get gardenMultiPlotPhotoNotice;

  /// No description provided for @gardenCollectorNameLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama pengepul'**
  String get gardenCollectorNameLabel;

  /// No description provided for @gardenLastDeductionOffer.
  ///
  /// In id, this message translates to:
  /// **'Potongan terakhir pengepul ini: {kg}'**
  String gardenLastDeductionOffer(String kg);

  /// No description provided for @gardenBrutoKgLabel.
  ///
  /// In id, this message translates to:
  /// **'Berat kotor / bruto (kg)'**
  String get gardenBrutoKgLabel;

  /// No description provided for @gardenDeductionKgLabel.
  ///
  /// In id, this message translates to:
  /// **'Potongan berat (kg)'**
  String get gardenDeductionKgLabel;

  /// No description provided for @gardenNettoKgLabel.
  ///
  /// In id, this message translates to:
  /// **'Berat bersih (kg)'**
  String get gardenNettoKgLabel;

  /// No description provided for @gardenPricePerKgLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga per kg'**
  String get gardenPricePerKgLabel;

  /// No description provided for @gardenPricePendingLabel.
  ///
  /// In id, this message translates to:
  /// **'Menunggu harga'**
  String get gardenPricePendingLabel;

  /// No description provided for @gardenAdjustmentRupiahLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlahnya'**
  String get gardenAdjustmentRupiahLabel;

  /// No description provided for @gardenAdjustmentNoteLabel.
  ///
  /// In id, this message translates to:
  /// **'Untuk apa?'**
  String get gardenAdjustmentNoteLabel;

  /// No description provided for @gardenTotalOnReceiptLabel.
  ///
  /// In id, this message translates to:
  /// **'Total di nota'**
  String get gardenTotalOnReceiptLabel;

  /// No description provided for @gardenCalculationMismatchBadge.
  ///
  /// In id, this message translates to:
  /// **'Hitungan tidak cocok'**
  String get gardenCalculationMismatchBadge;

  /// No description provided for @gardenBrondolanToggle.
  ///
  /// In id, this message translates to:
  /// **'Penjualan brondolan sawit'**
  String get gardenBrondolanToggle;

  /// No description provided for @gardenBrondolanBadge.
  ///
  /// In id, this message translates to:
  /// **'Brondolan'**
  String get gardenBrondolanBadge;

  /// No description provided for @gardenQualityReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga dipotong karena mutu?'**
  String get gardenQualityReasonLabel;

  /// No description provided for @gardenQualityNone.
  ///
  /// In id, this message translates to:
  /// **'Tidak dipotong'**
  String get gardenQualityNone;

  /// No description provided for @gardenQualityWet.
  ///
  /// In id, this message translates to:
  /// **'Basah'**
  String get gardenQualityWet;

  /// No description provided for @gardenQualityContaminated.
  ///
  /// In id, this message translates to:
  /// **'Tercampur tanah / kayu'**
  String get gardenQualityContaminated;

  /// No description provided for @gardenQualityOther.
  ///
  /// In id, this message translates to:
  /// **'Lainnya'**
  String get gardenQualityOther;

  /// No description provided for @gardenLinkHarvestsTitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih panen yang terjual'**
  String get gardenLinkHarvestsTitle;

  /// No description provided for @gardenRemainingKgLabel.
  ///
  /// In id, this message translates to:
  /// **'Sisa {kg}'**
  String gardenRemainingKgLabel(String kg);

  /// No description provided for @gardenMultiPlotSplitToggle.
  ///
  /// In id, this message translates to:
  /// **'Nota ini dari beberapa kebun'**
  String get gardenMultiPlotSplitToggle;

  /// No description provided for @gardenHasOtherUnregisteredPlotToggle.
  ///
  /// In id, this message translates to:
  /// **'Sebagian dari kebun yang tidak ada di aplikasi'**
  String get gardenHasOtherUnregisteredPlotToggle;

  /// No description provided for @gardenOtherPlotRemainderBadge.
  ///
  /// In id, this message translates to:
  /// **'Nota ini juga memuat kebun lain'**
  String get gardenOtherPlotRemainderBadge;

  /// No description provided for @gardenSuggestEstimatedKgButton.
  ///
  /// In id, this message translates to:
  /// **'Bantu bagi beratnya'**
  String get gardenSuggestEstimatedKgButton;

  /// No description provided for @gardenEstimatedKgBadge.
  ///
  /// In id, this message translates to:
  /// **'Kg perkiraan'**
  String get gardenEstimatedKgBadge;

  /// No description provided for @gardenSplitKgMismatchError.
  ///
  /// In id, this message translates to:
  /// **'Jumlah kg semua kebun harus sama dengan berat bersih di nota ({expectedKg}).'**
  String gardenSplitKgMismatchError(String expectedKg);

  /// No description provided for @gardenDuplicateCollectorTitle.
  ///
  /// In id, this message translates to:
  /// **'Ini penjualan yang sama?'**
  String get gardenDuplicateCollectorTitle;

  /// No description provided for @gardenDuplicateCollectorBody.
  ///
  /// In id, this message translates to:
  /// **'Pengepul {collector} sudah mencatat nota pada tanggal ini. Jika sama, tidak perlu mencatat ulang.'**
  String gardenDuplicateCollectorBody(String collector);

  /// No description provided for @gardenDuplicateUseExistingButton.
  ///
  /// In id, this message translates to:
  /// **'Ya, penjualan yang sama'**
  String get gardenDuplicateUseExistingButton;

  /// No description provided for @gardenDuplicateRecordNewButton.
  ///
  /// In id, this message translates to:
  /// **'Bukan, catat baru'**
  String get gardenDuplicateRecordNewButton;

  /// No description provided for @gardenSaleSubmitButton.
  ///
  /// In id, this message translates to:
  /// **'Kirim laporan jual'**
  String get gardenSaleSubmitButton;

  /// No description provided for @gardenSaleSaved.
  ///
  /// In id, this message translates to:
  /// **'Laporan penjualan tersimpan.'**
  String get gardenSaleSaved;

  /// No description provided for @gardenHistoryTitle.
  ///
  /// In id, this message translates to:
  /// **'Riwayat kebun'**
  String get gardenHistoryTitle;

  /// No description provided for @gardenFilterAllPlots.
  ///
  /// In id, this message translates to:
  /// **'Semua kebun'**
  String get gardenFilterAllPlots;

  /// No description provided for @gardenUnsyncedBadge.
  ///
  /// In id, this message translates to:
  /// **'Belum terkirim'**
  String get gardenUnsyncedBadge;

  /// No description provided for @gardenSevenDayPrompt.
  ///
  /// In id, this message translates to:
  /// **'Sudah lebih dari 7 hari belum terjual. Bagaimana keadaannya?'**
  String get gardenSevenDayPrompt;

  /// No description provided for @gardenWrongPlotCancelButton.
  ///
  /// In id, this message translates to:
  /// **'Salah pilih kebun'**
  String get gardenWrongPlotCancelButton;

  /// No description provided for @gardenWrongPlotCancelTitle.
  ///
  /// In id, this message translates to:
  /// **'Batalkan karena salah kebun'**
  String get gardenWrongPlotCancelTitle;

  /// No description provided for @gardenWrongPlotReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan pembatalan'**
  String get gardenWrongPlotReasonLabel;

  /// No description provided for @gardenNoHistoryEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada catatan panen atau penjualan.'**
  String get gardenNoHistoryEmpty;

  /// No description provided for @proofStatusNeedsInspection.
  ///
  /// In id, this message translates to:
  /// **'Perlu diperiksa'**
  String get proofStatusNeedsInspection;

  /// No description provided for @proofStatusPricePending.
  ///
  /// In id, this message translates to:
  /// **'Menunggu harga'**
  String get proofStatusPricePending;

  /// No description provided for @proofStatusVerified.
  ///
  /// In id, this message translates to:
  /// **'Terverifikasi'**
  String get proofStatusVerified;

  /// No description provided for @proofStatusSufficientProof.
  ///
  /// In id, this message translates to:
  /// **'Cukup bukti'**
  String get proofStatusSufficientProof;

  /// No description provided for @proofPhotoUploadingLabel.
  ///
  /// In id, this message translates to:
  /// **'Foto sedang dikirim'**
  String get proofPhotoUploadingLabel;

  /// No description provided for @proofWithoutReceiptBadge.
  ///
  /// In id, this message translates to:
  /// **'Tanpa nota'**
  String get proofWithoutReceiptBadge;

  /// No description provided for @proofNewCollectorBadge.
  ///
  /// In id, this message translates to:
  /// **'Pengepul baru'**
  String get proofNewCollectorBadge;

  /// No description provided for @proofRubberShrinkageInfo.
  ///
  /// In id, this message translates to:
  /// **'Getah menyusut saat disimpan'**
  String get proofRubberShrinkageInfo;

  /// No description provided for @proofWorkerEnteredPhoneNote.
  ///
  /// In id, this message translates to:
  /// **'Nomor diisi penggarap. Disarankan mencari nomor pengepul sendiri.'**
  String get proofWorkerEnteredPhoneNote;

  /// No description provided for @proofCrossPlotDuplicateNote.
  ///
  /// In id, this message translates to:
  /// **'Nota ini mungkin sudah dipakai di catatan lain'**
  String get proofCrossPlotDuplicateNote;

  /// No description provided for @remitScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Kirim bagian pemilik'**
  String get remitScreenTitle;

  /// No description provided for @remitBankAccountTitle.
  ///
  /// In id, this message translates to:
  /// **'Rekening pemilik'**
  String get remitBankAccountTitle;

  /// No description provided for @remitBankAccountEmptyHint.
  ///
  /// In id, this message translates to:
  /// **'Pemilik belum mengisi nomor rekening di aplikasi. Minta pemilik mengisinya terlebih dahulu.'**
  String get remitBankAccountEmptyHint;

  /// No description provided for @remitBankRecentlyChangedBadge.
  ///
  /// In id, this message translates to:
  /// **'Baru diganti'**
  String get remitBankRecentlyChangedBadge;

  /// No description provided for @remitAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah kirim (Rp)'**
  String get remitAmountLabel;

  /// No description provided for @remitForLoanLabel.
  ///
  /// In id, this message translates to:
  /// **'Untuk cicilan pinjaman (Rp, opsional)'**
  String get remitForLoanLabel;

  /// No description provided for @remitMethodTransfer.
  ///
  /// In id, this message translates to:
  /// **'Transfer'**
  String get remitMethodTransfer;

  /// No description provided for @remitMethodCash.
  ///
  /// In id, this message translates to:
  /// **'Tunai'**
  String get remitMethodCash;

  /// No description provided for @remitProofCameraButton.
  ///
  /// In id, this message translates to:
  /// **'Foto bukti kirim (kamera)'**
  String get remitProofCameraButton;

  /// No description provided for @remitProofGalleryButton.
  ///
  /// In id, this message translates to:
  /// **'Pilih bukti dari galeri'**
  String get remitProofGalleryButton;

  /// No description provided for @remitSendButton.
  ///
  /// In id, this message translates to:
  /// **'Kirim setoran'**
  String get remitSendButton;

  /// No description provided for @remitSentSuccess.
  ///
  /// In id, this message translates to:
  /// **'Setoran dicatat sebagai dikirim.'**
  String get remitSentSuccess;

  /// No description provided for @remitDifferentOwnersError.
  ///
  /// In id, this message translates to:
  /// **'Setoran untuk pemilik yang berbeda tidak dapat digabung.'**
  String get remitDifferentOwnersError;

  /// No description provided for @remitLateBadge.
  ///
  /// In id, this message translates to:
  /// **'Terlambat disetor {days} hari'**
  String remitLateBadge(int days);

  /// No description provided for @remitOverpaymentNotice.
  ///
  /// In id, this message translates to:
  /// **'Kelebihan setor {amount} tersedia untuk nota berikutnya.'**
  String remitOverpaymentNotice(String amount);

  /// No description provided for @remitUnpaidByCollectorButton.
  ///
  /// In id, this message translates to:
  /// **'Belum dibayar pengepul'**
  String get remitUnpaidByCollectorButton;

  /// No description provided for @remitCollectorPaidButton.
  ///
  /// In id, this message translates to:
  /// **'Sudah dibayar pengepul'**
  String get remitCollectorPaidButton;

  /// No description provided for @remitCallCollectorSuggestion.
  ///
  /// In id, this message translates to:
  /// **'Sudah lebih dari 14 hari belum dibayar pengepul. Disarankan menelepon pengepulnya.'**
  String get remitCallCollectorSuggestion;

  /// No description provided for @remitSuggestSeparatePayment.
  ///
  /// In id, this message translates to:
  /// **'Terlambat disetor 3 kali. Pertimbangkan cara bayar terpisah bersama penggarap.'**
  String get remitSuggestSeparatePayment;

  /// No description provided for @inspectScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Periksa laporan'**
  String get inspectScreenTitle;

  /// No description provided for @inspectVerifyBankReminder.
  ///
  /// In id, this message translates to:
  /// **'Periksa rekening bank atau uang tunai terlebih dahulu sebelum menekan Uang diterima.'**
  String get inspectVerifyBankReminder;

  /// No description provided for @inspectConfirmReceivedButton.
  ///
  /// In id, this message translates to:
  /// **'Uang diterima'**
  String get inspectConfirmReceivedButton;

  /// No description provided for @inspectUndoConfirmButton.
  ///
  /// In id, this message translates to:
  /// **'Batalkan konfirmasi'**
  String get inspectUndoConfirmButton;

  /// No description provided for @inspectUndoReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan pembatalan konfirmasi'**
  String get inspectUndoReasonLabel;

  /// No description provided for @inspectDisputeButton.
  ///
  /// In id, this message translates to:
  /// **'Belum terima'**
  String get inspectDisputeButton;

  /// No description provided for @inspectAskWorkerButton.
  ///
  /// In id, this message translates to:
  /// **'Tanyakan'**
  String get inspectAskWorkerButton;

  /// No description provided for @inspectRejectExplanationButton.
  ///
  /// In id, this message translates to:
  /// **'Belum bisa diterima'**
  String get inspectRejectExplanationButton;

  /// No description provided for @inspectExplainButton.
  ///
  /// In id, this message translates to:
  /// **'Kirim penjelasan'**
  String get inspectExplainButton;

  /// No description provided for @inspectExplainHint.
  ///
  /// In id, this message translates to:
  /// **'Tulis penjelasan singkat...'**
  String get inspectExplainHint;

  /// No description provided for @inspectMarkDifferentSaleButton.
  ///
  /// In id, this message translates to:
  /// **'Nyatakan penjualan berbeda'**
  String get inspectMarkDifferentSaleButton;

  /// No description provided for @oversightScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Cek acak & Ringkasan 3 bulan'**
  String get oversightScreenTitle;

  /// No description provided for @oversightPriceRefTitle.
  ///
  /// In id, this message translates to:
  /// **'Acuan harga (khusus pemilik)'**
  String get oversightPriceRefTitle;

  /// No description provided for @oversightPriceRefFieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga acuan per kg (Rp)'**
  String get oversightPriceRefFieldLabel;

  /// No description provided for @oversightSavePriceRefButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan acuan harga'**
  String get oversightSavePriceRefButton;

  /// No description provided for @oversightRandomCheckTitle.
  ///
  /// In id, this message translates to:
  /// **'Cek acak bulan ini'**
  String get oversightRandomCheckTitle;

  /// No description provided for @oversightCheckMatchButton.
  ///
  /// In id, this message translates to:
  /// **'Cocok'**
  String get oversightCheckMatchButton;

  /// No description provided for @oversightCheckDifferentButton.
  ///
  /// In id, this message translates to:
  /// **'Beda'**
  String get oversightCheckDifferentButton;

  /// No description provided for @oversightCheckUnreachableButton.
  ///
  /// In id, this message translates to:
  /// **'Tidak terhubung'**
  String get oversightCheckUnreachableButton;

  /// No description provided for @oversightSummaryTitle.
  ///
  /// In id, this message translates to:
  /// **'Ringkasan 3 bulan'**
  String get oversightSummaryTitle;

  /// No description provided for @oversightEscalationTitle.
  ///
  /// In id, this message translates to:
  /// **'Saran langkah bertahap'**
  String get oversightEscalationTitle;

  /// No description provided for @oversightEscalationStep1.
  ///
  /// In id, this message translates to:
  /// **'1. Tanyakan langsung ke penggarap dengan santun.'**
  String get oversightEscalationStep1;

  /// No description provided for @oversightEscalationStep2.
  ///
  /// In id, this message translates to:
  /// **'2. Pertimbangkan bayar terpisah dan cek acak dua nota per bulan.'**
  String get oversightEscalationStep2;

  /// No description provided for @oversightEscalationStep3.
  ///
  /// In id, this message translates to:
  /// **'3. Kunjungi kebun dan bicarakan ulang kesepakatan bersama.'**
  String get oversightEscalationStep3;

  /// No description provided for @monitorNotProducingLabel.
  ///
  /// In id, this message translates to:
  /// **'Belum menghasilkan'**
  String get monitorNotProducingLabel;

  /// No description provided for @monitorRestingUntilLabel.
  ///
  /// In id, this message translates to:
  /// **'Istirahat sampai {date}'**
  String monitorRestingUntilLabel(String date);

  /// No description provided for @monitorStatusTooHigh.
  ///
  /// In id, this message translates to:
  /// **'Terlalu tinggi, periksa apakah hasil kebun lain ikut tercatat'**
  String get monitorStatusTooHigh;

  /// No description provided for @monitorStatusOnTrack.
  ///
  /// In id, this message translates to:
  /// **'Sesuai'**
  String get monitorStatusOnTrack;

  /// No description provided for @monitorStatusNeedsAsking.
  ///
  /// In id, this message translates to:
  /// **'Perlu ditanya'**
  String get monitorStatusNeedsAsking;

  /// No description provided for @monitorStatusFarBelow.
  ///
  /// In id, this message translates to:
  /// **'Jauh di bawah'**
  String get monitorStatusFarBelow;

  /// No description provided for @monitorStatusWaitingSale.
  ///
  /// In id, this message translates to:
  /// **'Menunggu dijual'**
  String get monitorStatusWaitingSale;

  /// No description provided for @monitorTotalRupiahLabel.
  ///
  /// In id, this message translates to:
  /// **'Total rupiah semua kebun'**
  String get monitorTotalRupiahLabel;

  /// No description provided for @monitorTotalRubberKgLabel.
  ///
  /// In id, this message translates to:
  /// **'Total karet'**
  String get monitorTotalRubberKgLabel;

  /// No description provided for @monitorTotalPalmKgLabel.
  ///
  /// In id, this message translates to:
  /// **'Total sawit'**
  String get monitorTotalPalmKgLabel;

  /// No description provided for @monitorFairYieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Hasil wajar: {kg}'**
  String monitorFairYieldLabel(String kg);

  /// No description provided for @monitorActualYieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Realita: {kg}'**
  String monitorActualYieldLabel(String kg);

  /// No description provided for @monitorBenchmarkPerHaLabel.
  ///
  /// In id, this message translates to:
  /// **'Patokan per ha: {kg}/ha'**
  String monitorBenchmarkPerHaLabel(String kg);

  /// No description provided for @monitorPlotAverageLabel.
  ///
  /// In id, this message translates to:
  /// **'Rata-rata kebun: {kg}'**
  String monitorPlotAverageLabel(String kg);

  /// No description provided for @monitorUnverifiedKgNote.
  ///
  /// In id, this message translates to:
  /// **'{kg} masih perlu diperiksa'**
  String monitorUnverifiedKgNote(String kg);

  /// No description provided for @monitorUnsoldKgNote.
  ///
  /// In id, this message translates to:
  /// **'Menunggu dijual: {kg}'**
  String monitorUnsoldKgNote(String kg);

  /// No description provided for @monitorUnsoldCountNote.
  ///
  /// In id, this message translates to:
  /// **'{count} panen belum dijual'**
  String monitorUnsoldCountNote(int count);

  /// No description provided for @monitorCrossPlotShiftNote.
  ///
  /// In id, this message translates to:
  /// **'Periksa pembagian kg antar kebun'**
  String get monitorCrossPlotShiftNote;

  /// No description provided for @monitorPlotDetailTitle.
  ///
  /// In id, this message translates to:
  /// **'Rincian kebun'**
  String get monitorPlotDetailTitle;

  /// No description provided for @monitorMonthlyChartTitle.
  ///
  /// In id, this message translates to:
  /// **'Perbandingan hasil wajar dan realita'**
  String get monitorMonthlyChartTitle;

  /// No description provided for @monitorEditFairYieldButton.
  ///
  /// In id, this message translates to:
  /// **'Ubah hasil wajar'**
  String get monitorEditFairYieldButton;

  /// No description provided for @monitorEditFairYieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Hasil wajar sebulan (kg)'**
  String get monitorEditFairYieldLabel;

  /// No description provided for @monitorSaveFairYieldButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan hasil wajar'**
  String get monitorSaveFairYieldButton;

  /// No description provided for @monitorAskWorkerButton.
  ///
  /// In id, this message translates to:
  /// **'Tanya penggarap'**
  String get monitorAskWorkerButton;

  /// No description provided for @monitorAskWorkerWaMessage.
  ///
  /// In id, this message translates to:
  /// **'Halo {workerName}, izin bertanya kabar hasil {plotName} bulan ini. Apakah ada kendala di kebun?'**
  String monitorAskWorkerWaMessage(String workerName, String plotName);

  /// No description provided for @monitorLowYieldReasonTitle.
  ///
  /// In id, this message translates to:
  /// **'Alasan hasil rendah'**
  String get monitorLowYieldReasonTitle;

  /// No description provided for @monitorReasonRain.
  ///
  /// In id, this message translates to:
  /// **'Hujan'**
  String get monitorReasonRain;

  /// No description provided for @monitorReasonLeafFall.
  ///
  /// In id, this message translates to:
  /// **'Gugur daun'**
  String get monitorReasonLeafFall;

  /// No description provided for @monitorReasonDisease.
  ///
  /// In id, this message translates to:
  /// **'Sakit tanaman'**
  String get monitorReasonDisease;

  /// No description provided for @monitorReasonPest.
  ///
  /// In id, this message translates to:
  /// **'Hama'**
  String get monitorReasonPest;

  /// No description provided for @monitorReasonDamage.
  ///
  /// In id, this message translates to:
  /// **'Rusak'**
  String get monitorReasonDamage;

  /// No description provided for @monitorReasonFertilizing.
  ///
  /// In id, this message translates to:
  /// **'Pemupukan'**
  String get monitorReasonFertilizing;

  /// No description provided for @monitorReasonReplanting.
  ///
  /// In id, this message translates to:
  /// **'Peremajaan'**
  String get monitorReasonReplanting;

  /// No description provided for @monitorReasonOther.
  ///
  /// In id, this message translates to:
  /// **'Lainnya'**
  String get monitorReasonOther;

  /// No description provided for @monitorReasonCameraRequired.
  ///
  /// In id, this message translates to:
  /// **'Alasan sakit, hama, atau rusak wajib disertai foto dari kamera aplikasi.'**
  String get monitorReasonCameraRequired;

  /// No description provided for @monitorTakeReasonPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Ambil foto bukti (kamera)'**
  String get monitorTakeReasonPhotoButton;

  /// No description provided for @monitorSubmitReasonButton.
  ///
  /// In id, this message translates to:
  /// **'Kirim alasan'**
  String get monitorSubmitReasonButton;

  /// No description provided for @monitorAcceptReasonButton.
  ///
  /// In id, this message translates to:
  /// **'Terima alasan'**
  String get monitorAcceptReasonButton;

  /// No description provided for @monitorRejectReasonButton.
  ///
  /// In id, this message translates to:
  /// **'Tolak alasan'**
  String get monitorRejectReasonButton;

  /// No description provided for @monitorMarkerFertilizer.
  ///
  /// In id, this message translates to:
  /// **'Pemupukan'**
  String get monitorMarkerFertilizer;

  /// No description provided for @monitorMarkerWorkerChange.
  ///
  /// In id, this message translates to:
  /// **'Ganti penggarap'**
  String get monitorMarkerWorkerChange;

  /// No description provided for @monitorPerTenancyTitle.
  ///
  /// In id, this message translates to:
  /// **'Capaian per garapan'**
  String get monitorPerTenancyTitle;

  /// No description provided for @monitorOpenOversightButton.
  ///
  /// In id, this message translates to:
  /// **'Cek acak & Ringkasan 3 bulan'**
  String get monitorOpenOversightButton;

  /// No description provided for @notifScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Kabar'**
  String get notifScreenTitle;

  /// No description provided for @notifEmptyTitle.
  ///
  /// In id, this message translates to:
  /// **'Belum ada kabar baru'**
  String get notifEmptyTitle;

  /// No description provided for @notifEmptyBody.
  ///
  /// In id, this message translates to:
  /// **'Semua kabar nota, setoran, dan pengingat kebun akan muncul di sini, termasuk saat pemberitahuan HP dimatikan.'**
  String get notifEmptyBody;

  /// No description provided for @notifMarkAllReadButton.
  ///
  /// In id, this message translates to:
  /// **'Tandai semua dibaca'**
  String get notifMarkAllReadButton;

  /// No description provided for @notifUnreadBadge.
  ///
  /// In id, this message translates to:
  /// **'Baru'**
  String get notifUnreadBadge;

  /// No description provided for @notifAnswerIdleTitle.
  ///
  /// In id, this message translates to:
  /// **'Jawab jadwal kosong'**
  String get notifAnswerIdleTitle;

  /// No description provided for @notifAnswerIdlePrompt.
  ///
  /// In id, this message translates to:
  /// **'{plotName} belum ada penjualan selama {days} hari. Bagaimana keadaannya?'**
  String notifAnswerIdlePrompt(String plotName, int days);

  /// No description provided for @notifIdleOptionNotHarvested.
  ///
  /// In id, this message translates to:
  /// **'Belum panen'**
  String get notifIdleOptionNotHarvested;

  /// No description provided for @notifIdleOptionHeld.
  ///
  /// In id, this message translates to:
  /// **'Panen ditahan (menunggu harga / simpan)'**
  String get notifIdleOptionHeld;

  /// No description provided for @notifIdleOptionAlreadySold.
  ///
  /// In id, this message translates to:
  /// **'Sudah dijual'**
  String get notifIdleOptionAlreadySold;

  /// No description provided for @notifIdleNewTargetDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Perkiraan tanggal jual'**
  String get notifIdleNewTargetDateLabel;

  /// No description provided for @notifIdleNoteLabel.
  ///
  /// In id, this message translates to:
  /// **'Keterangan (opsional)'**
  String get notifIdleNoteLabel;

  /// No description provided for @notifIdleSubmitButton.
  ///
  /// In id, this message translates to:
  /// **'Kirim jawaban'**
  String get notifIdleSubmitButton;

  /// No description provided for @notifIdleSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Jawaban tersimpan. Pengingat untuk pemilik dihentikan.'**
  String get notifIdleSavedMessage;

  /// No description provided for @calendarScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Kalender kebun'**
  String get calendarScreenTitle;

  /// No description provided for @calendarSettingsTitle.
  ///
  /// In id, this message translates to:
  /// **'Atur jadwal kebun'**
  String get calendarSettingsTitle;

  /// No description provided for @calendarTaskDetailTitle.
  ///
  /// In id, this message translates to:
  /// **'Rincian pekerjaan'**
  String get calendarTaskDetailTitle;

  /// No description provided for @calendarAddAdHocButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah pekerjaan di luar jadwal'**
  String get calendarAddAdHocButton;

  /// No description provided for @calendarFilterAllPlots.
  ///
  /// In id, this message translates to:
  /// **'Semua kebun'**
  String get calendarFilterAllPlots;

  /// No description provided for @calendarStatusScheduled.
  ///
  /// In id, this message translates to:
  /// **'Terjadwal'**
  String get calendarStatusScheduled;

  /// No description provided for @calendarStatusApproved.
  ///
  /// In id, this message translates to:
  /// **'Disetujui'**
  String get calendarStatusApproved;

  /// No description provided for @calendarStatusUnapproved.
  ///
  /// In id, this message translates to:
  /// **'Belum disetujui'**
  String get calendarStatusUnapproved;

  /// No description provided for @calendarStatusPostponed.
  ///
  /// In id, this message translates to:
  /// **'Ditunda'**
  String get calendarStatusPostponed;

  /// No description provided for @calendarStatusSkipped.
  ///
  /// In id, this message translates to:
  /// **'Dilewati'**
  String get calendarStatusSkipped;

  /// No description provided for @calendarStatusDone.
  ///
  /// In id, this message translates to:
  /// **'Selesai'**
  String get calendarStatusDone;

  /// No description provided for @calendarStatusOverdue.
  ///
  /// In id, this message translates to:
  /// **'Terlambat'**
  String get calendarStatusOverdue;

  /// No description provided for @calendarIntervalDaysLabel.
  ///
  /// In id, this message translates to:
  /// **'Jarak ulang (hari)'**
  String get calendarIntervalDaysLabel;

  /// No description provided for @calendarNextDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal berikutnya'**
  String get calendarNextDateLabel;

  /// No description provided for @calendarEstimatedCostLabel.
  ///
  /// In id, this message translates to:
  /// **'Perkiraan biaya (Rp, opsional)'**
  String get calendarEstimatedCostLabel;

  /// No description provided for @calendarActiveToggle.
  ///
  /// In id, this message translates to:
  /// **'Jadwal aktif'**
  String get calendarActiveToggle;

  /// No description provided for @calendarSaveScheduleButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan jadwal'**
  String get calendarSaveScheduleButton;

  /// No description provided for @calendarOwnerOnlyIntervalNote.
  ///
  /// In id, this message translates to:
  /// **'Hanya pemilik yang dapat mengubah jarak ulang dan aturan jadwal.'**
  String get calendarOwnerOnlyIntervalNote;

  /// No description provided for @calendarApproveButton.
  ///
  /// In id, this message translates to:
  /// **'Setujui jadwal'**
  String get calendarApproveButton;

  /// No description provided for @calendarPostponeButton.
  ///
  /// In id, this message translates to:
  /// **'Tunda'**
  String get calendarPostponeButton;

  /// No description provided for @calendarSkipButton.
  ///
  /// In id, this message translates to:
  /// **'Lewati'**
  String get calendarSkipButton;

  /// No description provided for @calendarPostponeReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan penundaan (misalnya hujan / kemarau)'**
  String get calendarPostponeReasonLabel;

  /// No description provided for @calendarPostponeReasonRequired.
  ///
  /// In id, this message translates to:
  /// **'Isi alasan penundaan dulu.'**
  String get calendarPostponeReasonRequired;

  /// No description provided for @calendarPostponeNewDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal baru (YYYY-MM-DD)'**
  String get calendarPostponeNewDateLabel;

  /// No description provided for @calendarCompleteButton.
  ///
  /// In id, this message translates to:
  /// **'Selesai'**
  String get calendarCompleteButton;

  /// No description provided for @calendarPhotoCameraButton.
  ///
  /// In id, this message translates to:
  /// **'Ambil foto pekerjaan (kamera)'**
  String get calendarPhotoCameraButton;

  /// No description provided for @calendarPhotoCapturedBadge.
  ///
  /// In id, this message translates to:
  /// **'Foto kamera terlampir'**
  String get calendarPhotoCapturedBadge;

  /// No description provided for @calendarCannotPhotographToggle.
  ///
  /// In id, this message translates to:
  /// **'Tidak bisa memotret'**
  String get calendarCannotPhotographToggle;

  /// No description provided for @calendarCannotPhotographReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan tidak bisa memotret'**
  String get calendarCannotPhotographReasonLabel;

  /// No description provided for @calendarPhotoOrReasonRequired.
  ///
  /// In id, this message translates to:
  /// **'Foto pekerjaan dari kamera wajib dilampirkan, kecuali memilih tidak bisa memotret dan mengisi alasan.'**
  String get calendarPhotoOrReasonRequired;

  /// No description provided for @calendarOutsidePlotBadge.
  ///
  /// In id, this message translates to:
  /// **'Foto di luar kebun'**
  String get calendarOutsidePlotBadge;

  /// No description provided for @calendarFertilizerAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah pupuk yang ditebar (isi sendiri)'**
  String get calendarFertilizerAmountLabel;

  /// No description provided for @calendarFertilizerUnitLabel.
  ///
  /// In id, this message translates to:
  /// **'Satuan (misalnya karung / kg)'**
  String get calendarFertilizerUnitLabel;

  /// No description provided for @calendarFertilizerAmountRequired.
  ///
  /// In id, this message translates to:
  /// **'Isi jumlah pupuk yang ditebar (tidak diisi otomatis).'**
  String get calendarFertilizerAmountRequired;

  /// No description provided for @calendarRubberTappingPanelHint.
  ///
  /// In id, this message translates to:
  /// **'Potret juga bidang sadap beberapa pohon agar sadapan yang terlalu dalam atau terlalu sering cepat terlihat.'**
  String get calendarRubberTappingPanelHint;

  /// No description provided for @calendarFertilizerPhotoHint.
  ///
  /// In id, this message translates to:
  /// **'Potret karung pupuk dan hasil penebarannya di kebun.'**
  String get calendarFertilizerPhotoHint;

  /// No description provided for @calendarTaskSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Pekerjaan berhasil ditandai selesai.'**
  String get calendarTaskSavedMessage;

  /// No description provided for @calendarNoTasksEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada pekerjaan kebun terjadwal.'**
  String get calendarNoTasksEmpty;

  /// No description provided for @calendarFirstDatePendingLabel.
  ///
  /// In id, this message translates to:
  /// **'Pilih tanggal pertama'**
  String get calendarFirstDatePendingLabel;

  /// No description provided for @calendarAdHocTaskNameLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama pekerjaan'**
  String get calendarAdHocTaskNameLabel;

  /// No description provided for @calendarAdHocTaskDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal rencana'**
  String get calendarAdHocTaskDateLabel;

  /// No description provided for @calendarReminderUnapprovedPrefix.
  ///
  /// In id, this message translates to:
  /// **'Belum disetujui pemilik'**
  String get calendarReminderUnapprovedPrefix;

  /// No description provided for @expenseScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Biaya kebun'**
  String get expenseScreenTitle;

  /// No description provided for @expenseAddScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Tambah biaya kebun'**
  String get expenseAddScreenTitle;

  /// No description provided for @expenseBudgetScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Anggaran dan realisasi'**
  String get expenseBudgetScreenTitle;

  /// No description provided for @expensePayReimbursementTitle.
  ///
  /// In id, this message translates to:
  /// **'Bayar penggantian'**
  String get expensePayReimbursementTitle;

  /// No description provided for @expenseCategoryLabel.
  ///
  /// In id, this message translates to:
  /// **'Jenis biaya'**
  String get expenseCategoryLabel;

  /// No description provided for @expenseCategoryFertilizer.
  ///
  /// In id, this message translates to:
  /// **'Pupuk'**
  String get expenseCategoryFertilizer;

  /// No description provided for @expenseCategoryHerbicide.
  ///
  /// In id, this message translates to:
  /// **'Obat / herbisida'**
  String get expenseCategoryHerbicide;

  /// No description provided for @expenseCategoryTools.
  ///
  /// In id, this message translates to:
  /// **'Alat dan jalan'**
  String get expenseCategoryTools;

  /// No description provided for @expenseCategoryWage.
  ///
  /// In id, this message translates to:
  /// **'Upah'**
  String get expenseCategoryWage;

  /// No description provided for @expenseCategoryBonus.
  ///
  /// In id, this message translates to:
  /// **'Bonus'**
  String get expenseCategoryBonus;

  /// No description provided for @expenseCategoryOther.
  ///
  /// In id, this message translates to:
  /// **'Lainnya'**
  String get expenseCategoryOther;

  /// No description provided for @expenseAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah biaya (Rp)'**
  String get expenseAmountLabel;

  /// No description provided for @expensePayDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal bayar (YYYY-MM-DD)'**
  String get expensePayDateLabel;

  /// No description provided for @expenseUseDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal pakai (kosongkan jika masih stok)'**
  String get expenseUseDateLabel;

  /// No description provided for @expensePayerOwner.
  ///
  /// In id, this message translates to:
  /// **'Dibayar pemilik'**
  String get expensePayerOwner;

  /// No description provided for @expensePayerWorker.
  ///
  /// In id, this message translates to:
  /// **'Ditalangi penggarap'**
  String get expensePayerWorker;

  /// No description provided for @expenseGroupOperational.
  ///
  /// In id, this message translates to:
  /// **'Operasional'**
  String get expenseGroupOperational;

  /// No description provided for @expenseGroupInvestment.
  ///
  /// In id, this message translates to:
  /// **'Investasi (peremajaan / alat mahal)'**
  String get expenseGroupInvestment;

  /// No description provided for @expenseShareOwnerAll.
  ///
  /// In id, this message translates to:
  /// **'Ditanggung pemilik (100%)'**
  String get expenseShareOwnerAll;

  /// No description provided for @expenseShareWorkerAll.
  ///
  /// In id, this message translates to:
  /// **'Ditanggung penggarap (100%)'**
  String get expenseShareWorkerAll;

  /// No description provided for @expenseShareSplit.
  ///
  /// In id, this message translates to:
  /// **'Dibagi sesuai aturan'**
  String get expenseShareSplit;

  /// No description provided for @expenseShareBeforeSplit.
  ///
  /// In id, this message translates to:
  /// **'Dipotong sebelum bagi hasil'**
  String get expenseShareBeforeSplit;

  /// No description provided for @expenseQuantityBoughtLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah dibeli (pupuk / obat)'**
  String get expenseQuantityBoughtLabel;

  /// No description provided for @expenseUnitLabel.
  ///
  /// In id, this message translates to:
  /// **'Satuan (karung / liter / kg)'**
  String get expenseUnitLabel;

  /// No description provided for @expenseRequiredError.
  ///
  /// In id, this message translates to:
  /// **'Isi jenis biaya dan jumlahnya dulu. Jumlah harus lebih dari Rp0.'**
  String get expenseRequiredError;

  /// No description provided for @dateFormatError.
  ///
  /// In id, this message translates to:
  /// **'Tanggal belum benar. Contoh: 2026-12-31.'**
  String get dateFormatError;

  /// No description provided for @photoAttachedLabel.
  ///
  /// In id, this message translates to:
  /// **'Foto sudah terlampir'**
  String get photoAttachedLabel;

  /// No description provided for @photoCaptureFailedMessage.
  ///
  /// In id, this message translates to:
  /// **'Foto belum terambil. Periksa izin kamera BukuTimbang di pengaturan HP, lalu coba lagi.'**
  String get photoCaptureFailedMessage;

  /// No description provided for @expensePhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Lampirkan foto nota belanja'**
  String get expensePhotoButton;

  /// No description provided for @expensePhotoAttachedBadge.
  ///
  /// In id, this message translates to:
  /// **'Foto nota terlampir'**
  String get expensePhotoAttachedBadge;

  /// No description provided for @expenseSaveButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan biaya'**
  String get expenseSaveButton;

  /// No description provided for @expenseSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Biaya kebun tersimpan.'**
  String get expenseSavedMessage;

  /// No description provided for @expenseStatusApproved.
  ///
  /// In id, this message translates to:
  /// **'Disetujui'**
  String get expenseStatusApproved;

  /// No description provided for @expenseStatusPending.
  ///
  /// In id, this message translates to:
  /// **'Menunggu persetujuan pemilik'**
  String get expenseStatusPending;

  /// No description provided for @expenseStatusRejected.
  ///
  /// In id, this message translates to:
  /// **'Ditolak'**
  String get expenseStatusRejected;

  /// No description provided for @expenseApproveButton.
  ///
  /// In id, this message translates to:
  /// **'Setujui'**
  String get expenseApproveButton;

  /// No description provided for @expenseRejectButton.
  ///
  /// In id, this message translates to:
  /// **'Tolak'**
  String get expenseRejectButton;

  /// No description provided for @expenseRejectReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan penolakan'**
  String get expenseRejectReasonLabel;

  /// No description provided for @expenseDuplicatePhotoBadge.
  ///
  /// In id, this message translates to:
  /// **'Foto nota sama dengan biaya lain'**
  String get expenseDuplicatePhotoBadge;

  /// No description provided for @expenseHighUnitPriceBadge.
  ///
  /// In id, this message translates to:
  /// **'Harga satuan >20% di atas pembelian sebelumnya'**
  String get expenseHighUnitPriceBadge;

  /// No description provided for @expenseStockSectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Stok pupuk & obat'**
  String get expenseStockSectionTitle;

  /// No description provided for @expenseStockRemainingAlert.
  ///
  /// In id, this message translates to:
  /// **'Sisa {remaining} {unit} belum dijelaskan lebih dari 30 hari setelah pemupukan.'**
  String expenseStockRemainingAlert(String remaining, String unit);

  /// No description provided for @expenseBudgetLabel.
  ///
  /// In id, this message translates to:
  /// **'Anggaran'**
  String get expenseBudgetLabel;

  /// No description provided for @expenseActualLabel.
  ///
  /// In id, this message translates to:
  /// **'Realisasi'**
  String get expenseActualLabel;

  /// No description provided for @expenseVarianceLabel.
  ///
  /// In id, this message translates to:
  /// **'Selisih'**
  String get expenseVarianceLabel;

  /// No description provided for @expenseCostPerHaLabel.
  ///
  /// In id, this message translates to:
  /// **'Biaya per hektare'**
  String get expenseCostPerHaLabel;

  /// No description provided for @expenseCostPerKgLabel.
  ///
  /// In id, this message translates to:
  /// **'Biaya per kg'**
  String get expenseCostPerKgLabel;

  /// No description provided for @expenseCompletedTasksCount.
  ///
  /// In id, this message translates to:
  /// **'{count} pekerjaan selesai'**
  String expenseCompletedTasksCount(int count);

  /// No description provided for @expenseReimbursementBalanceLabel.
  ///
  /// In id, this message translates to:
  /// **'Sisa penggantian ke penggarap'**
  String get expenseReimbursementBalanceLabel;

  /// No description provided for @expensePayReimbursementButton.
  ///
  /// In id, this message translates to:
  /// **'Catat bayar penggantian'**
  String get expensePayReimbursementButton;

  /// No description provided for @expensePayReimbursementAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah bayar penggantian (Rp)'**
  String get expensePayReimbursementAmountLabel;

  /// No description provided for @expensePayReimbursementSuccess.
  ///
  /// In id, this message translates to:
  /// **'Pembayaran penggantian tercatat.'**
  String get expensePayReimbursementSuccess;

  /// No description provided for @expenseEmptyList.
  ///
  /// In id, this message translates to:
  /// **'Belum ada biaya kebun tercatat.'**
  String get expenseEmptyList;

  /// No description provided for @expenseWorkerCannotApproveNote.
  ///
  /// In id, this message translates to:
  /// **'Hanya pemilik yang dapat menyetujui biaya kebun.'**
  String get expenseWorkerCannotApproveNote;

  /// No description provided for @ownerReportScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Laporan penghasilan bersih'**
  String get ownerReportScreenTitle;

  /// No description provided for @ownerReportAllPlotsOption.
  ///
  /// In id, this message translates to:
  /// **'Semua kebun'**
  String get ownerReportAllPlotsOption;

  /// No description provided for @ownerReportIncomeLabel.
  ///
  /// In id, this message translates to:
  /// **'Pemasukan pemilik'**
  String get ownerReportIncomeLabel;

  /// No description provided for @ownerReportExpenseLabel.
  ///
  /// In id, this message translates to:
  /// **'Pengeluaran operasional'**
  String get ownerReportExpenseLabel;

  /// No description provided for @ownerReportNetLabel.
  ///
  /// In id, this message translates to:
  /// **'Penghasilan bersih'**
  String get ownerReportNetLabel;

  /// No description provided for @ownerReportCashInHandLabel.
  ///
  /// In id, this message translates to:
  /// **'Sudah di tangan'**
  String get ownerReportCashInHandLabel;

  /// No description provided for @ownerReportInvestmentLabel.
  ///
  /// In id, this message translates to:
  /// **'Investasi (di luar bersih)'**
  String get ownerReportInvestmentLabel;

  /// No description provided for @ownerReportCashModeLabel.
  ///
  /// In id, this message translates to:
  /// **'Menurut tanggal bayar'**
  String get ownerReportCashModeLabel;

  /// No description provided for @ownerReportSpreadModeLabel.
  ///
  /// In id, this message translates to:
  /// **'Beban merata (12 bulan)'**
  String get ownerReportSpreadModeLabel;

  /// No description provided for @ownerReportStockDiffNote.
  ///
  /// In id, this message translates to:
  /// **'Total tahun ini berbeda {diff} antara tanggal bayar dan beban merata karena ada stok pupuk/obat yang belum dipakai.'**
  String ownerReportStockDiffNote(String diff);

  /// No description provided for @ownerReportPricePendingNote.
  ///
  /// In id, this message translates to:
  /// **'{count} nota ({kg}) menunggu harga, belum dihitung.'**
  String ownerReportPricePendingNote(int count, String kg);

  /// No description provided for @ownerReportUnverifiedNote.
  ///
  /// In id, this message translates to:
  /// **'Termasuk {amount} yang masih perlu diperiksa.'**
  String ownerReportUnverifiedNote(String amount);

  /// No description provided for @ownerReportMonthlyChartTitle.
  ///
  /// In id, this message translates to:
  /// **'Grafik 12 bulan (ketuk bulan untuk rincian)'**
  String get ownerReportMonthlyChartTitle;

  /// No description provided for @ownerReportMonthUpdatedBadge.
  ///
  /// In id, this message translates to:
  /// **'Diperbarui'**
  String get ownerReportMonthUpdatedBadge;

  /// No description provided for @ownerReportPlotComparisonTitle.
  ///
  /// In id, this message translates to:
  /// **'Perbandingan kebun (urut bersih/ha)'**
  String get ownerReportPlotComparisonTitle;

  /// No description provided for @ownerReportNetPerHaLabel.
  ///
  /// In id, this message translates to:
  /// **'Bersih/ha: {amount}'**
  String ownerReportNetPerHaLabel(String amount);

  /// No description provided for @ownerReportDrilldownTitle.
  ///
  /// In id, this message translates to:
  /// **'Rincian bulan {month}'**
  String ownerReportDrilldownTitle(String month);

  /// No description provided for @ownerReportReceiptsSection.
  ///
  /// In id, this message translates to:
  /// **'Nota penjualan'**
  String get ownerReportReceiptsSection;

  /// No description provided for @ownerReportExpensesSection.
  ///
  /// In id, this message translates to:
  /// **'Biaya operasional'**
  String get ownerReportExpensesSection;

  /// No description provided for @ownerReportNoEntriesMonth.
  ///
  /// In id, this message translates to:
  /// **'Belum ada penjualan atau biaya di bulan ini.'**
  String get ownerReportNoEntriesMonth;

  /// No description provided for @settlementStopScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Berhentikan penggarap'**
  String get settlementStopScreenTitle;

  /// No description provided for @settlementRequestStopTitle.
  ///
  /// In id, this message translates to:
  /// **'Ajukan berhenti'**
  String get settlementRequestStopTitle;

  /// No description provided for @settlementScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Penyelesaian akhir'**
  String get settlementScreenTitle;

  /// No description provided for @settlementPlotStatusTitle.
  ///
  /// In id, this message translates to:
  /// **'Status kebun & penggarap'**
  String get settlementPlotStatusTitle;

  /// No description provided for @settlementStopTypeTerminate.
  ///
  /// In id, this message translates to:
  /// **'Berhentikan'**
  String get settlementStopTypeTerminate;

  /// No description provided for @settlementStopTypeResign.
  ///
  /// In id, this message translates to:
  /// **'Mengundurkan diri'**
  String get settlementStopTypeResign;

  /// No description provided for @settlementStopTypeDeceased.
  ///
  /// In id, this message translates to:
  /// **'Meninggal'**
  String get settlementStopTypeDeceased;

  /// No description provided for @settlementStopDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal berhenti (YYYY-MM-DD)'**
  String get settlementStopDateLabel;

  /// No description provided for @settlementStopReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan (opsional)'**
  String get settlementStopReasonLabel;

  /// No description provided for @settlementStartStopButton.
  ///
  /// In id, this message translates to:
  /// **'Mulai penyelesaian & matikan kode'**
  String get settlementStartStopButton;

  /// No description provided for @settlementSubmitRequestButton.
  ///
  /// In id, this message translates to:
  /// **'Ajukan berhenti'**
  String get settlementSubmitRequestButton;

  /// No description provided for @settlementCancelRequestButton.
  ///
  /// In id, this message translates to:
  /// **'Batalkan pengajuan berhenti'**
  String get settlementCancelRequestButton;

  /// No description provided for @settlementFinalizeUnansweredButton.
  ///
  /// In id, this message translates to:
  /// **'Hentikan garapan (lewat 14 hari)'**
  String get settlementFinalizeUnansweredButton;

  /// No description provided for @settlementRemainingShareLabel.
  ///
  /// In id, this message translates to:
  /// **'Sisa bagian'**
  String get settlementRemainingShareLabel;

  /// No description provided for @settlementReimbursementLabel.
  ///
  /// In id, this message translates to:
  /// **'Penggantian biaya'**
  String get settlementReimbursementLabel;

  /// No description provided for @settlementLoanTotalLabel.
  ///
  /// In id, this message translates to:
  /// **'Sisa pinjaman'**
  String get settlementLoanTotalLabel;

  /// No description provided for @settlementLoanDeductionLabel.
  ///
  /// In id, this message translates to:
  /// **'Pinjaman dipotong'**
  String get settlementLoanDeductionLabel;

  /// No description provided for @settlementOwnerPaysLabel.
  ///
  /// In id, this message translates to:
  /// **'Dibayar pemilik ke penggarap'**
  String get settlementOwnerPaysLabel;

  /// No description provided for @settlementWorkerPaysLabel.
  ///
  /// In id, this message translates to:
  /// **'Dibayar penggarap ke pemilik'**
  String get settlementWorkerPaysLabel;

  /// No description provided for @settlementBothMustApproveNote.
  ///
  /// In id, this message translates to:
  /// **'Garapan menjadi selesai setelah pemilik dan penggarap menyetujui.'**
  String get settlementBothMustApproveNote;

  /// No description provided for @settlementApproveButton.
  ///
  /// In id, this message translates to:
  /// **'Setuju penyelesaian'**
  String get settlementApproveButton;

  /// No description provided for @settlementPaperApproveButton.
  ///
  /// In id, this message translates to:
  /// **'Catat penggarap setuju di kertas'**
  String get settlementPaperApproveButton;

  /// No description provided for @settlementPaperBadge.
  ///
  /// In id, this message translates to:
  /// **'Di kertas'**
  String get settlementPaperBadge;

  /// No description provided for @settlementRepresentativeLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama wakil / keluarga'**
  String get settlementRepresentativeLabel;

  /// No description provided for @settlementPaperPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Foto persetujuan kertas'**
  String get settlementPaperPhotoButton;

  /// No description provided for @settlementDisputeButton.
  ///
  /// In id, this message translates to:
  /// **'Belum sepakat'**
  String get settlementDisputeButton;

  /// No description provided for @settlementObjectionLabel.
  ///
  /// In id, this message translates to:
  /// **'Catatan keberatan'**
  String get settlementObjectionLabel;

  /// No description provided for @settlementStatusDisputed.
  ///
  /// In id, this message translates to:
  /// **'Belum sepakat'**
  String get settlementStatusDisputed;

  /// No description provided for @settlementStatusSettling.
  ///
  /// In id, this message translates to:
  /// **'Dalam penyelesaian'**
  String get settlementStatusSettling;

  /// No description provided for @settlementStatusFinished.
  ///
  /// In id, this message translates to:
  /// **'Selesai'**
  String get settlementStatusFinished;

  /// No description provided for @settlementRecordPaymentButton.
  ///
  /// In id, this message translates to:
  /// **'Catat pembayaran akhir'**
  String get settlementRecordPaymentButton;

  /// No description provided for @settlementPlotItemsTitle.
  ///
  /// In id, this message translates to:
  /// **'Barang kebun'**
  String get settlementPlotItemsTitle;

  /// No description provided for @settlementAddItemLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama barang kebun'**
  String get settlementAddItemLabel;

  /// No description provided for @settlementAddItemButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah barang'**
  String get settlementAddItemButton;

  /// No description provided for @settlementItemReturnedBadge.
  ///
  /// In id, this message translates to:
  /// **'Sudah kembali'**
  String get settlementItemReturnedBadge;

  /// No description provided for @settlementMarkReturnedButton.
  ///
  /// In id, this message translates to:
  /// **'Tandai kembali'**
  String get settlementMarkReturnedButton;

  /// No description provided for @settlementLateSyncBadge.
  ///
  /// In id, this message translates to:
  /// **'Terkirim setelah berhenti'**
  String get settlementLateSyncBadge;

  /// No description provided for @settlementUnansweredWarning.
  ///
  /// In id, this message translates to:
  /// **'Pengajuan berhenti menunggu jawaban. Pengingat dikirim hari ke-3 & ke-7; dapat dihentikan setelah 14 hari.'**
  String get settlementUnansweredWarning;

  /// No description provided for @plotLifecycleActive.
  ///
  /// In id, this message translates to:
  /// **'Aktif'**
  String get plotLifecycleActive;

  /// No description provided for @plotLifecycleResting.
  ///
  /// In id, this message translates to:
  /// **'Istirahat'**
  String get plotLifecycleResting;

  /// No description provided for @plotLifecycleClosed.
  ///
  /// In id, this message translates to:
  /// **'Berhenti'**
  String get plotLifecycleClosed;

  /// No description provided for @plotLifecycleTransferred.
  ///
  /// In id, this message translates to:
  /// **'Pindah pemilik'**
  String get plotLifecycleTransferred;

  /// No description provided for @plotRestingUntilLabel.
  ///
  /// In id, this message translates to:
  /// **'Istirahat sampai tanggal'**
  String get plotRestingUntilLabel;

  /// No description provided for @plotTransferConsentLabel.
  ///
  /// In id, this message translates to:
  /// **'Izinkan riwayat lama ikut ke pemilik baru'**
  String get plotTransferConsentLabel;

  /// No description provided for @plotTempReplacementTitle.
  ///
  /// In id, this message translates to:
  /// **'Penggarap pengganti sementara'**
  String get plotTempReplacementTitle;

  /// No description provided for @plotTempReplacementNameLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama penggarap pengganti'**
  String get plotTempReplacementNameLabel;

  /// No description provided for @plotTempReplacementEndDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Berakhir pada'**
  String get plotTempReplacementEndDateLabel;

  /// No description provided for @plotTempReplacementSaveButton.
  ///
  /// In id, this message translates to:
  /// **'Aktifkan penggarap pengganti'**
  String get plotTempReplacementSaveButton;

  /// No description provided for @plotNewWorkerButton.
  ///
  /// In id, this message translates to:
  /// **'Undang penggarap baru'**
  String get plotNewWorkerButton;

  /// No description provided for @plotSaveStatusButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan status kebun'**
  String get plotSaveStatusButton;

  /// No description provided for @staffScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Petugas timbang'**
  String get staffScreenTitle;

  /// No description provided for @staffInviteButton.
  ///
  /// In id, this message translates to:
  /// **'Undang petugas lewat WA'**
  String get staffInviteButton;

  /// No description provided for @staffInviteDialogTitle.
  ///
  /// In id, this message translates to:
  /// **'Undang petugas baru'**
  String get staffInviteDialogTitle;

  /// No description provided for @staffNameLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama petugas'**
  String get staffNameLabel;

  /// No description provided for @staffWaLabel.
  ///
  /// In id, this message translates to:
  /// **'Nomor WhatsApp (opsional)'**
  String get staffWaLabel;

  /// No description provided for @staffInviteWaMessage.
  ///
  /// In id, this message translates to:
  /// **'Halo {name}, Anda diundang sebagai petugas timbang di {businessName}. Buka tautan ini untuk bergabung: {url}'**
  String staffInviteWaMessage(String name, String businessName, String url);

  /// No description provided for @staffActiveSectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Petugas aktif'**
  String get staffActiveSectionTitle;

  /// No description provided for @staffPendingSectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Menunggu bergabung'**
  String get staffPendingSectionTitle;

  /// No description provided for @staffEmptyActive.
  ///
  /// In id, this message translates to:
  /// **'Belum ada petugas timbang aktif.'**
  String get staffEmptyActive;

  /// No description provided for @staffRevokeButton.
  ///
  /// In id, this message translates to:
  /// **'Hentikan'**
  String get staffRevokeButton;

  /// No description provided for @staffRevokeConfirmTitle.
  ///
  /// In id, this message translates to:
  /// **'Hentikan petugas?'**
  String get staffRevokeConfirmTitle;

  /// No description provided for @staffRevokeConfirmBody.
  ///
  /// In id, this message translates to:
  /// **'{name} akan kehilangan akses saat HP-nya tersambung. Lanjutkan?'**
  String staffRevokeConfirmBody(String name);

  /// No description provided for @staffRevokedMessage.
  ///
  /// In id, this message translates to:
  /// **'Akses petugas telah dihentikan.'**
  String get staffRevokedMessage;

  /// No description provided for @staffReceiptOfficerLabel.
  ///
  /// In id, this message translates to:
  /// **'Petugas: {name}'**
  String staffReceiptOfficerLabel(String name);

  /// No description provided for @staffOfflineLimitBlockedTitle.
  ///
  /// In id, this message translates to:
  /// **'Perlu tersambung dulu'**
  String get staffOfflineLimitBlockedTitle;

  /// No description provided for @staffOfflineLimitBlockedBody.
  ///
  /// In id, this message translates to:
  /// **'HP petugas sudah lebih dari 7 hari tanpa tersambung. Sambungkan internet dulu sebelum menimbang.'**
  String get staffOfflineLimitBlockedBody;

  /// No description provided for @staffOfflineDaysAgoLabel.
  ///
  /// In id, this message translates to:
  /// **'Terakhir tersambung {days} hari lalu'**
  String staffOfflineDaysAgoLabel(int days);

  /// No description provided for @staffPinScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'PIN pengguna HP ini'**
  String get staffPinScreenTitle;

  /// No description provided for @staffPinSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Satu HP dipakai bergantian? Pakai PIN masing-masing agar setiap nota tercatat atas nama petugas yang benar.'**
  String get staffPinSubtitle;

  /// No description provided for @staffPinSetButton.
  ///
  /// In id, this message translates to:
  /// **'Atur PIN'**
  String get staffPinSetButton;

  /// No description provided for @staffPinVerifyButton.
  ///
  /// In id, this message translates to:
  /// **'Masuk dengan PIN'**
  String get staffPinVerifyButton;

  /// No description provided for @staffPinFieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Masukkan PIN (4–6 angka)'**
  String get staffPinFieldLabel;

  /// No description provided for @staffPinInvalidFormat.
  ///
  /// In id, this message translates to:
  /// **'PIN harus 4 sampai 6 angka.'**
  String get staffPinInvalidFormat;

  /// No description provided for @staffPinWrongError.
  ///
  /// In id, this message translates to:
  /// **'PIN salah. Coba lagi.'**
  String get staffPinWrongError;

  /// No description provided for @staffPinSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'PIN tersimpan di HP ini.'**
  String get staffPinSavedMessage;

  /// No description provided for @staffPinVerifiedMessage.
  ///
  /// In id, this message translates to:
  /// **'Pengguna aktif berpindah ke {name}.'**
  String staffPinVerifiedMessage(String name);

  /// No description provided for @staffCorrectionReportTitle.
  ///
  /// In id, this message translates to:
  /// **'Laporan koreksi per petugas'**
  String get staffCorrectionReportTitle;

  /// No description provided for @staffCorrectionReportEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada nota untuk dihitung.'**
  String get staffCorrectionReportEmpty;

  /// No description provided for @staffCorrectionTotalLabel.
  ///
  /// In id, this message translates to:
  /// **'Total nota: {count}'**
  String staffCorrectionTotalLabel(int count);

  /// No description provided for @staffCorrectionCorrectedLabel.
  ///
  /// In id, this message translates to:
  /// **'Dikoreksi: {count}'**
  String staffCorrectionCorrectedLabel(int count);

  /// No description provided for @staffCorrectionCancelledLabel.
  ///
  /// In id, this message translates to:
  /// **'Dibatalkan: {count}'**
  String staffCorrectionCancelledLabel(int count);

  /// No description provided for @staffCalibrationScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Tera timbangan'**
  String get staffCalibrationScreenTitle;

  /// No description provided for @staffCalibrationDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal tera terakhir'**
  String get staffCalibrationDateLabel;

  /// No description provided for @staffCalibrationValidUntilLabel.
  ///
  /// In id, this message translates to:
  /// **'Masa berlaku tera sampai'**
  String get staffCalibrationValidUntilLabel;

  /// No description provided for @staffCalibrationValidUntilHint.
  ///
  /// In id, this message translates to:
  /// **'Isi tanggal habis tera sesuai surat tera Anda.'**
  String get staffCalibrationValidUntilHint;

  /// No description provided for @staffCalibrationReminderDaysLabel.
  ///
  /// In id, this message translates to:
  /// **'Ingatkan sebelum habis (hari)'**
  String get staffCalibrationReminderDaysLabel;

  /// No description provided for @staffCalibrationNoteLabel.
  ///
  /// In id, this message translates to:
  /// **'Catatan tera (opsional)'**
  String get staffCalibrationNoteLabel;

  /// No description provided for @staffCalibrationSaveButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan tanggal tera'**
  String get staffCalibrationSaveButton;

  /// No description provided for @staffCalibrationSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Tanggal tera timbangan tersimpan.'**
  String get staffCalibrationSavedMessage;

  /// No description provided for @staffCalibrationStatusNotSet.
  ///
  /// In id, this message translates to:
  /// **'Belum diisi'**
  String get staffCalibrationStatusNotSet;

  /// No description provided for @staffCalibrationStatusValid.
  ///
  /// In id, this message translates to:
  /// **'Tera masih berlaku ({days} hari lagi)'**
  String staffCalibrationStatusValid(int days);

  /// No description provided for @staffCalibrationStatusExpiringSoon.
  ///
  /// In id, this message translates to:
  /// **'Tera segera habis ({days} hari lagi)'**
  String staffCalibrationStatusExpiringSoon(int days);

  /// No description provided for @staffCalibrationStatusExpired.
  ///
  /// In id, this message translates to:
  /// **'Masa tera sudah lewat {days} hari'**
  String staffCalibrationStatusExpired(int days);

  /// No description provided for @factorySalesScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Penjualan pabrik & Laba'**
  String get factorySalesScreenTitle;

  /// No description provided for @factorySalesRecordButton.
  ///
  /// In id, this message translates to:
  /// **'Catat penjualan ke pabrik'**
  String get factorySalesRecordButton;

  /// No description provided for @factorySalesTotalProfitLabel.
  ///
  /// In id, this message translates to:
  /// **'Total laba'**
  String get factorySalesTotalProfitLabel;

  /// No description provided for @factorySalesTotalLossLabel.
  ///
  /// In id, this message translates to:
  /// **'Total rugi'**
  String get factorySalesTotalLossLabel;

  /// No description provided for @factorySalesStockSectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Sisa stok per sesi'**
  String get factorySalesStockSectionTitle;

  /// No description provided for @factorySalesStockRemainingLabel.
  ///
  /// In id, this message translates to:
  /// **'Sisa stok: {kg}'**
  String factorySalesStockRemainingLabel(String kg);

  /// No description provided for @factorySalesStockEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada stok dari nota terkunci.'**
  String get factorySalesStockEmpty;

  /// No description provided for @factorySalesHistoryTitle.
  ///
  /// In id, this message translates to:
  /// **'Riwayat penjualan pabrik'**
  String get factorySalesHistoryTitle;

  /// No description provided for @factorySalesHistoryEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada penjualan ke pabrik.'**
  String get factorySalesHistoryEmpty;

  /// No description provided for @factorySalesProvisionalBadge.
  ///
  /// In id, this message translates to:
  /// **'Sementara (ada nota menunggu harga)'**
  String get factorySalesProvisionalBadge;

  /// No description provided for @factorySalesShrinkageLabel.
  ///
  /// In id, this message translates to:
  /// **'Susut: {kg}'**
  String factorySalesShrinkageLabel(String kg);

  /// No description provided for @factorySalesBuyCostLabel.
  ///
  /// In id, this message translates to:
  /// **'Nilai beli: {amount}'**
  String factorySalesBuyCostLabel(String amount);

  /// No description provided for @factorySalesExpenseLabel.
  ///
  /// In id, this message translates to:
  /// **'Biaya: {amount}'**
  String factorySalesExpenseLabel(String amount);

  /// No description provided for @factorySalesProfitLabel.
  ///
  /// In id, this message translates to:
  /// **'Laba: {amount}'**
  String factorySalesProfitLabel(String amount);

  /// No description provided for @factorySalesRecordTitle.
  ///
  /// In id, this message translates to:
  /// **'Catat penjualan pabrik'**
  String get factorySalesRecordTitle;

  /// No description provided for @factorySalesFactoryNameLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama pabrik'**
  String get factorySalesFactoryNameLabel;

  /// No description provided for @factorySalesDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal jual'**
  String get factorySalesDateLabel;

  /// No description provided for @factorySalesAcceptedKgLabel.
  ///
  /// In id, this message translates to:
  /// **'Berat diterima pabrik (kg)'**
  String get factorySalesAcceptedKgLabel;

  /// No description provided for @factorySalesSellPriceLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga jual per kg (Rp)'**
  String get factorySalesSellPriceLabel;

  /// No description provided for @factorySalesSelectSessionsTitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih sesi yang dijual (isi kg)'**
  String get factorySalesSelectSessionsTitle;

  /// No description provided for @factorySalesSessionKgLabel.
  ///
  /// In id, this message translates to:
  /// **'Kg dijual dari sesi ini'**
  String get factorySalesSessionKgLabel;

  /// No description provided for @factorySalesExpenseTypeLabel.
  ///
  /// In id, this message translates to:
  /// **'Jenis biaya (misal angkut / upah)'**
  String get factorySalesExpenseTypeLabel;

  /// No description provided for @factorySalesExpenseAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Biaya usaha (Rp, opsional)'**
  String get factorySalesExpenseAmountLabel;

  /// No description provided for @factorySalesSaveButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan penjualan'**
  String get factorySalesSaveButton;

  /// No description provided for @factorySalesSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Penjualan pabrik tersimpan.'**
  String get factorySalesSavedMessage;

  /// No description provided for @activityScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Keaktifan anggota'**
  String get activityScreenTitle;

  /// No description provided for @activityPeriodOneYearLabel.
  ///
  /// In id, this message translates to:
  /// **'1 tahun terakhir'**
  String get activityPeriodOneYearLabel;

  /// No description provided for @activityRatioLabel.
  ///
  /// In id, this message translates to:
  /// **'{attended} dari {total} kali timbang'**
  String activityRatioLabel(int attended, int total);

  /// No description provided for @activityEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada sesi timbang yang ditutup pada periode ini.'**
  String get activityEmpty;

  /// No description provided for @dueDebtsScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Utang jatuh tempo'**
  String get dueDebtsScreenTitle;

  /// No description provided for @dueDebtsEmpty.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada utang yang jatuh tempo dalam 7 hari ke depan.'**
  String get dueDebtsEmpty;

  /// No description provided for @dueDebtsOverdueBadge.
  ///
  /// In id, this message translates to:
  /// **'Lewat {days} hari'**
  String dueDebtsOverdueBadge(int days);

  /// No description provided for @dueDebtsTodayBadge.
  ///
  /// In id, this message translates to:
  /// **'Jatuh tempo hari ini'**
  String get dueDebtsTodayBadge;

  /// No description provided for @dueDebtsSoonBadge.
  ///
  /// In id, this message translates to:
  /// **'Jatuh tempo {days} hari lagi'**
  String dueDebtsSoonBadge(int days);

  /// No description provided for @dueDebtsDisputedNote.
  ///
  /// In id, this message translates to:
  /// **'Utang sedang dipersoalkan'**
  String get dueDebtsDisputedNote;

  /// No description provided for @dueDebtsRemindButton.
  ///
  /// In id, this message translates to:
  /// **'Ingatkan'**
  String get dueDebtsRemindButton;

  /// No description provided for @dueDebtsWaMessage.
  ///
  /// In id, this message translates to:
  /// **'Halo {memberName}, izin mengingatkan utang sebesar {amount} yang jatuh tempo pada {dueDate}. Terima kasih.'**
  String dueDebtsWaMessage(String memberName, String amount, String dueDate);

  /// No description provided for @verifyExtScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Pembenaran nota pengepul luar'**
  String get verifyExtScreenTitle;

  /// No description provided for @verifyExtOpenButton.
  ///
  /// In id, this message translates to:
  /// **'Pembenaran nota luar'**
  String get verifyExtOpenButton;

  /// No description provided for @verifyExtOwnerDisclaimer.
  ///
  /// In id, this message translates to:
  /// **'Aplikasi tidak bisa memastikan siapa yang menekan tombol di tautan. Pastikan Anda sudah menghubungi nomor pengepulnya terlebih dahulu.'**
  String get verifyExtOwnerDisclaimer;

  /// No description provided for @verifyExtCollectorPhoneLabel.
  ///
  /// In id, this message translates to:
  /// **'Nomor pengepul: {phone}'**
  String verifyExtCollectorPhoneLabel(String phone);

  /// No description provided for @verifyExtNoPhoneLabel.
  ///
  /// In id, this message translates to:
  /// **'Nomor WA pengepul belum diisi'**
  String get verifyExtNoPhoneLabel;

  /// No description provided for @verifyExtMarkContactedButton.
  ///
  /// In id, this message translates to:
  /// **'Sudah saya hubungi'**
  String get verifyExtMarkContactedButton;

  /// No description provided for @verifyExtContactedBadge.
  ///
  /// In id, this message translates to:
  /// **'Sudah dihubungi pemilik'**
  String get verifyExtContactedBadge;

  /// No description provided for @verifyExtRequestButton.
  ///
  /// In id, this message translates to:
  /// **'Minta pembenaran'**
  String get verifyExtRequestButton;

  /// No description provided for @verifyExtMustContactHint.
  ///
  /// In id, this message translates to:
  /// **'Hubungi nomor pengepul sekali dan tekan \"Sudah saya hubungi\" agar tombol aktif.'**
  String get verifyExtMustContactHint;

  /// No description provided for @verifyExtLabelConfirmed.
  ///
  /// In id, this message translates to:
  /// **'Dibenarkan pengepul'**
  String get verifyExtLabelConfirmed;

  /// No description provided for @verifyExtLabelSelfRecorded.
  ///
  /// In id, this message translates to:
  /// **'Dicatat sendiri'**
  String get verifyExtLabelSelfRecorded;

  /// No description provided for @verifyExtWorkerUnavailable.
  ///
  /// In id, this message translates to:
  /// **'Tautan pembenaran hanya tersedia untuk pemilik kebun.'**
  String get verifyExtWorkerUnavailable;

  /// No description provided for @verifyExtEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada nota dari pengepul luar pada kebun ini.'**
  String get verifyExtEmpty;

  /// No description provided for @verifyExtLinkValidityNote.
  ///
  /// In id, this message translates to:
  /// **'Tautan berlaku 7 hari dan hanya bisa dipakai sekali.'**
  String get verifyExtLinkValidityNote;

  /// No description provided for @verifyExtWaMessage.
  ///
  /// In id, this message translates to:
  /// **'Halo {collectorName}, mohon periksa nota tanggal {date} ({netto}, {total}). Silakan buka tautan ini untuk konfirmasi (berlaku 7 hari, sekali pakai): {url}'**
  String verifyExtWaMessage(
    String collectorName,
    String date,
    String netto,
    String total,
    String url,
  );

  /// No description provided for @verifyExtApprovedSuccess.
  ///
  /// In id, this message translates to:
  /// **'Nomor pengepul ditandai sudah dihubungi.'**
  String get verifyExtApprovedSuccess;

  /// No description provided for @exportShareButton.
  ///
  /// In id, this message translates to:
  /// **'Bagikan'**
  String get exportShareButton;

  /// No description provided for @exportFormatTitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih format laporan'**
  String get exportFormatTitle;

  /// No description provided for @exportFormatSubtitle.
  ///
  /// In id, this message translates to:
  /// **'File dibuat langsung di HP dan bisa dibagikan walau tanpa sinyal.'**
  String get exportFormatSubtitle;

  /// No description provided for @exportPdfButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan & bagikan PDF'**
  String get exportPdfButton;

  /// No description provided for @exportExcelButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan & bagikan Excel (.xlsx)'**
  String get exportExcelButton;

  /// No description provided for @exportProgressLabel.
  ///
  /// In id, this message translates to:
  /// **'Menyiapkan laporan ({processed} dari {total})...'**
  String exportProgressLabel(int processed, int total);

  /// No description provided for @exportCancelButton.
  ///
  /// In id, this message translates to:
  /// **'Batal'**
  String get exportCancelButton;

  /// No description provided for @exportCancelledMessage.
  ///
  /// In id, this message translates to:
  /// **'Ekspor laporan dibatalkan.'**
  String get exportCancelledMessage;

  /// No description provided for @exportSuccessMessage.
  ///
  /// In id, this message translates to:
  /// **'Laporan siap dibagikan.'**
  String get exportSuccessMessage;

  /// No description provided for @pointsWorkerTitle.
  ///
  /// In id, this message translates to:
  /// **'Poin saya'**
  String get pointsWorkerTitle;

  /// No description provided for @pointsOwnerTitle.
  ///
  /// In id, this message translates to:
  /// **'Poin penggarap'**
  String get pointsOwnerTitle;

  /// No description provided for @pointsOwnerDisclaimer.
  ///
  /// In id, this message translates to:
  /// **'Poin menilai kerajinan melapor. Poin tidak membuktikan semua hasil sudah dilaporkan.'**
  String get pointsOwnerDisclaimer;

  /// No description provided for @pointsNotAvailable.
  ///
  /// In id, this message translates to:
  /// **'Poin hanya tampil untuk garapan dengan penggarap berakun.'**
  String get pointsNotAvailable;

  /// No description provided for @pointsInsufficientData.
  ///
  /// In id, this message translates to:
  /// **'Belum cukup data'**
  String get pointsInsufficientData;

  /// No description provided for @pointsTierVeryDiligent.
  ///
  /// In id, this message translates to:
  /// **'Sangat rajin'**
  String get pointsTierVeryDiligent;

  /// No description provided for @pointsTierDiligent.
  ///
  /// In id, this message translates to:
  /// **'Rajin'**
  String get pointsTierDiligent;

  /// No description provided for @pointsTierFair.
  ///
  /// In id, this message translates to:
  /// **'Cukup'**
  String get pointsTierFair;

  /// No description provided for @pointsTierNeedsHelp.
  ///
  /// In id, this message translates to:
  /// **'Perlu dibantu'**
  String get pointsTierNeedsHelp;

  /// No description provided for @pointsHabitKabar.
  ///
  /// In id, this message translates to:
  /// **'Kabar mingguan'**
  String get pointsHabitKabar;

  /// No description provided for @pointsHabitPanen.
  ///
  /// In id, this message translates to:
  /// **'Panen langsung dicatat'**
  String get pointsHabitPanen;

  /// No description provided for @pointsHabitJual.
  ///
  /// In id, this message translates to:
  /// **'Penjualan langsung dilaporkan'**
  String get pointsHabitJual;

  /// No description provided for @pointsHabitSetor.
  ///
  /// In id, this message translates to:
  /// **'Setor tepat waktu'**
  String get pointsHabitSetor;

  /// No description provided for @pointsHabitKerja.
  ///
  /// In id, this message translates to:
  /// **'Pekerjaan kebun'**
  String get pointsHabitKerja;

  /// No description provided for @pointsHabitJawab.
  ///
  /// In id, this message translates to:
  /// **'Menjawab pertanyaan'**
  String get pointsHabitJawab;

  /// No description provided for @pointsHabitTallyLabel.
  ///
  /// In id, this message translates to:
  /// **'{onTime} dari {required} tepat'**
  String pointsHabitTallyLabel(int onTime, int required);

  /// No description provided for @pointsHabitNoObligation.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada kewajiban bulan ini'**
  String get pointsHabitNoObligation;

  /// No description provided for @pointsMissedItemsTitle.
  ///
  /// In id, this message translates to:
  /// **'Catatan yang belum tepat (ketuk untuk rincian)'**
  String get pointsMissedItemsTitle;

  /// No description provided for @pointsRecordDetailTitle.
  ///
  /// In id, this message translates to:
  /// **'Rincian catatan'**
  String get pointsRecordDetailTitle;

  /// No description provided for @pointsAchievementSideBySide.
  ///
  /// In id, this message translates to:
  /// **'Capaian hasil bulan ini: {percent}%'**
  String pointsAchievementSideBySide(int percent);

  /// No description provided for @pointsOwnerPromiseTitle.
  ///
  /// In id, this message translates to:
  /// **'Janji pemilik (dalam 3 hari)'**
  String get pointsOwnerPromiseTitle;

  /// No description provided for @pointsOwnerPromiseRemits.
  ///
  /// In id, this message translates to:
  /// **'Uang dikonfirmasi cepat: {fast} dari {total} setoran'**
  String pointsOwnerPromiseRemits(int fast, int total);

  /// No description provided for @pointsOwnerPromiseQuestions.
  ///
  /// In id, this message translates to:
  /// **'Pertanyaan dijawab cepat: {fast} dari {total}'**
  String pointsOwnerPromiseQuestions(int fast, int total);

  /// No description provided for @pointsRelaxationSuggestion.
  ///
  /// In id, this message translates to:
  /// **'Sudah 3 bulan berturut-turut bernilai 90 ke atas tanpa pertanyaan terbuka. Pertimbangkan memberi kelonggaran batas hari setor, bonus, atau batas kasbon.'**
  String get pointsRelaxationSuggestion;

  /// No description provided for @pointsBonusSectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Bonus bulanan'**
  String get pointsBonusSectionTitle;

  /// No description provided for @pointsBonusMaxLabel.
  ///
  /// In id, this message translates to:
  /// **'Batas bonus sebulan: {amount}'**
  String pointsBonusMaxLabel(String amount);

  /// No description provided for @pointsBonusAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Perkiraan / nilai bonus: {amount}'**
  String pointsBonusAmountLabel(String amount);

  /// No description provided for @pointsBonusStatusPending.
  ///
  /// In id, this message translates to:
  /// **'Menunggu dibayar pemilik'**
  String get pointsBonusStatusPending;

  /// No description provided for @pointsBonusStatusHeld.
  ///
  /// In id, this message translates to:
  /// **'Ditahan sampai pertanyaan/alasan hasil selesai'**
  String get pointsBonusStatusHeld;

  /// No description provided for @pointsBonusStatusPaid.
  ///
  /// In id, this message translates to:
  /// **'Sudah dibayar'**
  String get pointsBonusStatusPaid;

  /// No description provided for @pointsBonusStatusDeclined.
  ///
  /// In id, this message translates to:
  /// **'Tidak diberikan'**
  String get pointsBonusStatusDeclined;

  /// No description provided for @pointsBonusSetRuleButton.
  ///
  /// In id, this message translates to:
  /// **'Atur batas bonus'**
  String get pointsBonusSetRuleButton;

  /// No description provided for @pointsBonusRuleDialogTitle.
  ///
  /// In id, this message translates to:
  /// **'Atur batas bonus sebulan'**
  String get pointsBonusRuleDialogTitle;

  /// No description provided for @pointsBonusRuleInputLabel.
  ///
  /// In id, this message translates to:
  /// **'Batas bonus sebulan (Rp, 0 berarti tanpa bonus)'**
  String get pointsBonusRuleInputLabel;

  /// No description provided for @pointsBonusRuleNextMonthNote.
  ///
  /// In id, this message translates to:
  /// **'Perubahan di tengah bulan berlaku mulai bulan berikutnya.'**
  String get pointsBonusRuleNextMonthNote;

  /// No description provided for @pointsBonusPayButton.
  ///
  /// In id, this message translates to:
  /// **'Bayar bonus'**
  String get pointsBonusPayButton;

  /// No description provided for @pointsBonusDeclineButton.
  ///
  /// In id, this message translates to:
  /// **'Tidak diberikan'**
  String get pointsBonusDeclineButton;

  /// No description provided for @pointsBonusDeclineReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan tidak memberikan bonus'**
  String get pointsBonusDeclineReasonLabel;

  /// No description provided for @pointsBonusPaidSuccess.
  ///
  /// In id, this message translates to:
  /// **'Bonus dicatat sebagai biaya kebun (100% tanggungan pemilik).'**
  String get pointsBonusPaidSuccess;

  /// No description provided for @pointsWeeklyCheckinTitle.
  ///
  /// In id, this message translates to:
  /// **'Kabar mingguan'**
  String get pointsWeeklyCheckinTitle;

  /// No description provided for @pointsWeeklyCheckinEmpty.
  ///
  /// In id, this message translates to:
  /// **'Semua kebun sudah punya kabar minggu lalu.'**
  String get pointsWeeklyCheckinEmpty;

  /// No description provided for @pointsWeeklyNoHarvestButton.
  ///
  /// In id, this message translates to:
  /// **'Tidak panen'**
  String get pointsWeeklyNoHarvestButton;

  /// No description provided for @pointsWeeklyPickReasonTitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih alasan tidak panen'**
  String get pointsWeeklyPickReasonTitle;

  /// No description provided for @pointsReasonRain.
  ///
  /// In id, this message translates to:
  /// **'Hujan'**
  String get pointsReasonRain;

  /// No description provided for @pointsReasonSick.
  ///
  /// In id, this message translates to:
  /// **'Sakit'**
  String get pointsReasonSick;

  /// No description provided for @pointsReasonHoliday.
  ///
  /// In id, this message translates to:
  /// **'Libur'**
  String get pointsReasonHoliday;

  /// No description provided for @pointsReasonLeafFall.
  ///
  /// In id, this message translates to:
  /// **'Gugur daun'**
  String get pointsReasonLeafFall;

  /// No description provided for @pointsReasonNotRipe.
  ///
  /// In id, this message translates to:
  /// **'Belum matang'**
  String get pointsReasonNotRipe;

  /// No description provided for @pointsReasonOther.
  ///
  /// In id, this message translates to:
  /// **'Lainnya'**
  String get pointsReasonOther;

  /// No description provided for @pointsWeeklySavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Kabar mingguan tersimpan.'**
  String get pointsWeeklySavedMessage;

  /// No description provided for @pointsDialogCloseButton.
  ///
  /// In id, this message translates to:
  /// **'Tutup'**
  String get pointsDialogCloseButton;

  /// No description provided for @pointsDialogSaveButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan'**
  String get pointsDialogSaveButton;

  /// No description provided for @kasbonTitle.
  ///
  /// In id, this message translates to:
  /// **'Kasbon'**
  String get kasbonTitle;

  /// No description provided for @kasbonPlotTitle.
  ///
  /// In id, this message translates to:
  /// **'Kasbon kebun'**
  String get kasbonPlotTitle;

  /// No description provided for @kasbonBalanceLabel.
  ///
  /// In id, this message translates to:
  /// **'Uang yang masih dipinjam'**
  String get kasbonBalanceLabel;

  /// No description provided for @kasbonLimitLabel.
  ///
  /// In id, this message translates to:
  /// **'Batas kasbon: {amount}'**
  String kasbonLimitLabel(String amount);

  /// No description provided for @kasbonNoLimitLabel.
  ///
  /// In id, this message translates to:
  /// **'Batas kasbon: tanpa batas'**
  String get kasbonNoLimitLabel;

  /// No description provided for @kasbonAvgShare3mLabel.
  ///
  /// In id, this message translates to:
  /// **'Rata-rata bagian penggarap 3 bulan terakhir: {amount}'**
  String kasbonAvgShare3mLabel(String amount);

  /// No description provided for @kasbonOverLimitBadge.
  ///
  /// In id, this message translates to:
  /// **'Melewati batas'**
  String get kasbonOverLimitBadge;

  /// No description provided for @kasbonRequestButton.
  ///
  /// In id, this message translates to:
  /// **'Ajukan kasbon'**
  String get kasbonRequestButton;

  /// No description provided for @kasbonAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah kasbon (Rp)'**
  String get kasbonAmountLabel;

  /// No description provided for @kasbonPurposeLabel.
  ///
  /// In id, this message translates to:
  /// **'Keperluan'**
  String get kasbonPurposeLabel;

  /// No description provided for @kasbonInstallmentLabel.
  ///
  /// In id, this message translates to:
  /// **'Rencana cicilan per setoran (Rp, opsional)'**
  String get kasbonInstallmentLabel;

  /// No description provided for @kasbonDueDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Rencana lunas (YYYY-MM-DD, opsional)'**
  String get kasbonDueDateLabel;

  /// No description provided for @kasbonStatusRequested.
  ///
  /// In id, this message translates to:
  /// **'Menunggu jawaban'**
  String get kasbonStatusRequested;

  /// No description provided for @kasbonStatusApproved.
  ///
  /// In id, this message translates to:
  /// **'Disetujui — menunggu diserahkan'**
  String get kasbonStatusApproved;

  /// No description provided for @kasbonStatusRejected.
  ///
  /// In id, this message translates to:
  /// **'Ditolak'**
  String get kasbonStatusRejected;

  /// No description provided for @kasbonStatusCancelled.
  ///
  /// In id, this message translates to:
  /// **'Dibatalkan'**
  String get kasbonStatusCancelled;

  /// No description provided for @kasbonStatusExpired.
  ///
  /// In id, this message translates to:
  /// **'Kedaluwarsa (7 hari)'**
  String get kasbonStatusExpired;

  /// No description provided for @kasbonStatusHandedOver.
  ///
  /// In id, this message translates to:
  /// **'Sudah diserahkan — tunggu konfirmasi penerima'**
  String get kasbonStatusHandedOver;

  /// No description provided for @kasbonStatusDisputed.
  ///
  /// In id, this message translates to:
  /// **'Berselisih'**
  String get kasbonStatusDisputed;

  /// No description provided for @kasbonStatusReceived.
  ///
  /// In id, this message translates to:
  /// **'Uang diterima'**
  String get kasbonStatusReceived;

  /// No description provided for @kasbonPaperBadge.
  ///
  /// In id, this message translates to:
  /// **'Di kertas'**
  String get kasbonPaperBadge;

  /// No description provided for @kasbonOpeningBalanceBadge.
  ///
  /// In id, this message translates to:
  /// **'Saldo awal'**
  String get kasbonOpeningBalanceBadge;

  /// No description provided for @kasbonApproveButton.
  ///
  /// In id, this message translates to:
  /// **'Setujui'**
  String get kasbonApproveButton;

  /// No description provided for @kasbonApprovePartialButton.
  ///
  /// In id, this message translates to:
  /// **'Setujui sebagian'**
  String get kasbonApprovePartialButton;

  /// No description provided for @kasbonApproveAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah disetujui (Rp)'**
  String get kasbonApproveAmountLabel;

  /// No description provided for @kasbonRejectButton.
  ///
  /// In id, this message translates to:
  /// **'Tolak'**
  String get kasbonRejectButton;

  /// No description provided for @kasbonRejectReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan penolakan'**
  String get kasbonRejectReasonLabel;

  /// No description provided for @kasbonMarkHandedOverButton.
  ///
  /// In id, this message translates to:
  /// **'Sudah diserahkan'**
  String get kasbonMarkHandedOverButton;

  /// No description provided for @kasbonConfirmReceivedButton.
  ///
  /// In id, this message translates to:
  /// **'Uang diterima'**
  String get kasbonConfirmReceivedButton;

  /// No description provided for @kasbonDisputeButton.
  ///
  /// In id, this message translates to:
  /// **'Belum diterima'**
  String get kasbonDisputeButton;

  /// No description provided for @kasbonDisputeReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Keterangan belum diterima'**
  String get kasbonDisputeReasonLabel;

  /// No description provided for @kasbonForgiveButton.
  ///
  /// In id, this message translates to:
  /// **'Anggap lunas'**
  String get kasbonForgiveButton;

  /// No description provided for @kasbonForgiveReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan anggap lunas'**
  String get kasbonForgiveReasonLabel;

  /// No description provided for @kasbonEmptyList.
  ///
  /// In id, this message translates to:
  /// **'Belum ada permintaan kasbon.'**
  String get kasbonEmptyList;

  /// No description provided for @kasbonPhotosSectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Foto kesepakatan'**
  String get kasbonPhotosSectionTitle;

  /// No description provided for @kasbonNoAgreementPhotoNote.
  ///
  /// In id, this message translates to:
  /// **'Tanpa foto kesepakatan'**
  String get kasbonNoAgreementPhotoNote;

  /// No description provided for @kasbonKtpReminder.
  ///
  /// In id, this message translates to:
  /// **'Ingat: jangan menyertakan KTP bila tidak perlu.'**
  String get kasbonKtpReminder;

  /// No description provided for @kasbonAddPhotoCameraButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah foto (kamera)'**
  String get kasbonAddPhotoCameraButton;

  /// No description provided for @kasbonAddPhotoGalleryButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah foto (galeri)'**
  String get kasbonAddPhotoGalleryButton;

  /// No description provided for @kasbonPhotoPendingUpload.
  ///
  /// In id, this message translates to:
  /// **'Belum terkirim ke server'**
  String get kasbonPhotoPendingUpload;

  /// No description provided for @kasbonPhotoOriginCamera.
  ///
  /// In id, this message translates to:
  /// **'Kamera'**
  String get kasbonPhotoOriginCamera;

  /// No description provided for @kasbonPhotoOriginGallery.
  ///
  /// In id, this message translates to:
  /// **'Galeri'**
  String get kasbonPhotoOriginGallery;

  /// No description provided for @kasbonInstallmentOfferHint.
  ///
  /// In id, this message translates to:
  /// **'Tawaran cicilan kasbon: {amount} (boleh diubah sampai Rp0)'**
  String kasbonInstallmentOfferHint(String amount);

  /// No description provided for @kasbonZeroInstallmentReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan cicilan Rp0 (opsional)'**
  String get kasbonZeroInstallmentReasonLabel;

  /// No description provided for @kasbonInstallmentExceedsBalanceError.
  ///
  /// In id, this message translates to:
  /// **'Cicilan tidak boleh melebihi sisa kasbon ({max}).'**
  String kasbonInstallmentExceedsBalanceError(String max);

  /// No description provided for @kasbonSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Permintaan kasbon tersimpan.'**
  String get kasbonSavedMessage;

  /// No description provided for @kasbonConfirmedMessage.
  ///
  /// In id, this message translates to:
  /// **'Uang diterima. Saldo kasbon diperbarui.'**
  String get kasbonConfirmedMessage;

  /// No description provided for @collectorKasbonTitle.
  ///
  /// In id, this message translates to:
  /// **'Permintaan kasbon anggota'**
  String get collectorKasbonTitle;

  /// No description provided for @collectorKasbonEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada permintaan kasbon dari anggota.'**
  String get collectorKasbonEmpty;

  /// No description provided for @collectorKasbonMemberDebtLabel.
  ///
  /// In id, this message translates to:
  /// **'Sisa utang saat ini: {amount}'**
  String collectorKasbonMemberDebtLabel(String amount);

  /// No description provided for @collectorKasbonMemberSales3mLabel.
  ///
  /// In id, this message translates to:
  /// **'Nilai nota 3 bulan terakhir: {amount}'**
  String collectorKasbonMemberSales3mLabel(String amount);

  /// No description provided for @collectorKasbonNearestDueLabel.
  ///
  /// In id, this message translates to:
  /// **'Jatuh tempo terdekat: {date}'**
  String collectorKasbonNearestDueLabel(String date);

  /// No description provided for @collectorKasbonBlockedDebtState.
  ///
  /// In id, this message translates to:
  /// **'Permintaan kasbon baru tidak dapat diajukan karena utang sedang dipersoalkan atau dibekukan.'**
  String get collectorKasbonBlockedDebtState;

  /// No description provided for @friendlyErrorMessage.
  ///
  /// In id, this message translates to:
  /// **'Terjadi kendala tampilan. Silakan kembali atau buka ulang halaman ini.'**
  String get friendlyErrorMessage;

  /// No description provided for @routerPageNotFoundTitle.
  ///
  /// In id, this message translates to:
  /// **'Halaman tidak ditemukan'**
  String get routerPageNotFoundTitle;

  /// No description provided for @routerPageNotFoundBody.
  ///
  /// In id, this message translates to:
  /// **'Tautan atau halaman yang Anda buka tidak tersedia. Kembali ke beranda untuk melanjutkan.'**
  String get routerPageNotFoundBody;

  /// No description provided for @routerBackHomeButton.
  ///
  /// In id, this message translates to:
  /// **'Kembali ke beranda'**
  String get routerBackHomeButton;

  /// No description provided for @routerLoadingPage.
  ///
  /// In id, this message translates to:
  /// **'Memuat halaman...'**
  String get routerLoadingPage;

  /// No description provided for @defaultLocationName.
  ///
  /// In id, this message translates to:
  /// **'Umum'**
  String get defaultLocationName;

  /// No description provided for @defaultExpenseFertilizer.
  ///
  /// In id, this message translates to:
  /// **'Pupuk'**
  String get defaultExpenseFertilizer;

  /// No description provided for @defaultUnitSack.
  ///
  /// In id, this message translates to:
  /// **'karung'**
  String get defaultUnitSack;

  /// No description provided for @calendarIntervalDaysShort.
  ///
  /// In id, this message translates to:
  /// **'{days} hr'**
  String calendarIntervalDaysShort(int days);

  /// No description provided for @gardenPickTenancyTitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih penggarap'**
  String get gardenPickTenancyTitle;

  /// No description provided for @workerNoPendingRemittance.
  ///
  /// In id, this message translates to:
  /// **'Belum ada nota kebun yang perlu disetor.'**
  String get workerNoPendingRemittance;

  /// No description provided for @plotNoReportToInspect.
  ///
  /// In id, this message translates to:
  /// **'Belum ada laporan penjualan untuk diperiksa.'**
  String get plotNoReportToInspect;

  /// No description provided for @evidencePhotoLoading.
  ///
  /// In id, this message translates to:
  /// **'Membuka foto…'**
  String get evidencePhotoLoading;

  /// No description provided for @evidencePhotoNeedsSignal.
  ///
  /// In id, this message translates to:
  /// **'Foto belum bisa dibuka. Coba lagi saat ada sinyal.'**
  String get evidencePhotoNeedsSignal;

  /// No description provided for @evidencePhotoNotSent.
  ///
  /// In id, this message translates to:
  /// **'Foto masih di HP pengirim dan belum terkirim.'**
  String get evidencePhotoNotSent;

  /// No description provided for @inspectReceiptPhotoLabel.
  ///
  /// In id, this message translates to:
  /// **'Foto nota'**
  String get inspectReceiptPhotoLabel;

  /// No description provided for @checkRemitTitle.
  ///
  /// In id, this message translates to:
  /// **'Cek uang masuk'**
  String get checkRemitTitle;

  /// No description provided for @checkRemitFrom.
  ///
  /// In id, this message translates to:
  /// **'Dari {worker}, {plot}'**
  String checkRemitFrom(String worker, String plot);

  /// No description provided for @checkRemitSentTransfer.
  ///
  /// In id, this message translates to:
  /// **'Ditransfer {date}'**
  String checkRemitSentTransfer(String date);

  /// No description provided for @checkRemitSentCash.
  ///
  /// In id, this message translates to:
  /// **'Dibayar tunai {date}'**
  String checkRemitSentCash(String date);

  /// No description provided for @checkRemitLoanPart.
  ///
  /// In id, this message translates to:
  /// **'Termasuk cicilan pinjaman {amount}'**
  String checkRemitLoanPart(String amount);

  /// No description provided for @checkRemitSalesTitle.
  ///
  /// In id, this message translates to:
  /// **'Untuk penjualan'**
  String get checkRemitSalesTitle;

  /// No description provided for @checkRemitProofLabel.
  ///
  /// In id, this message translates to:
  /// **'Bukti kirim'**
  String get checkRemitProofLabel;

  /// No description provided for @checkRemitNoProof.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada foto bukti kirim.'**
  String get checkRemitNoProof;

  /// No description provided for @checkRemitBankReminder.
  ///
  /// In id, this message translates to:
  /// **'Buka rekening Anda dulu. Apakah uangnya sudah masuk?'**
  String get checkRemitBankReminder;

  /// No description provided for @checkRemitCashReminder.
  ///
  /// In id, this message translates to:
  /// **'Apakah uang tunainya sudah Anda pegang?'**
  String get checkRemitCashReminder;

  /// No description provided for @checkRemitQuestionButton.
  ///
  /// In id, this message translates to:
  /// **'Belum masuk, tanyakan'**
  String get checkRemitQuestionButton;

  /// No description provided for @checkRemitQuestionTitle.
  ///
  /// In id, this message translates to:
  /// **'Tanyakan ke penggarap'**
  String get checkRemitQuestionTitle;

  /// No description provided for @checkRemitQuestionHint.
  ///
  /// In id, this message translates to:
  /// **'Misalnya: belum masuk sampai hari ini'**
  String get checkRemitQuestionHint;

  /// No description provided for @checkRemitReasonMissing.
  ///
  /// In id, this message translates to:
  /// **'Tulis dulu keterangannya.'**
  String get checkRemitReasonMissing;

  /// No description provided for @checkRemitReasonSave.
  ///
  /// In id, this message translates to:
  /// **'Simpan'**
  String get checkRemitReasonSave;

  /// No description provided for @checkRemitStatusSent.
  ///
  /// In id, this message translates to:
  /// **'Menunggu pemilik memeriksa uangnya'**
  String get checkRemitStatusSent;

  /// No description provided for @checkRemitStatusReceived.
  ///
  /// In id, this message translates to:
  /// **'Uang sudah diterima pemilik'**
  String get checkRemitStatusReceived;

  /// No description provided for @checkRemitStatusDisputed.
  ///
  /// In id, this message translates to:
  /// **'Pemilik bilang uangnya belum masuk'**
  String get checkRemitStatusDisputed;

  /// No description provided for @checkRemitStatusCancelled.
  ///
  /// In id, this message translates to:
  /// **'Setoran ini dibatalkan'**
  String get checkRemitStatusCancelled;

  /// No description provided for @checkRemitCancelExplain.
  ///
  /// In id, this message translates to:
  /// **'Salah isi? Batalkan lalu catat lagi.'**
  String get checkRemitCancelExplain;

  /// No description provided for @checkRemitCancelButton.
  ///
  /// In id, this message translates to:
  /// **'Batalkan setoran'**
  String get checkRemitCancelButton;

  /// No description provided for @checkRemitFailed.
  ///
  /// In id, this message translates to:
  /// **'Belum tersimpan. Coba sekali lagi.'**
  String get checkRemitFailed;

  /// No description provided for @checkRemitNotFound.
  ///
  /// In id, this message translates to:
  /// **'Setoran ini belum ada di HP Anda. Coba lagi saat ada sinyal.'**
  String get checkRemitNotFound;

  /// No description provided for @checkRemitCardTitle.
  ///
  /// In id, this message translates to:
  /// **'Cek uang masuk {amount}'**
  String checkRemitCardTitle(String amount);

  /// No description provided for @checkRemitCardCount.
  ///
  /// In id, this message translates to:
  /// **'{count} setoran menunggu Anda periksa'**
  String checkRemitCardCount(int count);

  /// No description provided for @photoTakenRetake.
  ///
  /// In id, this message translates to:
  /// **'Foto sudah diambil. Tekan untuk ganti'**
  String get photoTakenRetake;

  /// No description provided for @costAddWorker.
  ///
  /// In id, this message translates to:
  /// **'Tambah nama'**
  String get costAddWorker;

  /// No description provided for @costAllTitle.
  ///
  /// In id, this message translates to:
  /// **'Semua biaya'**
  String get costAllTitle;

  /// No description provided for @costAllowButton.
  ///
  /// In id, this message translates to:
  /// **'Izinkan'**
  String get costAllowButton;

  /// No description provided for @costAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah rupiah'**
  String get costAmountLabel;

  /// No description provided for @costAmountMissing.
  ///
  /// In id, this message translates to:
  /// **'Jumlah rupiah belum diisi.'**
  String get costAmountMissing;

  /// No description provided for @costAmountQuestion.
  ///
  /// In id, this message translates to:
  /// **'Berapa rupiah?'**
  String get costAmountQuestion;

  /// No description provided for @costApproveOtherShare.
  ///
  /// In id, this message translates to:
  /// **'Setujui dengan pembagian lain'**
  String get costApproveOtherShare;

  /// No description provided for @costArrivalButton.
  ///
  /// In id, this message translates to:
  /// **'Barang sudah datang'**
  String get costArrivalButton;

  /// No description provided for @costArrivalPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Foto barang yang datang'**
  String get costArrivalPhotoButton;

  /// No description provided for @costArrivalPhotoHint.
  ///
  /// In id, this message translates to:
  /// **'Jajarkan barangnya supaya bisa dihitung di foto.'**
  String get costArrivalPhotoHint;

  /// No description provided for @costArrivalPhotoLabel.
  ///
  /// In id, this message translates to:
  /// **'Foto barang datang'**
  String get costArrivalPhotoLabel;

  /// No description provided for @costArrivalPhotoMissing.
  ///
  /// In id, this message translates to:
  /// **'Foto barang belum diambil.'**
  String get costArrivalPhotoMissing;

  /// No description provided for @costArrivalQuestion.
  ///
  /// In id, this message translates to:
  /// **'Apakah {barang} datang semua?'**
  String costArrivalQuestion(String barang);

  /// No description provided for @costArrivalSave.
  ///
  /// In id, this message translates to:
  /// **'Semua datang'**
  String get costArrivalSave;

  /// No description provided for @costArrivalSaved.
  ///
  /// In id, this message translates to:
  /// **'Barang datang sudah dicatat.'**
  String get costArrivalSaved;

  /// No description provided for @costArrivedQuantityLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah yang datang'**
  String get costArrivedQuantityLabel;

  /// No description provided for @costArrivedQuantityMissing.
  ///
  /// In id, this message translates to:
  /// **'Jumlah yang datang belum diisi.'**
  String get costArrivedQuantityMissing;

  /// No description provided for @costAskPermissionButton.
  ///
  /// In id, this message translates to:
  /// **'Minta izin belanja'**
  String get costAskPermissionButton;

  /// No description provided for @costBearOwner.
  ///
  /// In id, this message translates to:
  /// **'Saya semua'**
  String get costBearOwner;

  /// No description provided for @costBearSplit.
  ///
  /// In id, this message translates to:
  /// **'Dibagi seperti hasil kebun'**
  String get costBearSplit;

  /// No description provided for @costBearWorker.
  ///
  /// In id, this message translates to:
  /// **'Penggarap semua'**
  String get costBearWorker;

  /// No description provided for @costBilledAbove.
  ///
  /// In id, this message translates to:
  /// **'Tagihan lebih besar dari hitungan. Pemilik akan ditanya soal ini.'**
  String get costBilledAbove;

  /// No description provided for @costBilledLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah yang ditagih'**
  String get costBilledLabel;

  /// No description provided for @costBilledQuestion.
  ///
  /// In id, this message translates to:
  /// **'Berapa yang ditagih?'**
  String get costBilledQuestion;

  /// No description provided for @costBudgetTitle.
  ///
  /// In id, this message translates to:
  /// **'Anggaran tahun ini'**
  String get costBudgetTitle;

  /// No description provided for @costCalculated.
  ///
  /// In id, this message translates to:
  /// **'Menurut hasil kerja: {jumlah}'**
  String costCalculated(String jumlah);

  /// No description provided for @costCancelButton.
  ///
  /// In id, this message translates to:
  /// **'Batalkan biaya'**
  String get costCancelButton;

  /// No description provided for @costCancelQuestion.
  ///
  /// In id, this message translates to:
  /// **'Batalkan biaya ini?'**
  String get costCancelQuestion;

  /// No description provided for @costCancelReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan dibatalkan'**
  String get costCancelReasonLabel;

  /// No description provided for @costCategoryChemical.
  ///
  /// In id, this message translates to:
  /// **'Obat'**
  String get costCategoryChemical;

  /// No description provided for @costCategoryTool.
  ///
  /// In id, this message translates to:
  /// **'Alat'**
  String get costCategoryTool;

  /// No description provided for @costCategoryTransport.
  ///
  /// In id, this message translates to:
  /// **'Ongkos angkut'**
  String get costCategoryTransport;

  /// No description provided for @costCategoryWage.
  ///
  /// In id, this message translates to:
  /// **'Upah kerja'**
  String get costCategoryWage;

  /// No description provided for @costCompleteButton.
  ///
  /// In id, this message translates to:
  /// **'Isi nota belanja'**
  String get costCompleteButton;

  /// No description provided for @costCompleteQuestion.
  ///
  /// In id, this message translates to:
  /// **'Berapa harga sebenarnya?'**
  String get costCompleteQuestion;

  /// No description provided for @costDenyButton.
  ///
  /// In id, this message translates to:
  /// **'Jangan dulu'**
  String get costDenyButton;

  /// No description provided for @costDenyQuestion.
  ///
  /// In id, this message translates to:
  /// **'Kenapa jangan dulu?'**
  String get costDenyQuestion;

  /// No description provided for @costDenyReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan untuk penggarap'**
  String get costDenyReasonLabel;

  /// No description provided for @costDetailButton.
  ///
  /// In id, this message translates to:
  /// **'Lihat foto dan rincian'**
  String get costDetailButton;

  /// No description provided for @costDuplicatePhotoQuestion.
  ///
  /// In id, this message translates to:
  /// **'Foto notanya sama dengan biaya lain. Apakah tercatat dua kali?'**
  String get costDuplicatePhotoQuestion;

  /// No description provided for @costEmptyHint.
  ///
  /// In id, this message translates to:
  /// **'Belum ada biaya. Tekan Catat biaya untuk mulai.'**
  String get costEmptyHint;

  /// No description provided for @costEstimateLabel.
  ///
  /// In id, this message translates to:
  /// **'Perkiraan harga'**
  String get costEstimateLabel;

  /// No description provided for @costEstimateWas.
  ///
  /// In id, this message translates to:
  /// **'Perkiraan {jumlah}'**
  String costEstimateWas(String jumlah);

  /// No description provided for @costHighPriceQuestion.
  ///
  /// In id, this message translates to:
  /// **'Harganya naik lebih dari 20% dari pembelian lalu. Apakah harganya memang naik?'**
  String get costHighPriceQuestion;

  /// No description provided for @costHowMuchWork.
  ///
  /// In id, this message translates to:
  /// **'Berapa banyak hasil kerjanya?'**
  String get costHowMuchWork;

  /// No description provided for @costInvestmentSwitch.
  ///
  /// In id, this message translates to:
  /// **'Untuk tanam ulang atau alat mahal'**
  String get costInvestmentSwitch;

  /// No description provided for @costLimitChange.
  ///
  /// In id, this message translates to:
  /// **'Ubah batas'**
  String get costLimitChange;

  /// No description provided for @costLimitForWorker.
  ///
  /// In id, this message translates to:
  /// **'Belanja di atas {jumlah} perlu izin dulu.'**
  String costLimitForWorker(String jumlah);

  /// No description provided for @costLimitNone.
  ///
  /// In id, this message translates to:
  /// **'Semua belanja boleh tanpa izin dulu. Pemilik tetap harus menyetujui.'**
  String get costLimitNone;

  /// No description provided for @costLimitNotice.
  ///
  /// In id, this message translates to:
  /// **'Belanja di atas {jumlah} perlu izin pemilik dulu.'**
  String costLimitNotice(String jumlah);

  /// No description provided for @costLimitQuestion.
  ///
  /// In id, this message translates to:
  /// **'Belanja di atas berapa perlu izin?'**
  String get costLimitQuestion;

  /// No description provided for @costLimitRemove.
  ///
  /// In id, this message translates to:
  /// **'Hapus batas'**
  String get costLimitRemove;

  /// No description provided for @costLimitSave.
  ///
  /// In id, this message translates to:
  /// **'Simpan batas'**
  String get costLimitSave;

  /// No description provided for @costLimitTitle.
  ///
  /// In id, this message translates to:
  /// **'Batas belanja'**
  String get costLimitTitle;

  /// No description provided for @costMismatchNoteLabel.
  ///
  /// In id, this message translates to:
  /// **'Apa yang berbeda?'**
  String get costMismatchNoteLabel;

  /// No description provided for @costMismatchNoteMissing.
  ///
  /// In id, this message translates to:
  /// **'Tulis apa yang berbeda.'**
  String get costMismatchNoteMissing;

  /// No description provided for @costMismatchSave.
  ///
  /// In id, this message translates to:
  /// **'Simpan, tidak sesuai'**
  String get costMismatchSave;

  /// No description provided for @costMismatchSwitch.
  ///
  /// In id, this message translates to:
  /// **'Tidak sesuai'**
  String get costMismatchSwitch;

  /// No description provided for @costMoreButton.
  ///
  /// In id, this message translates to:
  /// **'Tambah rincian lain'**
  String get costMoreButton;

  /// No description provided for @costMoreTitle.
  ///
  /// In id, this message translates to:
  /// **'Lainnya'**
  String get costMoreTitle;

  /// No description provided for @costNeedsAnswerTitle.
  ///
  /// In id, this message translates to:
  /// **'Menunggu jawaban Anda'**
  String get costNeedsAnswerTitle;

  /// No description provided for @costNeedsReceiptTitle.
  ///
  /// In id, this message translates to:
  /// **'Sudah diizinkan, isi notanya'**
  String get costNeedsReceiptTitle;

  /// No description provided for @costNextButton.
  ///
  /// In id, this message translates to:
  /// **'Lanjut'**
  String get costNextButton;

  /// No description provided for @costNoIdCard.
  ///
  /// In id, this message translates to:
  /// **'Cukup nama. Tidak perlu KTP.'**
  String get costNoIdCard;

  /// No description provided for @costNoPhotoAtAll.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada foto.'**
  String get costNoPhotoAtAll;

  /// No description provided for @costNoPhotoNote.
  ///
  /// In id, this message translates to:
  /// **'Tanpa nota juga bisa disimpan.'**
  String get costNoPhotoNote;

  /// No description provided for @costOtherButton.
  ///
  /// In id, this message translates to:
  /// **'Pakai yang saya tulis'**
  String get costOtherButton;

  /// No description provided for @costOtherLabel.
  ///
  /// In id, this message translates to:
  /// **'Tulis barang atau keperluannya'**
  String get costOtherLabel;

  /// No description provided for @costOtherMissing.
  ///
  /// In id, this message translates to:
  /// **'Tulis dulu barang atau keperluannya.'**
  String get costOtherMissing;

  /// No description provided for @costOwnerMayChange.
  ///
  /// In id, this message translates to:
  /// **'Pemilik bisa mengubah pembagian ini saat menyetujui.'**
  String get costOwnerMayChange;

  /// No description provided for @costPaidPer.
  ///
  /// In id, this message translates to:
  /// **'Dibayar per apa?'**
  String get costPaidPer;

  /// No description provided for @costPayDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal bayar'**
  String get costPayDateLabel;

  /// No description provided for @costPayerStoreDirect.
  ///
  /// In id, this message translates to:
  /// **'Saya bayar toko langsung'**
  String get costPayerStoreDirect;

  /// No description provided for @costPriceLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga per {satuan}'**
  String costPriceLabel(String satuan);

  /// No description provided for @costPriceMissing.
  ///
  /// In id, this message translates to:
  /// **'Harganya belum diisi.'**
  String get costPriceMissing;

  /// No description provided for @costProofQuestion.
  ///
  /// In id, this message translates to:
  /// **'Ada nota belanjanya?'**
  String get costProofQuestion;

  /// No description provided for @costQuantityInvalid.
  ///
  /// In id, this message translates to:
  /// **'Jumlah barang belum benar. Contoh: 10 atau 2,5.'**
  String get costQuantityInvalid;

  /// No description provided for @costQuantityLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah barang'**
  String get costQuantityLabel;

  /// No description provided for @costQuantityLine.
  ///
  /// In id, this message translates to:
  /// **'Jumlah barang: {barang}'**
  String costQuantityLine(String barang);

  /// No description provided for @costRateAdd.
  ///
  /// In id, this message translates to:
  /// **'Tambah tarif'**
  String get costRateAdd;

  /// No description provided for @costRateAgreeButton.
  ///
  /// In id, this message translates to:
  /// **'Saya setuju tarif ini'**
  String get costRateAgreeButton;

  /// No description provided for @costRateAgreed.
  ///
  /// In id, this message translates to:
  /// **'Penggarap sudah setuju.'**
  String get costRateAgreed;

  /// No description provided for @costRateFrom.
  ///
  /// In id, this message translates to:
  /// **'Berlaku mulai {tanggal}'**
  String costRateFrom(String tanggal);

  /// No description provided for @costRateFromLabel.
  ///
  /// In id, this message translates to:
  /// **'Berlaku mulai'**
  String get costRateFromLabel;

  /// No description provided for @costRateNotAgreed.
  ///
  /// In id, this message translates to:
  /// **'Menunggu persetujuan penggarap.'**
  String get costRateNotAgreed;

  /// No description provided for @costRatePer.
  ///
  /// In id, this message translates to:
  /// **'{harga} per {satuan}'**
  String costRatePer(String harga, String satuan);

  /// No description provided for @costRateQuestion.
  ///
  /// In id, this message translates to:
  /// **'Berapa tarif yang disepakati?'**
  String get costRateQuestion;

  /// No description provided for @costRateSave.
  ///
  /// In id, this message translates to:
  /// **'Simpan tarif'**
  String get costRateSave;

  /// No description provided for @costRateSaved.
  ///
  /// In id, this message translates to:
  /// **'Tarif tersimpan.'**
  String get costRateSaved;

  /// No description provided for @costRatesEmpty.
  ///
  /// In id, this message translates to:
  /// **'Pemilik belum mengisi tarif.'**
  String get costRatesEmpty;

  /// No description provided for @costRatesEmptyOwner.
  ///
  /// In id, this message translates to:
  /// **'Belum ada tarif. Tanyakan harga setempat, lalu isi di sini.'**
  String get costRatesEmptyOwner;

  /// No description provided for @costRatesListTitle.
  ///
  /// In id, this message translates to:
  /// **'Tarif kerja'**
  String get costRatesListTitle;

  /// No description provided for @costRatesTitle.
  ///
  /// In id, this message translates to:
  /// **'Tarif kerja dan batas belanja'**
  String get costRatesTitle;

  /// No description provided for @costReasonGiven.
  ///
  /// In id, this message translates to:
  /// **'Alasan: {alasan}'**
  String costReasonGiven(String alasan);

  /// No description provided for @costReasonMissing.
  ///
  /// In id, this message translates to:
  /// **'Alasannya belum diisi.'**
  String get costReasonMissing;

  /// No description provided for @costReceiptPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Foto nota belanja'**
  String get costReceiptPhotoButton;

  /// No description provided for @costReceiptPhotoLabel.
  ///
  /// In id, this message translates to:
  /// **'Foto nota'**
  String get costReceiptPhotoLabel;

  /// No description provided for @costReceiptPhotoMissing.
  ///
  /// In id, this message translates to:
  /// **'Foto nota belum diambil.'**
  String get costReceiptPhotoMissing;

  /// No description provided for @costRecordButton.
  ///
  /// In id, this message translates to:
  /// **'Catat biaya'**
  String get costRecordButton;

  /// No description provided for @costRejectQuestion.
  ///
  /// In id, this message translates to:
  /// **'Tolak biaya ini?'**
  String get costRejectQuestion;

  /// No description provided for @costRemoveWorker.
  ///
  /// In id, this message translates to:
  /// **'Hapus nama'**
  String get costRemoveWorker;

  /// No description provided for @costRequestQuestion.
  ///
  /// In id, this message translates to:
  /// **'Mau belanja apa?'**
  String get costRequestQuestion;

  /// No description provided for @costRequestSend.
  ///
  /// In id, this message translates to:
  /// **'Kirim permintaan izin'**
  String get costRequestSend;

  /// No description provided for @costRequestSent.
  ///
  /// In id, this message translates to:
  /// **'Permintaan izin tersimpan. Dikirim saat ada sinyal.'**
  String get costRequestSent;

  /// No description provided for @costSaveFailed.
  ///
  /// In id, this message translates to:
  /// **'Belum tersimpan. Coba sekali lagi.'**
  String get costSaveFailed;

  /// No description provided for @costSavedMessage.
  ///
  /// In id, this message translates to:
  /// **'Biaya tersimpan di HP. Dikirim saat ada sinyal.'**
  String get costSavedMessage;

  /// No description provided for @costShareForOwner.
  ///
  /// In id, this message translates to:
  /// **'Anda menanggung {pemilik}, penggarap {penggarap}.'**
  String costShareForOwner(String pemilik, String penggarap);

  /// No description provided for @costShareForWorker.
  ///
  /// In id, this message translates to:
  /// **'Pemilik menanggung {pemilik}, Anda {penggarap}.'**
  String costShareForWorker(String pemilik, String penggarap);

  /// No description provided for @costSplitButton.
  ///
  /// In id, this message translates to:
  /// **'Nota ini untuk beberapa kebun'**
  String get costSplitButton;

  /// No description provided for @costSplitMismatch.
  ///
  /// In id, this message translates to:
  /// **'Jumlah semua kebun harus {jumlah}.'**
  String costSplitMismatch(String jumlah);

  /// No description provided for @costSplitOnlyOne.
  ///
  /// In id, this message translates to:
  /// **'Anda baru punya satu kebun di aplikasi ini.'**
  String get costSplitOnlyOne;

  /// No description provided for @costSplitTitle.
  ///
  /// In id, this message translates to:
  /// **'Untuk kebun mana saja?'**
  String get costSplitTitle;

  /// No description provided for @costStageAsking.
  ///
  /// In id, this message translates to:
  /// **'Menunggu izin pemilik'**
  String get costStageAsking;

  /// No description provided for @costStageCancelled.
  ///
  /// In id, this message translates to:
  /// **'Dibatalkan'**
  String get costStageCancelled;

  /// No description provided for @costStageDenied.
  ///
  /// In id, this message translates to:
  /// **'Belum diizinkan'**
  String get costStageDenied;

  /// No description provided for @costStageGranted.
  ///
  /// In id, this message translates to:
  /// **'Boleh dibeli'**
  String get costStageGranted;

  /// No description provided for @costStatePhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Foto keadaannya'**
  String get costStatePhotoButton;

  /// No description provided for @costStatePhotoLabel.
  ///
  /// In id, this message translates to:
  /// **'Foto keadaan'**
  String get costStatePhotoLabel;

  /// No description provided for @costStatePhotoMissing.
  ///
  /// In id, this message translates to:
  /// **'Foto keadaannya belum diambil.'**
  String get costStatePhotoMissing;

  /// No description provided for @costUnitHectare.
  ///
  /// In id, this message translates to:
  /// **'hektare'**
  String get costUnitHectare;

  /// No description provided for @costUnitKg.
  ///
  /// In id, this message translates to:
  /// **'kg'**
  String get costUnitKg;

  /// No description provided for @costUnitLabel.
  ///
  /// In id, this message translates to:
  /// **'Satuan'**
  String get costUnitLabel;

  /// No description provided for @costUnitPersonDay.
  ///
  /// In id, this message translates to:
  /// **'orang per hari'**
  String get costUnitPersonDay;

  /// No description provided for @costUnitTree.
  ///
  /// In id, this message translates to:
  /// **'pohon'**
  String get costUnitTree;

  /// No description provided for @costUrgentReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Kalau mendesak, tulis alasannya'**
  String get costUrgentReasonLabel;

  /// No description provided for @costUrgentReasonMissing.
  ///
  /// In id, this message translates to:
  /// **'Minta izin dulu, atau tulis alasan mendesaknya.'**
  String get costUrgentReasonMissing;

  /// No description provided for @costUseDateHelper.
  ///
  /// In id, this message translates to:
  /// **'Kosongkan bila barangnya belum dipakai.'**
  String get costUseDateHelper;

  /// No description provided for @costUseDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal dipakai'**
  String get costUseDateLabel;

  /// No description provided for @costWageSave.
  ///
  /// In id, this message translates to:
  /// **'Simpan upah'**
  String get costWageSave;

  /// No description provided for @costWhatQuestion.
  ///
  /// In id, this message translates to:
  /// **'Beli apa?'**
  String get costWhatQuestion;

  /// No description provided for @costWhoBears.
  ///
  /// In id, this message translates to:
  /// **'Siapa yang menanggung?'**
  String get costWhoBears;

  /// No description provided for @costWhoWorked.
  ///
  /// In id, this message translates to:
  /// **'Siapa yang bekerja?'**
  String get costWhoWorked;

  /// No description provided for @costWorkAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Jumlah hasil kerja'**
  String get costWorkAmountLabel;

  /// No description provided for @costWorkAmountMissing.
  ///
  /// In id, this message translates to:
  /// **'Jumlah hasil kerja belum diisi.'**
  String get costWorkAmountMissing;

  /// No description provided for @costWorkDate.
  ///
  /// In id, this message translates to:
  /// **'Tanggal kerja'**
  String get costWorkDate;

  /// No description provided for @costWorkNameLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama pekerjaan, misalnya semprot'**
  String get costWorkNameLabel;

  /// No description provided for @costWorkNameMissing.
  ///
  /// In id, this message translates to:
  /// **'Nama pekerjaan belum diisi.'**
  String get costWorkNameMissing;

  /// No description provided for @costWorkPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Foto saat bekerja'**
  String get costWorkPhotoButton;

  /// No description provided for @costWorkPhotoMissing.
  ///
  /// In id, this message translates to:
  /// **'Foto saat bekerja belum diambil.'**
  String get costWorkPhotoMissing;

  /// No description provided for @costWorkQuestion.
  ///
  /// In id, this message translates to:
  /// **'Upah untuk kerja apa?'**
  String get costWorkQuestion;

  /// No description provided for @costWorkerDays.
  ///
  /// In id, this message translates to:
  /// **'Hari'**
  String get costWorkerDays;

  /// No description provided for @costWorkerLine.
  ///
  /// In id, this message translates to:
  /// **'{nama}, {hari} hari'**
  String costWorkerLine(String nama, int hari);

  /// No description provided for @costWorkerName.
  ///
  /// In id, this message translates to:
  /// **'Nama'**
  String get costWorkerName;

  /// No description provided for @costWorkersMissing.
  ///
  /// In id, this message translates to:
  /// **'Isi nama dan jumlah hari tiap orang.'**
  String get costWorkersMissing;

  /// No description provided for @costWorkersTitle.
  ///
  /// In id, this message translates to:
  /// **'Yang bekerja'**
  String get costWorkersTitle;

  /// No description provided for @budgetUsedSentence.
  ///
  /// In id, this message translates to:
  /// **'Sudah terpakai {terpakai} dari {rencana}.'**
  String budgetUsedSentence(String terpakai, String rencana);

  /// No description provided for @budgetNotSetSentence.
  ///
  /// In id, this message translates to:
  /// **'Sudah terpakai {terpakai}. Anggaran belum diisi.'**
  String budgetNotSetSentence(String terpakai);

  /// No description provided for @budgetSetButton.
  ///
  /// In id, this message translates to:
  /// **'Atur anggaran'**
  String get budgetSetButton;

  /// No description provided for @budgetSetQuestion.
  ///
  /// In id, this message translates to:
  /// **'Berapa anggaran setahun?'**
  String get budgetSetQuestion;

  /// No description provided for @budgetCategoryLabel.
  ///
  /// In id, this message translates to:
  /// **'Untuk apa?'**
  String get budgetCategoryLabel;

  /// No description provided for @budgetAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Anggaran setahun'**
  String get budgetAmountLabel;

  /// No description provided for @budgetSave.
  ///
  /// In id, this message translates to:
  /// **'Simpan anggaran'**
  String get budgetSave;

  /// No description provided for @budgetSaved.
  ///
  /// In id, this message translates to:
  /// **'Anggaran tersimpan.'**
  String get budgetSaved;

  /// No description provided for @pointAdd.
  ///
  /// In id, this message translates to:
  /// **'Tambah titik'**
  String get pointAdd;

  /// No description provided for @pointAddHint.
  ///
  /// In id, this message translates to:
  /// **'Pasang papan nomor di pohon, lalu tekan simpan di sebelahnya.'**
  String get pointAddHint;

  /// No description provided for @pointAddQuestion.
  ///
  /// In id, this message translates to:
  /// **'Nomor berapa di papannya?'**
  String get pointAddQuestion;

  /// No description provided for @pointAnswerSaved.
  ///
  /// In id, this message translates to:
  /// **'Tersimpan di HP. Dikirim saat ada sinyal.'**
  String get pointAnswerSaved;

  /// No description provided for @pointAskButton.
  ///
  /// In id, this message translates to:
  /// **'Tanyakan'**
  String get pointAskButton;

  /// No description provided for @pointAskLabel.
  ///
  /// In id, this message translates to:
  /// **'Pertanyaan Anda'**
  String get pointAskLabel;

  /// No description provided for @pointAskMissing.
  ///
  /// In id, this message translates to:
  /// **'Tulis dulu pertanyaannya.'**
  String get pointAskMissing;

  /// No description provided for @pointAskSend.
  ///
  /// In id, this message translates to:
  /// **'Kirim pertanyaan'**
  String get pointAskSend;

  /// No description provided for @pointAskTitle.
  ///
  /// In id, this message translates to:
  /// **'Apa yang ingin ditanyakan?'**
  String get pointAskTitle;

  /// No description provided for @pointBoardMissing.
  ///
  /// In id, this message translates to:
  /// **'Papan tidak ada atau tidak terbaca'**
  String get pointBoardMissing;

  /// No description provided for @pointCannotReachButton.
  ///
  /// In id, this message translates to:
  /// **'Tidak bisa ke titik ini'**
  String get pointCannotReachButton;

  /// No description provided for @pointCannotReachQuestion.
  ///
  /// In id, this message translates to:
  /// **'Kenapa tidak bisa ke sana?'**
  String get pointCannotReachQuestion;

  /// No description provided for @pointDangerous.
  ///
  /// In id, this message translates to:
  /// **'Berbahaya'**
  String get pointDangerous;

  /// No description provided for @pointDeadline.
  ///
  /// In id, this message translates to:
  /// **'Paling lambat {tanggal}'**
  String pointDeadline(String tanggal);

  /// No description provided for @pointFirstPhoto.
  ///
  /// In id, this message translates to:
  /// **'Ini foto pertama dari titik ini.'**
  String get pointFirstPhoto;

  /// No description provided for @pointFlooded.
  ///
  /// In id, this message translates to:
  /// **'Terendam air'**
  String get pointFlooded;

  /// No description provided for @pointGoodButton.
  ///
  /// In id, this message translates to:
  /// **'Baik'**
  String get pointGoodButton;

  /// No description provided for @pointLocationFound.
  ///
  /// In id, this message translates to:
  /// **'Lokasi titik ikut disimpan.'**
  String get pointLocationFound;

  /// No description provided for @pointLocationNone.
  ///
  /// In id, this message translates to:
  /// **'Lokasi tidak terbaca. Nomornya tetap bisa disimpan.'**
  String get pointLocationNone;

  /// No description provided for @pointMissedLine.
  ///
  /// In id, this message translates to:
  /// **'Titik {nomor} belum difoto sampai {tanggal}. Ada kendala apa?'**
  String pointMissedLine(int nomor, String tanggal);

  /// No description provided for @pointNeedsBoard.
  ///
  /// In id, this message translates to:
  /// **'Papannya perlu dipasang lagi.'**
  String get pointNeedsBoard;

  /// No description provided for @pointNewPhoto.
  ///
  /// In id, this message translates to:
  /// **'Foto baru, {tanggal}'**
  String pointNewPhoto(String tanggal);

  /// No description provided for @pointNoLocation.
  ///
  /// In id, this message translates to:
  /// **'Lokasinya belum tersimpan.'**
  String get pointNoLocation;

  /// No description provided for @pointNotProof.
  ///
  /// In id, this message translates to:
  /// **'Foto ini menunjukkan keadaan kebun. Foto tidak bisa memastikan jumlah pupuk.'**
  String get pointNotProof;

  /// No description provided for @pointNotReviewed.
  ///
  /// In id, this message translates to:
  /// **'Belum dilihat'**
  String get pointNotReviewed;

  /// No description provided for @pointNumber.
  ///
  /// In id, this message translates to:
  /// **'Titik nomor {nomor}'**
  String pointNumber(int nomor);

  /// No description provided for @pointNumberLabel.
  ///
  /// In id, this message translates to:
  /// **'Nomor papan'**
  String get pointNumberLabel;

  /// No description provided for @pointNumberMissing.
  ///
  /// In id, this message translates to:
  /// **'Nomor papan belum diisi.'**
  String get pointNumberMissing;

  /// No description provided for @pointNumberUsed.
  ///
  /// In id, this message translates to:
  /// **'Nomor {nomor} sudah dipakai. Pilih nomor lain.'**
  String pointNumberUsed(int nomor);

  /// No description provided for @pointOldPhoto.
  ///
  /// In id, this message translates to:
  /// **'Foto sebelumnya'**
  String get pointOldPhoto;

  /// No description provided for @pointOldPhotoOn.
  ///
  /// In id, this message translates to:
  /// **'Foto sebelumnya, {tanggal}'**
  String pointOldPhotoOn(String tanggal);

  /// No description provided for @pointPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Ambil foto titik'**
  String get pointPhotoButton;

  /// No description provided for @pointPhotoHint.
  ///
  /// In id, this message translates to:
  /// **'Nomor papannya harus terlihat di foto.'**
  String get pointPhotoHint;

  /// No description provided for @pointPhotoMissing.
  ///
  /// In id, this message translates to:
  /// **'Foto titik belum diambil.'**
  String get pointPhotoMissing;

  /// No description provided for @pointPhotoQuestion.
  ///
  /// In id, this message translates to:
  /// **'Pergi ke papan nomor ini'**
  String get pointPhotoQuestion;

  /// No description provided for @pointPhotoSave.
  ///
  /// In id, this message translates to:
  /// **'Simpan foto titik'**
  String get pointPhotoSave;

  /// No description provided for @pointPhotoTitle.
  ///
  /// In id, this message translates to:
  /// **'Foto titik'**
  String get pointPhotoTitle;

  /// No description provided for @pointRemoveBody.
  ///
  /// In id, this message translates to:
  /// **'Titik ini tidak akan diminta lagi. Foto lamanya tetap ada.'**
  String get pointRemoveBody;

  /// No description provided for @pointRemoveButton.
  ///
  /// In id, this message translates to:
  /// **'Berhenti pakai titik ini'**
  String get pointRemoveButton;

  /// No description provided for @pointRemoveQuestion.
  ///
  /// In id, this message translates to:
  /// **'Berhenti pakai titik nomor {nomor}?'**
  String pointRemoveQuestion(int nomor);

  /// No description provided for @pointReviewSaved.
  ///
  /// In id, this message translates to:
  /// **'Jawaban Anda tersimpan.'**
  String get pointReviewSaved;

  /// No description provided for @pointReviewed.
  ///
  /// In id, this message translates to:
  /// **'Sudah dilihat'**
  String get pointReviewed;

  /// No description provided for @pointSave.
  ///
  /// In id, this message translates to:
  /// **'Simpan titik'**
  String get pointSave;

  /// No description provided for @pointSaved.
  ///
  /// In id, this message translates to:
  /// **'Titik nomor {nomor} tersimpan.'**
  String pointSaved(int nomor);

  /// No description provided for @pointTreeHint.
  ///
  /// In id, this message translates to:
  /// **'Foto pohonnya saja. Pemilik akan tahu papannya hilang.'**
  String get pointTreeHint;

  /// No description provided for @pointTreePhotoMissing.
  ///
  /// In id, this message translates to:
  /// **'Foto pohonnya belum diambil.'**
  String get pointTreePhotoMissing;

  /// No description provided for @pointsBoards.
  ///
  /// In id, this message translates to:
  /// **'Papan nomor: {jumlah}'**
  String pointsBoards(int jumlah);

  /// No description provided for @pointsMissed.
  ///
  /// In id, this message translates to:
  /// **'Terlewat'**
  String get pointsMissed;

  /// No description provided for @pointsNothingToDo.
  ///
  /// In id, this message translates to:
  /// **'Belum ada titik yang perlu difoto.'**
  String get pointsNothingToDo;

  /// No description provided for @pointsPhotos.
  ///
  /// In id, this message translates to:
  /// **'Foto dari titik'**
  String get pointsPhotos;

  /// No description provided for @pointsSuggestion.
  ///
  /// In id, this message translates to:
  /// **'Sebaiknya ada {jumlah} titik: 3 di dalam, 2 di batas, 1 di tempat kumpul hasil.'**
  String pointsSuggestion(int jumlah);

  /// No description provided for @pointsTitle.
  ///
  /// In id, this message translates to:
  /// **'Titik kebun'**
  String get pointsTitle;

  /// No description provided for @pointsToPhotograph.
  ///
  /// In id, this message translates to:
  /// **'Perlu difoto'**
  String get pointsToPhotograph;

  /// No description provided for @pointsUnreachable.
  ///
  /// In id, this message translates to:
  /// **'Tidak bisa didatangi'**
  String get pointsUnreachable;

  /// No description provided for @pointsWaiting.
  ///
  /// In id, this message translates to:
  /// **'Menunggu foto'**
  String get pointsWaiting;

  /// No description provided for @toolAdd.
  ///
  /// In id, this message translates to:
  /// **'Tambah alat'**
  String get toolAdd;

  /// No description provided for @toolAddQuestion.
  ///
  /// In id, this message translates to:
  /// **'Alat apa yang dititipkan?'**
  String get toolAddQuestion;

  /// No description provided for @toolBroken.
  ///
  /// In id, this message translates to:
  /// **'Rusak'**
  String get toolBroken;

  /// No description provided for @toolCheckButton.
  ///
  /// In id, this message translates to:
  /// **'Cek alat ini'**
  String get toolCheckButton;

  /// No description provided for @toolCheckQuestion.
  ///
  /// In id, this message translates to:
  /// **'Bagaimana keadaan alat ini?'**
  String get toolCheckQuestion;

  /// No description provided for @toolCheckSave.
  ///
  /// In id, this message translates to:
  /// **'Simpan keadaan alat'**
  String get toolCheckSave;

  /// No description provided for @toolLastChecked.
  ///
  /// In id, this message translates to:
  /// **'Terakhir dicek {tanggal}'**
  String toolLastChecked(String tanggal);

  /// No description provided for @toolLost.
  ///
  /// In id, this message translates to:
  /// **'Hilang'**
  String get toolLost;

  /// No description provided for @toolNameLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama alat, misalnya mesin potong rumput'**
  String get toolNameLabel;

  /// No description provided for @toolNameMissing.
  ///
  /// In id, this message translates to:
  /// **'Nama alat belum diisi.'**
  String get toolNameMissing;

  /// No description provided for @toolNeverChecked.
  ///
  /// In id, this message translates to:
  /// **'Belum pernah dicek'**
  String get toolNeverChecked;

  /// No description provided for @toolPhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Foto alat'**
  String get toolPhotoButton;

  /// No description provided for @toolPhotoMissing.
  ///
  /// In id, this message translates to:
  /// **'Foto alat belum diambil.'**
  String get toolPhotoMissing;

  /// No description provided for @toolPresent.
  ///
  /// In id, this message translates to:
  /// **'Ada dan bisa dipakai'**
  String get toolPresent;

  /// No description provided for @toolPurchaseTitle.
  ///
  /// In id, this message translates to:
  /// **'Dibeli dengan biaya yang mana?'**
  String get toolPurchaseTitle;

  /// No description provided for @toolReplaceButton.
  ///
  /// In id, this message translates to:
  /// **'Catat alat pengganti'**
  String get toolReplaceButton;

  /// No description provided for @toolReplaceQuestion.
  ///
  /// In id, this message translates to:
  /// **'Apa pengganti {alat}?'**
  String toolReplaceQuestion(String alat);

  /// No description provided for @toolReplaces.
  ///
  /// In id, this message translates to:
  /// **'Pengganti {alat} yang lama'**
  String toolReplaces(String alat);

  /// No description provided for @toolReturned.
  ///
  /// In id, this message translates to:
  /// **'Sudah dikembalikan'**
  String get toolReturned;

  /// No description provided for @toolSave.
  ///
  /// In id, this message translates to:
  /// **'Simpan alat'**
  String get toolSave;

  /// No description provided for @toolSaved.
  ///
  /// In id, this message translates to:
  /// **'Alat tersimpan.'**
  String get toolSaved;

  /// No description provided for @toolsDue.
  ///
  /// In id, this message translates to:
  /// **'{jumlah} alat perlu dicek dan difoto lagi.'**
  String toolsDue(int jumlah);

  /// No description provided for @toolsEmptyOwner.
  ///
  /// In id, this message translates to:
  /// **'Belum ada alat. Catat alat milik Anda yang dititipkan.'**
  String get toolsEmptyOwner;

  /// No description provided for @toolsEmptyWorker.
  ///
  /// In id, this message translates to:
  /// **'Belum ada alat yang dititipkan.'**
  String get toolsEmptyWorker;

  /// No description provided for @toolsTitle.
  ///
  /// In id, this message translates to:
  /// **'Daftar alat'**
  String get toolsTitle;

  /// No description provided for @gardenHarvestPhotoTitle.
  ///
  /// In id, this message translates to:
  /// **'Foto hasil panennya'**
  String get gardenHarvestPhotoTitle;

  /// No description provided for @gardenHarvestPhotoTimeHint.
  ///
  /// In id, this message translates to:
  /// **'Jam ikut tersimpan. Pemilik kebun bisa melihatnya.'**
  String get gardenHarvestPhotoTimeHint;

  /// No description provided for @gardenHarvestReadyTitle.
  ///
  /// In id, this message translates to:
  /// **'Fotonya sudah jelas?'**
  String get gardenHarvestReadyTitle;

  /// No description provided for @gardenHarvestMoreTitle.
  ///
  /// In id, this message translates to:
  /// **'Isi beratnya juga'**
  String get gardenHarvestMoreTitle;

  /// No description provided for @gardenOptionalHint.
  ///
  /// In id, this message translates to:
  /// **'Boleh dilewati'**
  String get gardenOptionalHint;

  /// No description provided for @gardenHarvestHeldToggle.
  ///
  /// In id, this message translates to:
  /// **'Belum mau dijual dulu'**
  String get gardenHarvestHeldToggle;

  /// No description provided for @gardenHarvestLostButton.
  ///
  /// In id, this message translates to:
  /// **'Hasilnya hilang di jalan?'**
  String get gardenHarvestLostButton;

  /// No description provided for @gardenHarvestLostTitle.
  ///
  /// In id, this message translates to:
  /// **'Apa yang terjadi?'**
  String get gardenHarvestLostTitle;

  /// No description provided for @gardenHarvestLostHint.
  ///
  /// In id, this message translates to:
  /// **'Foto atau ceritanya wajib diisi. Pemilik kebun akan melihatnya.'**
  String get gardenHarvestLostHint;

  /// No description provided for @gardenHarvestUseCameraButton.
  ///
  /// In id, this message translates to:
  /// **'Kembali ke foto'**
  String get gardenHarvestUseCameraButton;

  /// No description provided for @gardenWeightUnreadableError.
  ///
  /// In id, this message translates to:
  /// **'Beratnya belum terbaca. Contoh: 52,4'**
  String get gardenWeightUnreadableError;

  /// No description provided for @gardenUnitsUnreadableError.
  ///
  /// In id, this message translates to:
  /// **'Jumlah keping atau tandan harus angka.'**
  String get gardenUnitsUnreadableError;

  /// No description provided for @gardenSaleNumbersTitle.
  ///
  /// In id, this message translates to:
  /// **'Berapa angka di nota?'**
  String get gardenSaleNumbersTitle;

  /// No description provided for @gardenSalePhotoOptionalHint.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada nota? Lewati saja, nanti pemilik memeriksanya.'**
  String get gardenSalePhotoOptionalHint;

  /// No description provided for @gardenSaleDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal jual'**
  String get gardenSaleDateLabel;

  /// No description provided for @gardenPriceEmptyHint.
  ///
  /// In id, this message translates to:
  /// **'Kosongkan bila harganya belum keluar'**
  String get gardenPriceEmptyHint;

  /// No description provided for @gardenSaleCollectorMissingError.
  ///
  /// In id, this message translates to:
  /// **'Isi nama pengepulnya dulu.'**
  String get gardenSaleCollectorMissingError;

  /// No description provided for @gardenSaleWeightMissingError.
  ///
  /// In id, this message translates to:
  /// **'Isi berat bersihnya dulu. Contoh: 52,4'**
  String get gardenSaleWeightMissingError;

  /// No description provided for @gardenSaleDeductionUnreadableError.
  ///
  /// In id, this message translates to:
  /// **'Potongan beratnya belum terbaca. Contoh: 2,5'**
  String get gardenSaleDeductionUnreadableError;

  /// No description provided for @gardenSaleOtherTitle.
  ///
  /// In id, this message translates to:
  /// **'Ada yang lain di nota?'**
  String get gardenSaleOtherTitle;

  /// No description provided for @gardenSaleOtherHint.
  ///
  /// In id, this message translates to:
  /// **'Ongkos, bonus, potongan, atau mutu'**
  String get gardenSaleOtherHint;

  /// No description provided for @gardenAdjustmentCostOption.
  ///
  /// In id, this message translates to:
  /// **'Ongkos'**
  String get gardenAdjustmentCostOption;

  /// No description provided for @gardenAdjustmentBonusOption.
  ///
  /// In id, this message translates to:
  /// **'Bonus'**
  String get gardenAdjustmentBonusOption;

  /// No description provided for @gardenCalculationMatchLabel.
  ///
  /// In id, this message translates to:
  /// **'Hitungan di nota ini cocok.'**
  String get gardenCalculationMatchLabel;

  /// No description provided for @gardenSaleNextButton.
  ///
  /// In id, this message translates to:
  /// **'Lanjut'**
  String get gardenSaleNextButton;

  /// No description provided for @gardenSaleSplitTitle.
  ///
  /// In id, this message translates to:
  /// **'Berapa kilo dari tiap kebun?'**
  String get gardenSaleSplitTitle;

  /// No description provided for @gardenSaleConfirmTitle.
  ///
  /// In id, this message translates to:
  /// **'Sudah benar?'**
  String get gardenSaleConfirmTitle;

  /// No description provided for @gardenSaleWorkerShareLabel.
  ///
  /// In id, this message translates to:
  /// **'Untuk Anda'**
  String get gardenSaleWorkerShareLabel;

  /// No description provided for @gardenSaleOwnerShareLabel.
  ///
  /// In id, this message translates to:
  /// **'Untuk pemilik {plot}'**
  String gardenSaleOwnerShareLabel(String plot);

  /// No description provided for @gardenSplitShortLabel.
  ///
  /// In id, this message translates to:
  /// **'Masih kurang {kg}'**
  String gardenSplitShortLabel(String kg);

  /// No description provided for @gardenSplitOverLabel.
  ///
  /// In id, this message translates to:
  /// **'Kelebihan {kg}'**
  String gardenSplitOverLabel(String kg);

  /// No description provided for @gardenSplitRestLabel.
  ///
  /// In id, this message translates to:
  /// **'Sisanya {kg} dari kebun lain'**
  String gardenSplitRestLabel(String kg);

  /// No description provided for @gardenSplitExactLabel.
  ///
  /// In id, this message translates to:
  /// **'Pas {kg}'**
  String gardenSplitExactLabel(String kg);

  /// No description provided for @gardenCalculationMismatchHint.
  ///
  /// In id, this message translates to:
  /// **'Hitungan tidak cocok. Periksa lagi berat, harga, dan totalnya.'**
  String get gardenCalculationMismatchHint;

  /// No description provided for @correctionWeightSectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Berat tiap timbangan'**
  String get correctionWeightSectionTitle;

  /// No description provided for @correctionWeightFieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Timbangan {number}, {quality} (kg kotor)'**
  String correctionWeightFieldLabel(int number, String quality);

  /// No description provided for @correctionMemberChangedNote.
  ///
  /// In id, this message translates to:
  /// **'Uang yang sudah dibayar untuk nota ini menjadi titipan {member}. Bila nota ini terhubung ke kebun, hubungkan lagi dari nota yang baru.'**
  String correctionMemberChangedNote(String member);

  /// No description provided for @correctionNothingChangedError.
  ///
  /// In id, this message translates to:
  /// **'Belum ada yang diubah. Ubah anggota, berat, atau harganya dulu.'**
  String get correctionNothingChangedError;

  /// No description provided for @correctionFailedError.
  ///
  /// In id, this message translates to:
  /// **'Koreksi belum bisa disimpan. Periksa lagi berat, tara, dan harganya.'**
  String get correctionFailedError;

  /// No description provided for @correctionAlreadyCorrectedError.
  ///
  /// In id, this message translates to:
  /// **'Nota ini sudah dikoreksi atau dibatalkan dari HP lain.'**
  String get correctionAlreadyCorrectedError;

  /// No description provided for @orphanPaymentBanner.
  ///
  /// In id, this message translates to:
  /// **'Nota ini sudah dibatalkan, tetapi {amount} terlanjur dibayar dari HP {device}.'**
  String orphanPaymentBanner(String amount, String device);

  /// No description provided for @orphanPaymentToDepositButton.
  ///
  /// In id, this message translates to:
  /// **'Jadikan titipan anggota'**
  String get orphanPaymentToDepositButton;

  /// No description provided for @orphanPaymentReason.
  ///
  /// In id, this message translates to:
  /// **'Dibayar setelah nota dibatalkan'**
  String get orphanPaymentReason;

  /// No description provided for @gardenQualityUnripe.
  ///
  /// In id, this message translates to:
  /// **'Buah mentah'**
  String get gardenQualityUnripe;

  /// No description provided for @gardenScalePhotoButton.
  ///
  /// In id, this message translates to:
  /// **'Foto layar timbangan'**
  String get gardenScalePhotoButton;

  /// No description provided for @gardenScalePhotoHint.
  ///
  /// In id, this message translates to:
  /// **'Tidak wajib. Pemilik kebun lebih mudah percaya bila angkanya terlihat.'**
  String get gardenScalePhotoHint;

  /// No description provided for @gardenScalePhotoAttached.
  ///
  /// In id, this message translates to:
  /// **'Foto timbangan sudah ada'**
  String get gardenScalePhotoAttached;

  /// No description provided for @gardenHarvestStateHeldLabel.
  ///
  /// In id, this message translates to:
  /// **'Ditahan, belum mau dijual'**
  String get gardenHarvestStateHeldLabel;

  /// No description provided for @gardenHarvestStateLostLabel.
  ///
  /// In id, this message translates to:
  /// **'Dilaporkan hilang'**
  String get gardenHarvestStateLostLabel;

  /// No description provided for @gardenHarvestStateSaveButton.
  ///
  /// In id, this message translates to:
  /// **'Simpan'**
  String get gardenHarvestStateSaveButton;

  /// No description provided for @gardenHarvestHoldButton.
  ///
  /// In id, this message translates to:
  /// **'Ditahan dulu'**
  String get gardenHarvestHoldButton;

  /// No description provided for @gardenHarvestReleaseButton.
  ///
  /// In id, this message translates to:
  /// **'Siap dijual lagi'**
  String get gardenHarvestReleaseButton;

  /// No description provided for @gardenHarvestMarkLostButton.
  ///
  /// In id, this message translates to:
  /// **'Hilang'**
  String get gardenHarvestMarkLostButton;

  /// No description provided for @gardenHarvestHoldNoteLabel.
  ///
  /// In id, this message translates to:
  /// **'Kenapa ditahan?'**
  String get gardenHarvestHoldNoteLabel;

  /// No description provided for @gardenHarvestLostNoteLabel.
  ///
  /// In id, this message translates to:
  /// **'Ceritakan kejadiannya dan siapa yang mengangkut'**
  String get gardenHarvestLostNoteLabel;

  /// No description provided for @gardenHarvestStateNoteMissing.
  ///
  /// In id, this message translates to:
  /// **'Isi keterangannya dulu.'**
  String get gardenHarvestStateNoteMissing;

  /// No description provided for @gardenHarvestStateSaved.
  ///
  /// In id, this message translates to:
  /// **'Keadaan panen sudah diperbarui.'**
  String get gardenHarvestStateSaved;

  /// No description provided for @gardenAddLossPhotoTitle.
  ///
  /// In id, this message translates to:
  /// **'Ada foto buktinya?'**
  String get gardenAddLossPhotoTitle;

  /// No description provided for @gardenAddLossPhotoBody.
  ///
  /// In id, this message translates to:
  /// **'Foto lokasi atau surat laporan membantu pemilik kebun memahami kejadiannya.'**
  String get gardenAddLossPhotoBody;

  /// No description provided for @gardenAddLossPhotoSkip.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada foto'**
  String get gardenAddLossPhotoSkip;

  /// No description provided for @gardenOwnerRecordedSaleNote.
  ///
  /// In id, this message translates to:
  /// **'Penjualan ini dicatat pemilik kebun. Apakah sudah benar?'**
  String get gardenOwnerRecordedSaleNote;

  /// No description provided for @gardenOwnerRecordedApproveButton.
  ///
  /// In id, this message translates to:
  /// **'Ya, benar'**
  String get gardenOwnerRecordedApproveButton;

  /// No description provided for @gardenOwnerRecordedApproved.
  ///
  /// In id, this message translates to:
  /// **'Terima kasih, penjualan ini sudah kamu setujui.'**
  String get gardenOwnerRecordedApproved;

  /// No description provided for @ownerRecordSaleButton.
  ///
  /// In id, this message translates to:
  /// **'Catat penjualan'**
  String get ownerRecordSaleButton;

  /// No description provided for @remitCollectorPaidDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal pengepul membayar kamu'**
  String get remitCollectorPaidDateLabel;

  /// No description provided for @remitCollectorPaidDateHint.
  ///
  /// In id, this message translates to:
  /// **'Isi bila pengepul membayar belakangan. Batas hari setor dihitung dari tanggal ini.'**
  String get remitCollectorPaidDateHint;

  /// No description provided for @remitCollectorPaidDateSaved.
  ///
  /// In id, this message translates to:
  /// **'Tanggal pembayaran pengepul sudah disimpan.'**
  String get remitCollectorPaidDateSaved;

  /// No description provided for @remitCollectorPaidBeforeSaleError.
  ///
  /// In id, this message translates to:
  /// **'Tanggalnya tidak boleh sebelum hari penjualan.'**
  String get remitCollectorPaidBeforeSaleError;

  /// No description provided for @settlementNotFoundText.
  ///
  /// In id, this message translates to:
  /// **'Belum ada penyelesaian untuk penggarap ini. Penyelesaian dibuat saat penggarap berhenti.'**
  String get settlementNotFoundText;

  /// No description provided for @settlementEditLoanDeductionButton.
  ///
  /// In id, this message translates to:
  /// **'Ubah potongan pinjaman'**
  String get settlementEditLoanDeductionButton;

  /// No description provided for @settlementLoanDeductionFieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Pinjaman yang dipotong (Rp)'**
  String get settlementLoanDeductionFieldLabel;

  /// No description provided for @settlementLoanDeductionMissing.
  ///
  /// In id, this message translates to:
  /// **'Isi jumlahnya. Isi 0 bila tidak dipotong.'**
  String get settlementLoanDeductionMissing;

  /// No description provided for @settlementLoanDeductionTooMuch.
  ///
  /// In id, this message translates to:
  /// **'Potongan tidak boleh lebih dari sisa pinjaman.'**
  String get settlementLoanDeductionTooMuch;

  /// No description provided for @settlementLoanDeductionSaved.
  ///
  /// In id, this message translates to:
  /// **'Potongan diubah. Kedua pihak perlu menyetujui lagi.'**
  String get settlementLoanDeductionSaved;

  /// No description provided for @settlementOldHarvestTitle.
  ///
  /// In id, this message translates to:
  /// **'Panen lama yang belum dijual'**
  String get settlementOldHarvestTitle;

  /// No description provided for @settlementOldHarvestNote.
  ///
  /// In id, this message translates to:
  /// **'Hanya panen sampai tanggal berhenti. Bagi hasilnya memakai aturan pada hari panen.'**
  String get settlementOldHarvestNote;

  /// No description provided for @settlementOldHarvestRow.
  ///
  /// In id, this message translates to:
  /// **'Panen {date}, sisa {weight}'**
  String settlementOldHarvestRow(String date, String weight);

  /// No description provided for @settlementOldHarvestRowNoWeight.
  ///
  /// In id, this message translates to:
  /// **'Panen {date}, belum ditimbang'**
  String settlementOldHarvestRowNoWeight(String date);

  /// No description provided for @settlementOldHarvestSellButton.
  ///
  /// In id, this message translates to:
  /// **'Catat penjualan'**
  String get settlementOldHarvestSellButton;

  /// No description provided for @settlementOldHarvestSaved.
  ///
  /// In id, this message translates to:
  /// **'Penjualan disimpan. Bagian pemilik {owner}, bagian penggarap {worker}.'**
  String settlementOldHarvestSaved(String owner, String worker);

  /// No description provided for @settlementOldHarvestCollectorLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama pengepul'**
  String get settlementOldHarvestCollectorLabel;

  /// No description provided for @settlementOldHarvestDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Tanggal jual'**
  String get settlementOldHarvestDateLabel;

  /// No description provided for @settlementOldHarvestWeightLabel.
  ///
  /// In id, this message translates to:
  /// **'Berat bersih (kg)'**
  String get settlementOldHarvestWeightLabel;

  /// No description provided for @settlementOldHarvestPriceLabel.
  ///
  /// In id, this message translates to:
  /// **'Harga per kg (Rp)'**
  String get settlementOldHarvestPriceLabel;

  /// No description provided for @settlementOldHarvestIncomplete.
  ///
  /// In id, this message translates to:
  /// **'Isi nama pengepul, berat, dan harga dengan benar.'**
  String get settlementOldHarvestIncomplete;

  /// No description provided for @settlementOldHarvestTooEarly.
  ///
  /// In id, this message translates to:
  /// **'Tanggal jual tidak boleh sebelum hari panen.'**
  String get settlementOldHarvestTooEarly;

  /// No description provided for @settlementPaymentHowTitle.
  ///
  /// In id, this message translates to:
  /// **'Dibayar dengan apa?'**
  String get settlementPaymentHowTitle;

  /// No description provided for @settlementPaymentCash.
  ///
  /// In id, this message translates to:
  /// **'Uang tunai'**
  String get settlementPaymentCash;

  /// No description provided for @settlementPaymentTransfer.
  ///
  /// In id, this message translates to:
  /// **'Transfer'**
  String get settlementPaymentTransfer;

  /// No description provided for @settlementPaymentRecorded.
  ///
  /// In id, this message translates to:
  /// **'Pembayaran akhir sudah dicatat.'**
  String get settlementPaymentRecorded;

  /// No description provided for @pointsExcuseWriteButton.
  ///
  /// In id, this message translates to:
  /// **'Tulis alasan'**
  String get pointsExcuseWriteButton;

  /// No description provided for @pointsExcuseDialogTitle.
  ///
  /// In id, this message translates to:
  /// **'Kenapa terlambat?'**
  String get pointsExcuseDialogTitle;

  /// No description provided for @pointsExcuseFieldLabel.
  ///
  /// In id, this message translates to:
  /// **'Alasan'**
  String get pointsExcuseFieldLabel;

  /// No description provided for @pointsExcuseMissing.
  ///
  /// In id, this message translates to:
  /// **'Tulis alasannya dulu.'**
  String get pointsExcuseMissing;

  /// No description provided for @pointsExcuseWaiting.
  ///
  /// In id, this message translates to:
  /// **'Menunggu jawaban pemilik: {reason}'**
  String pointsExcuseWaiting(String reason);

  /// No description provided for @pointsExcuseRejected.
  ///
  /// In id, this message translates to:
  /// **'Alasan belum diterima pemilik: {reason}'**
  String pointsExcuseRejected(String reason);

  /// No description provided for @pointsExcuseOwnerTitle.
  ///
  /// In id, this message translates to:
  /// **'Alasan dari penggarap'**
  String get pointsExcuseOwnerTitle;

  /// No description provided for @pointsExcuseOwnerNote.
  ///
  /// In id, this message translates to:
  /// **'Bila diterima, catatan itu tidak ikut dinilai.'**
  String get pointsExcuseOwnerNote;

  /// No description provided for @pointsExcuseAcceptButton.
  ///
  /// In id, this message translates to:
  /// **'Terima'**
  String get pointsExcuseAcceptButton;

  /// No description provided for @pointsExcuseRejectButton.
  ///
  /// In id, this message translates to:
  /// **'Tidak diterima'**
  String get pointsExcuseRejectButton;

  /// No description provided for @kasbonOwnerRecordButton.
  ///
  /// In id, this message translates to:
  /// **'Catat uang yang dipinjam'**
  String get kasbonOwnerRecordButton;

  /// No description provided for @kasbonOwnerKindNew.
  ///
  /// In id, this message translates to:
  /// **'Uang baru diserahkan'**
  String get kasbonOwnerKindNew;

  /// No description provided for @kasbonOwnerKindOpening.
  ///
  /// In id, this message translates to:
  /// **'Kasbon lama, sebelum pakai aplikasi'**
  String get kasbonOwnerKindOpening;

  /// No description provided for @kasbonOwnerWaitNote.
  ///
  /// In id, this message translates to:
  /// **'Sisa kasbon baru bertambah setelah penggarap menekan Uang diterima.'**
  String get kasbonOwnerWaitNote;

  /// No description provided for @kasbonOwnerPaperNote.
  ///
  /// In id, this message translates to:
  /// **'Penggarap ini belum punya akun. Foto tanda terima yang ditandatangani wajib dilampirkan.'**
  String get kasbonOwnerPaperNote;

  /// No description provided for @kasbonOwnerOldNotePhotoLabel.
  ///
  /// In id, this message translates to:
  /// **'Foto catatan lama'**
  String get kasbonOwnerOldNotePhotoLabel;

  /// No description provided for @kasbonOwnerPaperPhotoLabel.
  ///
  /// In id, this message translates to:
  /// **'Foto tanda terima'**
  String get kasbonOwnerPaperPhotoLabel;

  /// No description provided for @kasbonOwnerPhotoMissing.
  ///
  /// In id, this message translates to:
  /// **'Fotonya belum ada.'**
  String get kasbonOwnerPhotoMissing;

  /// No description provided for @kasbonOwnerAmountMissing.
  ///
  /// In id, this message translates to:
  /// **'Isi jumlah uangnya.'**
  String get kasbonOwnerAmountMissing;

  /// No description provided for @kasbonOwnerPurposeMissing.
  ///
  /// In id, this message translates to:
  /// **'Isi keperluannya.'**
  String get kasbonOwnerPurposeMissing;

  /// No description provided for @kasbonOwnerInstallmentLabel.
  ///
  /// In id, this message translates to:
  /// **'Cicilan yang disepakati (Rp, boleh kosong)'**
  String get kasbonOwnerInstallmentLabel;

  /// No description provided for @kasbonOwnerRecordedMessage.
  ///
  /// In id, this message translates to:
  /// **'Kasbon sudah dicatat.'**
  String get kasbonOwnerRecordedMessage;

  /// No description provided for @kasbonCancelReceivedButton.
  ///
  /// In id, this message translates to:
  /// **'Salah catat, batalkan'**
  String get kasbonCancelReceivedButton;

  /// No description provided for @kasbonCancelReceivedReasonLabel.
  ///
  /// In id, this message translates to:
  /// **'Apa yang salah?'**
  String get kasbonCancelReceivedReasonLabel;

  /// No description provided for @kasbonCancelReceivedMissing.
  ///
  /// In id, this message translates to:
  /// **'Isi alasannya dulu.'**
  String get kasbonCancelReceivedMissing;

  /// No description provided for @kasbonCancelReceivedMessage.
  ///
  /// In id, this message translates to:
  /// **'Kasbon dibatalkan. Sisa kasbon sudah dihitung ulang.'**
  String get kasbonCancelReceivedMessage;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['id'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'id':
      return AppLocalizationsId();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
