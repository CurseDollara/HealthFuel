import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'diary_screen.dart';
import 'recipes_screen.dart';
import 'analytics_screen.dart';
import 'profile_screen.dart';
import '../api/offline_api_client.dart';
import '../repositories/auth_repository.dart';
import '../cubit/profile_cubit.dart';
import '../widgets/hf_ui.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int currentIndex = 0;
  int _revision = 0;
  bool _dialogOpen = false;
  HybridApiClient? _watchedHybrid;
  String? _lastSyncNotice;
  final screens = const [DiaryScreen(), RecipesScreen(), AnalyticsScreen(), ProfileScreen()];

  HybridApiClient? get _hybrid {
    final api = context.read<AuthRepository>().apiClient;
    return api is HybridApiClient ? api : null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _watchedHybrid = _hybrid;
    _watchedHybrid?.syncStatus.addListener(_onSyncStatus);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onSyncStatus());
  }

  @override
  void dispose() {
    _watchedHybrid?.syncStatus.removeListener(_onSyncStatus);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _hybrid?.refreshConnection();
    }
  }

  // Online errors remain actionable without a permanent status banner.
  void _onSyncStatus() {
    final api = _watchedHybrid;
    if (!mounted || api == null) return;
    final status = api.syncStatus.value;
    if (status.syncing) return;
    if (!status.online) {
      _lastSyncNotice = null;
      return;
    }
    final String message;
    final String key;
    if (status.conflictId != null) {
      key = 'conflict:${status.conflictId}';
      message = 'Конфликт синхронизации: выберите версию записи.';
    } else if (status.needsLogin) {
      key = 'login';
      message = 'Для синхронизации войдите в аккаунт заново.';
    } else if (status.message.isNotEmpty) {
      key = status.message;
      message = status.message;
    } else {
      _lastSyncNotice = null;
      return;
    }
    if (_dialogOpen || _lastSyncNotice == key) return;
    _lastSyncNotice = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _lastSyncNotice != key || !api.syncStatus.value.online) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) return;
      messenger.showSnackBar(SnackBar(
        content: Text(message),
        action: status.needsLogin && status.conflictId == null ? null : SnackBarAction(
          label: status.conflictId != null ? 'Выбрать' : 'Повторить',
          onPressed: () {
            if (mounted) _syncTapped(api, api.syncStatus.value);
          },
        ),
      ));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _refreshVisible() async {
    if (!mounted) return;
    await context.read<ProfileCubit>().refreshProfileQuietly();
    if (mounted) setState(() => _revision++);
  }

  Future<void> _syncTapped(HybridApiClient api, HybridSyncStatus status) async {
    if (_dialogOpen || status.syncing) return;
    _dialogOpen = true;
    try {
      if (status.conflictId != null) {
        final choice = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Конфликт синхронизации'),
            content: SingleChildScrollView(child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Этот документ изменён на другом устройстве. Локальная версия сохранена.'),
                const SizedBox(height: 12),
                Text('На телефоне: ${status.localDescription ?? "Нет записи"}'),
                const SizedBox(height: 8),
                Text('На сервере: ${status.serverDescription ?? "Нет записи"}'),
                const SizedBox(height: 12),
                const Text('Выбор серверной версии отменит несинхронизированные изменения этой записи.'),
              ],
            )),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Позже')),
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Версия сервера')),
              if (status.canKeepLocal)
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Моя версия')),
            ],
          ),
        );
        if (choice == null || !mounted) return;
        await api.resolveConflict(keepLocal: choice);
      } else {
        await api.syncNow();
      }
      if (!mounted) return;
      final now = api.syncStatus.value;
      if (now.message.isNotEmpty || now.conflictId != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(now.conflictId != null ? 'Нужен выбор версии документа' : now.message),
        ));
      }
      await _refreshVisible();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      _dialogOpen = false;
    }
  }

  Widget _statusBar(HybridApiClient api) {
    return ValueListenableBuilder<HybridSyncStatus>(
      valueListenable: api.syncStatus,
      builder: (context, status, _) {
        if (status.online) return const SizedBox.shrink();
        final color = HfColors.muted;
        final label = status.conflictId != null
          ? 'Автономный режим · конфликт синхронизации'
          : status.needsLogin
          ? 'Автономный режим · требуется вход'
          : 'Автономный режим';
        return Material(
          color: HfColors.surface,
          child: InkWell(
            onTap: status.syncing ? null : () => _syncTapped(api, status),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(children: [
                Icon(status.conflictId != null ? Icons.warning_amber_rounded
                  : Icons.cloud_off_outlined,
                  size: 18, color: color),
                const SizedBox(width: 8),
                Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: color))),
                if (status.pending > 0 && !status.online)
                  Padding(padding: const EdgeInsets.only(right: 6), child: Text('${status.pending}', style: TextStyle(color: color))),
                if (status.syncing)
                  const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                else
                  Icon(status.conflictId != null ? Icons.chevron_right_rounded : Icons.sync_rounded,
                    size: 18, color: color),
              ]),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hybrid = _hybrid;
    return Scaffold(
      body: KeyedSubtree(
        key: ValueKey('$currentIndex:$_revision'),
        child: currentIndex == 3 && hybrid != null
          ? ProfileScreen(onSync: () => _syncTapped(hybrid, hybrid.syncStatus.value))
          : screens[currentIndex],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: HfColors.border))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (hybrid != null) _statusBar(hybrid),
          NavigationBar(
            selectedIndex: currentIndex,
            onDestinationSelected: (index) {
              if (index != currentIndex) {
                if (hybrid != null) context.read<ProfileCubit>().refreshProfileQuietly();
                setState(() => currentIndex = index);
              }
            },
            destinations: const [
              NavigationDestination(icon: Icon(Icons.today_outlined),selectedIcon: Icon(Icons.today_rounded),label: 'Дневник'),
              NavigationDestination(icon: Icon(Icons.menu_book_outlined),selectedIcon: Icon(Icons.menu_book_rounded),label: 'Рецепты'),
              NavigationDestination(icon: Icon(Icons.bar_chart_outlined),selectedIcon: Icon(Icons.bar_chart_rounded),label: 'Аналитика'),
              NavigationDestination(icon: Icon(Icons.person_outline_rounded),selectedIcon: Icon(Icons.person_rounded),label: 'Профиль'),
            ],
          ),
        ]),
      ),
    );
  }
}
