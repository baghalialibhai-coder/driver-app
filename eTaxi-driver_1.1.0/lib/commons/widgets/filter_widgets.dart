import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:e_taxi/commons/widgets/app_snackbar.dart';
import 'package:e_taxi/commons/widgets/checkbox_widget.dart';
import 'package:e_taxi/commons/widgets/common_text.dart';
import 'package:e_taxi/commons/widgets/custom_textfeild.dart';
import 'package:e_taxi/commons/widgets/custome_img.dart';
import 'package:e_taxi/core/constants/app_string.dart';
import 'package:e_taxi/core/constants/assets.dart';
import 'package:e_taxi/core/theme/app_colors.dart';
import 'package:e_taxi/utils/utils.dart';

/// Horizontal strip of "Label ▾" chips shown above a filterable list. Each
/// chip opens that filter's bottom sheet via [onTap].
class FilterChipBar extends StatelessWidget {
  const FilterChipBar({
    required this.labels,
    required this.onTap,
    this.height,
    this.spacing,
    this.padding,
    this.chipPadding,
    super.key,
  });

  /// Translation keys.
  final List<String> labels;
  final ValueChanged<int>? onTap;
  final double? height;
  final double? spacing;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? chipPadding;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height ?? 40.h,
      child: ListView.separated(
        padding: padding,
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, _) => (spacing ?? 16.w).horizontalSpace,
        itemBuilder: (context, index) => GestureDetector(
          onTap: onTap == null ? null : () => onTap!(index),
          child: Container(
            padding: chipPadding ?? EdgeInsets.all(8.w),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.textFieldBorderColor),
              borderRadius: BorderRadius.circular(12.r),
              color: AppColors.whiteColor,
            ),
            child: Row(
              children: [
                CommonText(string: labels[index].tr),
                4.horizontalSpace,
                CustomImage(image: IconAsset.arrowDown, ht: 16.h, wt: 16.h),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Single-select checkbox list bound to [selected] (`-1` = nothing picked),
/// used inside filter bottom sheets. With [toggleable], tapping the picked
/// option clears it again.
class FilterOptionList extends StatelessWidget {
  const FilterOptionList({
    required this.labels,
    required this.selected,
    this.toggleable = true,
    this.translate = true,
    this.radius,
    this.onChanged,
    super.key,
  });

  final List<String> labels;
  final RxInt selected;
  final bool toggleable;

  /// Whether [labels] are translation keys (`.tr` is applied) or final text.
  final bool translate;
  final double? radius;

  /// Called after [selected] changes.
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: List.generate(labels.length, (index) {
        return Obx(
          () => CheckboxWidget(
            title: translate ? labels[index].tr : labels[index],
            select: selected.value == index,
            radius: radius,
            onTap: (_) {
              selected.value = toggleable && selected.value == index
                  ? -1
                  : index;
              onChanged?.call(selected.value);
            },
          ).paddingOnly(bottom: 21.h),
        );
      }),
    );
  }
}

/// Amount filter: four preset ranges plus a "custom range" option that
/// reveals min/max inputs. Preset indexes match the controllers'
/// `['0-25', '25-50', '50-100', '100-']` query table.
class AmountRangeFilter extends StatefulWidget {
  const AmountRangeFilter({
    required this.selected,
    required this.min,
    required this.max,
    required this.onMinChanged,
    required this.onMaxChanged,
    this.toggleable = true,
    super.key,
  });

  /// Index of the "custom range" option.
  static const int customIndex = 4;

  final RxInt selected;
  final String min;
  final String max;
  final ValueChanged<String> onMinChanged;
  final ValueChanged<String> onMaxChanged;
  final bool toggleable;

  /// Returns `false` (and tells the user) when a custom range is selected
  /// but min is not below max.
  static bool validate({
    required int selected,
    required String min,
    required String max,
  }) {
    if (selected != customIndex) return true;
    final minValue = num.tryParse(min) ?? 0;
    final maxValue = num.tryParse(max) ?? 0;
    if (minValue >= maxValue) {
      AppSnackBar.showErrorSnackBar(
        message: "Enter correct max amount",
        isError: true,
      );
      return false;
    }
    return true;
  }

  @override
  State<AmountRangeFilter> createState() => _AmountRangeFilterState();
}

class _AmountRangeFilterState extends State<AmountRangeFilter> {
  late final TextEditingController _minController = TextEditingController(
    text: widget.min,
  );
  late final TextEditingController _maxController = TextEditingController(
    text: widget.max,
  );

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  List<String> get _labels => [
    "<${Utils.formatCurrency("25")}",
    "${Utils.formatCurrency("25")} - ${Utils.formatCurrency("50")}",
    "${Utils.formatCurrency("50")} - ${Utils.formatCurrency("100")}",
    ">${Utils.formatCurrency("100")}",
    AppString.customRange.tr,
  ];

  Widget _field({
    required String hint,
    required TextEditingController controller,
    required ValueChanged<String> onChanged,
    required TextInputAction action,
  }) {
    return Expanded(
      child: CustomTextField(
        hintText: hint,
        controller: controller,
        textinputformate: [FilteringTextInputFormatter.digitsOnly],
        keyboardType: TextInputType.number,
        textInputAction: action,
        onChanged: onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FilterOptionList(
          labels: _labels,
          translate: false,
          selected: widget.selected,
          toggleable: widget.toggleable,
          onChanged: (value) {
            if (value != AmountRangeFilter.customIndex) {
              _minController.clear();
              _maxController.clear();
              widget.onMinChanged('');
              widget.onMaxChanged('');
            }
          },
        ),
        Obx(
          () => widget.selected.value == AmountRangeFilter.customIndex
              ? Row(
                  spacing: 16.w,
                  children: [
                    _field(
                      hint: AppString.enterMinAmount.tr,
                      controller: _minController,
                      onChanged: widget.onMinChanged,
                      action: TextInputAction.next,
                    ),
                    _field(
                      hint: AppString.enterMaxAmount.tr,
                      controller: _maxController,
                      onChanged: widget.onMaxChanged,
                      action: TextInputAction.done,
                    ),
                  ],
                ).paddingSymmetric(horizontal: 16.w)
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// "From" / "To" date pickers for a custom date-range filter. Dates are
/// stored in [start]/[end] in server format (`yyyy-MM-dd`); "To" stays
/// disabled until "From" is picked, and re-picking "From" clears "To".
class DateRangeFilterFields extends StatelessWidget {
  const DateRangeFilterFields({
    required this.start,
    required this.end,
    super.key,
  });

  final RxString start;
  final RxString end;

  Widget _box({required String text, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.textFieldBorderColor),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: MainAxisSize.min,
          children: [
            CommonText(string: text),
            CustomImage(image: IconAsset.calender, ht: 16.h, wt: 16.h),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Row(
        spacing: 12.w,
        children: [
          Expanded(
            child: _box(
              text: start.value.isNotEmpty ? start.value : AppString.from.tr,
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  firstDate: DateTime.now().subtract(
                    const Duration(days: 365 * 5),
                  ),
                  lastDate: DateTime.now(),
                );
                if (picked != null) {
                  end.value = "";
                  start.value = Utils().serverDesDate(picked);
                }
              },
            ),
          ),
          Expanded(
            child: IgnorePointer(
              ignoring: start.value.isEmpty,
              child: _box(
                text: end.value.isNotEmpty ? end.value : AppString.to.tr,
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    firstDate:
                        Utils().calenderDate(start.value) ?? DateTime.now(),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    end.value = Utils().serverDesDate(picked);
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
