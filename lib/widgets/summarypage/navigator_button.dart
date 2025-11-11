import 'package:flutter/material.dart';
import 'package:pems/constants.dart'; // Ensure AppColor is defined here


class SummaryBottomNavigationBarWidget extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onTabChanged;

  const SummaryBottomNavigationBarWidget({
    Key? key,
    required this.selectedIndex,
    required this.onTabChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 100.0,
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 15.0),
      decoration: BoxDecoration(
        color: Theme.of(context).bottomAppBarTheme.color ??
            Theme.of(context).scaffoldBackgroundColor,
        border:
            Border(top: BorderSide(color: Colors.grey.shade300, width: 0.5)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: <Widget>[
          Expanded(
            child: SummaryButtonWidget(
              label: 'AMMONIA',
              index: 0,
              selectedIndex: selectedIndex,
              onPressed: () {
                onTabChanged(0);
              },
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: SummaryButtonWidget(
              label: 'TEMPERATURE',
              index: 1,
              selectedIndex: selectedIndex,
              onPressed: () {
                onTabChanged(1);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class SummaryButtonWidget extends StatelessWidget {
  final String label;
  final int index;
  final int selectedIndex;
  final VoidCallback onPressed;

  const SummaryButtonWidget({
    Key? key,
    required this.label,
    required this.index,
    required this.selectedIndex,
    required this.onPressed,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    bool isSelected = selectedIndex == index;
    Color activeColor =
        label == 'AMMONIA' ? AppColor.PRIMARY : AppColor.SECONDARY;
    Color outlineColor = label == 'AMMONIA'
        ? AppColor.PRIMARY_BUTTON_OUTLINE
        : AppColor.SECONDARY_BUTTON_OUTLINE;

    return SizedBox(
      height: 50.0,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: isSelected ? activeColor : Colors.white,
          foregroundColor: isSelected ? Colors.white : AppColor.TEXT_HINT,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.0),
          ),
          elevation: isSelected ? 2 : 0,
          side: BorderSide(
            color: isSelected ? outlineColor : Colors.grey.withOpacity(0.5),
            width: isSelected ? 3.0 : 1.5,
          ),
        ).copyWith(
          overlayColor: MaterialStateProperty.all(activeColor.withOpacity(0.1)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: "Poppins",
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}