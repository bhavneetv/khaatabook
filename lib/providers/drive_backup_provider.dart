import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/google_drive_backup_service.dart';

final driveBackupStatusProvider = FutureProvider<DriveBackupStatus>((ref) async {
  return GoogleDriveBackupService().getStatus();
});
