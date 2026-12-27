import 'package:wild/l10n/app_strings.dart';
import 'package:wild/settings/settings_widgets.dart' show settingsAppBar;
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/ios_solid_surface.dart';
import 'package:wild/widgets/ios_top_bar_backdrop.dart';
import 'package:wild/widgets/platform_controls.dart';
import 'package:flutter/material.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/app_loading_indicator.dart';
import 'package:wild/widgets/left_aligned_scrollable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'account_cubit.dart';

class AccountPage extends StatelessWidget {
  const AccountPage({super.key, this.cubit});

  final AccountCubit? cubit;

  @override
  Widget build(BuildContext context) {
    final scaffold = IosTopBarScaffold(
      appBar:
          usesAppleGlass
              ? settingsAppBar(context, context.ui('账户'))
              : AppBar(title: Text(context.ui('账户'))),
      body: BlocBuilder<AccountCubit, AccountState>(
        builder: (context, state) {
          switch (state.status) {
            case AccountStatus.loading:
              return const CenteredLoadingIndicator();
            case AccountStatus.error:
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        state.errorMessage ?? context.ui('加载失败'),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      usesMaterialYou
                          ? AppButton.tonal(
                            onPressed: () {
                              context.read<AccountCubit>().loadUserDetail();
                            },
                            child: Text(context.ui('重试')),
                          )
                          : AppButton.elevated(
                            onPressed: () {
                              context.read<AccountCubit>().loadUserDetail();
                            },
                            child: Text(context.ui('重试')),
                          ),
                    ],
                  ),
                ),
              );
            case AccountStatus.loaded:
              final userDetail = state.userDetail;
              if (userDetail == null) {
                return AppEmptyState(
                  icon: Icons.person_off_outlined,
                  message: context.ui('未找到用户信息'),
                );
              }
              return LeftAlignedScrollView(
                topInset: 16,
                bottomInset: 24,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (usesMaterialYou || usesAppleGlass) ...[
                      _buildHeroHeader(
                        context,
                        username: userDetail.username,
                        nickname: userDetail.nickname,
                        level: userDetail.level,
                        title: userDetail.title,
                      ),
                      const SizedBox(height: 16),
                    ],
                    _buildSection(context, context.ui('基本信息'), [
                      _buildInfoRow(context, '用户名', userDetail.username),
                      _buildInfoRow(context, '昵称', userDetail.nickname),
                      _buildInfoRow(context, '用户ID', userDetail.userId),
                      _buildInfoRow(context, '等级', userDetail.level),
                      _buildInfoRow(context, '头衔', userDetail.title),
                      _buildInfoRow(context, '性别', userDetail.sex),
                    ]),
                    const SizedBox(height: 16),
                    _buildSection(context, context.ui('联系方式'), [
                      _buildInfoRow(context, '邮箱', userDetail.email),
                      _buildInfoRow(context, 'QQ', userDetail.qq),
                      _buildInfoRow(context, 'MSN', userDetail.msn),
                      _buildInfoRow(context, '网站', userDetail.web),
                    ]),
                    const SizedBox(height: 16),
                    _buildSection(context, context.ui('账户信息'), [
                      _buildInfoRow(context, '注册日期', userDetail.registerDate),
                      _buildInfoRow(context, '贡献值', userDetail.contributePoint),
                      _buildInfoRow(context, '经验值', userDetail.experienceValue),
                      _buildInfoRow(context, '持有积分', userDetail.holdingPoints),
                      _buildInfoRow(
                        context,
                        '好友数量',
                        userDetail.quantityOfFriends,
                      ),
                      _buildInfoRow(context, '邮件数量', userDetail.quantityOfMail),
                      _buildInfoRow(
                        context,
                        '收藏数量',
                        userDetail.quantityOfCollection,
                      ),
                      _buildInfoRow(
                        context,
                        '每日推荐',
                        userDetail.quantityOfRecommendDaily,
                      ),
                    ]),
                    const SizedBox(height: 16),
                    _buildSection(context, context.ui('个人签名'), [
                      _buildInfoRow(
                        context,
                        '签名',
                        userDetail.personalizedSignature,
                      ),
                      _buildInfoRow(
                        context,
                        '描述',
                        userDetail.personalizedDescription,
                      ),
                    ]),
                    const SizedBox(height: 24),
                  ],
                ),
              );
            default:
              return const SizedBox();
          }
        },
      ),
    );
    if (cubit != null) {
      return BlocProvider.value(value: cubit!, child: scaffold);
    }
    return BlocProvider(
      create: (context) => AccountCubit()..loadUserDetail(),
      child: scaffold,
    );
  }

  Widget _buildHeroHeader(
    BuildContext context, {
    required String username,
    required String nickname,
    required String level,
    required String title,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final displayName = nickname.trim().isNotEmpty ? nickname.trim() : username;
    final initial =
        displayName.characters.isEmpty ? '读' : displayName.characters.first;
    final inner = Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color:
                  usesAppleGlass
                      ? colors.primary.withValues(alpha: .14)
                      : colors.primaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              initial,
              style: theme.textTheme.headlineSmall?.copyWith(
                color:
                    usesAppleGlass ? colors.primary : colors.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(displayName, style: theme.textTheme.titleLarge),
                if (username.isNotEmpty && username != displayName) ...[
                  const SizedBox(height: 2),
                  Text(
                    '@$username',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                if (level.isNotEmpty || title.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (level.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: ShapeDecoration(
                            color:
                                usesAppleGlass
                                    ? colors.primary.withValues(alpha: .10)
                                    : colors.secondaryContainer,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            level,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color:
                                  usesAppleGlass
                                      ? colors.primary
                                      : colors.onSecondaryContainer,
                            ),
                          ),
                        ),
                      if (title.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: ShapeDecoration(
                            color:
                                usesAppleGlass
                                    ? colors.surfaceContainerHighest
                                    : colors.tertiaryContainer,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            title,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color:
                                  usesAppleGlass
                                      ? colors.onSurfaceVariant
                                      : colors.onTertiaryContainer,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    if (usesAppleGlass) {
      return IosGroupedCardSurface(color: colors.surface, child: inner);
    }
    return Card(child: inner);
  }

  Widget _buildSection(
    BuildContext context,
    String title,
    List<Widget> children,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final body = Padding(
      padding: EdgeInsets.all(usesMaterialYou || usesAppleGlass ? 20 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color:
                  usesMaterialYou || usesAppleGlass ? colors.primary : null,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
    if (usesAppleGlass) {
      return IosGroupedCardSurface(color: colors.surface, child: body);
    }
    return AppleGlassCard(child: body);
  }

  Widget _buildInfoRow(BuildContext context, String labelKey, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              context.ui(labelKey),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? context.ui('未设置') : value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
