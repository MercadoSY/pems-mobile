import 'dart:developer';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pems/constants.dart';
import 'package:pems/models/channel_config.dart';
import 'package:pems/providers/channel_provider.dart';
import 'package:pems/providers/navigation_provider.dart';
import 'package:pems/providers/settings_provider.dart';
import 'package:pems/providers/summary_data_notifier.dart';
import 'package:pems/services/thinkspeakapi.dart';
import 'package:pems/widgets/loading_indicator.dart';
import 'package:pems/widgets/titlewithbutton.dart';
import 'package:pems/widgets/summarypage/annual_data.dart';
import 'package:pems/widgets/summarypage/timeframe.dart';
import 'package:pems/widgets/summarypage/charts.dart';
import 'package:pems/widgets/summarypage/peak_low.dart';
import 'package:pems/widgets/summarypage/navigator_button.dart';
import 'package:provider/provider.dart';

// Displays detailed summary data, charts, and annual reports.
class SummaryPage extends StatefulWidget {
  const SummaryPage({Key? key}) : super(key: key);

  @override
  State<SummaryPage> createState() => _SummaryPageState();
}

class _SummaryPageState extends State<SummaryPage> {
  int _selectedIndex = 0;
  String _chartDays = '1';

  final ScrollController _scrollController = ScrollController();
  ChannelProvider? _channelProviderInstance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _channelProviderInstance = Provider.of<ChannelProvider>(context, listen: false);
      _channelProviderInstance!.addListener(_handleChannelChange);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _channelProviderInstance?.removeListener(_handleChannelChange);
    super.dispose();
  }

  // Handles channel changes by reloading the summary data.
  void _handleChannelChange() {
    if (mounted) {
      log("SummaryPage: Detected channel change. Reloading summary data.");
      final summaryNotifier = Provider.of<SummaryDataNotifier>(context, listen: false);
      final channelProvider = Provider.of<ChannelProvider>(context, listen: false);
      final currentChannel = channelProvider.selectedChannel;
      if (currentChannel != null) {
        summaryNotifier.loadInitialSummaryData(channelConfig: currentChannel, forceApiRefresh: true);
      }
    }
  }

  // Gets the ThingSpeak field ID based on the selected tab (Ammonia/Temp).
  int _getCurrentFieldId(ChannelConfig channelConfig) {
    return (_selectedIndex == 0) ? channelConfig.ammoniaFieldIdNumeric : channelConfig.tempFieldIdNumeric;
  }

  // Retrieves the monthly data for the current tab from the provider.
  List<Map<String, dynamic>> _getCurrentMonthlyData(SummaryDataNotifier notifier, ChannelConfig channelConfig) {
    final fieldId = _getCurrentFieldId(channelConfig);
    return notifier.allMonthlyData[fieldId] ?? ThingSpeakService.generateEmptyMonthlyDataList();
  }

  // Handles tab changes for Ammonia/Temperature.
  void _onTabChanged(int index) {
    if (_selectedIndex != index) setState(() => _selectedIndex = index);
  }

  // Handles time frame selection changes for the chart.
  void _onChartTimeFrameSelected(String selectedValue) {
    if (_chartDays != selectedValue) setState(() => _chartDays = selectedValue);
  }

  // Programmatically scrolls the page up or down.
  void _scroll(bool up) {
    if (_scrollController.hasClients) {
      final double scrollAmount = 500.0;
      final newOffset = up ? _scrollController.offset - scrollAmount : _scrollController.offset + scrollAmount;
      _scrollController.animateTo(newOffset, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  // Generates a dynamic title for High/Low cards based on the selected time frame.
  String _getDynamicPeakLowTitle(String baseTitle, String chartDaysValue) {
    switch (chartDaysValue) {
      case '1':
        return "Today's $baseTitle";
      case '7':
        return "7 Days $baseTitle";
      case '30':
        return "30 Days $baseTitle";
      case '90':
        return "90 Days $baseTitle";
      default:
        return baseTitle;
    }
  }

  // Generates a standard empty result for chart data as a fallback.
  Map<String, dynamic> _emptyChartResult(String days) {
    return {
      'dataPoints': <FlSpot>[],
      'tooltipTimestamps': <String>[],
      'minDataTimestamp': null,
      'maxDataTimestamp': null,
      'xAxisLabelType': days == '1' ? 'hourly' : 'daily',
    };
  }

  @override
  Widget build(BuildContext context) {
    final channelProvider = Provider.of<ChannelProvider>(context);
    final ChannelConfig? currentChannel = channelProvider.selectedChannel;

    return Consumer2<SummaryDataNotifier, SettingsProvider>(
      builder: (context, notifier, settings, child) {
        // Loading State
        if (notifier.isLoading) {
          return LoadingIndicator(text: "Loading summary for\n${currentChannel?.name ?? '...'}");
        }

        // Error State
        if (notifier.hasError || currentChannel == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, color: Colors.red.shade300, size: 50),
                  const SizedBox(height: 16),
                  Text(
                    notifier.errorMessage.isNotEmpty ? notifier.errorMessage : "No poultry house selected.",
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16),
                  ),
                ],
              ),
            ),
          );
        }

        // Success State
        final bool isCurrentTabAmmonia = (_selectedIndex == 0);
        final currentFieldId = _getCurrentFieldId(currentChannel);
        final chartDataForCurrentView = notifier.allChartData[currentFieldId]?[_chartDays];

        if (chartDataForCurrentView == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && notifier.allChartData[currentFieldId]?[_chartDays] == null) {
              notifier.ensureChartDataIsLoaded(
                fieldId: currentFieldId,
                chartDays: _chartDays,
                channelConfig: currentChannel,
              );
            }
          });
        }

        final currentChartMap = chartDataForCurrentView ?? _emptyChartResult(_chartDays);
        List<FlSpot> dataPoints = currentChartMap['dataPoints'] as List<FlSpot>? ?? [];

        if (!isCurrentTabAmmonia && !settings.isCelsius) {
          dataPoints = dataPoints
              .map((spot) => FlSpot(spot.x, (spot.y * 9 / 5) + 32))
              .toList();
        }   

        final List<String> tooltipTimestamps = currentChartMap['tooltipTimestamps'] as List<String>? ?? [];
        final DateTime? minTimestamp = currentChartMap['minDataTimestamp'] as DateTime?;
        final String xAxisLabelType = currentChartMap['xAxisLabelType'] as String? ?? 'daily';
        final DateTime? maxTimestamp = currentChartMap['maxDataTimestamp'] as DateTime?;
        final List<Map<String, dynamic>> monthlyDataForDisplay = _getCurrentMonthlyData(notifier, currentChannel);

        double highestValue = dataPoints.isNotEmpty ? dataPoints.map((e) => e.y).reduce((max, e) => e > max ? e : max) : 0;
        double lowestValue = dataPoints.isNotEmpty ? dataPoints.map((e) => e.y).reduce((min, e) => e < min ? e : min) : 0;

        final String title = isCurrentTabAmmonia ? 'Ammonia' : 'Temperature';
        final String peakIconPath = isCurrentTabAmmonia ? 'assets/ammonia_icon_peak.png' : 'assets/temp_icon_peak.png';
        final String lowIconPath = isCurrentTabAmmonia ? 'assets/ammonia_icon_low.png' : 'assets/temp_icon_low.png';

        final String currentDataTypeLabel = isCurrentTabAmmonia ? "PPM" : settings.isCelsius ? "°C" : "°F";
        final Color themeColor = isCurrentTabAmmonia ? AppColor.PRIMARY : AppColor.SECONDARY;
        final Color scrollButtonColor = isCurrentTabAmmonia ? AppColor.PRIMARY_BUTTON_NAVIGATION : AppColor.SECONDARY_BUTTON_NAVIGATION;
        final String peakCardTitle = _getDynamicPeakLowTitle("High", _chartDays);
        final String lowCardTitle = _getDynamicPeakLowTitle("Low", _chartDays);
        final String currentMonthShortName = DateFormat.MMM().format(DateTime.now());

  

        return Scaffold(
          bottomNavigationBar: SummaryBottomNavigationBarWidget(selectedIndex: _selectedIndex, onTabChanged: _onTabChanged),
          body: Stack(
            children: [
              SingleChildScrollView(
                controller: _scrollController,
                child: Column(
                  children: <Widget>[
                    TitleWithBackButton(
                      title: title,
                      buttonColor: themeColor,
                      onPressed: () => Provider.of<NavigationProvider>(context, listen: false).setIndex(0),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                      child: Row(
                        children: [
                          Expanded(
                            child: PeakLowWidget(cardTitle: peakCardTitle, imagePath: peakIconPath, label: currentDataTypeLabel, value: highestValue),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: PeakLowWidget(cardTitle: lowCardTitle, imagePath: lowIconPath, label: currentDataTypeLabel, value: lowestValue),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 15),
                    TimeFrameWidget(title: 'Chart', onSelected: _onChartTimeFrameSelected, currentSelection: _chartDays),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: chartDataForCurrentView == null
                          ? SizedBox(
                              height: 370,
                              child: Center(child: CircularProgressIndicator(color: themeColor)),
                            )
                          :  dataPoints.isEmpty
                            ? SizedBox(
                                height: 370,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Image.asset(
                                      'assets/noData_Logo-2.png',
                                      height: 120,
                                      fit: BoxFit.contain,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      "No chart data available",
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: Colors.grey.shade600,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            :ChartWidget(
                              dataPoints: dataPoints,
                              tooltipTimestamps: tooltipTimestamps,
                              isAmmonia: isCurrentTabAmmonia,
                              selectedIndex: _chartDays,
                              minTimestamp: minTimestamp,
                              maxTimestamp: maxTimestamp,
                              xAxisLabelType: xAxisLabelType,
                            ),
                    ),
                    const Divider(color: Colors.grey, thickness: 1, indent: 16.0, endIndent: 16.0, height: 41),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
                      child: AnnualDataWidget(
                        dataType: "HIGH/LOW",
                        monthlyData: monthlyDataForDisplay,
                        headerRowColor: themeColor,
                        currentMonth: currentMonthShortName,
                        isAmmonia: isCurrentTabAmmonia,
                        isCelsius: settings.isCelsius,
                      ),
                    ),
                    const SizedBox(height: 80.0),
                  ],
                ),
              ),
              Positioned(
                bottom: 20,
                right: 20,
                child: Column(
                  children: [
                    FloatingActionButton(mini: true, backgroundColor: scrollButtonColor, foregroundColor: Colors.white, onPressed: () => _scroll(true), heroTag: 'summaryUp', child: const Icon(Icons.arrow_upward)),
                    const SizedBox(height: 5),
                    FloatingActionButton(mini: true, backgroundColor: scrollButtonColor, foregroundColor: Colors.white, onPressed: () => _scroll(false), heroTag: 'summaryDown', child: const Icon(Icons.arrow_downward)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}