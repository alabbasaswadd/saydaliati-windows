import 'package:json_annotation/json_annotation.dart';

part 'sale_dto.g.dart';

/// Wire model for `pharmacy-api/Sale` responses.
@JsonSerializable(createToJson: false)
class SaleDto {
  const SaleDto({
    this.id,
    this.invoiceNumber,
    this.customerId,
    this.customer,
    this.saleDate,
    this.totalAmount,
    this.discountAmount,
    this.paymentMethod,
    this.currency,
    this.originalCurrencyId,
    this.exchangeRate,
    this.isPrescription,
    this.paymentAccountId,
    this.warehouseId,
    this.items,
  });

  final String? id;
  final int? invoiceNumber;
  final String? customerId;
  final SaleCustomerDto? customer;
  final DateTime? saleDate;
  final num? totalAmount;
  final num? discountAmount;
  final int? paymentMethod;
  final SaleCurrencyDto? currency;
  final String? originalCurrencyId;
  final num? exchangeRate;
  final bool? isPrescription;
  final String? paymentAccountId;

  /// مستودعُ الفاتورة. يُقرأ ليُعيد التعديلُ أثرَها إلى مستودعها هي، لا إلى
  /// مستودع الجهاز الافتراضي. خادمٌ لا يُعيده يتركه `null` فيبقى السلوك
  /// كما كان (السقوط إلى الافتراضي).
  final String? warehouseId;

  final List<SaleItemDto>? items;

  factory SaleDto.fromJson(Map<String, dynamic> json) =>
      _$SaleDtoFromJson(json);
}

@JsonSerializable(createToJson: false)
class SaleCustomerDto {
  const SaleCustomerDto({this.firstName, this.lastName});

  final String? firstName;
  final String? lastName;

  factory SaleCustomerDto.fromJson(Map<String, dynamic> json) =>
      _$SaleCustomerDtoFromJson(json);
}

@JsonSerializable(createToJson: false)
class SaleCurrencyDto {
  const SaleCurrencyDto({this.code, this.symbol});

  final String? code;
  final String? symbol;

  factory SaleCurrencyDto.fromJson(Map<String, dynamic> json) =>
      _$SaleCurrencyDtoFromJson(json);
}

@JsonSerializable(createToJson: false)
class SaleItemDto {
  const SaleItemDto({
    this.medicineId,
    this.unitId,
    this.stockId,
    this.individual,
    this.quantity,
    this.discount,
    this.subTotal,
    this.unitCost,
    this.medicine,
    this.unit,
  });

  final String? medicineId;
  final String? unitId;

  /// الدفعة التي خُصم منها هذا السطر (صلاحيتها وكلفتها).
  ///
  /// تُقرأ ليُعيد التعديلُ تثبيتَها كما هي: بدونها يصل كلُّ سطرٍ عند التحديث
  /// بـ`stockId: null` فيُعيد الخادمُ توزيعَه بـFEFO على دفعةٍ قد تكون غيرَها،
  /// فتتغيّر تكلفةُ البضاعة المباعة ويُظهر تقريرُ الصلاحيات دفعةً عادت للرفّ.
  /// خادمٌ لا يُعيدها يتركها `null` فيبقى السلوك كما كان.
  final String? stockId;

  final num? individual;
  final num? quantity;
  final num? discount;
  final num? subTotal;
  final num? unitCost;
  final SaleMedicineDto? medicine;
  final SaleUnitDto? unit;

  factory SaleItemDto.fromJson(Map<String, dynamic> json) =>
      _$SaleItemDtoFromJson(json);
}

@JsonSerializable(createToJson: false)
class SaleMedicineDto {
  const SaleMedicineDto({this.brandName, this.genericName});

  final String? brandName;
  final String? genericName;

  factory SaleMedicineDto.fromJson(Map<String, dynamic> json) =>
      _$SaleMedicineDtoFromJson(json);
}

@JsonSerializable(createToJson: false)
class SaleUnitDto {
  const SaleUnitDto({this.name});

  final String? name;

  factory SaleUnitDto.fromJson(Map<String, dynamic> json) =>
      _$SaleUnitDtoFromJson(json);
}
