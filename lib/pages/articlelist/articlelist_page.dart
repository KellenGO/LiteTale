import 'package:wild/l10n/app_strings.dart';
import 'package:wild/widgets/platform_controls.dart';
import 'package:flutter/material.dart';
import 'package:wild/widgets/book_grid_delegate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../cubits/articlelist_cubit.dart';
import 'package:wild/widgets/novel_card.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/widgets/app_loading_indicator.dart';

class ArticlelistPage extends StatefulWidget {
  const ArticlelistPage({super.key});

  @override
  State<ArticlelistPage> createState() => _ArticlelistPageState();
}

class _ArticlelistPageState extends State<ArticlelistPage> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    context.read<ArticlelistCubit>().loadNovels();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      context.read<ArticlelistCubit>().loadNovels();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ArticlelistCubit, ArticlelistState>(
      builder: (context, state) {
        if (state is ArticlelistError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 40,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(height: 12),
                  Text(state.message, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  AppButton.filled(
                    onPressed:
                        () => context.read<ArticlelistCubit>().loadNovels(
                          refresh: true,
                        ),
                    child: Text(context.ui('重试')),
                  ),
                ],
              ),
            ),
          );
        }

        if (state is ArticlelistLoaded) {
          return RefreshIndicator.adaptive(
            onRefresh:
                () =>
                    context.read<ArticlelistCubit>().loadNovels(refresh: true),
            child:
                state.novels.isEmpty
                    ? state.hasMore
                        ? const CenteredLoadingIndicator()
                        : ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(24),
                          children: [
                            const SizedBox(height: 120),
                            AppEmptyState(
                              icon: Icons.menu_book_outlined,
                              message: context.ui('暂无书目'),
                            ),
                          ],
                        )
                    : GridView.builder(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(8),
                      gridDelegate: const BookGridDelegate(
                        childAspectRatio: 0.7,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                      ),
                      itemCount: state.novels.length + (state.hasMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == state.novels.length) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.all(16.0),
                              child: AppLoadingIndicator(size: 24),
                            ),
                          );
                        }
                        final novel = state.novels[index];
                        return NovelCard.fromNovel(
                          novel: novel,
                          source: sourceOf(novel.id),
                          onTap: () {
                            Navigator.pushNamed(
                              context,
                              '/novel/info',
                              arguments: novel.id,
                            );
                          },
                        );
                      },
                    ),
          );
        }

        return const CenteredLoadingIndicator();
      },
    );
  }
}
