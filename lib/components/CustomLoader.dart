import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'Colors.dart';

class CustomLoader extends StatelessWidget {
  const CustomLoader({
    super.key,
    this.height = 24.0, // Default height
    this.width = 24.0, // Default width
  });

  final double height;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: width,
      child:  CircularProgressIndicator(
        color: Theme.of(context).brightness == Brightness.light
            ? AppColors.badgecolor
            : AppColors.green,
        backgroundColor: AppColors.white,
      ),
    );
  }
}