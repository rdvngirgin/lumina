import 'package:flutter/material.dart';

/// [MapScreen] gibi rotalar, üzerine başka sayfa (ör. [GameScreen]) açılıp
/// kapanınca `RouteAware.didPopNext` ile kaydırma konumunu güncelleyebilir.
final RouteObserver<PageRoute<dynamic>> appRouteObserver =
    RouteObserver<PageRoute<dynamic>>();
