library;

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/order_item.dart';
import 'bill_printer.dart';

enum PrinterStatus { connected, disconnected, error }

class PrinterResult {
  final PrinterStatus status;
  final String message;

  PrinterResult(this.status, this.message);
}

class PrinterService {
  static final _supabase = Supabase.instance.client;

  /// ===============================
  /// PRINT TEMP BILL
  /// ===============================
  static Future<PrinterResult> printTempBill({
    required String tableName,
    required String staffName,
    required List<OrderItem> items,
    required int total,
    required int orderCount,
    bool isReprint = false,
  }) async {
    /// WEB -> gửi job vào Supabase
    if (kIsWeb) {
      await _supabase.from('print_jobs').insert({
        "type": "temp",
        "table_name": tableName,
        "staff_name": staffName,
        "order_count": orderCount,
        "total": total,
        "items": items.map((e) => e.toJson()).toList(),
      });

      return PrinterResult(PrinterStatus.connected, "Đã gửi job in tạm");
    }

    /// ANDROID IN LOCAL
    await BillPrinter.printTemp(
      tableName: tableName,
      staffName: staffName,
      items: items,
      total: total,
      orderCount: orderCount,
      isReprint: isReprint,
    );

    return PrinterResult(PrinterStatus.connected, "Đã in bill tạm");
  }

  /// ===============================
  /// PRINT FINAL BILL
  /// ===============================
  static Future<PrinterResult> printFinalBill({
    required String tableName,
    required String staffName,
    required List<OrderItem> items,
    required int total,
    bool isReprint = false,
  }) async {
    /// WEB -> gửi job vào Supabase
    if (kIsWeb) {
      await _supabase.from('print_jobs').insert({
        "type": "final",
        "table_name": tableName,
        "staff_name": staffName,
        "total": total,
        "items": items.map((e) => e.toJson()).toList(),
      });

      return PrinterResult(PrinterStatus.connected, "Đã gửi job in");
    }

    /// ANDROID IN LOCAL
    await BillPrinter.printFinal(
      tableName: tableName,
      staffName: staffName,
      items: items,
      total: total,
      isReprint: isReprint,
    );

    return PrinterResult(PrinterStatus.connected, "Đã in bill");
  }

  /// ===============================
  /// ANDROID LISTEN REALTIME
  /// ===============================
  static void startRealtimePrinter() {
    if (kIsWeb) return;

    _supabase
        .channel('print_jobs')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'print_jobs',
          callback: (payload) async {
            final data = payload.newRecord;

            final items = (data['items'] as List)
                .map((e) => OrderItem.fromJson(e))
                .toList();

            if (data['type'] == "temp") {
              await BillPrinter.printTemp(
                tableName: data['table_name'],
                staffName: data['staff_name'],
                items: items,
                total: data['total'],
                orderCount: data['order_count'] ?? 1,
              );
            } else {
              await BillPrinter.printFinal(
                tableName: data['table_name'],
                staffName: data['staff_name'],
                items: items,
                total: data['total'],
              );
            }
          },
        )
        .subscribe();

    print("REALTIME PRINTER STARTED");
  }
}
