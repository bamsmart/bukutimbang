import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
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
  /// **'Mulai (YYYY-MM-DD)'**
  String get priceFormStartDateLabel;

  /// No description provided for @priceFormEndDateLabel.
  ///
  /// In id, this message translates to:
  /// **'Sampai (YYYY-MM-DD)'**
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
  /// **'Format tanggal tidak valid. Gunakan YYYY-MM-DD.'**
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
  /// **'Mulai berlaku (YYYY-MM-DD)'**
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
