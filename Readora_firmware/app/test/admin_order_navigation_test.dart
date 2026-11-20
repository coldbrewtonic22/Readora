import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readora/app/app.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/nfc/application/admin_tag_writer.dart';
import 'package:readora/features/nfc/application/tag_orders.dart';
import 'package:readora/features/nfc/domain/bookmark_tag.dart';
import 'package:readora/features/nfc/domain/tag_order.dart';

void main() {
  testWidgets('Admin accepts, records a bookmark, and dispatches an order', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final details = StreamController<TagOrder>();
    addTearDown(() => unawaited(details.close()));
    final requestedAt = DateTime(2026, 11, 10, 20, 15);
    final requested = TagOrderEvent(TagOrderStatus.pending, requestedAt, null);
    TagOrder order(
      TagOrderStatus status,
      List<TagOrderEvent> history, {
      String? tagId,
    }) => TagOrder(
      id: 'sample',
      code: 'RD-9911',
      status: status,
      items: [TagOrderItem(bookId: 'book', bookTitle: 'Sapiens', tagId: tagId)],
      handledBy: status == TagOrderStatus.pending ? null : 'admin',
      extraBlank: 0,
      history: history,
      contactName: 'Lan Chi',
      contactPhone: '0901234567',
      address: '12 Đường Sách',
    );
    final pending = order(TagOrderStatus.pending, [requested]);
    details.add(pending);
    final writing = Completer<void>();
    final accepted = TagOrderEvent(
      TagOrderStatus.processing,
      requestedAt,
      null,
    );
    String? acceptedId;
    int? writeIndex;
    TagOrderStatus? nextStatus;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminTagOrdersProvider.overrideWith((_) => Stream.value([pending])),
          adminTagOrderProvider('sample').overrideWith((_) => details.stream),
          currentUidProvider.overrideWithValue('admin'),
          writeOrderTagProvider.overrideWithValue((value, index) async {
            expect(value.id, 'sample');
            writeIndex = index;
            await writing.future;
            details.add(
              order(TagOrderStatus.processing, [
                requested,
                accepted,
              ], tagId: 'abcdef012345'),
            );
          }),
          progressTagOrderProvider.overrideWithValue((
            id,
            status, {
            reason,
          }) async {
            expect(id, 'sample');
            nextStatus = status;
            details.add(
              order(status, [
                requested,
                accepted,
                TagOrderEvent(status, requestedAt, reason),
              ], tagId: 'abcdef012345'),
            );
          }),
          acceptTagOrderProvider.overrideWithValue((id) async {
            acceptedId = id;
            details.add(
              order(TagOrderStatus.processing, [
                requested,
                TagOrderEvent(TagOrderStatus.processing, requestedAt, null),
              ]),
            );
          }),
        ],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
    final preview = find.text(AppStrings.openDemo);
    await tester.ensureVisible(preview);
    await tester.tap(preview);
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.continueAsAdmin));
    await tester.pumpAndSettle();

    await tester.tap(find.text(AppStrings.adminPendingOrders(1)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('RD-9911'));
    await tester.pumpAndSettle();
    final accept = find.text(AppStrings.nfcAcceptOrder);
    await tester.ensureVisible(accept);
    await tester.tap(accept);
    await tester.pumpAndSettle();

    expect(acceptedId, 'sample');
    expect(accept, findsNothing);
    expect(find.text(AppStrings.nfcOrderProcessing), findsWidgets);
    expect(find.text(AppStrings.nfcAdminOrderHistory), findsOneWidget);
    expect(find.text(AppStrings.nfcOrderRequested), findsOneWidget);
    final ship = find.widgetWithText(
      FilledButton,
      AppStrings.nfcAdminMarkShipped,
    );
    expect(tester.widget<FilledButton>(ship).onPressed, isNull);

    final write = find.text(AppStrings.nfcAdminWriteTag);
    await tester.ensureVisible(write);
    await tester.tap(write);
    await tester.pumpAndSettle();
    expect(writeIndex, 0);
    expect(find.text(AppStrings.nfcAdminWaitForTag), findsOneWidget);
    writing.complete();
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.nfcAdminWritten), findsOneWidget);
    expect(tester.widget<FilledButton>(ship).onPressed, isNotNull);
    await tester.ensureVisible(ship);
    await tester.tap(ship);
    await tester.pumpAndSettle();
    expect(nextStatus, TagOrderStatus.shipped);
    expect(find.text(AppStrings.nfcOrderDispatched), findsWidgets);
  });

  testWidgets('Admin sees the inventory counts and writes a second batch tag', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final date = DateTime(2026, 11, 1);
    final stock = List.generate(
      8,
      (i) => BookmarkTag(
        id: 'mock-stock-$i',
        source: TagSource.stock,
        status: TagStatus.active,
        ownerUid: i == 0 ? null : 'customer',
        createdAt: date,
        claimedAt: i == 0 ? null : date,
      ),
    );
    var writes = 0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminTagOrdersProvider.overrideWith((_) => Stream.value([])),
          adminStockProvider.overrideWith((_) => Stream.value(stock)),
          stockOwnerProvider('customer').overrideWith((_) async => 'Lan Chi'),
          writeStockTagProvider.overrideWithValue(() async {
            writes++;
          }),
        ],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
    final preview = find.text(AppStrings.openDemo);
    await tester.ensureVisible(preview);
    await tester.tap(preview);
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.continueAsAdmin));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.adminPendingOrders(0)));
    await tester.pumpAndSettle();
    final inventory = find.text(AppStrings.nfcAdminStock);
    await tester.ensureVisible(inventory);
    await tester.tap(inventory);
    await tester.pumpAndSettle();

    for (final count in ['8', '7', '1']) {
      expect(find.text(count), findsOneWidget);
    }
    expect(find.text(AppStrings.nfcStockRemaining(6)), findsOneWidget);
    await tester.tap(find.text(AppStrings.nfcStockBatch));
    await tester.pumpAndSettle();
    expect(writes, 1);
    expect(find.text(AppStrings.nfcStockBatchCount(1)), findsOneWidget);
    await tester.tap(find.text(AppStrings.nfcStockWriteNext));
    await tester.pumpAndSettle();
    expect(writes, 2);
    expect(find.text(AppStrings.nfcStockBatchCount(2)), findsOneWidget);
  });
}
