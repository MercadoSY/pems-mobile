// lib\widgets\settingspage\toggleSwitchButton.dart
import 'package:flutter/material.dart';

class CustomToggleSwitch extends StatelessWidget { // Changed to StatelessWidget as state is managed by parent
  final bool value; // false for left state, true for right state
  final ValueChanged<bool> onChanged;
  final double height;
  final double width;

  final String textLeft; // Text on thumb when in left state
  final Color colorLeft;  // Color of textLeft
  final String textRight; // Text on thumb when in right state
  final Color colorRight; // Color of textRight

  // Text displayed on the track for the inactive option
  final String inactiveTextLeft; // e.g., if thumb is right, this text shows on the left track portion
  final String inactiveTextRight; // e.g., if thumb is left, this text shows on the right track portion
  
  final Color inactiveTrackTextColor;
  final Color thumbColor;
  final Color trackColor;

  const CustomToggleSwitch({
    Key? key,
    required this.value,
    required this.onChanged,
    this.height = 40.0,
    this.width = 100.0,
    required this.textLeft,
    this.colorLeft = Colors.black, // Default color for left text
    required this.textRight,
    this.colorRight = Colors.black, // Default color for right text
    this.inactiveTextLeft = "", // Text on left part of track when thumb is right
    this.inactiveTextRight = "", // Text on right part of track when thumb is left
    this.inactiveTrackTextColor = const Color(0xFF757575), // Colors.grey[600]
    this.thumbColor = Colors.white,
    this.trackColor = const Color(0xFFE0E0E0), // Colors.grey[300]
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final bool isThumbOnRight = value;

    String activeThumbText;
    Color activeThumbTextColor;
    String textOnLeftTrackPart;
    String textOnRightTrackPart;

    if (isThumbOnRight) {
      activeThumbText = textRight;
      activeThumbTextColor = colorRight;
      textOnLeftTrackPart = inactiveTextLeft;
      textOnRightTrackPart = ""; // Thumb covers this part
    } else { // Thumb is on Left
      activeThumbText = textLeft;
      activeThumbTextColor = colorLeft;
      textOnLeftTrackPart = ""; // Thumb covers this part
      textOnRightTrackPart = inactiveTextRight;
    }

    // Ensure width is at least twice the height for a decent pill shape
    double effectiveWidth = width < height * 1.8 ? height * 1.8 : width;
    // Thumb width is half of the track, minus padding for the border effect
    double thumbWidth = (effectiveWidth / 2) - 4; // 2px padding on each side of thumb

    return GestureDetector(
      onTap: () {
        onChanged(!value); // Toggles the state
      },
      child: Container(
        width: effectiveWidth,
        height: height,
        decoration: BoxDecoration(
          color: trackColor,
          borderRadius: BorderRadius.circular(height / 2), // Pill shape
          boxShadow: [ // Subtle inset shadow for the track
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              offset: const Offset(1, 1),
              blurRadius: 2,
            ),
            BoxShadow(
              color: Colors.white.withOpacity(0.7),
              offset: const Offset(-1, -1),
              blurRadius: 2,
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Texts on the track (for the inactive side)
            Row(
              children: [
                Expanded(
                  child: Center(
                    child: Text(
                      textOnLeftTrackPart,
                      style: TextStyle(
                        fontSize: height * 0.4,
                        color: inactiveTrackTextColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      textOnRightTrackPart,
                      style: TextStyle(
                        fontSize: height * 0.4,
                        color: inactiveTrackTextColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Animated Thumb with Active Text
            AnimatedAlign(
              alignment: isThumbOnRight ? Alignment.centerRight : Alignment.centerLeft,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              child: Container(
                width: thumbWidth,
                height: height - 4, // Thumb slightly smaller than track
                margin: const EdgeInsets.all(2), // Creates the border effect
                decoration: BoxDecoration(
                  color: thumbColor,
                  borderRadius: BorderRadius.circular((height - 4) / 2),
                  boxShadow: [ // Shadow for the thumb
                    BoxShadow(
                      color: Colors.black.withOpacity(0.25),
                      blurRadius: 3,
                      spreadRadius: 0,
                      offset: const Offset(0, 1.5),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    activeThumbText,
                    style: TextStyle(
                      fontSize: height * 0.42,
                      color: activeThumbTextColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}