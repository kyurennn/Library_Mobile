import 'package:flutter/widgets.dart';

// Pembesaran teks dari pengaturan HP: 1.0 normal, 2.0 dua kali lebih besar
double textScaleOf(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(12) / 12;
