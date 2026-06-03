import 'package:flutter/material.dart';

MaterialPageRoute<T> namedRoute<T>(String name, WidgetBuilder builder,
    {Object? arguments}) {
  return MaterialPageRoute<T>(
    settings: RouteSettings(name: name, arguments: arguments),
    builder: builder,
  );
}
