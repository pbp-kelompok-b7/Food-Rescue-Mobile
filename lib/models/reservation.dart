import 'user_ref.dart';

/// Reservation status as returned by the backend (effective status).
enum ReservationStatus { pending, accepted, rejected, cancelled, unknown }

ReservationStatus reservationStatusFromString(String? value) {
  switch (value) {
    case 'PENDING':
      return ReservationStatus.pending;
    case 'ACCEPTED':
      return ReservationStatus.accepted;
    case 'REJECTED':
      return ReservationStatus.rejected;
    case 'CANCELLED':
      return ReservationStatus.cancelled;
    default:
      return ReservationStatus.unknown;
  }
}

String reservationStatusLabel(ReservationStatus status) {
  switch (status) {
    case ReservationStatus.pending:
      return 'Menunggu';
    case ReservationStatus.accepted:
      return 'Diterima';
    case ReservationStatus.rejected:
      return 'Ditolak';
    case ReservationStatus.cancelled:
      return 'Dibatalkan';
    case ReservationStatus.unknown:
      return 'Tidak diketahui';
  }
}

/// How the reservation originated.
enum SourceType { listingClaim, requestOffer, unknown }

SourceType sourceTypeFromString(String? value) {
  switch (value) {
    case 'LISTING_CLAIM':
      return SourceType.listingClaim;
    case 'REQUEST_OFFER':
      return SourceType.requestOffer;
    default:
      return SourceType.unknown;
  }
}

String sourceTypeLabel(SourceType type) {
  switch (type) {
    case SourceType.listingClaim:
      return 'Claim Listing';
    case SourceType.requestOffer:
      return 'Offer Request';
    case SourceType.unknown:
      return 'Lainnya';
  }
}

/// Agreed terms of the reservation (the serializer's `terms` object). The
/// backend returns decimals as strings; they are kept as strings here to
/// preserve precision for display.
class ReservationTerms {
  const ReservationTerms({
    required this.raw,
    this.resourceType,
    this.title,
    this.category,
    this.description,
    this.condition,
    this.suitability = const [],
    this.location,
    this.storageNotes,
    this.allergenNotes,
    this.packagingStatus,
    this.quantity,
    this.unit,
    this.mode,
    this.unitPrice,
    this.totalPrice,
    this.resourceDeadline,
  });

  /// Full terms map, so UI can show any additional keys without a model change.
  final Map<String, dynamic> raw;
  final String? resourceType;
  final String? title;
  final String? category;
  final String? description;
  final String? condition;
  final List<String> suitability;
  final Map<String, dynamic>? location;
  final String? storageNotes;
  final String? allergenNotes;
  final String? packagingStatus;
  final String? quantity;
  final String? unit;
  final String? mode;
  final String? unitPrice;
  final String? totalPrice;
  final String? resourceDeadline;

  factory ReservationTerms.fromJson(Map<String, dynamic> json) {
    String? s(String key) => json[key]?.toString();
    return ReservationTerms(
      raw: json,
      resourceType: s('resource_type'),
      title: s('title'),
      category: s('category'),
      description: s('description'),
      condition: s('condition'),
      suitability:
          (json['suitability'] as List?)?.whereType<String>().toList(
            growable: false,
          ) ??
          const [],
      location: json['location'] is Map<String, dynamic>
          ? json['location'] as Map<String, dynamic>
          : null,
      storageNotes: s('storage_notes'),
      allergenNotes: s('allergen_notes'),
      packagingStatus: s('packaging_status'),
      quantity: s('quantity'),
      unit: s('unit'),
      mode: s('mode'),
      unitPrice: s('unit_price'),
      totalPrice: s('total_price'),
      resourceDeadline: s('resource_deadline'),
    );
  }
}

/// Counterparty contact, revealed by the backend only for ACCEPTED
/// reservations where the other party filled a WhatsApp number.
class CounterpartyContact {
  const CounterpartyContact({
    required this.userId,
    this.whatsappNumber,
    this.whatsappUrl,
  });

  final int userId;
  final String? whatsappNumber;
  final String? whatsappUrl;

  factory CounterpartyContact.fromJson(Map<String, dynamic> json) {
    return CounterpartyContact(
      userId: json['user_id'] as int,
      whatsappNumber: json['whatsapp_number'] as String?,
      whatsappUrl: json['whatsapp_url'] as String?,
    );
  }
}

class ReservationPickup {
  const ReservationPickup({
    this.id,
    required this.status,
    this.scheduledAt,
    this.location,
    this.instructions,
  });

  final int? id;
  final String status;
  final DateTime? scheduledAt;
  final Map<String, dynamic>? location;
  final String? instructions;

  factory ReservationPickup.fromJson(Map<String, dynamic> json) {
    final scheduledAt = json['scheduled_at'];
    return ReservationPickup(
      id: json['id'] as int?,
      status: (json['status'] as String?) ?? 'UNKNOWN',
      scheduledAt: scheduledAt is String
          ? DateTime.tryParse(scheduledAt)
          : null,
      location: json['location'] is Map<String, dynamic>
          ? json['location'] as Map<String, dynamic>
          : null,
      instructions: json['instructions'] as String?,
    );
  }
}

/// A reservation as returned by `GET /reservations/` and `/reservations/{id}/`.
class Reservation {
  const Reservation({
    required this.id,
    required this.version,
    required this.status,
    required this.sourceType,
    required this.provider,
    required this.receiver,
    required this.submittedById,
    required this.terms,
    this.acceptedSnapshot,
    this.pickup,
    this.listingId,
    this.requestId,
    this.acceptedAt,
    this.reason,
    this.cancellationCode,
    this.contact,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final int version;
  final ReservationStatus status;
  final SourceType sourceType;
  final UserRef provider;
  final UserRef receiver;
  final int submittedById;
  final ReservationTerms terms;
  final ReservationTerms? acceptedSnapshot;
  final ReservationPickup? pickup;
  final int? listingId;
  final int? requestId;
  final DateTime? acceptedAt;
  final String? reason;
  final String? cancellationCode;
  final CounterpartyContact? contact;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory Reservation.fromJson(Map<String, dynamic> json) {
    DateTime? dt(String key) {
      final v = json[key];
      return v is String ? DateTime.tryParse(v) : null;
    }

    final contactJson = json['counterparty_contact'];
    final acceptedSnapshotJson = json['accepted_snapshot'];
    final pickupJson = json['pickup'];
    return Reservation(
      id: json['id'] as int,
      version: (json['version'] as int?) ?? 0,
      status: reservationStatusFromString(json['status'] as String?),
      sourceType: sourceTypeFromString(json['source_type'] as String?),
      provider: UserRef.fromJson(json['provider'] as Map<String, dynamic>),
      receiver: UserRef.fromJson(json['receiver'] as Map<String, dynamic>),
      submittedById: (json['submitted_by_id'] as int?) ?? 0,
      terms: ReservationTerms.fromJson(
        (json['terms'] as Map<String, dynamic>?) ?? const {},
      ),
      acceptedSnapshot: acceptedSnapshotJson is Map<String, dynamic>
          ? ReservationTerms.fromJson(acceptedSnapshotJson)
          : null,
      pickup: pickupJson is Map<String, dynamic>
          ? ReservationPickup.fromJson(pickupJson)
          : null,
      listingId: json['listing_id'] as int?,
      requestId: json['request_id'] as int?,
      acceptedAt: dt('accepted_at'),
      reason: json['reason'] as String?,
      cancellationCode: json['cancellation_code'] as String?,
      contact: contactJson is Map<String, dynamic>
          ? CounterpartyContact.fromJson(contactJson)
          : null,
      createdAt: dt('created_at'),
      updatedAt: dt('updated_at'),
    );
  }
}

/// A page of reservations from the `{count, next, previous, results}` envelope.
class ReservationPage {
  const ReservationPage({
    required this.count,
    required this.results,
    this.next,
    this.previous,
  });

  final int count;
  final List<Reservation> results;
  final String? next;
  final String? previous;

  factory ReservationPage.fromJson(Map<String, dynamic> json) {
    final rawResults = (json['results'] as List?) ?? const [];
    return ReservationPage(
      count: (json['count'] as int?) ?? rawResults.length,
      next: json['next'] as String?,
      previous: json['previous'] as String?,
      results: rawResults
          .whereType<Map<String, dynamic>>()
          .map(Reservation.fromJson)
          .toList(),
    );
  }
}
