import 'package:json_annotation/json_annotation.dart';

part 'purchase_dto.g.dart';

@JsonSerializable(createToJson: false)
class PurchaseDto {
  const PurchaseDto({
    this.id,
    this.invoiceNumber,
    this.purchaseDate,
    this.supplierName,
    this.totalAmount,
    this.discountAmount,
    this.paymentAccountId,
    this.items,
    this.isOpeningBalance,
    this.supplierId,
    this.paymentMethod,
    this.warehouseId,
  });

  final String? id;
  final int? invoiceNumber;
  final DateTime? purchaseDate;
  final String? supplierName;
  final num? totalAmount;
  final num? discountAmount;
  final String? paymentAccountId;
  final List<PurchaseItemDto>? items;
  final bool? isOpeningBalance;

  /// يلزم شاشة التعديل لتعرض المورّد وطريقة الدفع الأصليّين.
  final String? supplierId;
  final int? paymentMethod;

  /// مستودعُ الفاتورة — انظر [SaleDto.warehouseId].
  final String? warehouseId;

  factory PurchaseDto.fromJson(Map<String, dynamic> json) =>
      _$PurchaseDtoFromJson(json);
}

@JsonSerializable(createToJson: false)
class PurchaseItemDto {
  const PurchaseItemDto({
    this.medicineId,
    this.unitId,
    this.unitPrice,
    this.quantity,
    this.bonusQuantity,
    this.discount,
    this.subTotal,
    this.expiryDate,
    this.medicine,
    this.unit,
  });

  final String? medicineId;
  final String? unitId;
  final num? unitPrice;
  final num? quantity;
  final num? bonusQuantity;
  final num? discount;
  final num? subTotal;
  final DateTime? expiryDate;
  final PurchaseMedicineDto? medicine;
  final PurchaseUnitDto? unit;

  factory PurchaseItemDto.fromJson(Map<String, dynamic> json) =>
      _$PurchaseItemDtoFromJson(json);
}

@JsonSerializable(createToJson: false)
class PurchaseMedicineDto {
  const PurchaseMedicineDto({this.brandName, this.genericName});

  final String? brandName;
  final String? genericName;

  factory PurchaseMedicineDto.fromJson(Map<String, dynamic> json) =>
      _$PurchaseMedicineDtoFromJson(json);
}

@JsonSerializable(createToJson: false)
class PurchaseUnitDto {
  const PurchaseUnitDto({this.name});

  final String? name;

  factory PurchaseUnitDto.fromJson(Map<String, dynamic> json) =>
      _$PurchaseUnitDtoFromJson(json);
}
