import 'package:flutter/material.dart';

// A reusable widget for a screen title with a standardized, responsive back button.
class TitleWithBackButton extends StatelessWidget {
  final String title;
  final VoidCallback onPressed;
  final Color buttonColor;

  const TitleWithBackButton({
    super.key,
    required this.title,
    required this.buttonColor,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    final double leftPadding = screenWidth * 0.05;
    final double buttonSize = screenWidth * 0.1;
    final double rightSpacerWidth = leftPadding + buttonSize;

    return Column(
      children: [
        SizedBox(height: screenHeight * 0.035),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Padding(
              padding: EdgeInsets.only(left: leftPadding),
              child: InkWell(
                onTap: onPressed,
                splashColor: Colors.transparent,
                highlightColor: Colors.transparent,
                child: Container(
                  width: buttonSize,
                  height: buttonSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: buttonColor,
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 1,
                        spreadRadius: 0.5,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.keyboard_arrow_left_rounded,
                    color: Colors.white,
                    size: buttonSize,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: screenWidth * 0.09,
                    fontWeight: FontWeight.w500,
                    color: Colors.black,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            SizedBox(width: rightSpacerWidth),
          ],
        ),
        SizedBox(height: screenHeight * 0.05),
      ],
    );
  }
}