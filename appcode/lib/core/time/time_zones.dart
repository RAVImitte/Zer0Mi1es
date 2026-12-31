import 'package:timezone/data/latest_all.dart' as data;

/// Every zone, older names included. Phones still report some of those, such as
/// Asia/Calcutta, and the shorter list does not know them.
void loadTimeZones() => data.initializeTimeZones();
