import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Big language choice: a letter in that script, the language's own name,
/// and its English name. Recognisable even for users who read little.
class LanguageOptionTile extends StatelessWidget {
  const LanguageOptionTile({
    super.key,
    required this.glyph,
    required this.nativeName,
    required this.englishName,
    required this.selected,
    required this.onTap,
  });

  final String glyph;
  final String nativeName;
  final String englishName;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final borderColor = selected ? AppColors.forestGreen : Colors.black12;

    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: Material(
          color: selected ? AppColors.forestGreen.withValues(alpha: 0.08) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: borderColor, width: selected ? 3 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.freshGreen.withValues(alpha: 0.2),
                    child: Text(
                      glyph,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppColors.forestGreen,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(nativeName,
                            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                        if (englishName != nativeName)
                          Text(englishName, style: textTheme.bodyMedium),
                      ],
                    ),
                  ),
                  Icon(
                    selected ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 32,
                    color: selected ? AppColors.forestGreen : Colors.black38,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The languages shown in the app. Must match `supportedLanguageCodes`.
class LanguageOption {
  const LanguageOption(this.code, this.glyph, this.nativeName, this.englishName);

  final String code;
  final String glyph;
  final String nativeName;
  final String englishName;
}

const languageOptions = [
  LanguageOption('en', 'A', 'English', 'English'),
  LanguageOption('hi', 'अ', 'हिन्दी', 'Hindi'),
];
