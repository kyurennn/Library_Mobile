import 'package:flutter/material.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/data/models/room_model.dart';

class RoomImage extends StatelessWidget {
  const RoomImage(this.room, {super.key});
  final Room room;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(
      color: AppColors.subtle,
      child: Icon(
        Icons.meeting_room_outlined,
        color: AppColors.textMuted,
        size: 38,
      ),
    );
    final url = room.imageUrl;
    if (url == null) return placeholder;
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}
