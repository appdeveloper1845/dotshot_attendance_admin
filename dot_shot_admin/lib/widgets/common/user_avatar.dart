import 'package:flutter/material.dart';
import 'employee_avatar.dart';

class UserAvatar extends StatelessWidget {
  final String initials;
  final String? photoUrl;
  final double size;
  final bool isCircle;
  final Color? backgroundColor;
  final Color? textColor;

  const UserAvatar({
    super.key,
    required this.initials,
    this.photoUrl,
    this.size = 36,
    this.isCircle = false,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return EmployeeAvatar(
      initials: initials,
      photoUrl: photoUrl,
      size: size,
      isCircle: isCircle,
      backgroundColor: backgroundColor,
      textColor: textColor,
    );
  }
}
