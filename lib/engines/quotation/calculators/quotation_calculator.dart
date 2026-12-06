import '../models/quotation.dart';

/// Calculated amount for one quotation line.
final class QuotationLineTotal {
  final QuotationLine line;

  final int totalClp;

  const QuotationLineTotal._({required this.line, required this.totalClp});
}

/// Immutable commercial calculation result.
///
/// All monetary amounts are expressed in integer CLP.
final class QuotationResult {
  final QuotationDraft quotation;

  final List<QuotationLineTotal> lineTotals;

  final int subtotalClp;
  final int discountClp;
  final int netAmountClp;
  final int vatClp;
  final int totalClp;

  final int appliedVatBasisPoints;

  QuotationResult._({
    required this.quotation,
    required Iterable<QuotationLineTotal> lineTotals,
    required this.subtotalClp,
    required this.discountClp,
    required this.netAmountClp,
    required this.vatClp,
    required this.totalClp,
    required this.appliedVatBasisPoints,
  }) : lineTotals = List<QuotationLineTotal>.unmodifiable(lineTotals);

  bool get hasLines => lineTotals.isNotEmpty;

  bool get appliesGeneralVat =>
      quotation.vatMode == QuotationVatMode.generalRate;

  /// Subtotal for a commercial category.
  ///
  /// Does not allocate global discounts or VAT
  /// to individual categories.
  int subtotalForCategory(QuotationCategory category) {
    var subtotal = 0;

    for (final item in lineTotals) {
      if (item.line.category == category) {
        subtotal += item.totalClp;
      }
    }

    return subtotal;
  }

  String get currencyCode => 'CLP';

  String get calculationVersion => QuotationCalculator.version;
}

/// Integer-based CLP quotation calculator.
///
/// Rounding policy:
/// 1. Round each line to the nearest peso.
/// 2. Sum the rounded lines.
/// 3. Apply and round the global discount.
/// 4. Calculate the net amount.
/// 5. Apply and round VAT when selected.
/// 6. Calculate the final total.
///
/// Half-peso values are rounded upward.
///
/// This is a quotation calculator, not an electronic
/// tax document or accounting certification engine.
abstract final class QuotationCalculator {
  static const String version = '1.0.0';

  static const int generalVatBasisPoints = 1900;

  static const String vatSource =
      'Chile, DL 825, Article 14; '
      'Servicio de Impuestos Internos';

  static const String vatSourceUrl =
      'https://www.sii.cl/preguntas_frecuentes/'
      'impuestos_mensuales/001_130_0572.htm';

  /// Calculates one quotation line using exact
  /// intermediate integer arithmetic.
  static int calculateLineTotal(QuotationLine line) {
    final numerator =
        BigInt.from(line.quantityMilli) * BigInt.from(line.unitPriceClp);

    final rounded = _roundRatio(numerator, QuotationLimits.quantityScale);

    return _checkedAmount(rounded, 'line total');
  }

  /// Calculates a complete commercial quotation.
  static QuotationResult calculate(QuotationDraft quotation) {
    final lineTotals = <QuotationLineTotal>[];

    var subtotal = BigInt.zero;

    for (final line in quotation.lines) {
      final lineTotal = calculateLineTotal(line);

      lineTotals.add(QuotationLineTotal._(line: line, totalClp: lineTotal));

      subtotal += BigInt.from(lineTotal);

      _checkedAmount(subtotal, 'subtotal');
    }

    final discount = _calculatePercentage(
      subtotal,
      quotation.discountBasisPoints,
    );

    final net = subtotal - discount;

    final vatBasisPoints = quotation.vatMode == QuotationVatMode.generalRate
        ? generalVatBasisPoints
        : 0;

    final vat = _calculatePercentage(net, vatBasisPoints);

    final total = net + vat;

    return QuotationResult._(
      quotation: quotation,
      lineTotals: lineTotals,
      subtotalClp: _checkedAmount(subtotal, 'subtotal'),
      discountClp: _checkedAmount(discount, 'discount'),
      netAmountClp: _checkedAmount(net, 'net amount'),
      vatClp: _checkedAmount(vat, 'VAT'),
      totalClp: _checkedAmount(total, 'quotation total'),
      appliedVatBasisPoints: vatBasisPoints,
    );
  }

  static BigInt _calculatePercentage(BigInt amount, int basisPoints) {
    return _roundRatio(
      amount * BigInt.from(basisPoints),
      QuotationLimits.percentageScale,
    );
  }

  /// Exact half-up rounding for non-negative ratios.
  static BigInt _roundRatio(BigInt numerator, int denominator) {
    final divisor = BigInt.from(denominator);

    final quotient = numerator ~/ divisor;

    final remainder = numerator % divisor;

    return remainder * BigInt.from(2) >= divisor
        ? quotient + BigInt.one
        : quotient;
  }

  /// Checks the supported monetary range before
  /// converting an exact BigInt result to int.
  static int _checkedAmount(BigInt value, String field) {
    if (value < BigInt.zero ||
        value > BigInt.from(QuotationLimits.maximumAmountClp)) {
      throw StateError(
        'Calculated $field is outside '
        'the supported monetary range.',
      );
    }

    return value.toInt();
  }
}
