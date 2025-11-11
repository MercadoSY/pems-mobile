import 'package:flutter/material.dart';
import 'package:pems/constants.dart';

// A widget to display annual summary data in a DataTable format.
class AnnualDataWidget extends StatelessWidget {
  final String dataType;
  final List<Map<String, dynamic>> monthlyData;
  final Color headerRowColor;
  final String currentMonth;
  final bool isAmmonia;
  final bool isCelsius;   

  const AnnualDataWidget({
    Key? key,
    required this.dataType,
    required this.monthlyData,
    this.headerRowColor = Colors.grey,
    required this.currentMonth,
    required this.isAmmonia,
    required this.isCelsius,
  }) : super(key: key);

  double _convertTemperature(double value) {
    return isCelsius ? value : (value * 9 / 5) + 32;
  }

  // Formats numeric values for display, handling nulls and applying correct decimal places.
  String _formatDisplayPart(dynamic val, bool isAmmoniaValue) {
    if (val == null || val.toString().isEmpty) return "-";
    if (val is num) {
      final double finalVal = isAmmonia ? val.toDouble() : _convertTemperature(val.toDouble());
      return isAmmonia ? finalVal.toStringAsFixed(2) : finalVal.toStringAsFixed(1);
    }
    return val.toString();
  }

  @override
  Widget build(BuildContext context) {
    const noDataStyle = TextStyle(color: Colors.grey, fontStyle: FontStyle.italic, fontSize: 13);
    const dataStyle = TextStyle(color: AppColor.TEXT_DEFAULT, fontWeight: FontWeight.w500, fontSize: 13.5);
    const headerTextStyle = TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Text(
          'Annual Data',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColor.TEXT_DEFAULT),
        ),
        const SizedBox(height: 15),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0),
          child: Card(
            clipBehavior: Clip.antiAlias,
            elevation: 2,
            shadowColor: Colors.black.withOpacity(0.1),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final tableWidth = constraints.maxWidth;
                final double monthColWidth = tableWidth * 0.25;
                final double dataColWidth = tableWidth * 0.41;
                final double avgColWidth = tableWidth * 0.34;

                return DataTable(
                  headingRowHeight: 44,
                  dataRowMinHeight: 40,
                  dataRowMaxHeight: 42,
                  columnSpacing: 0,
                  horizontalMargin: 0,
                  headingRowColor: MaterialStateProperty.all(headerRowColor),
                  columns: [
                    DataColumn(label: Container(width: monthColWidth, alignment: Alignment.center, padding: const EdgeInsets.symmetric(horizontal: 4), child: Text('MONTH', style: headerTextStyle, textAlign: TextAlign.center))),
                    DataColumn(label: Container(width: dataColWidth, alignment: Alignment.center, padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(dataType, textAlign: TextAlign.center, style: headerTextStyle))),
                    DataColumn(label: Container(width: avgColWidth, alignment: Alignment.center, padding: const EdgeInsets.symmetric(horizontal: 4), child: Text('AVERAGE', textAlign: TextAlign.center, style: headerTextStyle))),
                  ],
                  rows: List.generate(monthlyData.length, (index) {
                    final monthData = monthlyData[index];
                    final String monthAbbreviation = (monthData['month'] as String).substring(0, 3);
                    
                    String maxDisplay = _formatDisplayPart(monthData['max'], isAmmonia);
                    String minDisplay = _formatDisplayPart(monthData['min'], isAmmonia);
                    String avgDisplay = _formatDisplayPart(monthData['avg'], isAmmonia);

                    String peakLowCellText = (maxDisplay == "-" && minDisplay == "-") ? "No Data" : "$maxDisplay / $minDisplay";
                    String avgCellText = (avgDisplay == "-") ? "No Data" : avgDisplay;
                    
                    bool isCurrentMonthRow = monthAbbreviation == currentMonth;

                    return DataRow(
                      color: WidgetStateProperty.resolveWith<Color?>((states) {
                        if (isCurrentMonthRow) return headerRowColor.withOpacity(0.15);
                        return index.isEven ? Colors.white : Colors.grey.shade50;
                      }),
                      cells: [
                        DataCell(Container(
                          width: monthColWidth,
                          alignment: Alignment.center,
                          child: Text(
                            monthAbbreviation,
                            style: dataStyle.copyWith(fontWeight: isCurrentMonthRow ? FontWeight.bold : FontWeight.w500),
                            textAlign: TextAlign.center,
                          ),
                        )),
                        DataCell(Container(
                          width: dataColWidth,
                          alignment: Alignment.center,
                          child: Text(
                            peakLowCellText,
                            style: (peakLowCellText == "No Data" ? noDataStyle : dataStyle).copyWith(fontWeight: isCurrentMonthRow ? FontWeight.bold : null),
                            textAlign: TextAlign.center,
                          ),
                        )),
                        DataCell(Container(
                          width: avgColWidth,
                          alignment: Alignment.center,
                          child: Text(
                            avgCellText,
                            style: (avgCellText == "No Data" ? noDataStyle : dataStyle).copyWith(fontWeight: isCurrentMonthRow ? FontWeight.bold : null),
                            textAlign: TextAlign.center,
                          ),
                        )),
                      ],
                    );
                  }),
                );
              }
            ),
          ),
        ),
      ],
    );
  }
}