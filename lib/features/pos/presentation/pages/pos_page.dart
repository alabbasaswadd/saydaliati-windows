import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:saydaliati/app/router/app_routes.dart';
import 'package:saydaliati/core/enums/payment_method.dart';
import 'package:saydaliati/core/theme/app_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/manufacturers/domain/entities/manufacturer.dart';
import 'package:saydaliati/features/manufacturers/manufacturer_providers.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/medicines/presentation/providers/medicines_provider.dart';
import 'package:saydaliati/features/sales/domain/entities/create_sale_input.dart';
import 'package:saydaliati/features/sales/sale_providers.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/feedback/failure_snackbar.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';

// ── Cart item (in-memory only) ──────────────────────────────────────────────

class _CartItem {
  _CartItem({required this.medicine, required this.unit}) : quantity = 1;

  final Medicine medicine;
  final MedicineUnit unit;
  double quantity;

  double get unitPrice => unit.salePrice;
  double get total => unitPrice * quantity;
}

// ── Page ────────────────────────────────────────────────────────────────────

class PosPage extends ConsumerStatefulWidget {
  const PosPage({super.key});

  @override
  ConsumerState<PosPage> createState() => _PosPageState();
}

class _PosPageState extends ConsumerState<PosPage> {
  final List<_CartItem> _cart = [];
  final TextEditingController _searchCtrl = TextEditingController();

  String? _selectedManufacturerId;
  String _searchQuery = '';
  bool _submitting = false;

  // عرض لوحة الفاتورة — يُحسَب عند أول بناء كنسبة من المساحة المتاحة.
  double? _invoiceWidth;

  double get _total => _cart.fold(0.0, (s, i) => s + i.total);

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _addToCart(Medicine medicine) {
    if (medicine.units.isEmpty) {
      AppSnackbar.error(context, 'هذا الدواء لا يملك وحدة مسعَّرة');
      return;
    }
    final unit = medicine.units.firstWhere(
      (u) => u.isDefault,
      orElse: () => medicine.units.first,
    );
    final existing = _cart
        .where(
          (i) => i.medicine.id == medicine.id && i.unit.unitId == unit.unitId,
        )
        .firstOrNull;

    if (existing != null) {
      setState(() => existing.quantity++);
    } else {
      setState(() => _cart.add(_CartItem(medicine: medicine, unit: unit)));
    }
  }

  Future<void> _charge() async {
    if (_cart.isEmpty) {
      AppSnackbar.error(context, 'الفاتورة فارغة، أضف دواءً على الأقل');
      return;
    }
    final base = ref.read(baseCurrencyProvider);
    if (base == null) {
      AppSnackbar.error(context, 'لا توجد عملة أساسية، تحقق من الإعدادات');
      return;
    }
    final warehouseId = await ref.read(defaultWarehouseIdProvider.future);
    if (!mounted) return;
    if (warehouseId == null || warehouseId.isEmpty) {
      AppSnackbar.error(context, 'لم يُحدَّد المستودع، تحقق من الإعدادات');
      return;
    }

    setState(() => _submitting = true);
    final input = CreateSaleInput(
      currencyId: base.id,
      warehouseId: warehouseId,
      saleDate: DateTime.now(),
      totalAmount: _total,
      paymentMethod: PaymentMethod.cash,
      lines: _cart
          .map(
            (i) => CreateSaleLineInput(
              medicineId: i.medicine.id,
              unitId: i.unit.unitId,
              individual: i.unitPrice,
              quantity: i.quantity,
            ),
          )
          .toList(),
    );

    final result = await ref.read(saleRepositoryProvider).createSale(input);
    if (!mounted) return;
    setState(() => _submitting = false);

    result.fold(
      (_) {
        setState(_cart.clear);
        AppSnackbar.success(context, 'تم إتمام عملية البيع بنجاح');
      },
      (failure) => showFailureSnackbar(context, failure),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('نقطة البيع'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'رجوع',
          onPressed: () => context.go(AppRoutes.home),
        ),
      ),
      // LayoutBuilder يمنع أي أبعاد ثابتة — كل شيء نسبي من المساحة المتاحة.
      body: LayoutBuilder(
        builder: (context, constraints) {
          final available = constraints.maxWidth;

          // أول بناء: 28% من العرض كبداية مناسبة.
          _invoiceWidth ??= available * 0.28;

          // حدود النسبية: 28% (الافتراضي) ← 60% من المساحة.
          final minW = available * 0.28;
          final maxW = available * 0.60;
          final invoiceW = _invoiceWidth!.clamp(minW, maxW);

          return Row(
            children: [
              Expanded(child: _buildCatalog()),
              _buildResizeDivider(minW, maxW),
              SizedBox(width: invoiceW, child: _buildCartPanel()),
            ],
          );
        },
      ),
    );
  }

  // ── Catalog (catalog + search + company filter + grid) ────────────────────

  Widget _buildCatalog() {
    final catalogAsync = ref.watch(medicineCatalogProvider);
    final manufacturersAsync = ref.watch(manufacturersProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. البحث أولاً
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'بحث عن دواء...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
        ),

        // 2. فلتر الشركات تحت البحث
        _buildManufacturerFilter(manufacturersAsync),

        // 3. شبكة الأدوية
        Expanded(
          child: catalogAsync.when(
            loading: () => const LoadingState(),
            error: (e, _) => ErrorState.fromError(
              e,
              onRetry: () => ref.invalidate(medicineCatalogProvider),
            ),
            data: (catalog) {
              var items = catalog;
              if (_selectedManufacturerId != null) {
                items = items
                    .where((m) => m.manufacturerId == _selectedManufacturerId)
                    .toList();
              }
              if (_searchQuery.isNotEmpty) {
                final q = _searchQuery.toLowerCase();
                items = items
                    .where(
                      (m) =>
                          m.displayName.toLowerCase().contains(q) ||
                          m.brandName.toLowerCase().contains(q) ||
                          m.barcode.contains(q),
                    )
                    .toList();
              }
              if (items.isEmpty) {
                return const EmptyState(
                  message: 'لا توجد أدوية مطابقة',
                  icon: Icons.medication_outlined,
                );
              }
              return GridView.builder(
                padding: const EdgeInsets.all(AppSpacing.lg),
                gridDelegate:
                    const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 180,
                  mainAxisSpacing: AppSpacing.md,
                  crossAxisSpacing: AppSpacing.md,
                  childAspectRatio: 1.0,
                ),
                itemCount: items.length,
                itemBuilder: (ctx, i) => _MedicineCard(
                  medicine: items[i],
                  onTap: () => _addToCart(items[i]),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildManufacturerFilter(
      AsyncValue<List<Manufacturer>> manufacturersAsync) {
    return manufacturersAsync.when(
      loading: () => const SizedBox(height: 44),
      error: (e, st) => const SizedBox.shrink(),
      data: (manufacturers) {
        if (manufacturers.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xs,
            ),
            children: [
              FilterChip(
                label: const Text('الكل'),
                selected: _selectedManufacturerId == null,
                onSelected: (_) =>
                    setState(() => _selectedManufacturerId = null),
              ),
              const SizedBox(width: AppSpacing.sm),
              ...manufacturers.map(
                (m) => Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.sm),
                  child: FilterChip(
                    label: Text(m.name),
                    selected: _selectedManufacturerId == m.id,
                    onSelected: (_) => setState(() {
                      _selectedManufacturerId =
                          _selectedManufacturerId == m.id ? null : m.id;
                    }),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── Resizable divider ──────────────────────────────────────────────────────

  Widget _buildResizeDivider(double minW, double maxW) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        // opaque: يلتقط الأحداث حتى فوق المنطقة الشفافة.
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (details) {
          setState(() {
            // في RTL: الفاتورة على اليسار، السحب يميناً (+dx) يوسّعها.
            _invoiceWidth =
                ((_invoiceWidth ?? minW) + details.delta.dx).clamp(minW, maxW);
          });
        },
        child: SizedBox(
          width: 10,
          child: Center(
            child: Container(
              width: 2,
              height: double.infinity,
              decoration: const BoxDecoration(
                color: AppColors.border,
                borderRadius: AppRadius.brSm,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Invoice panel (right side in RTL = left in physical layout) ───────────

  Widget _buildCartPanel() {
    final theme = Theme.of(context);
    final baseCurrency = ref.watch(baseCurrencyProvider);
    final currencyCode = baseCurrency?.code ?? '';

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: const Border(left: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                Icon(Icons.receipt_long_outlined,
                    color: theme.colorScheme.primary),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'الفاتورة',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (_cart.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(_cart.clear),
                    child: const Text('مسح الكل'),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Items
          Expanded(
            child: _cart.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 56,
                          color: theme.colorScheme.outlineVariant,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'اختر دواءً لإضافته للفاتورة',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding:
                        const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    itemCount: _cart.length,
                    separatorBuilder: (ctx2, idx) => const Divider(
                      height: 1,
                      indent: AppSpacing.lg,
                      endIndent: AppSpacing.lg,
                    ),
                    itemBuilder: (ctx, i) {
                      final item = _cart[i];
                      return _CartItemTile(
                        item: item,
                        currencyCode: currencyCode,
                        onRemove: () => setState(() => _cart.removeAt(i)),
                        onQtyChange: (delta) {
                          final newQty = item.quantity + delta;
                          if (newQty <= 0) {
                            setState(() => _cart.removeAt(i));
                          } else {
                            setState(() => item.quantity = newQty);
                          }
                        },
                      );
                    },
                  ),
          ),

          const Divider(height: 1),

          // Totals + charge button
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('المجموع الفرعي',
                        style: theme.textTheme.bodyMedium),
                    Text(Formatters.money(_total, currencyCode),
                        style: theme.textTheme.bodyMedium),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'الإجمالي',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      Formatters.money(_total, currencyCode),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                SizedBox(
                  height: AppSizes.buttonHeight,
                  child: FilledButton.icon(
                    onPressed: _submitting ? null : _charge,
                    icon: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.payment),
                    label: Text(
                      _submitting
                          ? 'جارٍ المعالجة...'
                          : 'تحصيل ${Formatters.money(_total, currencyCode)}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Medicine card ────────────────────────────────────────────────────────────

class _MedicineCard extends StatelessWidget {
  const _MedicineCard({required this.medicine, required this.onTap});

  final Medicine medicine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasUnits = medicine.units.isNotEmpty;
    final defaultUnit = hasUnits
        ? medicine.units.firstWhere(
            (u) => u.isDefault,
            orElse: () => medicine.units.first,
          )
        : null;
    final price = defaultUnit?.salePrice ?? 0.0;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: hasUnits ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon area — يتمدد لملء النصف العلوي من الكارد.
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer
                        .withValues(alpha: 0.35),
                    borderRadius: AppRadius.brSm,
                  ),
                  child: Icon(
                    Icons.medication_outlined,
                    size: 36,
                    color: hasUnits
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outlineVariant,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              // Medicine name
              Text(
                medicine.displayName,
                style: theme.textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),

              // Price
              if (!hasUnits)
                Text(
                  'لا يوجد سعر',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: theme.colorScheme.error),
                )
              else
                Text(
                  Formatters.money(price),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),

              // Unit name
              if (defaultUnit != null && hasUnits)
                Text(
                  defaultUnit.unitName,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.outlineVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Cart item tile ───────────────────────────────────────────────────────────

class _CartItemTile extends StatelessWidget {
  const _CartItemTile({
    required this.item,
    required this.currencyCode,
    required this.onRemove,
    required this.onQtyChange,
  });

  final _CartItem item;
  final String currencyCode;
  final VoidCallback onRemove;
  final ValueChanged<double> onQtyChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          // Name + unit
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.medicine.displayName,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  item.unit.unitName,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outlineVariant,
                  ),
                ),
              ],
            ),
          ),

          // Quantity controls
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _QtyButton(icon: Icons.remove, onPressed: () => onQtyChange(-1)),
              const SizedBox(width: AppSpacing.xs),
              SizedBox(
                width: 32,
                child: Text(
                  Formatters.qty(item.quantity),
                  style: theme.textTheme.labelLarge,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              _QtyButton(icon: Icons.add, onPressed: () => onQtyChange(1)),
            ],
          ),

          const SizedBox(width: AppSpacing.sm),

          // Line total
          SizedBox(
            width: 72,
            child: Text(
              Formatters.money(item.total, currencyCode),
              style:
                  theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.end,
            ),
          ),

          // Remove
          IconButton(
            icon: Icon(Icons.close, size: 16, color: theme.colorScheme.error),
            onPressed: onRemove,
            padding: const EdgeInsets.all(AppSpacing.xs),
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  const _QtyButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: AppRadius.brSm,
      child: SizedBox(
        width: 24,
        height: 24,
        child: Icon(icon, size: 18,
            color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}
