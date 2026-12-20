/// Flight quality; auto follows the measurement
enum SquawkQuality { auto, high, low }

SquawkQuality? squawkQualityFrom(String saved) => SquawkQuality.values.asNameMap()[saved];

// Auto stays high until judged otherwise
bool squawkFlyLow(SquawkQuality choice, SquawkQuality? judged) =>
    (choice == SquawkQuality.auto ? judged : choice) == SquawkQuality.low;
