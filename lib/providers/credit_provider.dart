import 'package:flutter/foundation.dart';
import 'package:spot365/model/credit_models.dart';
import 'package:spot365/services/credit_service.dart';

class CreditProvider with ChangeNotifier {
  final CreditService service;
  CreditProvider({CreditService? service}) : service = service ?? CreditService();

  CreditSummary? summary;
  List<CreditTransactionItem> transactions = const [];
  bool isLoading = false;
  bool hasError = false;

  Future<void> refresh(String token) async {
    isLoading = true; hasError = false; notifyListeners();
    try {
      summary = await service.fetchSummary(token);
      transactions = await service.fetchHistory(token);
    } catch (_) {
      hasError = true;
    } finally {
      isLoading = false; notifyListeners();
    }
  }
}
