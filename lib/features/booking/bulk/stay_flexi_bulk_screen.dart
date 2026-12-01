import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/models/room.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../config/config_cubit.dart';
import '../booking_repository.dart';
import 'stay_flexi_bulk_cubit.dart';

/// Paste many Stay Flexi booking IDs and import them in one go. Pops with
/// `true` if at least one booking was saved so the caller can refresh.
class StayFlexiBulkScreen extends StatelessWidget {
  const StayFlexiBulkScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => StayFlexiBulkCubit(BookingRepository()),
      child: const _BulkView(),
    );
  }
}

class _BulkView extends StatefulWidget {
  const _BulkView();

  @override
  State<_BulkView> createState() => _BulkViewState();
}

class _BulkViewState extends State<_BulkView> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<String> get _ids => StayFlexiBulkCubit.parseIds(_controller.text);

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.isEmpty) return;
    _controller.text =
        _controller.text.isEmpty ? text : '${_controller.text}\n$text';
  }

  ({List<Room> rooms, List<dynamic> sources, List<dynamic> destinations})?
      _config() {
    final s = context.read<ConfigCubit>().state;
    if (s is! ConfigLoaded) return null;
    return (
      rooms: s.rooms,
      sources: s.bookingSources.where((x) => x.isActive).toList(),
      destinations: s.paymentDestinations.where((x) => x.isActive).toList(),
    );
  }

  void _import() {
    final cfg = _config();
    if (cfg == null) return;
    FocusScope.of(context).unfocus();
    context.read<StayFlexiBulkCubit>().import(
          _ids,
          rooms: cfg.rooms,
          activeSources: cfg.sources,
          activeDestinations: cfg.destinations,
        );
  }

  void _retry() {
    final cfg = _config();
    if (cfg == null) return;
    context.read<StayFlexiBulkCubit>().retryFailed(
          rooms: cfg.rooms,
          activeSources: cfg.sources,
          activeDestinations: cfg.destinations,
        );
  }

  void _copyFailed(StayFlexiBulkState state) {
    final ids = state.items
        .where((i) => i.status == BulkItemStatus.failed)
        .map((i) => i.sfId)
        .join('\n');
    Clipboard.setData(ClipboardData(text: ids));
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Failed IDs copied')));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final cubit = context.watch<StayFlexiBulkCubit>();
    final state = cubit.state;
    final ids = _ids;
    final tooMany = ids.length > StayFlexiBulkCubit.maxBatch;
    final anySaved = state.count(BulkItemStatus.success) > 0;

    return PopScope(
      canPop: !state.running,
      onPopInvokedWithResult: (didPop, _) {},
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(
          backgroundColor: colors.background,
          title: const Text('Import Stay Flexi bookings'),
          leading: BackButton(
            onPressed: state.running ? null : () => context.pop(anySaved),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: state.hasStarted
                ? _Results(
                    state: state,
                    colors: colors,
                    onRetry: _retry,
                    onCopyFailed: () => _copyFailed(state),
                    onDone: () => context.pop(anySaved),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        label: 'Stay Flexi booking IDs',
                        hintText: 'One per line, or separated by commas / spaces',
                        controller: _controller,
                        maxLines: 8,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        suffixIcon: IconButton(
                          tooltip: 'Paste',
                          icon: Icon(Icons.content_paste_rounded,
                              color: colors.accent, size: 20),
                          onPressed: _paste,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        tooMany
                            ? '${ids.length} IDs — maximum is ${StayFlexiBulkCubit.maxBatch} per import'
                            : '${ids.length} ID${ids.length == 1 ? '' : 's'} detected',
                        style: TextStyle(
                          fontSize: 12,
                          color: tooMany ? colors.danger : colors.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.accent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed:
                            ids.isEmpty || tooMany ? null : _import,
                        child: Text(ids.isEmpty
                            ? 'Import'
                            : 'Import ${ids.length} booking${ids.length == 1 ? '' : 's'}'),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({
    required this.state,
    required this.colors,
    required this.onRetry,
    required this.onCopyFailed,
    required this.onDone,
  });

  final StayFlexiBulkState state;
  final AppColors colors;
  final VoidCallback onRetry;
  final VoidCallback onCopyFailed;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final done = state.items.where((i) =>
        i.status != BulkItemStatus.pending &&
        i.status != BulkItemStatus.processing).length;
    final failed = state.count(BulkItemStatus.failed);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: colors.border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                state.running
                    ? 'Importing… $done of ${state.items.length}'
                    : 'Import complete',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                '${state.count(BulkItemStatus.success)} added · '
                '${state.count(BulkItemStatus.skipped)} skipped · '
                '$failed failed',
                style: TextStyle(fontSize: 13, color: colors.textSecondary),
              ),
              if (state.running) ...[
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: state.items.isEmpty ? null : done / state.items.length,
                  color: colors.accent,
                  backgroundColor: colors.border,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.separated(
            itemCount: state.items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) =>
                _ResultTile(item: state.items[i], colors: colors),
          ),
        ),
        const SizedBox(height: 12),
        if (state.isDone && failed > 0)
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onCopyFailed,
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copy failed IDs'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Retry failed'),
                ),
              ),
            ],
          ),
        if (state.isDone) ...[
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: onDone,
            child: const Text('Done'),
          ),
        ],
      ],
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.item, required this.colors});

  final BulkItemResult item;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, IconData? icon, String label) =
        switch (item.status) {
      BulkItemStatus.success => (
          colors.success,
          colors.successSubtle,
          Icons.check_circle_rounded,
          'Added'
        ),
      BulkItemStatus.skipped => (
          colors.warning,
          colors.warningSubtle,
          Icons.remove_circle_outline_rounded,
          'Skipped'
        ),
      BulkItemStatus.failed => (
          colors.danger,
          colors.dangerSubtle,
          Icons.error_rounded,
          'Failed'
        ),
      BulkItemStatus.processing => (
          colors.accent,
          colors.accentSubtle,
          null,
          'Importing…'
        ),
      BulkItemStatus.pending => (
          colors.textSecondary,
          colors.surface,
          Icons.schedule_rounded,
          'Waiting'
        ),
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: icon == null
                ? CircularProgressIndicator(strokeWidth: 2, color: fg)
                : Icon(icon, color: fg, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.sfId,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  item.message == null ? label : '$label — ${item.message}',
                  style: TextStyle(fontSize: 12, color: fg),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
