import 'package:material_ui/material_ui.dart';

import '../../../core/utils/l10n_extensions.dart';
import '../../../models/pipe_enums.dart';
import '../../../models/verification_status.dart';

/// Source / status / depth inputs with the evidence rules applied live:
/// depth only for validated sources, AI hypotheses never confirmed.
class EvidenceFields extends StatelessWidget {
  const EvidenceFields({
    super.key,
    required this.source,
    required this.status,
    required this.statusChoices,
    required this.depth,
    required this.depthReference,
    required this.onSource,
    required this.onStatus,
  });

  final SourceType source;
  final VerificationStatus status;
  final List<VerificationStatus> statusChoices;
  final TextEditingController depth;
  final TextEditingController depthReference;
  final ValueChanged<SourceType> onSource;
  final ValueChanged<VerificationStatus> onStatus;

  static List<VerificationStatus> allowedStatuses(SourceType s, List<VerificationStatus> roleChoices) =>
      s == SourceType.aiHypothesis
          ? roleChoices.where(VerificationStatus.allowedForAi.contains).toList()
          : roleChoices;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final statuses = allowedStatuses(source, statusChoices);
    final depthAllowed = source.canProvideDepth;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<SourceType>(
          key: const Key('evidence.source'),
          initialValue: source,
          isExpanded: true,
          decoration: InputDecoration(labelText: l10n.sourceTypeLabel),
          items: [for (final s in SourceType.values) DropdownMenuItem(value: s, child: Text(s.label(l10n)))],
          onChanged: (v) => onSource(v!),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<VerificationStatus>(
          key: ValueKey('evidence.status.${source.name}'),
          initialValue: statuses.contains(status) ? status : statuses.first,
          isExpanded: true,
          decoration: InputDecoration(labelText: l10n.verificationStatusLabel),
          items: [for (final s in statuses) DropdownMenuItem(value: s, child: Text(s.label(l10n)))],
          onChanged: (v) => onStatus(v!),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('evidence.depth'),
          controller: depth,
          enabled: depthAllowed,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l10n.knownDepthLabel,
            helperText: depthAllowed ? l10n.knownDepthHelp : l10n.depthNotAllowedHelp,
            helperMaxLines: 3,
            suffixText: 'm',
          ),
          validator: (v) {
            if (!depthAllowed || (v ?? '').trim().isEmpty) return null;
            final d = double.tryParse(v!.replaceAll(',', '.'));
            if (d == null || d < 0 || d > 50) return l10n.valDepthOutOfRange;
            return null;
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('evidence.depthRef'),
          controller: depthReference,
          enabled: depthAllowed,
          decoration: InputDecoration(labelText: l10n.depthReferenceLabel, hintText: l10n.depthReferenceHint),
          validator: (v) => depthAllowed && depth.text.trim().isNotEmpty && (v ?? '').trim().isEmpty
              ? l10n.valDepthReferenceRequired
              : null,
        ),
      ],
    );
  }
}

double? parseDepth(String text) {
  final t = text.trim();
  return t.isEmpty ? null : double.tryParse(t.replaceAll(',', '.'));
}
