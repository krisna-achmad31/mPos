import 'dart:convert';

import '../../../core/error/app_exception.dart';

bool get supported => false;

String base64Of(List<int> bytes) => base64Encode(bytes);

void open(String url) => throw const AppException('RawBT hanya dipakai dari browser di HP Android.');
