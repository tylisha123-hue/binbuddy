import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';

String materialName(String code, AppLocalizations l10n) => switch (code) {
      'PET_BOTTLE' => l10n.materialPetBottle,
      'RIGID_PLASTIC' => l10n.materialRigidPlastic,
      'CARDBOARD' => l10n.materialCardboard,
      'NEWSPAPER' => l10n.materialNewspaper,
      'MIXED_PAPER' => l10n.materialMixedPaper,
      'ALUMINIUM_CAN' => l10n.materialAluminiumCan,
      'IRON_STEEL' => l10n.materialIronSteel,
      'GLASS_BOTTLE' => l10n.materialGlassBottle,
      _ => code,
    };

IconData materialIcon(String code) => switch (code) {
      'PET_BOTTLE' => Icons.local_drink_outlined,
      'RIGID_PLASTIC' => Icons.takeout_dining_outlined,
      'CARDBOARD' => Icons.inventory_2_outlined,
      'NEWSPAPER' => Icons.newspaper,
      'MIXED_PAPER' => Icons.description_outlined,
      'ALUMINIUM_CAN' => Icons.local_bar_outlined,
      'IRON_STEEL' => Icons.hardware_outlined,
      'GLASS_BOTTLE' => Icons.wine_bar_outlined,
      _ => Icons.recycling,
    };

String rupees(String amount) => '₹$amount';
