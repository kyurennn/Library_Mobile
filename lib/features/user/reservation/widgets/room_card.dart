import 'dart:math';

import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/data/models/room_model.dart';

// Kartu ruangan: foto, lokasi, fasilitas, ringkasan sesi, dan tombol pilih sesi
class RoomCard extends StatelessWidget {
  final Room room;
  final VoidCallback onPressed;

  const RoomCard({super.key, required this.room, required this.onPressed});

  static const Color _cardBg = AppColors.card;
  static const Color _cardBorder = AppColors.border;
  static const Color _primary = AppColors.primary;
  static const Color _green = AppColors.success;
  static const Color _textPrimary = AppColors.textPrimary;
  static const Color _textGrey = AppColors.textSecondary;
  static const Color _subGrey = AppColors.textMuted;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildImage(),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      color: _textGrey,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      room.location,
                      style: const TextStyle(color: _textGrey, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  room.name,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: room.facilities.map(_buildFacilityChip).toList(),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Pilih Sesi:',
                  style: TextStyle(color: _textGrey, fontSize: 12),
                ),
                const SizedBox(height: 10),
                _buildSessionSummary(),
              ],
            ),
          ),
          const Divider(color: _cardBorder, height: 1),
          InkWell(
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    room.preselectedIndex != null
                        ? 'Pesan Ruangan'
                        : 'Pilih Sesi',
                    style: const TextStyle(
                      color: _primary,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    color: _primary,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImage() {
    return SizedBox(
      height: 150,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            room.imageAsset,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              color: AppColors.subtle,
              child: const Icon(
                Icons.meeting_room_outlined,
                color: _textGrey,
                size: 36,
              ),
            ),
          ),
          Positioned(top: 10, left: 10, child: _buildBadge()),
        ],
      ),
    );
  }

  // Badge ketersediaan di pojok foto
  Widget _buildBadge() {
    final available = room.availableCount;
    final Widget content;

    if (available == 0) {
      final ended =
          room.sessions.isNotEmpty && room.sessions.every((s) => s.isPassed);
      content = Text(
        ended ? 'Sesi Berakhir' : 'Penuh',
        style: TextStyle(
          color: ended ? _textGrey : AppColors.danger,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      );
    } else if (available <= 2) {
      content = Text(
        '$available Slot Tersisa',
        style: const TextStyle(
          color: AppColors.warning,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      );
    } else {
      content = const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, color: _green, size: 7),
          SizedBox(width: 6),
          Text(
            'Tersedia',
            style: TextStyle(
              color: _green,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
      ),
      child: content,
    );
  }

  Widget _buildFacilityChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.subtle,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(color: _textPrimary, fontSize: 11.5),
      ),
    );
  }

  // Ringkasan maksimal 3 sesi, mengutamakan yang belum lewat
  Widget _buildSessionSummary() {
    final passed = room.sessions.takeWhile((s) => s.isPassed).length;
    final skip = min(passed, max(0, room.sessions.length - 3));
    final shown = room.sessions.skip(skip).take(3).toList();

    return Row(
      children: [
        for (int i = 0; i < shown.length; i++)
          Expanded(
            child: _buildSummaryItem(
              shown[i],
              skip + i == room.preselectedIndex,
            ),
          ),
      ],
    );
  }

  Widget _buildSummaryItem(RoomSession session, bool isSelected) {
    if (!session.isAvailable) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              session.timeRange,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _subGrey,
                fontSize: 12,
                decoration: TextDecoration.lineThrough,
                decorationColor: _subGrey,
              ),
            ),
          ),
          if (!session.isPassed) ...[
            const SizedBox(width: 3),
            const Icon(Icons.lock_outline, color: _subGrey, size: 12),
          ],
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            session.timeRange,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isSelected ? _primary : _textPrimary,
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
        if (isSelected) ...[
          const SizedBox(width: 3),
          const Icon(Icons.check, color: _primary, size: 13),
        ],
      ],
    );
  }
}