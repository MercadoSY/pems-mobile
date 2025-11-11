import 'package:flutter/material.dart';
import 'package:pems/constants.dart'; // Ensure AppColor is defined here

class PeakLowWidget extends StatelessWidget {
  final String cardTitle;
  final String imagePath;
  final String label; // "PPM" for Ammonia, "°C" for Temperature
  final double value;

  const PeakLowWidget({
    super.key,
    required this.cardTitle,
    required this.imagePath,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    bool isIntValue = value.truncateToDouble() == value;
    bool isAmmonia = label.toUpperCase() == "PPM"; // Determine if it's ammonia data

    String formattedValue;
    if (value == 0 && (cardTitle.toLowerCase().contains("high") || cardTitle.toLowerCase().contains("low"))) {
      formattedValue = isIntValue ? value.toInt().toString() 
                      : (isAmmonia ? value.toStringAsFixed(2) : value.toStringAsFixed(1));
    } else {
       formattedValue = isIntValue
          ? value.toInt().toString()
          : (isAmmonia ? value.toStringAsFixed(2) : value.toStringAsFixed(1));
    }


    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F6F6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            cardTitle,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight: FontWeight.w400,
              color: AppColor.TEXT_DEFAULT,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Image.asset(
                imagePath,
                width: 22,
                height: 55,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: (value == 0.0 && (cardTitle.toLowerCase().contains("high") || cardTitle.toLowerCase().contains("low"))) && !isIntValue
                    ? const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'No Data',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                            color: AppColor.TEXT_DEFAULT,
                            fontFamily: 'Poppins',
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            label, // "PPM" or "°C"
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.normal,
                              color: AppColor.TEXT_HINT,
                              fontFamily: 'Poppins',
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              formattedValue,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 26,
                                fontWeight: FontWeight.w500,
                                color: AppColor.TEXT_DEFAULT,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}