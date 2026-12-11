import '../../../l10n/l10n.dart';

/// Islem gecmisi etiketleri (context'siz; `l10nCurrent`). Testli.

String activityModuleLabel(String module) {
  final l = l10nCurrent;
  return switch (module) {
    'order' => l.activityModuleOrder,
    'payment' => l.activityModulePayment,
    'return' => l.activityModuleReturn,
    'receipt' => l.activityModuleReceipt,
    'count' => l.activityModuleCount,
    'movement' => l.activityModuleMovement,
    'visit' => l.activityModuleVisit,
    'task' => l.activityModuleTask,
    'partner' => l.activityModulePartner,
    'product' => l.activityModuleProduct,
    'check' => l.activityModuleCheck,
    'transfer' => l.activityModuleTransfer,
    _ => module,
  };
}

/// Satirin tur etiketi (Satis teklifi, Tahsilat, Alis iadesi ...).
String activityKindLabel(String module, String kind) {
  final l = l10nCurrent;
  switch (module) {
    case 'order':
      return switch (kind) {
        'quote' => l.activityKindQuote,
        'purchase' => l.activityKindPurchaseOrder,
        _ => l.activityKindSaleOrder,
      };
    case 'payment':
      final parts = kind.split(':');
      final sub = parts.length > 1 ? parts[1] : '';
      return switch (sub) {
        'expense' => l.activityKindExpense,
        'payroll' => l.activityKindPayroll,
        'tax' => l.activityKindTax,
        _ => parts.first == 'out'
            ? l.activityKindPaymentOut
            : l.activityKindPaymentIn,
      };
    case 'return':
      if (kind.startsWith('exchange')) return l.activityKindExchange;
      return kind.endsWith(':purchase')
          ? l.activityKindPurchaseReturn
          : l.activityKindSaleReturn;
    case 'partner':
      return switch (kind) {
        'supplier' => l.activityKindSupplier,
        'both' => l.activityKindCustomerSupplier,
        _ => l.activityKindCustomer,
      };
    case 'movement':
      return switch (kind) {
        'in' => l.activityKindMoveIn,
        'out' => l.activityKindMoveOut,
        'transfer' => l.activityKindMoveTransfer,
        _ => l.activityKindMoveAdjust,
      };
  }
  return activityModuleLabel(module);
}

/// Durum rozeti (ham API durumu -> Turkce).
String activityStatusLabel(String module, String status) {
  final l = l10nCurrent;
  return switch (status) {
    'cancelled' => l.activityStatusCancelled,
    'passive' => l.activityStatusPassive,
    'draft' =>
      module == 'order' ? l.activityStatusDraft : l.activityStatusDraftCount,
    'confirmed' => l.activityStatusConfirmed,
    'delivered' => l.activityStatusDelivered,
    'cleared' => l.activityStatusCleared,
    'bounced' => l.activityStatusBounced,
    'completed' || 'done' => l.activityStatusCompleted,
    'todo' => l.activityStatusTodo,
    'in_progress' => l.activityStatusInProgress,
    'planned' => l.activityStatusPlanned,
    'unplanned' => l.activityStatusUnplanned,
    'in_portfolio' => l.activityStatusInPortfolio,
    'deposited' => l.activityStatusDeposited,
    'collected' => l.activityStatusCollected,
    'endorsed' => l.activityStatusEndorsed,
    'returned' => l.activityStatusReturned,
    'potential' => l.activityStatusPotential,
    _ => l.activityStatusActive,
  };
}

/// Eylem dugmesi etiketi.
String activityActionLabel(String action) {
  final l = l10nCurrent;
  return switch (action) {
    'cancel' => l.activityActionCancel,
    'reactivate' => l.activityActionReactivate,
    _ => l.activityActionDelete,
  };
}
