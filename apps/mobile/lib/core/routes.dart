import 'package:uuid/uuid.dart';

bool isValidEntityId(String? value) {
  return value != null && Uuid.isValidUUID(fromString: value);
}
