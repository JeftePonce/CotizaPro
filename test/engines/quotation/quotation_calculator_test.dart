import 'package:flutter_test/flutter_test.dart';

import 'package:cotizapro/engines/quotation/calculators/quotation_calculator.dart';
import 'package:cotizapro/engines/quotation/models/quotation.dart';

QuotationLine line({
  String id = 'L1',
  String description = 'Test material',
  QuotationCategory category = QuotationCategory.material,
  QuotationUnit unit = QuotationUnit.unit,
  int quantityMilli = 1000,
  int unitPriceClp = 10000,
}) {
  return QuotationLine(
    id: id,
    description: description,
    category: category,
    unit: unit,
    quantityMilli: quantityMilli,
    unitPriceClp: unitPriceClp,
  );
}

QuotationDraft quotation({
  String id = 'Q1',
  Iterable<QuotationLine>? lines,
  int discountBasisPoints = 0,
  QuotationVatMode vatMode = QuotationVatMode.generalRate,
}) {
  return QuotationDraft(
    id: id,
    lines: lines ?? [line()],
    discountBasisPoints: discountBasisPoints,
    vatMode: vatMode,
  );
}

void main() {
  group('QuotationCalculator', () {
    test('calculates a complete commercial quotation', () {
      final draft = quotation(
        discountBasisPoints: 500,
        lines: [
          line(
            id: 'L1',
            description: 'Copper pipe',
            unit: QuotationUnit.meter,
            quantityMilli: 12000,
            unitPriceClp: 7950,
          ),
          line(
            id: 'L2',
            description: 'Accessories',
            quantityMilli: 8000,
            unitPriceClp: 4600,
          ),
          line(
            id: 'L3',
            description: 'Valves',
            quantityMilli: 2000,
            unitPriceClp: 14500,
          ),
          line(
            id: 'L4',
            description: 'Labor',
            category: QuotationCategory.labor,
            unit: QuotationUnit.service,
            unitPriceClp: 85000,
          ),
          line(
            id: 'L5',
            description: 'Transport',
            category: QuotationCategory.transport,
            unit: QuotationUnit.service,
            unitPriceClp: 15000,
          ),
        ],
      );

      final result = QuotationCalculator.calculate(draft);

      expect(result.lineTotals.length, 5);

      expect(result.subtotalClp, 261200);
      expect(result.discountClp, 13060);
      expect(result.netAmountClp, 248140);
      expect(result.vatClp, 47147);
      expect(result.totalClp, 295287);

      expect(result.appliedVatBasisPoints, 1900);
      expect(result.currencyCode, 'CLP');

      expect(result.subtotalForCategory(QuotationCategory.material), 161200);

      expect(result.subtotalForCategory(QuotationCategory.labor), 85000);

      expect(result.subtotalForCategory(QuotationCategory.transport), 15000);

      expect(result.subtotalForCategory(QuotationCategory.other), 0);
    });

    test('calculates fractional quantities exactly', () {
      final item = line(
        unit: QuotationUnit.meter,
        quantityMilli: 2500,
        unitPriceClp: 7990,
      );

      expect(QuotationCalculator.calculateLineTotal(item), 19975);

      final small = line(
        unit: QuotationUnit.meter,
        quantityMilli: 125,
        unitPriceClp: 8000,
      );

      expect(QuotationCalculator.calculateLineTotal(small), 1000);
    });

    test('rounds half-peso line amounts upward', () {
      final half = line(
        unit: QuotationUnit.meter,
        quantityMilli: 1500,
        unitPriceClp: 1001,
      );

      expect(QuotationCalculator.calculateLineTotal(half), 1502);

      final belowHalf = line(
        unit: QuotationUnit.meter,
        quantityMilli: 499,
        unitPriceClp: 1,
      );

      expect(QuotationCalculator.calculateLineTotal(belowHalf), 0);

      final exactHalf = line(
        unit: QuotationUnit.meter,
        quantityMilli: 500,
        unitPriceClp: 1,
      );

      expect(QuotationCalculator.calculateLineTotal(exactHalf), 1);

      final result = QuotationCalculator.calculate(
        quotation(
          lines: [
            exactHalf,
            line(
              id: 'L2',
              unit: QuotationUnit.meter,
              quantityMilli: 500,
              unitPriceClp: 1,
            ),
          ],
        ),
      );

      // Round each line before summing.
      expect(result.subtotalClp, 2);
    });

    test('rounds percentage discounts correctly', () {
      final result = QuotationCalculator.calculate(
        quotation(lines: [line(unitPriceClp: 1010)], discountBasisPoints: 500),
      );

      // 5% of 1010 is 50.5 pesos.
      expect(result.discountClp, 51);
      expect(result.netAmountClp, 959);
    });

    test('applies VAT after discounts', () {
      final result = QuotationCalculator.calculate(
        quotation(discountBasisPoints: 1000),
      );

      expect(result.subtotalClp, 10000);
      expect(result.discountClp, 1000);
      expect(result.netAmountClp, 9000);
      expect(result.vatClp, 1710);
      expect(result.totalClp, 10710);

      final halfVat = QuotationCalculator.calculate(
        quotation(lines: [line(unitPriceClp: 50)]),
      );

      // 19% of 50 is 9.5 pesos.
      expect(halfVat.vatClp, 10);
      expect(halfVat.totalClp, 60);
    });

    test('supports explicitly selected no-VAT mode', () {
      final result = QuotationCalculator.calculate(
        quotation(vatMode: QuotationVatMode.noVatAdded),
      );

      expect(result.subtotalClp, 10000);
      expect(result.netAmountClp, 10000);
      expect(result.vatClp, 0);
      expect(result.totalClp, 10000);

      expect(result.appliedVatBasisPoints, 0);
      expect(result.appliesGeneralVat, isFalse);
    });

    test('supports a 100 percent discount', () {
      final result = QuotationCalculator.calculate(
        quotation(discountBasisPoints: 10000),
      );

      expect(result.subtotalClp, 10000);
      expect(result.discountClp, 10000);
      expect(result.netAmountClp, 0);
      expect(result.vatClp, 0);
      expect(result.totalClp, 0);
    });

    test('supports an empty quotation draft', () {
      final result = QuotationCalculator.calculate(quotation(lines: []));

      expect(result.quotation.isEmpty, isTrue);
      expect(result.quotation.lineCount, 0);

      expect(result.lineTotals, isEmpty);
      expect(result.hasLines, isFalse);

      expect(result.subtotalClp, 0);
      expect(result.discountClp, 0);
      expect(result.netAmountClp, 0);
      expect(result.vatClp, 0);
      expect(result.totalClp, 0);
    });

    test('rejects invalid quotation line data', () {
      expect(() => line(id: ' '), throwsArgumentError);

      expect(() => line(description: ''), throwsArgumentError);

      for (final quantity in [-1000, 0, 1000000001]) {
        expect(() => line(quantityMilli: quantity), throwsArgumentError);
      }

      for (final price in [-1, 1000000000001]) {
        expect(() => line(unitPriceClp: price), throwsArgumentError);
      }

      expect(() => line(quantityMilli: 1500), throwsArgumentError);

      expect(
        () => line(unit: QuotationUnit.service, quantityMilli: 500),
        throwsArgumentError,
      );

      expect(line(id: ' L1 ').id, 'L1');
    });

    test('rejects invalid quotation draft data', () {
      expect(() => quotation(id: ''), throwsArgumentError);

      expect(() => quotation(discountBasisPoints: -1), throwsArgumentError);

      expect(() => quotation(discountBasisPoints: 10001), throwsArgumentError);

      expect(
        () => quotation(
          lines: [
            line(id: 'L1'),
            line(id: ' L1 '),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('preserves immutable quotation collections', () {
      final input = [line()];

      final draft = quotation(lines: input);

      final result = QuotationCalculator.calculate(draft);

      input.clear();

      expect(draft.lines.length, 1);
      expect(result.lineTotals.length, 1);

      expect(() => draft.lines.clear(), throwsUnsupportedError);

      expect(() => result.lineTotals.clear(), throwsUnsupportedError);

      expect(result.totalClp, 11900);
    });

    test('protects against excessive line totals', () {
      final item = line(quantityMilli: 1000000000, unitPriceClp: 1000000000000);

      expect(
        () => QuotationCalculator.calculateLineTotal(item),
        throwsStateError,
      );

      final maximum = line(unitPriceClp: QuotationLimits.maximumAmountClp);

      expect(
        QuotationCalculator.calculateLineTotal(maximum),
        QuotationLimits.maximumAmountClp,
      );
    });

    test('protects subtotal and final total limits', () {
      final maximum = line(unitPriceClp: QuotationLimits.maximumAmountClp);

      expect(
        () => QuotationCalculator.calculate(
          quotation(
            lines: [
              maximum,
              line(id: 'L2', unitPriceClp: 1),
            ],
          ),
        ),
        throwsStateError,
      );

      expect(
        () => QuotationCalculator.calculate(quotation(lines: [maximum])),
        throwsStateError,
      );
    });

    test('supports free items and calculation metadata', () {
      final item = line(unitPriceClp: 0);

      final result = QuotationCalculator.calculate(quotation(lines: [item]));

      expect(item.isFreeOfCharge, isTrue);
      expect(result.hasLines, isTrue);

      expect(result.lineTotals.single.totalClp, 0);
      expect(result.totalClp, 0);

      expect(result.calculationVersion, '1.0.0');

      expect(QuotationCalculator.vatSource, contains('Article 14'));

      expect(QuotationCalculator.vatSourceUrl, contains('sii.cl'));
    });
  });
}
