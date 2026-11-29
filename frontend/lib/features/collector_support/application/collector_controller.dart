import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/collector_models.dart';
import '../../../services/collector_api.dart';

/// Selected city for prices (null = all-India default prices). Kept for the session.
class SelectedCityNotifier extends Notifier<int?> {
  @override
  int? build() => null;

  void select(int? cityId) => state = cityId;
}

final selectedCityProvider = NotifierProvider<SelectedCityNotifier, int?>(SelectedCityNotifier.new);

final citiesProvider = FutureProvider<List<City>>((ref) => ref.read(collectorApiProvider).cities());

final collectorMaterialsProvider = FutureProvider.autoDispose<List<CollectorMaterial>>((ref) {
  final cityId = ref.watch(selectedCityProvider);
  return ref.read(collectorApiProvider).materials(cityId: cityId);
});
