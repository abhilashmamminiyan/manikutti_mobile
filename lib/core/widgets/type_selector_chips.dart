import 'package:flutter/material.dart';

import '../services/custom_options_service.dart';

/// Reusable chip selector that reveals a text input when "Other" is selected
/// and renders every other chip (both custom and built-in default) with an `x`
/// button to remove or hide it.
class TypeSelectorChips extends StatelessWidget {
  const TypeSelectorChips({
    super.key,
    required this.group,
    required this.selectedValue,
    required this.onChanged,
    required this.customController,
    required this.customLabel,
    required this.customHint,
    this.validateCustom = true,
  });

  final OptionGroup group;
  final String selectedValue;
  final ValueChanged<String> onChanged;
  final TextEditingController customController;
  final String customLabel;
  final String customHint;
  final bool validateCustom;

  @override
  Widget build(BuildContext context) {
    final service = CustomOptionsService.instance;

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final options = service.optionsFor(group);
        final effectiveValue = options.contains(selectedValue)
            ? selectedValue
            : 'Other';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: options.map((item) {
                final isSelected = effectiveValue == item;

                if (item != 'Other') {
                  final isCustom = service.isCustom(group, item);
                  return InputChip(
                    label: Text(item),
                    selected: isSelected,
                    onSelected: (_) => onChanged(item),
                    deleteIcon: const Icon(Icons.close, size: 16),
                    deleteButtonTooltipMessage: isCustom
                        ? 'Remove $item'
                        : 'Hide $item',
                    onDeleted: () async {
                      await service.removeOption(group, item);
                      if (effectiveValue == item) {
                        final remaining = service.optionsFor(group);
                        onChanged(remaining.first);
                      }
                    },
                  );
                }

                return ChoiceChip(
                  label: Text(item),
                  selected: isSelected,
                  onSelected: (_) => onChanged(item),
                );
              }).toList(),
            ),
            if (effectiveValue == 'Other') ...[
              const SizedBox(height: 10),
              TextFormField(
                controller: customController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: customLabel,
                  hintText: customHint,
                  prefixIcon: const Icon(Icons.edit_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: validateCustom
                    ? (value) {
                        if (effectiveValue == 'Other' &&
                            (value ?? '').trim().isEmpty) {
                          return 'Enter a name or pick an existing option';
                        }
                        return null;
                      }
                    : null,
              ),
            ],
          ],
        );
      },
    );
  }
}
