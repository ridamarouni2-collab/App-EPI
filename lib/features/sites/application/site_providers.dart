import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/repository_providers.dart';
import '../../../core/services/preferences_service.dart';
import '../../../models/site.dart';

final sitesProvider = StreamProvider<List<Site>>(
  (ref) => ref.watch(sitesRepositoryProvider).watchAll(),
);

/// Id of the site the user is working on, remembered on the device.
final selectedSiteIdProvider =
    NotifierProvider<SelectedSiteIdNotifier, String?>(SelectedSiteIdNotifier.new);

class SelectedSiteIdNotifier extends Notifier<String?> {
  static const _key = 'settings.currentSiteId';

  @override
  String? build() => ref.watch(sharedPreferencesProvider).getString(_key);

  Future<void> select(String siteId) async {
    state = siteId;
    await ref.read(sharedPreferencesProvider).setString(_key, siteId);
  }
}

/// The active site: the remembered one if it still exists, otherwise the
/// only site when there is exactly one. Null means the user must choose.
final currentSiteProvider = Provider<AsyncValue<Site?>>((ref) {
  final selected = ref.watch(selectedSiteIdProvider);
  return ref.watch(sitesProvider).whenData((sites) {
    for (final s in sites) {
      if (s.meta.id == selected) return s;
    }
    return sites.length == 1 ? sites.single : null;
  });
});
