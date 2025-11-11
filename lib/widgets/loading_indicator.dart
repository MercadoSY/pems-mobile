import 'package:flutter/material.dart';
import 'package:pems/constants.dart';

// A reusable, centered loading indicator with a customizable message.
class LoadingIndicator extends StatelessWidget {
  final String text;

  const LoadingIndicator({
    Key? key,
    required this.text,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 60,
            height: 60,
            child: CircularProgressIndicator(
              color: AppColor.PRIMARY,
              strokeWidth: 5,
              backgroundColor: AppColor.PRIMARY.withOpacity(0.2),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            text,
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}