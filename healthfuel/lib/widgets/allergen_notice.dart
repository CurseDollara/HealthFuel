import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/profile_cubit.dart';
import '../cubit/profile_state.dart';
import 'hf_ui.dart';

class AllergenNotice extends StatelessWidget {
  final List<String> possible;
  final List<String> traces;

  const AllergenNotice({
    super.key,
    required this.possible,
    this.traces = const [],
  });

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, state) {
        if (state is! ProfileLoaded || state.profile.allergens.isEmpty) {
          return const SizedBox.shrink();
        }
        final selected = state.profile.allergens.toSet();
        final matches = possible.where(selected.contains).toSet();
        final traceMatches = traces.where(selected.contains).toSet();
        final hasMatch = matches.isNotEmpty || traceMatches.isNotEmpty;
        return Card(
          color: hasMatch ? Theme.of(context).colorScheme.errorContainer : HfColors.surface,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(hasMatch ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
                color: hasMatch ? HfColors.red : HfColors.muted),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (matches.isNotEmpty)
                  Text('Возможные аллергены: ${matches.join(', ')}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                if (traceMatches.isNotEmpty)
                  Text('Возможные следы: ${traceMatches.join(', ')}'),
                if (!hasMatch)
                  const Text('По доступным данным совпадений нет.'),
                const SizedBox(height: 5),
                const Text('Проверка неполная. Сверяйте фактический состав и маркировку.',
                  style: TextStyle(fontSize: 12)),
              ])),
            ]),
          ),
        );
      },
    );
  }
}
