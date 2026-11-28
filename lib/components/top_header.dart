import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

class TopHeader extends StatelessWidget {
  const TopHeader({
    super.key,
    required this.greeting,
    required this.onNotificationsTap,
  });

  final String greeting;
  final VoidCallback onNotificationsTap;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final weekday = _weekdays[now.weekday - 1];
    final month = _months[now.month - 1];

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: const TextStyle(
                  color: AppTheme.ink,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$weekday, $month ${now.day}',
                style: const TextStyle(color: AppTheme.muted, fontSize: 14),
              ),
            ],
          ),
        ),
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE7EEEA)),
          ),
          child: IconButton(
            tooltip: 'Choose notification sound',
            onPressed: onNotificationsTap,
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: AppTheme.ink,
            ),
          ),
        ),
      ],
    );
  }

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
}
