import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/utils/member_card.dart';

class MemberAvatar extends StatelessWidget {
  const MemberAvatar({super.key});

  @override
  Widget build(BuildContext context) {
    final session = AuthSession.instance;
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final uri = Uri.tryParse(session.currentUser?.avatarUrl?.trim() ?? '');
        final fallback = ColoredBox(
          color: AppColors.subtle,
          child: Center(
            child: Text(
              MemberCard.firstName.characters.first.toUpperCase(),
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ),
        );
        return ClipOval(
          child: session.isOffline
              ? Image.asset(
                  'assets/images/profile_avatar.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => fallback,
                )
              : uri != null &&
                    uri.host.isNotEmpty &&
                    (uri.scheme == 'https' || uri.scheme == 'http')
              ? Image.network(
                  uri.toString(),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => fallback,
                )
              : fallback,
        );
      },
    );
  }
}
