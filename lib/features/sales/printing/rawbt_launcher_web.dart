import 'dart:convert';

import 'package:web/web.dart' as web;

bool get supported => true;

String base64Of(List<int> bytes) => base64Encode(bytes);

void open(String url) => web.window.location.href = url;
