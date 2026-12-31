import 'package:supabase_flutter/supabase_flutter.dart';

/// Whether a request failed because this database has not been given the table,
/// column or function yet. The feature then stays out of sight.
bool isMissing(PostgrestException e) => const {
  '42703', // column
  '42P01', // table
  '42883', // function
  'PGRST202', // function, as the API says it
  'PGRST204', // column, as the API says it
  'PGRST205', // table, as the API says it
}.contains(e.code);
