import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme.dart';
import '../../../providers/chat_provider.dart';
import '../minigame/game_result_bubble.dart';
import 'chat_image_grid.dart';
import 'location_bubble.dart';
import '../../../core/design_tokens.dart';

// Message Bubble Widget
class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMe;
  final VoidCallback? onLongPress;
  final VoidCallback? onRetry;
  final bool interactive;

  const MessageBubble({
    super.key,
    required this.message,
    required this.isMe,
    this.onLongPress,
    this.onRetry,
    this.interactive = true,
  });

  static LocationData? _parseLocation(String content) {
    if (!content.startsWith('__LOC__:')) return null;
    final parts = content.substring(8).split(':');
    if (parts.length < 2) return null;
    final coords = parts[0].split(',');
    if (coords.length != 2) return null;
    final lat = double.tryParse(coords[0]);
    final lng = double.tryParse(coords[1]);
    if (lat == null || lng == null) return null;
    return LocationData(lat, lng, parts.length > 1 ? parts[1] : '위치');
  }

  @override
  Widget build(BuildContext context) {
    final locData = _parseLocation(message.content);

    return Opacity(
      opacity: message.status == MessageStatus.sending ? 0.6 : 1.0,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: GestureDetector(
          onLongPress: onLongPress,
          behavior: HitTestBehavior.opaque,
          child: Row(
            mainAxisAlignment: isMe
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (isMe) ...[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (message.status == MessageStatus.sending)
                      SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.5,
                          color: AppTheme.textHint,
                        ),
                      )
                    else if (message.status == MessageStatus.failed)
                      GestureDetector(
                        onTap: onRetry,
                        child: Icon(
                          Icons.error_outline,
                          size: 16,
                          color: AppTheme.errorColor,
                        ),
                      )
                    else ...[
                      if (message.isRead)
                        Text(
                          '읽음',
                          style: TextStyle(
                            fontSize: AppType.caption,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      if (message.isEdited)
                        Text(
                          '수정됨',
                          style: TextStyle(
                            fontSize: AppType.caption,
                            color: AppTheme.textHint,
                          ),
                        ),
                    ],
                    Text(
                      DateFormat('a h:mm', 'ko').format(message.createdAt),
                      style: TextStyle(
                        fontSize: AppType.caption,
                        color: AppTheme.textHint,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: AppSpace.sm),
              ],
              // Bubble
              if (locData != null)
                LocationBubble(
                  data: locData,
                  isMe: isMe,
                  interactive: interactive,
                )
              else if (GameResultBubble.isGameMessage(message.content))
                GameResultBubble(
                  content: message.content,
                  isMe: isMe,
                  senderName: isMe ? '나' : (message.senderNickname ?? '상대방'),
                )
              else
                Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.65,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.lg,
                    vertical: AppSpace.md,
                  ),
                  decoration: BoxDecoration(
                    color: isMe ? AppTheme.primaryColor : AppTheme.cardColor,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(19),
                      topRight: const Radius.circular(19),
                      bottomLeft: Radius.circular(isMe ? 19 : 6),
                      bottomRight: Radius.circular(isMe ? 6 : 19),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (message.imageUrls.isNotEmpty) ...[
                        ChatImageGrid(
                          message: message,
                          isMe: isMe,
                          interactive: interactive,
                        ),
                        if (message.content.isNotEmpty)
                          const SizedBox(height: AppSpace.sm),
                      ],
                      if (message.content.isNotEmpty)
                        Text(
                          message.content,
                          style: TextStyle(
                            fontSize: AppType.sub,
                            color: isMe
                                ? AppTheme.onPrimary
                                : AppTheme.textPrimary,
                          ),
                        ),
                    ],
                  ),
                ),
              if (!isMe) ...[
                const SizedBox(width: AppSpace.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (message.isEdited)
                      Text(
                        '수정됨',
                        style: TextStyle(
                          fontSize: AppType.caption,
                          color: AppTheme.textHint,
                        ),
                      ),
                    Text(
                      DateFormat('a h:mm', 'ko').format(message.createdAt),
                      style: TextStyle(
                        fontSize: AppType.caption,
                        color: AppTheme.textHint,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
