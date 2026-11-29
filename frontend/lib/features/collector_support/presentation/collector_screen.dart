import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../models/collector_models.dart';
import '../../../routing/app_router.dart';
import '../application/collector_controller.dart';
import 'material_names.dart';

/// Collector Support: choose the city and the material.
class CollectorScreen extends ConsumerWidget {
  const CollectorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final materials = ref.watch(collectorMaterialsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.featureCollectorTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(l10n.collectorIntro, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 16),
            const CityPicker(),
            const SizedBox(height: 16),
            materials.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => Column(children: [
                Text(l10n.chatErrorNetwork),
                TextButton(
                  onPressed: () => ref.invalidate(collectorMaterialsProvider),
                  child: Text(l10n.retry),
                ),
              ]),
              data: (items) => Column(
                children: [
                  if (items.any((m) => m.hasPrice && !m.isVerified))
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.softYellow,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(l10n.collectorSampleBanner),
                    ),
                  for (final m in items) _MaterialTile(material: m),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CityPicker extends ConsumerWidget {
  const CityPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final cities = ref.watch(citiesProvider).when(
          data: (list) => list,
          loading: () => const <City>[],
          error: (_, _) => const <City>[],
        );
    final selected = ref.watch(selectedCityProvider);

    return InputDecorator(
      decoration: InputDecoration(
        labelText: l10n.collectorCity,
        prefixIcon: const Icon(Icons.location_city),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int?>(
          isExpanded: true,
          isDense: true,
          value: selected,
          items: [
            DropdownMenuItem<int?>(value: null, child: Text(l10n.collectorAllIndia)),
            for (final c in cities)
              DropdownMenuItem<int?>(value: c.id, child: Text('${c.name}, ${c.state}')),
          ],
          onChanged: (v) => ref.read(selectedCityProvider.notifier).select(v),
        ),
      ),
    );
  }
}

class _MaterialTile extends StatelessWidget {
  const _MaterialTile({required this.material});

  final CollectorMaterial material;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final price = material.hasPrice
        ? l10n.collectorPerKg(rupees(material.priceMin!), rupees(material.priceMax!))
        : l10n.collectorNoPrice;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        minTileHeight: 76,
        leading: CircleAvatar(
          radius: 26,
          backgroundColor: AppColors.freshGreen.withValues(alpha: 0.2),
          child: Icon(materialIcon(material.code), color: AppColors.forestGreen, size: 28),
        ),
        title: Text(materialName(material.code, l10n),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
        subtitle: Text(price),
        trailing: const Icon(Icons.chevron_right, size: 30),
        enabled: material.hasPrice,
        onTap: () => context.push('${AppRoutes.collectorCalc}?code=${material.code}'),
      ),
    );
  }
}
