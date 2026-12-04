import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_x.dart';
import '../../../core/utils/time_ago.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../data/models/app_notification.dart';
import '../../../data/providers.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    final container = ProviderScope.containerOf(context, listen: false);
    Future<void>(() async {
      try {
        await container.read(notificationsProvider.future);
        await container.read(socialRepositoryProvider).markNotificationsRead();
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        container.invalidate(notificationsProvider);
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('الإشعارات')),
      body: items.when(
        skipLoadingOnReload: true,
        skipLoadingOnRefresh: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => const Center(child: Text('تعذّر تحميل الإشعارات')),
        data: (list) => RefreshIndicator(
          onRefresh: () => ref.refresh(notificationsProvider.future),
          child: list.isEmpty
              ? ListView(
                  children: const [
                    SizedBox(height: 160),
                    Center(child: Text('لا توجد إشعارات بعد')),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: list.length,
                  itemBuilder: (context, i) => _NotificationTile(list[i]),
                ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile(this.item);

  final AppNotification item;

  IconData get _icon => switch (item.type) {
        NotificationType.like => Icons.favorite_rounded,
        NotificationType.comment => Icons.mode_comment_rounded,
        NotificationType.follow => Icons.person_add_alt_1_rounded,
        NotificationType.mention => Icons.alternate_email_rounded,
        NotificationType.message => Icons.mail_rounded,
      };

  Color get _color => switch (item.type) {
        NotificationType.like => AppColors.rose,
        NotificationType.comment => AppColors.violet,
        NotificationType.follow => const Color(0xFF0E9F6E),
        NotificationType.mention => AppColors.amber,
        NotificationType.message => const Color(0xFF2563EB),
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      color: item.isRead ? null : context.colors.primary.withAlpha(16),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            UserAvatar(user: item.user, radius: 24),
            PositionedDirectional(
              bottom: -2,
              end: -4,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: _color,
                  shape: BoxShape.circle,
                  border: Border.all(color: context.colors.surface, width: 2),
                ),
                child: Icon(_icon, size: 11, color: Colors.white),
              ),
            ),
          ],
        ),
        title: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: item.user.name,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              TextSpan(text: ' ${item.text}'),
            ],
          ),
        ),
        subtitle: Text(timeAgoAr(item.createdAt)),
      ),
    );
  }
}
