import 'resource_request.dart';

class RequestPage {
  const RequestPage({
    required this.count,
    required this.results,
    this.next,
    this.previous,
  });

  final int count;
  final List<ResourceRequest> results;
  final String? next;
  final String? previous;

  factory RequestPage.fromJson(Map<String, dynamic> json) {
    return RequestPage(
      count: json['count'] as int,
      next: json['next'] as String?,
      previous: json['previous'] as String?,
      results: [
        for (final item in json['results'] as List<dynamic>)
          ResourceRequest.fromJson(item as Map<String, dynamic>),
      ],
    );
  }
}

class RequestFilters {
  const RequestFilters({
    this.resourceType = '',
    this.category = '',
    this.intendedUse = '',
    this.donateOnly = '',
    this.status = '',
    this.ordering = '-created_at',
  });

  final String resourceType;
  final String category;
  final String intendedUse;
  final String donateOnly;
  final String status;
  final String ordering;

  Map<String, String> toQuery({bool mine = false}) => {
    if (resourceType.isNotEmpty) 'resource_type': resourceType,
    if (category.isNotEmpty) 'category': category,
    if (intendedUse.isNotEmpty) 'intended_use': intendedUse,
    if (donateOnly.isNotEmpty) 'donate_only': donateOnly,
    if (mine && status.isNotEmpty) 'status': status,
    if (ordering != '-created_at') 'ordering': ordering,
  };
}

typedef RequestFilterOption = ({String code, String label});
typedef RequestCategoryOption = ({
  String code,
  String label,
  String resourceType,
});
typedef RequestUnitOption = ({String code, String label, int decimals});

class RequestFilterOptions {
  const RequestFilterOptions({
    required this.resourceTypes,
    required this.categories,
    required this.intendedUses,
    required this.units,
  });

  final List<RequestFilterOption> resourceTypes;
  final List<RequestCategoryOption> categories;
  final List<RequestFilterOption> intendedUses;
  final List<RequestUnitOption> units;

  List<RequestFilterOption> categoriesFor(String resourceType) => [
    for (final item in categories)
      if (resourceType.isEmpty || item.resourceType == resourceType)
        (code: item.code, label: item.label),
  ];

  List<RequestFilterOption> intendedUsesFor(String resourceType) => [
    for (final item in intendedUses)
      if (resourceType.isEmpty ||
          (resourceType == 'PACKAGED_FOOD_SURPLUS') ==
              (item.code == 'HUMAN_CONSUMPTION'))
        item,
  ];

  factory RequestFilterOptions.fromJson(Map<String, dynamic> json) {
    final resourceTypes = (json['resource_types'] as List)
        .cast<Map<String, dynamic>>();
    final categories = (json['categories'] as List)
        .cast<Map<String, dynamic>>();
    final intendedUses = (json['suitabilities'] as List)
        .cast<Map<String, dynamic>>();
    final units = (json['units'] as List).cast<Map<String, dynamic>>();
    return RequestFilterOptions(
      resourceTypes: [
        for (final item in resourceTypes)
          (code: item['code'] as String, label: item['label'] as String),
      ],
      categories: [
        for (final item in categories)
          (
            code: item['code'] as String,
            label: item['label'] as String,
            resourceType: item['resource_type'] as String,
          ),
      ],
      intendedUses: [
        for (final item in intendedUses)
          (code: item['code'] as String, label: item['label'] as String),
      ],
      units: [
        for (final item in units)
          (
            code: item['code'] as String,
            label: item['label'] as String,
            decimals: item['max_decimal_places'] as int,
          ),
      ],
    );
  }
}
