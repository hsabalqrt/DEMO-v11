import 'package:flutter_riverpod/flutter_riverpod.dart';

enum HomeDesignType {
  classic, // White header
  wave, // Curved gradient header
  modern, // Compact blue header with toggle
}

final homeDesignProvider = NotifierProvider<HomeDesignNotifier, HomeDesignType>(
  () {
    return HomeDesignNotifier();
  },
);

class HomeDesignNotifier extends Notifier<HomeDesignType> {
  @override
  HomeDesignType build() {
    return HomeDesignType.wave;
  }

  void setDesign(HomeDesignType type) {
    state = type;
  }
}
