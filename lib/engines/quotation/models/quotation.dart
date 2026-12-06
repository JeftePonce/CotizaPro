/// Numerical limits for the initial CLP quotation engine.
///
/// These are application limits, not legal limits.
abstract final class QuotationLimits {
  static const int quantityScale = 1000;

  static const int percentageScale = 10000;

  static const int maximumQuantityMilli = 1000000000;

  static const int maximumAmountClp = 1000000000000;
}

/// Commercial classification of quotation lines.
enum QuotationCategory { material, labor, transport, other }

/// Supported measurement units.
enum QuotationUnit { unit, meter, hour, kilogram, service }

/// Explicit VAT calculation mode.
///
/// No VAT added does not establish a legal exemption.
enum QuotationVatMode { generalRate, noVatAdded }

/// Immutable commercial quotation line.
///
/// Quantities are stored in thousandths.
/// Unit prices are stored as integer Chilean pesos.
///
/// When general VAT is selected, the unit price
/// must exclude VAT.
final class QuotationLine {
  final String id;
  final String description;

  final QuotationCategory category;
  final QuotationUnit unit;

  final int quantityMilli;
  final int unitPriceClp;

  QuotationLine({
    required String id,
    required String description,
    required this.category,
    required this.unit,
    required this.quantityMilli,
    required this.unitPriceClp,
  }) : id = id.trim(),
       description = description.trim() {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'Line identifier cannot be empty.');
    }

    if (this.description.isEmpty) {
      throw ArgumentError.value(
        description,
        'description',
        'Line description cannot be empty.',
      );
    }

    if (quantityMilli <= 0 ||
        quantityMilli > QuotationLimits.maximumQuantityMilli) {
      throw ArgumentError.value(
        quantityMilli,
        'quantityMilli',
        'Quantity is outside the supported range.',
      );
    }

    if (requiresWholeQuantity &&
        quantityMilli % QuotationLimits.quantityScale != 0) {
      throw ArgumentError.value(
        quantityMilli,
        'quantityMilli',
        'This measurement unit requires a whole quantity.',
      );
    }

    if (unitPriceClp < 0 || unitPriceClp > QuotationLimits.maximumAmountClp) {
      throw ArgumentError.value(
        unitPriceClp,
        'unitPriceClp',
        'Price is outside the supported range.',
      );
    }
  }

  bool get requiresWholeQuantity =>
      unit == QuotationUnit.unit || unit == QuotationUnit.service;

  bool get isFreeOfCharge => unitPriceClp == 0;
}

/// Immutable quotation draft.
///
/// An empty draft is permitted.
/// Customer, document and project metadata will be
/// introduced separately.
final class QuotationDraft {
  final String id;

  final List<QuotationLine> lines;

  final int discountBasisPoints;

  final QuotationVatMode vatMode;

  QuotationDraft({
    required String id,
    required Iterable<QuotationLine> lines,
    required this.vatMode,
    this.discountBasisPoints = 0,
  }) : id = id.trim(),
       lines = List<QuotationLine>.unmodifiable(lines) {
    if (this.id.isEmpty) {
      throw ArgumentError.value(
        id,
        'id',
        'Quotation identifier cannot be empty.',
      );
    }

    if (discountBasisPoints < 0 ||
        discountBasisPoints > QuotationLimits.percentageScale) {
      throw ArgumentError.value(
        discountBasisPoints,
        'discountBasisPoints',
        'Discount must be between 0 and 100 percent.',
      );
    }

    final lineIds = <String>{};

    for (final line in this.lines) {
      if (!lineIds.add(line.id)) {
        throw ArgumentError(
          'Duplicate quotation line identifier: '
          '${line.id}.',
        );
      }
    }
  }

  bool get isEmpty => lines.isEmpty;

  int get lineCount => lines.length;
}
