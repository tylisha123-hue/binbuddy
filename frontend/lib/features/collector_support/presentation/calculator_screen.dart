import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../models/collector_models.dart';
import '../../../services/collector_api.dart';
import '../application/collector_controller.dart';
import 'material_names.dart';

/// Material and quantity calculator with a transparent breakdown.
class CalculatorScreen extends ConsumerStatefulWidget {
  const CalculatorScreen({super.key, required this.materialCode});

  final String materialCode;

  @override
  ConsumerState<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends ConsumerState<CalculatorScreen> {
  final _qty = TextEditingController();
  String _grade = 'average';
  Estimate? _estimate;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _qty.dispose();
    super.dispose();
  }

  Future<void> _calculate() async {
    final l10n = AppLocalizations.of(context);
    final qty = _qty.text.trim().replaceAll(',', '.');
    final value = double.tryParse(qty);
    if (value == null || value <= 0 || value > 10000) {
      setState(() => _error = l10n.collectorQtyInvalid);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final e = await ref.read(collectorApiProvider).estimate(
            materialCode: widget.materialCode,
            quantityKg: qty,
            qualityGrade: _grade,
            cityId: ref.read(selectedCityProvider),
          );
      if (mounted) setState(() => _estimate = e);
    } on DioException catch (e) {
      if (mounted) {
        setState(() => _error = e.response == null ? l10n.chatErrorNetwork : l10n.chatErrorUnknown);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(materialName(widget.materialCode, l10n))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: AppColors.freshGreen.withValues(alpha: 0.2),
                child: Icon(materialIcon(widget.materialCode), size: 34, color: AppColors.forestGreen),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(l10n.collectorCalcIntro, style: textTheme.bodyLarge)),
            ]),
            const SizedBox(height: 20),
            TextField(
              controller: _qty,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d{0,5}([.,]\d{0,2})?'))],
              style: const TextStyle(fontSize: 22),
              decoration: InputDecoration(
                labelText: l10n.collectorQuantity,
                suffixText: 'kg',
                prefixIcon: const Icon(Icons.scale),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onSubmitted: (_) => _calculate(),
            ),
            const SizedBox(height: 16),
            Text(l10n.collectorQuality, style: textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'clean', label: Text(l10n.collectorClean), icon: const Icon(Icons.auto_awesome)),
                ButtonSegment(value: 'average', label: Text(l10n.collectorAverage)),
                ButtonSegment(value: 'poor', label: Text(l10n.collectorPoor)),
              ],
              selected: {_grade},
              onSelectionChanged: (s) => setState(() => _grade = s.first),
            ),
            const SizedBox(height: 20),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!, style: const TextStyle(color: AppColors.error)),
              ),
            FilledButton.icon(
              onPressed: _loading ? null : _calculate,
              icon: const Icon(Icons.calculate),
              label: Text(l10n.collectorCalculate),
            ),
            if (_estimate != null) ...[
              const SizedBox(height: 20),
              _Breakdown(estimate: _estimate!),
            ],
          ],
        ),
      ),
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.estimate});

  final Estimate estimate;

  String _note(AppLocalizations l10n, String code) => switch (code) {
        'sample_price' => l10n.collectorNoteSample,
        'no_city_price_used_india_default' => l10n.collectorNoteNoCity,
        'grade_adjusted' => l10n.collectorNoteGrade(estimate.gradeMultiplier),
        'points_not_credited_until_confirmed_sale' => l10n.collectorNotePoints,
        'buyer_prices_vary' => l10n.collectorNoteVary,
        _ => code,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final e = estimate;

    Widget row(String label, String value, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(label, style: textTheme.bodyLarge)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(value,
                  textAlign: TextAlign.right,
                  style: textTheme.bodyLarge?.copyWith(fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
            ),
          ]),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(l10n.collectorBreakdown,
                style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: e.isVerified ? AppColors.freshGreen.withValues(alpha: 0.25) : AppColors.softYellow,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(e.isVerified ? l10n.collectorVerified : l10n.collectorSample,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ]),
          const Divider(),
          row(l10n.collectorRate, l10n.collectorPerKg(rupees(e.priceMin), rupees(e.priceMax))),
          row(l10n.collectorQuantity, '${e.quantityKg} kg'),
          row(l10n.collectorPayment,
              '${rupees(e.baseMin)} – ${rupees(e.baseMax)}'),
          Text(l10n.collectorFormula(e.quantityKg), style: textTheme.bodySmall),
          row(l10n.collectorReward, l10n.collectorPointsValue(e.rewardPoints, e.rewardPointsPerKg)),
          const Divider(),
          row(l10n.collectorTotal,
              l10n.collectorTotalValue(rupees(e.baseMin), rupees(e.baseMax), e.rewardPoints), bold: true),
          const SizedBox(height: 4),
          Text(l10n.collectorPriceArea(e.priceCity ?? l10n.collectorAllIndia), style: textTheme.bodySmall),
          if (e.source != null) Text(l10n.collectorSource(e.source!), style: textTheme.bodySmall),
          const SizedBox(height: 8),
          for (final n in e.notes)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(_note(l10n, n), style: textTheme.bodySmall)),
              ]),
            ),
        ]),
      ),
    );
  }
}
