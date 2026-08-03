import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../models/attachment.dart';

/// Result of a change in [AttachmentPicker]'s selection.
class PickedAttachments {
  const PickedAttachments({
    required this.staged,
    required this.removedExisting,
  });

  /// Newly picked files, not yet uploaded.
  final List<XFile> staged;

  /// Previously-uploaded attachments the user removed in this session.
  final List<Attachment> removedExisting;
}

/// Generic camera/gallery attachment picker. Stages picked files locally —
/// the caller is responsible for uploading them (e.g. via
/// `AttachmentRepository`) once the owning record has an id. Knows nothing
/// about any specific feature.
class AttachmentPicker extends StatefulWidget {
  const AttachmentPicker({
    super.key,
    this.existingAttachments = const [],
    required this.onChanged,
    this.fetchExistingBytes,
  });

  final List<Attachment> existingAttachments;
  final ValueChanged<PickedAttachments> onChanged;

  /// Loads the raw bytes of an already-uploaded attachment on demand, so it
  /// can be viewed full-screen. If omitted, existing attachments aren't
  /// tappable.
  final Future<Uint8List> Function(Attachment)? fetchExistingBytes;

  @override
  State<AttachmentPicker> createState() => _AttachmentPickerState();
}

class _AttachmentPickerState extends State<AttachmentPicker> {
  final _picker = ImagePicker();
  final List<XFile> _staged = [];
  final List<Attachment> _removedExisting = [];

  void _notify() {
    widget.onChanged(
      PickedAttachments(staged: _staged, removedExisting: _removedExisting),
    );
  }

  Future<void> _pick(ImageSource source) async {
    final file = await _picker.pickImage(source: source, imageQuality: 80);
    if (file == null) return;
    setState(() => _staged.add(file));
    _notify();
  }

  void _removeStaged(XFile file) {
    setState(() => _staged.remove(file));
    _notify();
  }

  void _removeExisting(Attachment attachment) {
    setState(() => _removedExisting.add(attachment));
    _notify();
  }

  Future<void> _showSourceSheet() async {
    final colors = Theme.of(context).extension<AppColors>()!;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.sheetHandle,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            ListTile(
              leading: Icon(Icons.photo_camera_outlined, color: colors.accent),
              title: Text('Camera',
                  style: TextStyle(color: colors.textPrimary)),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: Icon(Icons.photo_library_outlined, color: colors.accent),
              title: Text('Gallery',
                  style: TextStyle(color: colors.textPrimary)),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source != null) await _pick(source);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final visibleExisting = widget.existingAttachments
        .where((a) => !_removedExisting.contains(a))
        .toList();

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final attachment in visibleExisting)
          _ExistingTile(
            attachment: attachment,
            colors: colors,
            onRemove: () => _removeExisting(attachment),
            fetchBytes: widget.fetchExistingBytes,
          ),
        for (final file in _staged)
          _StagedTile(
            file: file,
            colors: colors,
            onRemove: () => _removeStaged(file),
          ),
        _AddTile(colors: colors, onTap: _showSourceSheet),
      ],
    );
  }
}

const double _tileSize = 72;

class _AddTile extends StatelessWidget {
  const _AddTile({required this.colors, required this.onTap});

  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: DottedContainer(
        colors: colors,
        child: Icon(Icons.add_a_photo_outlined, color: colors.accent, size: 22),
      ),
    );
  }
}

/// Simple dashed-look container (solid, low-opacity border — avoids a
/// third-party dependency just for a dashed line).
class DottedContainer extends StatelessWidget {
  const DottedContainer({super.key, required this.colors, required this.child});

  final AppColors colors;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _tileSize,
      height: _tileSize,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.accent.withValues(alpha: 0.4)),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}

class _StagedTile extends StatelessWidget {
  const _StagedTile({
    required this.file,
    required this.colors,
    required this.onRemove,
  });

  final XFile file;
  final AppColors colors;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return _ThumbnailFrame(
      colors: colors,
      onRemove: onRemove,
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) =>
            _ImageViewerDialog(bytesFuture: file.readAsBytes()),
      ),
      child: FutureBuilder<Uint8List>(
        future: file.readAsBytes(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: colors.accent,
                ),
              ),
            );
          }
          return Image.memory(snapshot.data!, fit: BoxFit.cover);
        },
      ),
    );
  }
}

class _ExistingTile extends StatelessWidget {
  const _ExistingTile({
    required this.attachment,
    required this.colors,
    required this.onRemove,
    this.fetchBytes,
  });

  final Attachment attachment;
  final AppColors colors;
  final VoidCallback onRemove;
  final Future<Uint8List> Function(Attachment)? fetchBytes;

  @override
  Widget build(BuildContext context) {
    final canView = fetchBytes != null;
    return _ThumbnailFrame(
      colors: colors,
      onRemove: onRemove,
      onTap: canView
          ? () => showDialog<void>(
                context: context,
                builder: (_) => _ImageViewerDialog(
                  bytesFuture: fetchBytes!(attachment),
                ),
              )
          : null,
      child: Container(
        color: colors.accentSubtle,
        padding: const EdgeInsets.all(4),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.description_outlined, color: colors.accent, size: 20),
            const SizedBox(height: 2),
            Text(
              attachment.fileName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 9, color: colors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThumbnailFrame extends StatelessWidget {
  const _ThumbnailFrame({
    required this.colors,
    required this.child,
    required this.onRemove,
    this.onTap,
  });

  final AppColors colors;
  final Widget child;
  final VoidCallback onRemove;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _tileSize,
      height: _tileSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: _tileSize,
              height: _tileSize,
              child: onTap != null
                  ? InkWell(onTap: onTap, child: child)
                  : child,
            ),
          ),
          Positioned(
            top: -6,
            right: -6,
            child: InkWell(
              onTap: onRemove,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.danger,
                ),
                child: const Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen viewer for a single attachment, opened via [showDialog].
class _ImageViewerDialog extends StatelessWidget {
  const _ImageViewerDialog({required this.bytesFuture});

  final Future<Uint8List> bytesFuture;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: EdgeInsets.zero,
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: Center(
              child: FutureBuilder<Uint8List>(
                future: bytesFuture,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text(
                      'Could not load attachment',
                      style: TextStyle(color: Colors.white),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const CircularProgressIndicator(
                      color: Colors.white,
                    );
                  }
                  return InteractiveViewer(
                    child: Image.memory(snapshot.data!),
                  );
                },
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
