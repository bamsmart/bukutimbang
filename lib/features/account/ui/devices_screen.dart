import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DevicesScreen extends ConsumerStatefulWidget {
  const DevicesScreen({super.key});

  @override
  ConsumerState<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends ConsumerState<DevicesScreen> {
  List<DeviceRecord> _devices = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  Future<void> _loadDevices() async {
    final items = await ref
        .read(sessionControllerProvider.notifier)
        .listDevices();
    if (!mounted) return;
    setState(() {
      _devices = items;
      _loading = false;
    });
  }

  Future<void> _revoke(String deviceId) async {
    await ref.read(sessionControllerProvider.notifier).revokeDevice(deviceId);
    await _loadDevices();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final session = ref.watch(sessionControllerProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.devicesTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.devicesLostPhoneAdvice,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else
                for (final device in _devices) ...[
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            device.deviceName ??
                                l10n.devicesDefaultName(device.deviceCode),
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            device.id == session?.deviceId
                                ? '${device.deviceCode} • ${l10n.devicesCurrentBadge}'
                                : device.deviceCode,
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 12),
                          if (device.isRevoked)
                            Text(
                              l10n.devicesRevokedBadge,
                              key: Key('device_revoked_${device.id}'),
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: theme.colorScheme.error,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          else
                            OutlinedButton(
                              key: Key('revoke_device_${device.id}'),
                              onPressed: () => _revoke(device.id),
                              child: Text(l10n.devicesRevokeButton),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
