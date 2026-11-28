import 'package:material_ui/material_ui.dart';

import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// One attachment row: type icon, name, "PDF · 1.2 MB", and a trailing
/// action (chevron to open, or a remove button for pending files).
class AttachmentTile extends StatelessWidget {
  const AttachmentTile({
    super.key,
    required this.name,
    required this.size,
    required this.mimeType,
    this.onTap,
    this.trailing,
  });

  final String name;
  final int size;
  final String mimeType;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPdf = mimeType == 'application/pdf';
    final kind = isPdf ? 'PDF' : 'Image';
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: context.colors.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
                color: isPdf ? context.colors.error : context.colors.secondary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '$kind · ${formatBytes(size)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            trailing ??
                Icon(
                  Icons.chevron_right_rounded,
                  color: context.colors.onSurfaceVariant,
                ),
          ],
        ),
      ),
    );
  }
}
