import 'package:flutter/material.dart';
import 'package:pems/constants.dart';

// A widget to display a single alert with acknowledgement and dismiss actions.
class AlertWidget extends StatelessWidget {
  final String alertMessage;
  final String alertDate;
  final String alertType;
  final String branchName;
  final bool isAcknowledged;
  final bool isAcknowledging;
  final int olderAlertsCount;
  final VoidCallback? onAcknowledge;
  final VoidCallback? onAnalyze;
  final List<String>? actionTaken;
  final String? acknowledgedBy;

  const AlertWidget({
    Key? key,
    required this.alertMessage,
    required this.alertDate,
    required this.branchName,
    required this.isAcknowledged,
    this.alertType = 'unknown',
    this.onAcknowledge,
    this.onAnalyze,
    this.isAcknowledging = false,
    this.olderAlertsCount = 0,
    this.actionTaken,
    this.acknowledgedBy,
  }) : super(key: key);

  // Helper to get icon based on type.
  IconData _getIconForType(String type) {
    switch (type.toLowerCase()) {
      case 'temperature':
        return Icons.thermostat;
      case 'ammonia':
        return Icons.coronavirus_rounded;
      case 'both':
        return Icons.warning_amber_rounded;
      default:
        return Icons.info_outline;
    }
  }

  // Helper to get icon color based on type.
  Color _getIconColor(String type) {
    switch (type.toLowerCase()) {
      case 'temperature':
        return Colors.redAccent;
      case 'ammonia':
        return Colors.lightGreenAccent;
      case 'both':
        return Colors.orangeAccent;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isSuperseded = isAcknowledged && actionTaken != null && actionTaken!.contains('No actions taken');
    
    // Define styles based on isAcknowledged and superseded status.
    final containerColor = isAcknowledged ? const Color(0xFF004418) : AppColor.PRIMARY_ALERTS;
    final borderColor = isAcknowledged ? const Color(0xFF00290C) : AppColor.PRIMARY;
    final messageFontWeight = isAcknowledged ? FontWeight.normal : FontWeight.w600;

    return GestureDetector(
      onTap: onAnalyze,
      child: Opacity(
        opacity: isAcknowledged ? (isSuperseded ? 0.5 : 0.7) : 1.0,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: containerColor,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: borderColor, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.only(left: 15, right: 8, top: 12, bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(_getIconForType(alertType), color: _getIconColor(alertType), size: 35),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Branch: $branchName',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      alertMessage,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: messageFontWeight,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Text(
                          alertDate,
                          style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 12),
                        ),
                        if (olderAlertsCount > 0 && !isAcknowledged)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.layers, color: Colors.orangeAccent, size: 12),
                                const SizedBox(width: 4),
                                Text(
                                  '+$olderAlertsCount Similar',
                                  style: const TextStyle(color: Colors.orangeAccent, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    if (isAcknowledged && acknowledgedBy != null && acknowledgedBy!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              isSuperseded ? Icons.person_outline : Icons.person, 
                              color: Colors.white.withOpacity(0.8), 
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                acknowledgedBy!,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.9),
                                  fontSize: 12,
                                  fontStyle: isSuperseded ? FontStyle.italic : FontStyle.normal,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (isAcknowledged && actionTaken != null && actionTaken!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              isSuperseded ? Icons.remove_circle_outline : Icons.build_circle_outlined,
                              color: Colors.white.withOpacity(0.8),
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: RichText(
                                text: TextSpan(
                                  style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 12),
                                  children: <TextSpan>[
                                    TextSpan(
                                      text: actionTaken!.join(', '),
                                      style: TextStyle(fontStyle: isSuperseded ? FontStyle.italic : FontStyle.normal),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Action Button Area
              SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: isAcknowledging
                      ? const CircularProgressIndicator(
                          strokeWidth: 3.0,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        )
                      : !isAcknowledged
                          ? Tooltip(
                              message: 'Acknowledge Alert',
                              child: InkWell(
                                onTap: onAcknowledge,
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.white.withOpacity(0.7), width: 2),
                                  ),
                                  child: Icon(
                                    Icons.check,
                                    color: Colors.white.withOpacity(0.25),
                                    size: 24,
                                  ),
                                ),
                              ),
                            )
                          : Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: isSuperseded ? Colors.orangeAccent : Colors.greenAccent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                isSuperseded ? Icons.remove : Icons.check,
                                color: const Color(0xFF004418),
                                size: 24,
                              ),
                            ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}