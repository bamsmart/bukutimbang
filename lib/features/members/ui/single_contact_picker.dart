import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A single contact returned by the system picker without requesting
/// `READ_CONTACTS` permission for the entire address book.
class PickedContact {
  final String name;
  final String? phoneNumber;

  const PickedContact({
    required this.name,
    this.phoneNumber,
  });
}

/// Interface for picking a single contact from the device's system picker.
abstract class SingleContactPicker {
  Future<PickedContact?> pickSingleContact();
}

/// Platform channel implementation backed by Android's `ACTION_PICK` on
/// `ContactsContract.CommonDataKinds.Phone.CONTENT_URI`, which grants
/// temporary read access to only the selected contact URI without requesting
/// `READ_CONTACTS`.
class MethodChannelSingleContactPicker implements SingleContactPicker {
  static const MethodChannel _channel = MethodChannel(
    'com.yubana.bukutimbang/contact_picker',
  );

  const MethodChannelSingleContactPicker();

  @override
  Future<PickedContact?> pickSingleContact() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'pickSingleContact',
      );
      if (result == null) return null;
      final name = (result['name'] as String?)?.trim() ?? '';
      final phone = (result['phoneNumber'] as String?)?.trim();
      if (name.isEmpty && (phone == null || phone.isEmpty)) return null;
      return PickedContact(
        name: name,
        phoneNumber: (phone == null || phone.isEmpty) ? null : phone,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}

final singleContactPickerProvider = Provider<SingleContactPicker>((ref) {
  return const MethodChannelSingleContactPicker();
});
