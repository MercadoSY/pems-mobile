import 'package:flutter/material.dart';
import 'package:pems/constants.dart'; // Ensure AppColor is defined here

class TimeFrameWidget extends StatefulWidget {
  final String title;
  final ValueChanged<String> onSelected;
  final String currentSelection;

  const TimeFrameWidget({
    Key? key,
    required this.title,
    required this.onSelected,
    required this.currentSelection,
  }) : super(key: key);

  @override
  State<TimeFrameWidget> createState() => _TimeFrameWidgetState();
}

class _TimeFrameWidgetState extends State<TimeFrameWidget> {
  String? _selectedTimeframeDisplayKey;

  final Map<String, String> _timeframes = {
    'Today': '1',
    '7 Days': '7',
    '30 Days': '30',
    '90 Days': '90',
  };

  @override
  void initState() {
    super.initState();
    _updateSelectedDisplayKeyFromValue(widget.currentSelection);

    if (_selectedTimeframeDisplayKey == null && _timeframes.isNotEmpty) {
      _selectedTimeframeDisplayKey = _timeframes.keys.first;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedTimeframeDisplayKey != null) {
          widget.onSelected(_timeframes[_selectedTimeframeDisplayKey!]!);
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant TimeFrameWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentSelection != oldWidget.currentSelection) {
      _updateSelectedDisplayKeyFromValue(widget.currentSelection);
    }
  }

  void _updateSelectedDisplayKeyFromValue(String value) {
    String? displayKey;
    _timeframes.forEach((key, val) {
      if (val == value) {
        displayKey = key;
      }
    });
    if (displayKey != null) {
      setState(() {
        _selectedTimeframeDisplayKey = displayKey;
      });
    } else if (_timeframes.isNotEmpty) {
      setState(() {
        _selectedTimeframeDisplayKey = _timeframes.keys.first;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final double buttonWidth = (screenWidth * 0.55).clamp(160.0, 220.0);

    const Color buttonBackgroundColor = Color.fromARGB(255, 250, 250, 250);
    const Color textColor = AppColor.TEXT_DEFAULT;
    const Color iconColor = AppColor.TEXT_HINT;
    const String fontFamily = "Poppins";

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 8),
        Material(
          elevation: 2,
          borderRadius: BorderRadius.circular(8),
          shadowColor: Colors.black.withAlpha(100),
          child: PopupMenuButton<String>(
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            offset: const Offset(0, 55),
            onSelected: (String selectedDisplayKey) {
              setState(() {
                _selectedTimeframeDisplayKey = selectedDisplayKey;
              });
              widget.onSelected(_timeframes[selectedDisplayKey]!);
            },
            itemBuilder: (BuildContext context) {
              return _timeframes.keys.map((displayKey) {
                return PopupMenuItem<String>(
                  value: displayKey,
                  child: SizedBox(
                    width: buttonWidth,
                    child: Text(
                      displayKey,
                      style: const TextStyle(
                        fontFamily: fontFamily,
                        color: textColor,
                        fontWeight: FontWeight.normal,
                        fontSize: 15,
                      ),
                    ),
                  ),
                );
              }).toList();
            },
            child: Container(
              width: buttonWidth,
              height: 55,
              decoration: BoxDecoration(
                color: buttonBackgroundColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        _selectedTimeframeDisplayKey ??
                            (_timeframes.isNotEmpty ? _timeframes.keys.first : 'Select...'),
                        style: const TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.normal,
                          fontSize: 16,
                          fontFamily: fontFamily,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down, color: iconColor, size: 35),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}