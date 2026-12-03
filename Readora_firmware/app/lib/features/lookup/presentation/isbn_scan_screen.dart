import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:readora/app/theme/tokens.dart';
import 'package:readora/core/errors/app_exception.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/core/utils/isbn.dart';
import 'package:readora/features/books/application/books_providers.dart';
import 'package:readora/features/lookup/data/book_lookup.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/books/presentation/book_visuals.dart';

class IsbnScanScreen extends ConsumerStatefulWidget {
  const IsbnScanScreen({super.key});

  @override
  ConsumerState<IsbnScanScreen> createState() => _IsbnScanScreenState();
}

class _IsbnScanScreenState extends ConsumerState<IsbnScanScreen> {
  final _scanner = MobileScannerController(
    formats: const [BarcodeFormat.ean13],
  );
  String? _isbn;
  String? _message;
  String? _deletingBookId;
  bool _busy = false;
  bool _openingInput = false;
  bool _armed = true;

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_busy || _openingInput || !_armed) return;
    for (final code in capture.barcodes) {
      final isbn = normalizeIsbn(code.rawValue ?? '');
      if (isbn != null) {
        _lookup(isbn);
        return;
      }
    }
  }

  Future<void> _lookup(String isbn) async {
    if (_busy) return;
    setState(() {
      _isbn = isbn;
      _message = null;
      _deletingBookId = null;
      _busy = true;
      _armed = false;
    });
    try {
      final existing = await ref.read(booksRepositoryProvider).findByIsbn(isbn);
      if (!mounted) return;
      if (existing != null) {
        setState(() {
          _deletingBookId = existing.deleting ? existing.id : null;
          _message = existing.deleting
              ? AppStrings.bookDeletePending
              : AppStrings.duplicateBook;
        });
        return;
      }
      final draft = await ref.read(bookLookupServiceProvider).byIsbn(isbn);
      if (!mounted) return;
      if (draft == null) {
        setState(() => _message = AppStrings.bookLookupNotFound);
      } else {
        await _openForm(draft);
      }
    } on AppException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } on Exception {
      if (mounted) {
        setState(() => _message = AppStrings.bookLookupUnavailable);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openForm(BookDraft draft) async {
    final status = await context.push<BookStatus>('/books/form', extra: draft);
    if (mounted && status != null) context.pop(status);
  }

  Future<void> _manual() async {
    if (_openingInput) return;
    _openingInput = true;
    final isbn = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _IsbnInput(initial: _isbn),
    );
    _openingInput = false;
    if (mounted && isbn != null) await _lookup(isbn);
  }

  @override
  Widget build(BuildContext context) {
    const ink = AppTokens.readingInk;
    return Theme(
      data: ThemeData.dark().copyWith(
        textTheme: Theme.of(context).textTheme
            .apply(bodyColor: ink, displayColor: ink),
      ),
      child: Scaffold(
        backgroundColor: AppTokens.readingNight,
        appBar: AppBar(
          backgroundColor: AppTokens.readingNight,
          foregroundColor: ink,
          leading: IconButton(
            tooltip: 'Đóng',
            onPressed: () => context.pop(),
            icon: const Icon(Symbols.close),
          ),
          toolbarHeight: bookToolbarHeight(context),
          titleSpacing: 0,
          title: const Text(
            scanIsbn,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
          ),
          actions: [
            IconButton.filledTonal(
              tooltip: 'Đèn flash',
              onPressed: () async {
                try {
                  await _scanner.toggleTorch();
                } on MobileScannerException {
                  if (mounted) {
                    setState(
                      () => _message = 'Camera hiện không có đèn flash.',
                    );
                  }
                }
              },
              icon: const Icon(Symbols.flash_on),
              style: IconButton.styleFrom(
                backgroundColor: AppTokens.readingNightSurface,
                foregroundColor: ink,
                minimumSize: const Size(48, 48),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final window = Rect.fromCenter(
                        center: Offset(box.maxWidth / 2, box.maxHeight * .56),
                        width: box.maxWidth - 46,
                        height: (box.maxHeight * .40).clamp(60, 170).toDouble(),
                      );
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            MobileScanner(
                              controller: _scanner,
                              scanWindow: window,
                              onDetect: _onDetect,
                              placeholderBuilder: (_) => const ColoredBox(
                                color: AppTokens.readingNightSurface,
                              ),
                              errorBuilder: (_, _) => const ColoredBox(
                                color: AppTokens.readingNightSurface,
                                child: Align(
                                  alignment: Alignment.topCenter,
                                  child: Padding(
                                    padding: EdgeInsets.all(20),
                                    child: Text(
                                      'Chưa mở được camera. Bạn có thể nhập ISBN bằng tay.',
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned.fromRect(
                              rect: window,
                              child: IgnorePointer(
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    for (final (index, corner) in [
                                      const Alignment(-1, -1),
                                      const Alignment(1, -1),
                                      const Alignment(1, 1),
                                      const Alignment(-1, 1),
                                    ].indexed)
                                      Align(
                                        alignment: corner,
                                        child: SizedBox.square(
                                          dimension: AppTokens.isbnCornerExtent,
                                          child: RotatedBox(
                                            quarterTurns: index,
                                            child: SvgPicture.asset(
                                              'assets/figma/isbn-corner-$index.svg',
                                            ),
                                          ),
                                        ),
                                      ),
                                    Center(
                                      child: Container(
                                        height: 1.5,
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                        ),
                                        color: AppTokens.readingInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (window.bottom + 44 < box.maxHeight)
                              Positioned(
                                left: 0,
                                right: 0,
                                top: window.bottom + 18,
                                child: const Text(
                                  'Đưa mã vạch sau bìa sách vào khung',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppTokens.readingMuted,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                if (_busy || _message != null || !_armed)
                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTokens.readingNightSurface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            if (_busy) ...[
                              SvgPicture.asset(
                                'assets/figma/isbn-loading.svg',
                                excludeFromSemantics: true,
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _busy
                                        ? 'Đang tra cứu...'
                                        : _message ?? 'Quét một mã khác',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (_isbn != null)
                                    Text(
                                      'ISBN $_isbn',
                                      style: const TextStyle(
                                        color: AppTokens.readingMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (!_busy)
                          Wrap(
                            spacing: 8,
                            children: [
                              TextButton(
                                onPressed: () => setState(() {
                                  _message = null;
                                  _deletingBookId = null;
                                  _armed = true;
                                }),
                                child: const Text(
                                  'Quét lại',
                                  style: TextStyle(color: ink),
                                ),
                              ),
                              if (_deletingBookId case final bookId?)
                                TextButton(
                                  onPressed: () => context.push(
                                    '/books/${Uri.encodeComponent(bookId)}',
                                  ),
                                  child: const Text(
                                    AppStrings.bookContinueDelete,
                                    style: TextStyle(color: ink),
                                  ),
                                )
                              else if (_isbn != null &&
                                  _message != AppStrings.duplicateBook)
                                TextButton(
                                  onPressed: () => _openForm(
                                    BookDraft(title: '', isbn13: _isbn),
                                  ),
                                  child: const Text(
                                    'Nhập thông tin sách',
                                    style: TextStyle(color: ink),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _manual,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ink,
                      side: const BorderSide(color: AppTokens.readingMuted),
                      minimumSize: const Size.fromHeight(48),
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(Symbols.edit, size: 18),
                    label: const Text('Nhập ISBN bằng tay'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IsbnInput extends StatefulWidget {
  const _IsbnInput({this.initial});
  final String? initial;

  @override
  State<_IsbnInput> createState() => _IsbnInputState();
}

class _IsbnInputState extends State<_IsbnInput> {
  final _form = GlobalKey<FormState>();
  late final _input = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _submit() {
    if (_form.currentState!.validate()) context.pop(normalizeIsbn(_input.text));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Nhập ISBN bằng tay',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _input,
              autofocus: true,
              maxLength: 24,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                labelText: 'ISBN-10 hoặc ISBN-13',
              ),
              validator: (value) => normalizeIsbn(value ?? '') == null
                  ? 'ISBN không hợp lệ'
                  : null,
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: _submit, child: const Text('Tra cứu ISBN')),
          ],
        ),
      ),
    ),
  );
}
