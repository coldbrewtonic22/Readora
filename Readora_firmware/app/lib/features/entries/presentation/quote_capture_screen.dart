import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/strings/app_strings.dart';
import '../../books/application/books_providers.dart';
import '../../books/presentation/book_visuals.dart';

class QuoteCaptureScreen extends ConsumerStatefulWidget {
  const QuoteCaptureScreen({this.bookId, super.key});
  final String? bookId;
  @override
  ConsumerState<QuoteCaptureScreen> createState() => _QuoteCaptureScreenState();
}

class _QuoteCaptureScreenState extends ConsumerState<QuoteCaptureScreen> {
  final _picker = ImagePicker();
  final _recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  String? _image;
  List<String> _lines = const [];
  final _selected = <int>{};
  bool _working = false;
  bool _failed = false;

  @override
  void dispose() {
    _recognizer.close();
    super.dispose();
  }

  Future<void> _capture(ImageSource source) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final photo = await _picker.pickImage(
        source: source,
        maxWidth: 2560,
        maxHeight: 2560,
      );
      if (photo == null || !mounted) return;
      final crop = await ImageCropper().cropImage(
        sourcePath: photo.path,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: AppStrings.ocrCrop,
            toolbarColor: AppTokens.readingNight,
            toolbarWidgetColor: AppTokens.readingInk,
            lockAspectRatio: false,
          ),
        ],
      );
      if (crop == null || !mounted) return;
      setState(() => _image = crop.path);
      final recognized = await _recognizer.processImage(
        InputImage.fromFilePath(crop.path),
      );
      if (!mounted) return;
      final lines = recognized.blocks
          .expand((block) => block.lines)
          .map((line) => line.text.trim())
          .where((line) => line.isNotEmpty)
          .toList();
      setState(() {
        _failed = lines.isEmpty;
        _lines = lines;
        _selected.clear();
      });
    } on Exception {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _compose({String? text}) => context.pushReplacement(
    Uri(
      path: '/entry/new',
      queryParameters: {if (widget.bookId != null) 'book': widget.bookId!},
    ).toString(),
    extra: text,
  );

  @override
  Widget build(BuildContext context) {
    if (_lines.isNotEmpty && !_failed) return _selection(context);
    if (_failed) return _failure(context);
    return Scaffold(
      backgroundColor: AppTokens.readingNight,
      appBar: _header(context, AppStrings.ocrCapture, camera: true),
      body: Center(
        child: _working
            ? const CircularProgressIndicator(color: AppTokens.lamp)
            : SvgPicture.asset(
                'assets/figma/ocr-crop-frame.svg',
                excludeFromSemantics: true,
              ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: AppTokens.readingInk.withValues(alpha: .06),
                  borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Text(
                    AppStrings.ocrPrivacy,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTokens.readingInk, fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(height: 36),
              Center(
                child: SizedBox(
                  width: 264,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton.filled(
                          tooltip: AppStrings.ocrGallery,
                          style: IconButton.styleFrom(
                            backgroundColor: AppTokens.readingInk.withValues(
                              alpha: .06,
                            ),
                            foregroundColor: AppTokens.readingInk,
                            fixedSize: const Size.square(56),
                          ),
                          onPressed: _working
                              ? null
                              : () => _capture(ImageSource.gallery),
                          icon: const Icon(Symbols.photo_library_rounded),
                        ),
                      ),
                      IconButton(
                        tooltip: AppStrings.ocrCapture,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 72,
                          minHeight: 72,
                        ),
                        onPressed: _working
                            ? null
                            : () => _capture(ImageSource.camera),
                        icon: SvgPicture.asset(
                          'assets/figma/ocr-shutter.svg',
                          excludeFromSemantics: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  AppBar _header(BuildContext context, String title, {bool camera = false}) =>
      AppBar(
        toolbarHeight: bookToolbarHeight(context),
        titleSpacing: 0,
        backgroundColor: camera ? AppTokens.readingNight : null,
        foregroundColor: camera ? AppTokens.readingInk : null,
        leading: camera ? CloseButton(onPressed: () => context.pop()) : null,
        title: Text(
          title,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),
      );

  Widget _imagePreview(double height, {double? width}) {
    final path = _image;
    final fallback = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(width == null ? 8 : 4),
      child: SizedBox(
        width: width ?? double.infinity,
        height: height,
        child: path == null
            ? fallback
            : ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Image.file(
                  File(path),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => fallback,
                ),
              ),
      ),
    );
  }

  Widget _failure(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: _header(context, AppStrings.ocrCapture),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          _imagePreview(160),
          const SizedBox(height: 36),
          Center(
            child: CircleAvatar(
              radius: 44,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.primary,
              child: const Icon(Symbols.document_scanner_rounded, size: 48),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            AppStrings.ocrFailure,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              height: 22 / 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              AppStrings.ocrFailureHint,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 20 / 14,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: FilledButton.tonalIcon(
              onPressed: _working ? null : () => _capture(ImageSource.camera),
              icon: const Icon(Symbols.photo_camera_rounded, size: 18),
              label: const Text(AppStrings.ocrRetry),
            ),
          ),
          const SizedBox(height: 36),
          Center(
            child: TextButton.icon(
              onPressed: _working ? null : _compose,
              icon: const Icon(Symbols.edit_rounded, size: 18),
              label: const Text(AppStrings.ocrManual),
            ),
          ),
        ],
      ),
    );
  }

  Widget _selection(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final book = widget.bookId == null
        ? null
        : ref
              .watch(booksStreamProvider)
              .value
              ?.where((book) => book.id == widget.bookId)
              .firstOrNull;
    final preview = [
      for (final (index, line) in _lines.indexed)
        if (_selected.contains(index)) line,
    ].join('\n');
    return Scaffold(
      appBar: _header(context, AppStrings.ocrSelect),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          Row(
            children: [
              for (var index = 0; index < 3; index++) ...[
                Container(
                  width: 24,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  AppStrings.ocrStep,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _imagePreview(40, width: 56),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (book != null)
                      Text(
                        book.title,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 20 / 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    Text(
                      AppStrings.ocrRecognized(_lines.length),
                      style: TextStyle(
                        fontSize: 12,
                        height: 16 / 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  AppStrings.ocrSelected(_selected.length, _lines.length),
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  if (_selected.length == _lines.length) {
                    _selected.clear();
                  } else {
                    _selected.addAll(
                      List.generate(_lines.length, (index) => index),
                    );
                  }
                }),
                child: Text(
                  _selected.length == _lines.length
                      ? AppStrings.ocrUnselectAll
                      : AppStrings.ocrSelectAll,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final (index, line) in _lines.indexed)
            Semantics(
              checked: _selected.contains(index),
              child: Material(
                color: _selected.contains(index)
                    ? colors.primaryContainer
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setState(() {
                    if (!_selected.remove(index)) _selected.add(index);
                  }),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          Icon(
                            _selected.contains(index)
                                ? Symbols.check_box_rounded
                                : Symbols.check_box_outline_blank_rounded,
                            fill: _selected.contains(index) ? 1 : 0,
                            color: _selected.contains(index)
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              line,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                color: _selected.contains(index)
                                    ? colors.primary
                                    : colors.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (preview.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              AppStrings.ocrPreview,
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: colors.outlineVariant),
                color: colors.surface,
              ),
              child: Text(preview, style: AppTokens.quoteItalic),
            ),
          ],
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: FilledButton.icon(
            onPressed: _selected.isEmpty ? null : () => _compose(text: preview),
            icon: const Icon(Symbols.chevron_right_rounded, size: 18),
            label: const Text(AppStrings.ocrNext),
          ),
        ),
      ),
    );
  }
}
