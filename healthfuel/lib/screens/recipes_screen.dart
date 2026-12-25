import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/recipe_cubit.dart';
import '../cubit/recipe_state.dart';
import '../models/recipe.dart';
import '../repositories/recipe_repository.dart';
import '../widgets/hf_ui.dart';
import 'create_recipe_screen.dart';
import 'recipe_detail_screen.dart';

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key, this.fromDiary = false, this.initialMealType});
  final bool fromDiary;
  final String? initialMealType;
  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final Set<String> _favoritePending = {};
  Timer? _debounce;
  String _category = 'Все';
  bool _favorites = false;
  static const categories = ['Все', 'Завтрак', 'Обед', 'Ужин', 'Перекус', 'Другое'];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
    final api = context.read<RecipeRepository>().apiClient;
    if (api.usesLocalSession) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final wasOffline = api.isOffline;
        await api.refreshConnection();
        if (!mounted) return;
        if (!api.isOffline) {
          if (wasOffline) _load();
          return;
        }
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(const SnackBar(
          content: Text('Сервер недоступен. В автономном режиме доступен сохранённый каталог рецептов.'),
          duration: Duration(seconds: 5),
        ));
      });
    }
  }

  Future<void> _load() => context.read<RecipeCubit>().loadRecipes(
    query: _search.text.trim(), category: _category, favoritesOnly: _favorites);

  void _top() { if (_scroll.hasClients) _scroll.jumpTo(0); }
  void _submit() {
    _debounce?.cancel();
    _top();
    _load();
  }

  void _onScroll() {
    final cubit = context.read<RecipeCubit>();
    final state = cubit.state;
    if (_scroll.hasClients && _scroll.position.extentAfter < 350 &&
        state is RecipeLoaded && state.hasMore && !state.isLoadingMore && state.loadMoreError == null) {
      cubit.loadMore();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _toggleFavorite(Recipe recipe) async {
    setState(() => _favoritePending.add(recipe.id));
    try {
      await context.read<RecipeCubit>().setFavorite(recipe.id, !recipe.isFavorite);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _favoritePending.remove(recipe.id));
    }
  }

  Future<void> _open(Recipe recipe) async {
    final added = await Navigator.push<bool>(context, MaterialPageRoute(
      builder: (_) => RecipeDetailScreen(recipe: recipe,
        initialMealType: widget.initialMealType, returnOnAdd: widget.fromDiary),
    ));
    if (mounted && widget.fromDiary && added == true) Navigator.pop(context, true);
  }

  Widget _card(Recipe recipe) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => _open(recipe),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          HfIconTile(mealIcon(recipe.category), size: 60,
            color: mealColor(recipe.category), background: mealBackground(recipe.category)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(recipe.name, style: Theme.of(context).textTheme.titleMedium,
              maxLines: 3, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text(recipe.category, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 7),
            Wrap(spacing: 7, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.local_fire_department_outlined, size: 15, color: HfColors.fat),
                const SizedBox(width: 3),
                Text('${recipe.nutritionEstimated ? '≈ ' : ''}${hfNumber(recipe.calories, 0)} ккал',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              ]),
              const Text('/ 100 г', style: TextStyle(fontSize: 11, color: HfColors.muted)),
            ]),
            const SizedBox(height: 5),
            Wrap(spacing: 9, runSpacing: 4, children: [
              Text('Б ${hfNumber(recipe.protein)}', style: const TextStyle(fontSize: 12, color: HfColors.protein, fontWeight: FontWeight.w600)),
              Text('Ж ${hfNumber(recipe.fat)}', style: const TextStyle(fontSize: 12, color: HfColors.fat, fontWeight: FontWeight.w600)),
              Text('У ${hfNumber(recipe.carbs)} г', style: const TextStyle(fontSize: 12, color: HfColors.carbs, fontWeight: FontWeight.w600)),
            ]),
          ])),
          IconButton(
            tooltip: recipe.isFavorite ? 'Убрать из избранного' : 'В избранное',
            icon: Icon(recipe.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: recipe.isFavorite ? HfColors.red : HfColors.muted),
            onPressed: _favoritePending.contains(recipe.id) ? null : () => _toggleFavorite(recipe),
          ),
        ]),
      ),
    ),
  );

  Widget _filters() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 5, 16, 8),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: _search,
        maxLength: 200,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Название или ингредиент', counterText: '',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _search.text.isEmpty ? null : IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Очистить поиск',
            onPressed: () { setState(() => _search.clear()); _submit(); },
          ),
        ),
        onChanged: (_) {
          setState(() {});
          _debounce?.cancel();
          _debounce = Timer(const Duration(milliseconds: 350), () {
            if (mounted) _submit();
          });
        },
        onSubmitted: (_) => _submit(),
      ),
      const SizedBox(height: 10),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
        FilterChip(
          avatar: Icon(_favorites ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 17),
          label: const Text('Избранное'), selected: _favorites,
          onSelected: (value) { setState(() => _favorites = value); _submit(); },
        ),
        const SizedBox(width: 8),
        for (final category in categories) ...[
          ChoiceChip(label: Text(category), selected: _category == category,
            onSelected: (_) { setState(() => _category = category); _submit(); }),
          const SizedBox(width: 7),
        ],
      ])),
    ]),
  );

  void _reset() {
    setState(() { _search.clear(); _category = 'Все'; _favorites = false; });
    _submit();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.fromDiary ? 'Выбрать блюдо' : 'Рецепты'),
      actions: [
        IconButton(icon: const Icon(Icons.refresh_rounded), tooltip: 'Обновить', onPressed: _submit),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateRecipeScreen())),
      icon: const Icon(Icons.add_rounded), label: const Text('Рецепт'),
      tooltip: 'Создать рецепт',
    ),
    body: SafeArea(top: false, child: Column(children: [
      _filters(),
      Expanded(child: BlocBuilder<RecipeCubit, RecipeState>(builder: (context, state) {
        if (state is RecipeLoading || state is RecipeInitial) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state is RecipeFailure) {
          return Center(child: HfEmpty(icon: Icons.cloud_off_outlined, title: 'Не удалось загрузить',
            message: state.message, action: FilledButton(onPressed: _submit, child: const Text('Повторить'))));
        }
        final loaded = state as RecipeLoaded;
        return RefreshIndicator(onRefresh: _load, child: ListView.builder(
          controller: _scroll, physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
          itemCount: loaded.recipes.length + 2,
          itemBuilder: (_, index) {
            if (index == 0) return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text('Найдено: ${loaded.count}', style: Theme.of(context).textTheme.bodySmall),
            );
            if (index <= loaded.recipes.length) return _card(loaded.recipes[index - 1]);
            if (loaded.recipes.isEmpty) return HfEmpty(
              icon: _favorites ? Icons.favorite_border_rounded : Icons.search_off_rounded,
              title: _favorites ? 'Нет избранных рецептов' : 'Рецепты не найдены',
              action: TextButton(onPressed: _reset, child: const Text('Сбросить фильтры')),
            );
            if (loaded.isLoadingMore) return const Center(child: Padding(
              padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
            if (loaded.loadMoreError != null) return HfEmpty(
              icon: Icons.cloud_off_outlined, title: 'Не удалось загрузить следующую страницу',
              action: TextButton(onPressed: () => context.read<RecipeCubit>().loadMore(), child: const Text('Повторить')));
            if (loaded.hasMore) return OutlinedButton(
              onPressed: () => context.read<RecipeCubit>().loadMore(), child: const Text('Загрузить ещё'));
            return const SizedBox.shrink();
          },
        ));
      })),
    ])),
  );
}
