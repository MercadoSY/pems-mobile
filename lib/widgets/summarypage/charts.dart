// ignore_for_file: unnecessary_cast
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:pems/constants.dart';
import 'package:pems/providers/settings_provider.dart';
import 'package:provider/provider.dart'; // Ensure AppColor is defined here

class ChartWidget extends StatelessWidget {
  final List<FlSpot> dataPoints;
  final List<String> tooltipTimestamps;
  final bool isAmmonia;
  final String selectedIndex; // Not directly used by new label logic, but kept for context
  final DateTime? minTimestamp;
  final DateTime? maxTimestamp;
  final String xAxisLabelType;

  const ChartWidget({
    Key? key,
    required this.dataPoints,
    required this.tooltipTimestamps,
    required this.isAmmonia,
    required this.selectedIndex,
    required this.minTimestamp,
    required this.maxTimestamp,
    required this.xAxisLabelType,
  }) : super(key: key);

  List<String> getDynamicExternalXAxisLabels() {
    final int numLabels = 7; // Fixed to 7 labels

    if (minTimestamp == null || maxTimestamp == null || dataPoints.isEmpty) {
      return List.filled(numLabels, "-");
    }

    Duration totalActualDuration = maxTimestamp!.difference(minTimestamp!);
    if (totalActualDuration.isNegative) totalActualDuration = Duration.zero;

    // --- Helper for formatting display values ---
    String formatDisplayValue(double value, String unitChar, String type, double totalDurationInUnits) {
      if (value < 0.001 && value > -0.001 && value != 0) value = 0;

      if (type == 'hourly') {
        // For hourly: use decimal if total duration is < 1 hour,
        // or if total duration is < numLabels (e.g. 7) hours and the value itself is fractional and small.
        bool useDecimal = totalDurationInUnits < 1.0 ||
                          (totalDurationInUnits < numLabels && value != value.round() && value.abs() < 10.0);
        return "${useDecimal ? value.toStringAsFixed(1) : value.round()}$unitChar";
      } else { // 'daily' (value is 0-indexed days elapsed)
        return "$unitChar${(value + 1).round()}"; // "D1", "D2", etc.
      }
    }
    // --- End Helper ---

    double totalUnits; // Total hours or total 0-indexed days
    String unitChar;
    String type = xAxisLabelType;

    if (type == 'hourly') {
      totalUnits = totalActualDuration.inMilliseconds / (1000.0 * 60.0 * 60.0);
      unitChar = "H";
    } else { // 'daily'
      totalUnits = totalActualDuration.inMilliseconds / (1000.0 * 60.0 * 60.0 * 24.0);
      unitChar = "D";
    }
    
    // Threshold for considering duration effectively zero
    double zeroDurationThreshold = (type == 'hourly' ? (1.0 / (60.0 * numLabels)) : (1.0 / (2.0 * numLabels))); 
    // e.g., for hourly & 7 labels: ~1/7th of a minute. For daily & 7 labels: ~1/14th of a day

    if (dataPoints.length <= 1 || totalUnits < zeroDurationThreshold) {
      String firstLabel = formatDisplayValue(0, unitChar, type, totalUnits);
      List<String> labels = List.filled(numLabels, "-");
      labels[0] = firstLabel;
      return labels;
    }

    List<String> labels = List.filled(numLabels, "-");
    String previousLabel = ""; // To avoid placing identical consecutive labels

    for (int i = 0; i < numLabels; i++) {
      double fraction = (numLabels <= 1) ? 0 : i / (numLabels - 1.0);
      double currentValue = totalUnits * fraction;
      String currentFormattedLabel = formatDisplayValue(currentValue, unitChar, type, totalUnits);

      // First label always gets placed
      if (i == 0) {
        labels[i] = currentFormattedLabel;
        previousLabel = currentFormattedLabel;
      } 
      // Last label always gets placed if different from previous, or if it's the only other distinct label possible
      else if (i == numLabels - 1) {
          if (currentFormattedLabel != previousLabel) {
              labels[i] = currentFormattedLabel;
          } else {
              // If last label is same as previous, check if any intermediate slots are still '-'
              // If so, we might still want to show the end label if it represents the true end,
              // even if identical to a previous one due to rounding.
              // However, the primary goal is to show distinct points.
              // If all previous labels were the same as the start, and this one is also the same,
              // it implies very short duration.
              // For now, if it's same as previous, let it be '-', unless previous was also the start.
              bool allIntermediatesArePlaceholders = true;
              for(int k=1; k < numLabels -1; k++) {
                  if(labels[k] != "-") {
                      allIntermediatesArePlaceholders = false;
                      break;
                  }
              }
              if (allIntermediatesArePlaceholders && currentFormattedLabel != labels[0]) {
                  labels[i] = currentFormattedLabel; // Place it if distinct from start & intermediates empty
              }
          }
      }
      // Intermediate labels: place if different from the previous one
      else {
        if (currentFormattedLabel != previousLabel) {
          labels[i] = currentFormattedLabel;
          previousLabel = currentFormattedLabel;
        }
      }
    }
    
    // Final check: if the last label is still "-", but it's genuinely different from the one before it (labels[numLabels-2]),
    // set it. This can happen if numLabels-1 and numLabels-2 formatted to the same intermediate string.
    if (labels[numLabels-1] == "-") {
        String actualEndLabel = formatDisplayValue(totalUnits, unitChar, type, totalUnits);
        String penultimatePlacedLabel = "";
        for (int k = numLabels - 2; k >=0; k--) {
            if (labels[k] != "-") {
                penultimatePlacedLabel = labels[k];
                break;
            }
        }
        if (actualEndLabel != penultimatePlacedLabel) {
            labels[numLabels-1] = actualEndLabel;
        } else if (penultimatePlacedLabel == "" && actualEndLabel != labels[0]) { 
            // This means only labels[0] was set.
            labels[numLabels-1] = actualEndLabel;
        }
    }


    // If very few distinct labels were generated (e.g., for very short durations),
    // try to fill at least start and end if possible.
    if (labels[0] != "-" && labels[numLabels-1] == "-") {
        String endFormatted = formatDisplayValue(totalUnits, unitChar, type, totalUnits);
        if (endFormatted != labels[0]) {
            labels[numLabels-1] = endFormatted;
        }
    }
    
    // If only start label is set, and end is different, set end.
    bool onlyStartSet = true;
    for(int i=1; i<numLabels; ++i) if(labels[i]!="-") onlyStartSet = false;

    if(onlyStartSet && labels[0]!="-") {
        String endFormatted = formatDisplayValue(totalUnits, unitChar, type, totalUnits);
        if(endFormatted != labels[0]) labels[numLabels-1] = endFormatted;
    }


    return labels;
  }

  // Helper for dynamic bottom titles on the chart itself
  Widget _bottomTitleWidgets(double value, TitleMeta meta) {
    return SideTitleWidget(
      space: 1.0, // Adjust space as needed
      meta: meta,
      child: const Text(
        "", // No text for bottom titles directly on the chart
        style: TextStyle(
          fontSize: 10,
          color: AppColor.TEXT_HINT,
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final double leftTitleSize = screenWidth * 0.12;
    final settings = context.watch<SettingsProvider>();

    double actualMinY;
    double actualMaxY;
    double yAxisInterval;
    String unitLabel = "";

    if (isAmmonia) {
      actualMinY = 0.0;
      actualMaxY = 35;
      yAxisInterval = 5;
    } else {
    if (settings.isCelsius) {
      actualMinY = 10;
      actualMaxY = 45;
      yAxisInterval = 5;
      unitLabel = "°C";
    } else {
      // Convert min/max from Celsius → Fahrenheit
      actualMinY = (10 * 9 / 5) + 32; // 50 °F
      actualMaxY = 100;
      yAxisInterval = 10; // cleaner intervFals in °F
      unitLabel = "°F";
    }
    }

    final Color tooltipColor =
        (isAmmonia ? AppColor.PRIMARY : AppColor.SECONDARY).withOpacity(0.9);

    List<FlSpot> spotsForChart;
    if (dataPoints.isEmpty) {
      spotsForChart = [FlSpot(0, actualMinY)];
    } else {
      spotsForChart = dataPoints.map((spot) {
        double clampedY = spot.y.clamp(actualMinY, actualMaxY);
        return FlSpot(spot.x, clampedY);
      }).toList();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8.0, 0.0, 8.0, 0.0),
      child: Column(
        children: [
          SizedBox(
            height: 300,
            child: LineChart(
              LineChartData(
                minY: actualMinY, 
                maxY: actualMaxY, 
                lineBarsData: [
                  LineChartBarData(
                    show: true,
                    spots: spotsForChart, 
                    color: isAmmonia ? AppColor.PRIMARY : AppColor.SECONDARY,
                    barWidth: 1.5,
                    isCurved: true,
                    curveSmoothness: 0.35,
                    preventCurveOverShooting: true,
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          (isAmmonia ? AppColor.PRIMARY : AppColor.SECONDARY)
                              .withAlpha(100),
                          Colors.white.withAlpha(50),
                        ],
                      ),
                    ),
                    dotData: const FlDotData(show: false),
                  ),
                ],
                lineTouchData: LineTouchData(
                  enabled: true,
                  handleBuiltInTouches: true,
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (LineBarSpot touchedSpot) {
                      return tooltipColor;
                    },
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    tooltipRoundedRadius: 8,
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        final index = spot.spotIndex;
                        final time = (index >= 0 && index < tooltipTimestamps.length)
                            ? tooltipTimestamps[index]
                            : "...";
                        
                        final String value;
                        if (isAmmonia) {
                          value = spot.y.toStringAsFixed(2);
                        } else {
                          value = spot.y.toStringAsFixed(1);
                        }
                        
                        return LineTooltipItem(
                          isAmmonia ? '$time\n$value ppm' : '$time\n$value $unitLabel',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            fontFamily: 'Poppins',
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                        reservedSize: leftTitleSize,
                        showTitles: true,
                        interval: yAxisInterval,
                        getTitlesWidget: (value, meta) {
                          if (value == meta.max) return const SizedBox.shrink(); 
                          return Padding(
                            padding: const EdgeInsets.only(left: 4.0),
                            child: Text(
                              value.toInt().toString(),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColor.TEXT_HINT,
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w500,
                              ),
                              textAlign: TextAlign.left,
                            ),
                          );
                        }),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 10, 
                      getTitlesWidget: _bottomTitleWidgets,
                    ),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: yAxisInterval,
                  getDrawingHorizontalLine: (value) {
                    return FlLine(
                      color: Colors.grey.withOpacity(0.25),
                      strokeWidth: 0.8,
                    );
                  },
                ),
              ),
              duration: const Duration(milliseconds: 250),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: EdgeInsets.only(
                left: leftTitleSize + 5, right: screenWidth * 0.04), 
            child: SizedBox(
              width: double.infinity,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: getDynamicExternalXAxisLabels()
                    .map((label) => Text(
                          label,
                          style: const TextStyle(
                              fontSize: 11,
                              color: AppColor.TEXT_HINT,
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w500),
                        ))
                    .toList(),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}