// lib/widgets/homepage/livetracker.dart
import 'package:flutter/material.dart';
import 'package:pems/constants.dart';
import 'package:pems/providers/settings_provider.dart';
import 'package:provider/provider.dart';

// Builds the responsive TabBar for the HomePage.
class HomeTabBar extends StatelessWidget implements PreferredSizeWidget {
  final TabController tabController;
  final List<Tab> tabs;

  const HomeTabBar({
    super.key,
    required this.tabController,
    required this.tabs,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final double labelFontSize = (screenWidth * 0.038).clamp(14.0, 18.0);
    final double horizontalPadding = (screenWidth * 0.15).clamp(30.0, 100.0);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: TabBar(
        controller: tabController,
        indicatorColor: AppColor.PRIMARY,
        indicatorWeight: 3.0,
        labelColor: Colors.black,
        unselectedLabelColor: Colors.grey,
        labelStyle: TextStyle(
          fontSize: labelFontSize,
          fontWeight: FontWeight.w500,
          fontFamily: 'Poppins',
        ),
        unselectedLabelStyle: TextStyle(
          fontSize: labelFontSize,
          fontWeight: FontWeight.w500,
          fontFamily: 'Poppins',
        ),
        indicator: const UnderlineTabIndicator(
          borderSide: BorderSide(
            width: 3.0,
            color: AppColor.PRIMARY,
          ),
          insets: EdgeInsets.zero,
        ),
        dividerColor: Colors.transparent,
        tabs: tabs,
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kTextTabBarHeight);
}

// Builds the responsive content area for a single tab in the HomePage TabBarView.
class HomeTabContent extends StatelessWidget {
  static const String loadingText = 'Loading...';
  static const String errorText = 'Error';
  static const String notAvailableText = 'N/A';
  static const String noValueIndicator = '--';
  static const String offlineText = 'Offline';

  final String iconPath;
  final String rawValue;
  final String unit;
  final String label;
  final String? highThreshold;
  final String? lowThreshold;

  const HomeTabContent({
    super.key,
    required this.iconPath,
    required this.rawValue,
    required this.unit,
    required this.label,
    this.highThreshold,
    this.lowThreshold,
  });

 @override
Widget build(BuildContext context) {
  final settings = context.watch<SettingsProvider>();
  final screenHeight = MediaQuery.of(context).size.height;
  final screenWidth = MediaQuery.of(context).size.width;

  final double valueFontSize = (screenWidth * 0.18).clamp(60.0, 90.0);
  final double unitFontSize = (screenWidth * 0.045).clamp(16.0, 22.0);
  final double labelFontSize = (screenWidth * 0.12).clamp(40.0, 60.0);
  final double iconHeight = (screenHeight * 0.14).clamp(100.0, 150.0);

  final bool isOffline = rawValue == offlineText;
  final String displayValue = isOffline
      ? offlineText
      : (rawValue == loadingText || rawValue == errorText || rawValue == notAvailableText)
          ? noValueIndicator
          : rawValue;

  final bool shouldDisplayUnit = !(isOffline || displayValue == noValueIndicator);
   
    // Convert thresholds for display and comparison
    double? highNumeric;
    double? lowNumeric;
    String displayHighThreshold = '';
    String displayLowThreshold = '';
    final bool isTemperature = label.toLowerCase().contains("temp");
    double? currentValue = double.tryParse(rawValue);
  
    if (highThreshold != null && highThreshold!.isNotEmpty) {
      final double? val = double.tryParse(highThreshold!);
      if (val != null) {
        highNumeric = isTemperature ? settings.convertTemperature(val) : val;
        displayHighThreshold = highNumeric.toStringAsFixed(1);
      }
    }

    if (lowThreshold != null && lowThreshold!.isNotEmpty) {
      final double? val = double.tryParse(lowThreshold!);
      if (val != null) {
        lowNumeric = isTemperature ? settings.convertTemperature(val) : val;
        displayLowThreshold = lowNumeric.toStringAsFixed(1);
      }
    }

  // Determine warnings
  bool isHighWarning = false;
  bool isLowWarning = false;

  if (currentValue != null) {
    if (highNumeric != null && currentValue >= highNumeric) isHighWarning = true;
    if (lowNumeric != null && currentValue <= lowNumeric) isLowWarning = true;
  }

  // Determine value color
  Color valueColor = Colors.black;
  if (isOffline) {
    valueColor = Colors.red.shade900;
  } else if (rawValue == errorText) {
    valueColor = Colors.red;
  } else if (isHighWarning || isLowWarning) {
    valueColor = Colors.red.shade700;
  }

  return Padding(
    padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
    child: SingleChildScrollView(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(height: screenHeight * 0.03),
          Image.asset(iconPath, height: iconHeight),
          SizedBox(height: screenHeight * 0.06),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: const TextStyle(fontFamily: 'Poppins', color: Colors.black),
              children: <TextSpan>[
                TextSpan(
                  text: displayValue,
                  style: TextStyle(
                    fontSize: valueFontSize,
                    fontWeight: FontWeight.w500,
                    height: 0.5,
                    color: valueColor,
                  ),
                ),
                if (shouldDisplayUnit)
                  TextSpan(
                    text: unit,
                    style: TextStyle(
                      fontSize: unitFontSize,
                      fontWeight: FontWeight.w300,
                      height: 0.5,
                      color: Colors.black,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: labelFontSize,
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: screenHeight * 0.01),
          _ThresholdInfo(
            highThreshold: displayHighThreshold,
            lowThreshold: displayLowThreshold,
            unit: unit,
          ),
          SizedBox(height: screenHeight * 0.03),
        ],
      ),
    ),
  );
}
}

// A widget to display high and low threshold information.
class _ThresholdInfo extends StatelessWidget {
  final String? highThreshold;
  final String? lowThreshold;
  final String unit;

  const _ThresholdInfo({
    this.highThreshold,
    this.lowThreshold,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final hasHigh = highThreshold != null && highThreshold!.isNotEmpty;
    final hasLow = lowThreshold != null && lowThreshold!.isNotEmpty;

    if (!hasHigh && !hasLow) {
      return const SizedBox.shrink();
    }

    final double fontSize = (screenWidth * 0.035).clamp(12.0, 16.0);
    final double iconSize = (screenWidth * 0.04).clamp(14.0, 18.0);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'Warning levels: ',
          style: TextStyle(
            fontSize: fontSize,
            color: Colors.grey.shade700,
            fontFamily: 'Poppins',
          ),
        ),
        if (hasLow) ...[
          Icon(Icons.arrow_downward, color: Colors.blue.shade700, size: iconSize),
          Text(
            '$lowThreshold$unit',
            style: TextStyle(
              fontSize: fontSize,
              color: Colors.grey.shade800,
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        if (hasHigh && hasLow) SizedBox(width: screenWidth * 0.02),
        if (hasHigh) ...[
          Icon(Icons.arrow_upward, color: Colors.red.shade700, size: iconSize),
          Text(
            '$highThreshold$unit',
            style: TextStyle(
              fontSize: fontSize,
              color: Colors.grey.shade800,
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}