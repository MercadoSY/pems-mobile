import 'package:flutter/material.dart';
import 'package:pems/constants.dart';

// A responsive action button for the homepage.
class HomePageActionButton extends StatelessWidget {
  final double width;
  final VoidCallback onPressed;
  final IconData icon;
  final String label;
  final Widget? badge;

  const HomePageActionButton({
    super.key,
    required this.width,
    required this.onPressed,
    required this.icon,
    required this.label,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final double iconSize = width * 0.12;
    final double badgeTopOffset = -iconSize * 0.55;
    final double badgeRightOffset = width * 0.01;

    final ButtonStyle buttonStyle = OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      backgroundColor: AppColor.PRIMARY_BUTTON,
      side: const BorderSide(
        color: AppColor.PRIMARY_BUTTON_OUTLINE,
        width: 4.0,
      ),
      padding: EdgeInsets.symmetric(vertical: width * 0.07),
      elevation: 5.0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(width * 0.05),
      ),
      shadowColor: Colors.grey.withOpacity(0.5),
    );

    final TextStyle buttonTextStyle = TextStyle(
      fontSize: width * 0.065,
      color: Colors.white,
      fontFamily: 'Poppins',
      fontWeight: FontWeight.w700,
    );

    return SizedBox(
      width: width,
      child: OutlinedButton(
        onPressed: onPressed,
        style: buttonStyle,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  color: Colors.white,
                  size: iconSize,
                ),
                SizedBox(width: width * 0.025),
                Text(
                  label,
                  style: buttonTextStyle,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            if (badge != null)
              Positioned(
                top: badgeTopOffset,
                right: badgeRightOffset,
                child: badge!,
              ),
          ],
        ),
      ),
    );
  }
}

// A widget that displays the unread alert count badge from a stream.
class UnreadAlertBadge extends StatelessWidget {
  final Stream<int> stream;

  const UnreadAlertBadge({
    super.key,
    required this.stream,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    final double fontSize = (screenWidth * 0.03).clamp(12.0, 16.0);
    final double borderRadius = (screenWidth * 0.025).clamp(8.0, 12.0);
    final double hPadding = (screenWidth * 0.025).clamp(8.0, 12.0);
    final double vPadding = (screenWidth * 0.005).clamp(2.0, 4.0);

    final TextStyle badgeTextStyle = TextStyle(
      fontSize: fontSize,
      color: Colors.black,
      fontFamily: 'Poppins',
      fontWeight: FontWeight.w600,
    );

    final BoxDecoration badgeDecoration = BoxDecoration(
      color: const Color.fromARGB(255, 240, 108, 93),
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(
        color: const Color.fromARGB(255, 183, 10, 10),
        width: 3.0,
      ),
    );

    return StreamBuilder<int>(
      stream: stream,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data! <= 0) {
          return const SizedBox.shrink();
        }

        final int unreadCount = snapshot.data!;

        return Container(
          padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: vPadding),
          decoration: badgeDecoration,
          child: Text(
            '$unreadCount ALERT${unreadCount > 1 ? 'S' : ''}!',
            style: badgeTextStyle,
          ),
        );
      },
    );
  }
}