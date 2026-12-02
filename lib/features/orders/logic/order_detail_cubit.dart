import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../core/network/api_error.dart';
import '../data/order_repository.dart';
import 'quote_cleanup.dart';

enum OrderDetailStatus { loading, loaded, error }

class OrderDetailState extends Equatable {
  const OrderDetailState({
    this.status = OrderDetailStatus.loading,
    this.order = const {},
    this.customerName = '',
    this.contact,
    this.otherQuotes = const [],
    this.error,
  });

  final OrderDetailStatus status;
  final Map<String, dynamic> order;
  final String customerName;

  /// Siparise bagli yetkili kisi (orders.contact_id) — ad, unvan, telefon, e-posta.
  final Map<String, dynamic>? contact;

  /// Ayni musterinin diger acik (taslak) satis teklifleri: "Diger acik
  /// teklifleri iptal et" onerisi. Yuklenemezse bos (oneri gizlenir).
  final List<Map<String, dynamic>> otherQuotes;
  final String? error;

  @override
  List<Object?> get props =>
      [status, order, customerName, contact, otherQuotes, error];
}

class OrderDetailCubit extends Cubit<OrderDetailState> {
  OrderDetailCubit(this._repo, this.id) : super(const OrderDetailState()) {
    load();
  }

  final OrderRepository _repo;
  final String id;

  /// [silent]: veri varken (aksiyon sonrasi, asagi cekme) sayfa spinner'a
  /// donmez; mevcut kayit gosterilirken yenilenir. Hata da sessizse mevcut
  /// veri korunur ve hata metni doner.
  Future<String?> load({bool silent = false}) async {
    final keep = silent && state.status == OrderDetailStatus.loaded;
    if (!keep) emit(const OrderDetailState(status: OrderDetailStatus.loading));
    try {
      final order = await _repo.detail(id);
      Map<String, dynamic>? contact;
      List<Map<String, dynamic>> others = const [];
      final cid = (order['customer_id'] ?? '').toString();
      final ctId = (order['contact_id'] ?? '').toString();
      // Musteri adi siparis yanitindan (customer_name); yoksa tek partner
      // kaydindan. 100 kayitlik ad listesine bagli degil.
      String name = (order['customer_name'] ?? '').toString();
      await Future.wait([
        () async {
          if (name.isNotEmpty || cid.isEmpty) return;
          try {
            name = ((await _repo.customerDetail(cid))['name'] ?? '').toString();
          } catch (_) {
            // Ad cozulemezse kart "Musteri" yazar; siparis yine gosterilir.
          }
        }(),
        () async {
          if (ctId.isEmpty) return;
          try {
            for (final c in await _repo.contacts(cid)) {
              if ('${c['id']}' == ctId) contact = c;
            }
          } catch (_) {
            // Yetkili kisi istege bagli bilgi; yuklenemezse kart gizlenir.
          }
        }(),
        () async {
          if (!offersQuoteCleanup(order) || cid.isEmpty) return;
          try {
            others = otherOpenQuotes(order, await _repo.openQuotes(cid));
          } catch (_) {
            // Oneri istege bagli; yuklenemezse kart gosterilmez, siparis yine acilir.
          }
        }(),
      ]);
      emit(OrderDetailState(
          status: OrderDetailStatus.loaded,
          order: order,
          customerName: name,
          contact: contact,
          otherQuotes: others));
      return null;
    } catch (e) {
      final msg = apiErrorMessage(e);
      if (keep) return msg;
      emit(OrderDetailState(status: OrderDetailStatus.error, error: msg));
      return msg;
    }
  }

  Future<String?> setStatus(String status) async {
    try {
      await _repo.setStatus(id, status);
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  /// Secilen diger teklifleri toplu iptal eder; sonra sessiz yeniler.
  Future<String?> cancelQuotes(List<String> ids) async {
    try {
      await _repo.cancelQuotes(ids);
      await load(silent: true);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  /// Bu (iptal edilmis) teklifi siler. Basarida null; sayfa listeye doner.
  Future<String?> deleteQuote() async {
    try {
      await _repo.deleteQuotes([id]);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  Future<String?> deliver(List<Map<String, dynamic>> lines,
      {DateTime? deliveredAt, String? contactId}) async {
    try {
      await deliverOrThrow(lines,
          deliveredAt: deliveredAt, contactId: contactId);
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  /// Hata firlatan teslimat (SKT onayi akisi icin: expired_lot yakalanir).
  Future<void> deliverOrThrow(List<Map<String, dynamic>> lines,
      {DateTime? deliveredAt,
      String? contactId,
      bool allowExpired = false}) async {
    await _repo.deliver(id, lines,
        deliveredAt: deliveredAt,
        contactId: contactId,
        allowExpired: allowExpired);
    await load(silent: true);
  }
}
