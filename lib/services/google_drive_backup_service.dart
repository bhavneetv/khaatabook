import 'dart:convert';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/customer.dart';
import '../models/transaction.dart';
import 'auth_service.dart';
import 'connectivity_service.dart';
import 'customer_service.dart';
import 'transaction_service.dart';

class DriveBackupStatus {
  final bool isSignedIn;
  final String? accountEmail;
  final String? linkedAppUserId;
  final int scheduleDays;
  final DateTime? lastBackupAt;
  final int? storageUsedBytes;
  final int? storageLimitBytes;

  const DriveBackupStatus({
    required this.isSignedIn,
    required this.scheduleDays,
    this.accountEmail,
    this.linkedAppUserId,
    this.lastBackupAt,
    this.storageUsedBytes,
    this.storageLimitBytes,
  });

  double? get storageUsedPercent {
    final used = storageUsedBytes;
    final limit = storageLimitBytes;
    if (used == null || limit == null || limit <= 0) return null;
    return (used / limit) * 100;
  }
}

class DriveBackupResult {
  final String accountEmail;
  final String dateFolderName;
  final int customerCount;
  final int transactionCount;
  final int uploadedInvoiceCount;

  const DriveBackupResult({
    required this.accountEmail,
    required this.dateFolderName,
    required this.customerCount,
    required this.transactionCount,
    required this.uploadedInvoiceCount,
  });
}

class GoogleDriveBackupService {
  static final GoogleDriveBackupService _instance =
      GoogleDriveBackupService._internal();

  factory GoogleDriveBackupService() => _instance;

  GoogleDriveBackupService._internal()
      : _googleSignIn = GoogleSignIn(
          scopes: _driveScopes,
          clientId: _envOrNull('GOOGLE_DRIVE_CLIENT_ID'),
          serverClientId: _envOrNull('GOOGLE_DRIVE_SERVER_CLIENT_ID'),
        );

  static const String _rootFolderName = 'SmartKhaata';
  static const String _intervalDaysKey = 'drive.backup_interval_days';
  static const String _lastBackupAtKey = 'drive.last_backup_at';
  static const String _linkedAppUserIdKey = 'drive.linked_app_user_id';
  static const String _linkedGoogleEmailKey = 'drive.linked_google_email';

  static const int _defaultIntervalDays = 7;

  static const List<String> _driveScopes = [
    drive.DriveApi.driveScope,
    'email',
  ];

  final ConnectivityService _connectivity = ConnectivityService();
  final GoogleSignIn _googleSignIn;

  static String? _envOrNull(String key) {
    final value = dotenv.env[key]?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  Future<int> getBackupIntervalDays() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_intervalDaysKey) ?? _defaultIntervalDays;
  }

  Future<void> setBackupIntervalDays(int days) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_intervalDaysKey, days);
  }

  Future<void> runScheduledBackupIfDue() async {
    if (!_connectivity.isOnline) return;
    if (AuthService.userId == null) return;

    final status = await getStatus();
    if (!status.isSignedIn) return;

    final last = status.lastBackupAt;
    final due =
        last == null || DateTime.now().difference(last) >= Duration(days: status.scheduleDays);

    if (!due) return;

    try {
      await backupNow(interactive: false);
    } catch (_) {}
  }

  Future<bool> connectDriveAccount() async {
    final account = await _googleSignIn.signIn();
    if (account == null) return false;

    await _rememberLink(account.email);
    return true;
  }

  Future<void> disconnectDriveAccount() async {
    await _googleSignIn.signOut();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_linkedGoogleEmailKey);
  }

  Future<DriveBackupStatus> getStatus() async {
    final scheduleDays = await getBackupIntervalDays();
    final prefs = await SharedPreferences.getInstance();

    final lastBackupRaw = prefs.getInt(_lastBackupAtKey);
    final lastBackupAt = lastBackupRaw == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(lastBackupRaw);

    final linkedAppUserId = prefs.getString(_linkedAppUserIdKey);

    final account = _googleSignIn.currentUser ?? await _googleSignIn.signInSilently();

    if (account == null) {
      return DriveBackupStatus(
        isSignedIn: false,
        scheduleDays: scheduleDays,
        linkedAppUserId: linkedAppUserId,
        lastBackupAt: lastBackupAt,
      );
    }

    final session = await _openDriveSession(interactive: false);
    if (session == null) {
      return DriveBackupStatus(
        isSignedIn: true,
        accountEmail: account.email,
        scheduleDays: scheduleDays,
        linkedAppUserId: linkedAppUserId,
        lastBackupAt: lastBackupAt,
      );
    }

    try {
      final about = await session.api.about.get($fields: 'storageQuota,user');
      final quota = about.storageQuota;

      final used = int.tryParse(quota?.usage ?? '');
      final limit = int.tryParse(quota?.limit ?? '');

      return DriveBackupStatus(
        isSignedIn: true,
        accountEmail: account.email,
        scheduleDays: scheduleDays,
        linkedAppUserId: linkedAppUserId,
        lastBackupAt: lastBackupAt,
        storageUsedBytes: used,
        storageLimitBytes: limit,
      );
    } finally {
      session.client.close();
    }
  }

  Future<DriveBackupResult> backupNow({bool interactive = true}) async {
    if (!_connectivity.isOnline) {
      throw Exception('Internet connection is required for Drive backup.');
    }

    final session = await _openDriveSession(interactive: interactive);
    if (session == null) {
      throw Exception('Google Drive sign-in required.');
    }

    try {
      await _rememberLink(session.account.email);

      final customers = await CustomerService.getCustomers();
      final transactions = await TransactionService.getTransactions();

      final rootFolderId = await _ensureFolder(session.api, _rootFolderName);
      final dateFolderName = DateFormat('dd-MM-yy').format(DateTime.now());
      final dateFolderId =
          await _ensureFolder(session.api, dateFolderName, parentId: rootFolderId);
      final invoicesFolderId =
          await _ensureFolder(session.api, 'invoices', parentId: dateFolderId);
      final csvFolderId = await _ensureFolder(session.api, 'csv', parentId: dateFolderId);

      final backupPayload = {
        'backup_at': DateTime.now().toIso8601String(),
        'app_user_id': AuthService.userId,
        'google_account': session.account.email,
        'customers': customers.map((c) => c.toJson()).toList(),
        'transactions': transactions.map((t) => t.toJson()).toList(),
      };

      await _uploadText(
        api: session.api,
        parentId: dateFolderId,
        fileName: 'backup_${DateFormat('HHmmss').format(DateTime.now())}.json',
        content: const JsonEncoder.withIndent('  ').convert(backupPayload),
        mimeType: 'application/json',
      );

      await _uploadText(
        api: session.api,
        parentId: csvFolderId,
        fileName: 'customers.csv',
        content: _buildCustomersCsv(customers),
        mimeType: 'text/csv',
      );

      await _uploadText(
        api: session.api,
        parentId: csvFolderId,
        fileName: 'transactions.csv',
        content: _buildTransactionsCsv(transactions, customers),
        mimeType: 'text/csv',
      );

      int uploadedInvoiceCount = 0;
      for (final tx in transactions) {
        final url = tx.invoiceUrl;
        if (url == null || url.trim().isEmpty) continue;

        final bytes = await _downloadBytes(url);
        if (bytes == null || bytes.isEmpty) continue;

        final ext = _fileExtensionFromUrl(url);
        await _uploadBytes(
          api: session.api,
          parentId: invoicesFolderId,
          fileName: '${tx.id}.$ext',
          bytes: bytes,
          mimeType: _mimeFromExt(ext),
        );
        uploadedInvoiceCount++;
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_lastBackupAtKey, DateTime.now().millisecondsSinceEpoch);

      return DriveBackupResult(
        accountEmail: session.account.email,
        dateFolderName: dateFolderName,
        customerCount: customers.length,
        transactionCount: transactions.length,
        uploadedInvoiceCount: uploadedInvoiceCount,
      );
    } finally {
      session.client.close();
    }
  }

  Future<_DriveSession?> _openDriveSession({required bool interactive}) async {
    final account = _googleSignIn.currentUser ??
        (interactive ? await _googleSignIn.signIn() : await _googleSignIn.signInSilently());

    if (account == null) return null;

    final client = await _googleSignIn.authenticatedClient();
    if (client == null) return null;

    return _DriveSession(
      account: account,
      client: client,
      api: drive.DriveApi(client),
    );
  }

  Future<void> _rememberLink(String googleEmail) async {
    final prefs = await SharedPreferences.getInstance();
    final appUserId = AuthService.userId;

    if (appUserId != null) {
      await prefs.setString(_linkedAppUserIdKey, appUserId);
    }
    await prefs.setString(_linkedGoogleEmailKey, googleEmail);
  }

  Future<String> _ensureFolder(
    drive.DriveApi api,
    String name, {
    String? parentId,
  }) async {
    final safeName = name.replaceAll("'", "\\'");
    final query = parentId == null
        ? "mimeType = 'application/vnd.google-apps.folder' and name = '$safeName' and 'root' in parents and trashed = false"
        : "mimeType = 'application/vnd.google-apps.folder' and name = '$safeName' and '$parentId' in parents and trashed = false";

    final existing = await api.files.list(
      q: query,
      spaces: 'drive',
      $fields: 'files(id,name)',
      pageSize: 1,
    );

    final existingId = existing.files?.firstOrNull?.id;
    if (existingId != null) return existingId;

    final folder = drive.File()
      ..name = name
      ..mimeType = 'application/vnd.google-apps.folder';

    if (parentId != null) {
      folder.parents = [parentId];
    }

    final created = await api.files.create(folder);
    final id = created.id;
    if (id == null) throw Exception('Failed to create Drive folder: $name');
    return id;
  }

  Future<void> _uploadText({
    required drive.DriveApi api,
    required String parentId,
    required String fileName,
    required String content,
    required String mimeType,
  }) async {
    final bytes = utf8.encode(content);
    await _uploadBytes(
      api: api,
      parentId: parentId,
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
    );
  }

  Future<void> _uploadBytes({
    required drive.DriveApi api,
    required String parentId,
    required String fileName,
    required List<int> bytes,
    required String mimeType,
  }) async {
    final file = drive.File()
      ..name = fileName
      ..parents = [parentId];

    final media = drive.Media(
      Stream<List<int>>.value(bytes),
      bytes.length,
      contentType: mimeType,
    );

    await api.files.create(file, uploadMedia: media);
  }

  Future<List<int>?> _downloadBytes(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;

    try {
      final response = await http.get(uri);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      return response.bodyBytes;
    } catch (_) {
      return null;
    }
  }

  String _buildCustomersCsv(List<Customer> customers) {
    final rows = <String>[
      'id,user_id,name,phone,address,city,created_at,updated_at,is_synced',
      ...customers.map(
        (c) => [
          c.id,
          c.userId,
          c.name,
          c.phone ?? '',
          c.address ?? '',
          c.city ?? '',
          c.createdAt.toIso8601String(),
          c.updatedAt.toIso8601String(),
          c.isSynced ? '1' : '0',
        ].map(_csvEscape).join(','),
      ),
    ];
    return rows.join('\n');
  }

  String _buildTransactionsCsv(List<Transaction> transactions, List<Customer> customers) {
    final customerNameById = {
      for (final c in customers) c.id: c.name,
    };

    final rows = <String>[
      'id,user_id,customer_id,customer_name,amount,type,note,invoice_url,date,created_at,is_synced',
      ...transactions.map(
        (t) => [
          t.id,
          t.userId,
          t.customerId,
          t.customerName ?? customerNameById[t.customerId] ?? '',
          t.amount.toStringAsFixed(2),
          t.type,
          t.note ?? '',
          t.invoiceUrl ?? '',
          t.date.toIso8601String(),
          t.createdAt.toIso8601String(),
          t.isSynced ? '1' : '0',
        ].map(_csvEscape).join(','),
      ),
    ];
    return rows.join('\n');
  }

  String _csvEscape(String value) {
    final needsQuotes =
        value.contains(',') || value.contains('"') || value.contains('\n');
    if (!needsQuotes) return value;
    return '"${value.replaceAll('"', '""')}"';
  }

  String _fileExtensionFromUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return 'jpg';
    final path = uri.path;
    final dot = path.lastIndexOf('.');
    if (dot == -1 || dot == path.length - 1) return 'jpg';
    final ext = path.substring(dot + 1).toLowerCase();
    if (ext.length > 8) return 'jpg';
    return ext;
  }

  String _mimeFromExt(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      case 'heic':
        return 'image/heic';
      case 'pdf':
        return 'application/pdf';
      default:
        return 'image/jpeg';
    }
  }
}

class _DriveSession {
  final GoogleSignInAccount account;
  final http.Client client;
  final drive.DriveApi api;

  _DriveSession({
    required this.account,
    required this.client,
    required this.api,
  });
}
