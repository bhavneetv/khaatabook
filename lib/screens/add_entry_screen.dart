import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_theme.dart';
import '../models/customer.dart';
import '../models/transaction.dart';
import '../providers/customer_provider.dart';
import '../providers/transaction_provider.dart';
import '../services/connectivity_service.dart';
import '../services/customer_service.dart';
import '../services/haptic_service.dart';
import '../services/transaction_service.dart';

class AddEntryScreen extends ConsumerStatefulWidget {
  final String? customerId;
  final String? transactionId;

  const AddEntryScreen({
    super.key,
    this.customerId,
    this.transactionId,
  });

  @override
  ConsumerState<AddEntryScreen> createState() => _AddEntryScreenState();
}

class _AddEntryScreenState extends ConsumerState<AddEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  String _type = 'advance';
  DateTime _date = DateTime.now();
  bool _isLoading = false;
  bool _isEditing = false;
  Customer? _selectedCustomer;
  Transaction? _existingTransaction;
  List<Customer> _customers = [];
  List<Customer> _nameSuggestions = [];
  bool _isNewCustomer = true;

  // Invoice state
  File? _invoiceFile;
  String? _existingInvoiceUrl;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _syncSelectedCustomerWithList() {
    if (_selectedCustomer == null) return;

    final selectedId = _selectedCustomer!.id;
    final index = _customers.indexWhere((c) => c.id == selectedId);

    if (index >= 0) {
      _selectedCustomer = _customers[index];
      return;
    }

    // Keep dropdown value valid even if customer list is stale.
    _customers = [_selectedCustomer!, ..._customers];
  }

  void _fillCustomerFields(Customer customer, {bool markAsExisting = true}) {
    _selectedCustomer = customer;
    _nameController.text = customer.name;
    _phoneController.text = customer.phone ?? '';
    _addressController.text = customer.address ?? '';
    _cityController.text = customer.city ?? '';
    if (markAsExisting) {
      _isNewCustomer = false;
    }
  }

  void _updateNameSuggestions(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      _nameSuggestions = [];
      return;
    }

    final startsWith = _customers
        .where((c) => c.name.toLowerCase().startsWith(normalized))
        .toList();
    final contains = _customers
        .where((c) =>
            !c.name.toLowerCase().startsWith(normalized) &&
            c.name.toLowerCase().contains(normalized))
        .toList();

    _nameSuggestions = [...startsWith, ...contains].take(6).toList();
  }

  String _customerMeta(Customer customer) {
    final city = (customer.city ?? '').trim();
    final phone = (customer.phone ?? '').trim();
    if (city.isNotEmpty && phone.isNotEmpty) return '$city • $phone';
    if (city.isNotEmpty) return city;
    if (phone.isNotEmpty) return phone;
    return 'No phone/city';
  }

  Future<void> _loadData() async {
    _customers = await CustomerService.getCustomers();

    if (widget.transactionId != null) {
      final transactions = await TransactionService.getTransactions();
      _existingTransaction =
          transactions.where((t) => t.id == widget.transactionId).firstOrNull;

      if (_existingTransaction != null) {
        _isEditing = true;
        _amountController.text =
            _existingTransaction!.amount.toStringAsFixed(0);
        _noteController.text = _existingTransaction!.note ?? '';
        _type = _existingTransaction!.type;
        _date = _existingTransaction!.date;
        _existingInvoiceUrl = _existingTransaction!.invoiceUrl;

        final customer =
            await CustomerService.getCustomer(_existingTransaction!.customerId);
        if (customer != null) {
          _selectedCustomer = customer;
          _isNewCustomer = false;
          _nameController.text = customer.name;
          _phoneController.text = customer.phone ?? '';
          _addressController.text = customer.address ?? '';
          _cityController.text = customer.city ?? '';
        }
      }
    } else if (widget.customerId != null) {
      final customer = await CustomerService.getCustomer(widget.customerId!);
      if (customer != null) {
        _selectedCustomer = customer;
        _isNewCustomer = false;
        _nameController.text = customer.name;
        _phoneController.text = customer.phone ?? '';
        _addressController.text = customer.address ?? '';
        _cityController.text = customer.city ?? '';
      }
    }

    _syncSelectedCustomerWithList();

    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      if (!mounted) return;
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_date),
      );
      if (!mounted) return;
      setState(() {
        _date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          time?.hour ?? _date.hour,
          time?.minute ?? _date.minute,
        );
      });
    }
  }

  // ============ INVOICE METHODS ============

  Future<void> _pickInvoice(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 80,
      );
      if (picked != null) {
        setState(() {
          _invoiceFile = File(picked.path);
          _existingInvoiceUrl = null; // Replace existing
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick image: $e')),
        );
      }
    }
  }

  void _showInvoiceSourcePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Upload Invoice',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.camera_alt_rounded,
                      color: AppTheme.primary),
                ),
                title: const Text('Take Photo'),
                subtitle: const Text('Capture invoice with camera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickInvoice(ImageSource.camera);
                },
              ),
              ListTile(
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.advance.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.photo_library_rounded,
                      color: AppTheme.advance),
                ),
                title: const Text('Choose from Gallery'),
                subtitle: const Text('Select from your photos'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickInvoice(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Upload invoice file to Supabase Storage and return public URL
  Future<String?> _uploadInvoice(String transactionId) async {
    if (_invoiceFile == null) return _existingInvoiceUrl;

    try {
      final userId = Supabase.instance.client.auth.currentUser!.id;
      final ext = _invoiceFile!.path.split('.').last;
      final path = '$userId/$transactionId.$ext';

      await Supabase.instance.client.storage
          .from('invoices')
          .upload(path, _invoiceFile!, fileOptions: const FileOptions(upsert: true));

      final publicUrl = Supabase.instance.client.storage
          .from('invoices')
          .getPublicUrl(path);

      return publicUrl;
    } catch (e) {
      debugPrint('Invoice upload failed: $e');
      return null;
    }
  }

  void _viewInvoice(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
              child: Row(
                children: [
                  Text(
                    'Invoice',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            // Image
            ClipRRect(
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.6,
                ),
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return const SizedBox(
                      height: 200,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  },
                  errorBuilder: (_, __, ___) => const SizedBox(
                    height: 200,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.broken_image_rounded, size: 48),
                          SizedBox(height: 8),
                          Text('Could not load invoice'),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _removeInvoice() {
    setState(() {
      _invoiceFile = null;
      _existingInvoiceUrl = null;
    });
  }

  // ============ SAVE ============

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final isOnlineAtSave = ConnectivityService().isOnline;

    setState(() => _isLoading = true);

    try {
      String customerId;

      if (_isNewCustomer || _selectedCustomer == null) {
        final duplicate = await CustomerService.findDuplicateForNewEntry(
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim().isEmpty
              ? null
              : _phoneController.text.trim(),
          address: _addressController.text.trim().isEmpty
              ? null
              : _addressController.text.trim(),
        );

        if (duplicate != null) {
          if (mounted) {
            setState(() {
              _fillCustomerFields(duplicate);
              _nameSuggestions = [];
            });

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Customer already saved. Select existing (${_customerMeta(duplicate)}).',
                ),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }

        final customer = await ref
            .read(customerListProvider.notifier)
            .addCustomer(
              name: _nameController.text.trim(),
              phone: _phoneController.text.trim().isEmpty
                  ? null
                  : _phoneController.text.trim(),
              address: _addressController.text.trim().isEmpty
                  ? null
                  : _addressController.text.trim(),
              city: _cityController.text.trim().isEmpty
                  ? null
                  : _cityController.text.trim(),
            );
        customerId = customer.id;
      } else {
        customerId = _selectedCustomer!.id;
      }

      // Upload invoice if a file was selected
      final txId = _isEditing ? _existingTransaction!.id : customerId;
      String? invoiceUrl = _existingInvoiceUrl;
      if (_invoiceFile != null) {
        invoiceUrl = await _uploadInvoice(txId);
      }

      if (_isEditing && _existingTransaction != null) {
        await ref.read(transactionListProvider.notifier).updateTransaction(
              _existingTransaction!.copyWith(
                customerId: customerId,
                amount: double.parse(_amountController.text.trim()),
                type: _type,
                note: _noteController.text.trim().isEmpty
                    ? null
                    : _noteController.text.trim(),
                invoiceUrl: invoiceUrl,
                date: _date,
              ),
            );
      } else {
        await ref.read(transactionListProvider.notifier).addTransaction(
              customerId: customerId,
              amount: double.parse(_amountController.text.trim()),
              type: _type,
              note: _noteController.text.trim().isEmpty
                  ? null
                  : _noteController.text.trim(),
              invoiceUrl: invoiceUrl,
              date: _date,
            );
      }

      if (mounted) {
        if (isOnlineAtSave) {
          unawaited(HapticService.light());
        } else {
          unawaited(HapticService.offlineAlert());
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isOnlineAtSave
                ? (_isEditing ? 'Entry updated!' : 'Entry added!')
                : (_isEditing
                    ? 'Entry updated offline. Will sync when online.'
                    : 'Entry added offline. Will sync when online.')),
            backgroundColor:
                isOnlineAtSave ? AppTheme.advance : Colors.orange,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppTheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ============ BUILD ============

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Entry' : 'New Entry'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Transaction Type Toggle
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _TypeButton(
                      label: 'Advance',
                      icon: Icons.arrow_downward_rounded,
                      selected: _type == 'advance',
                      color: AppTheme.advance,
                      onTap: () => setState(() => _type = 'advance'),
                    ),
                  ),
                  Expanded(
                    child: _TypeButton(
                      label: 'Debt',
                      icon: Icons.arrow_upward_rounded,
                      selected: _type == 'debt',
                      color: AppTheme.debt,
                      onTap: () => setState(() => _type = 'debt'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Amount
            Text(
              'Amount',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: _type == 'advance'
                        ? AppTheme.advance
                        : AppTheme.debt,
                  ),
              decoration: InputDecoration(
                prefixText: '₹ ',
                prefixStyle:
                    Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: _type == 'advance'
                              ? AppTheme.advance
                              : AppTheme.debt,
                        ),
                hintText: '0',
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Enter amount';
                if (double.tryParse(v) == null) return 'Invalid amount';
                if (double.parse(v) <= 0) return 'Amount must be > 0';
                return null;
              },
            ),
            const SizedBox(height: 24),

            // Customer section
            Row(
              children: [
                Text(
                  'Customer',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const Spacer(),
                if (_customers.isNotEmpty &&
                    !_isEditing &&
                    widget.customerId == null)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _isNewCustomer = !_isNewCustomer;
                        if (_isNewCustomer) {
                          _selectedCustomer = null;
                          _nameSuggestions = [];
                          _nameController.clear();
                          _phoneController.clear();
                          _addressController.clear();
                          _cityController.clear();
                        }
                      });
                    },
                    child: Text(
                        _isNewCustomer ? 'Select existing' : 'Add new'),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            if (widget.customerId != null &&
                _selectedCustomer != null &&
                !_isEditing) ...[
              TextFormField(
                initialValue: _selectedCustomer!.name,
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: 'Customer',
                ),
              ),
            ] else if (!_isNewCustomer && !_isEditing) ...[
              Builder(
                builder: (context) {
                  final dropdownValue = _selectedCustomer == null
                      ? null
                      : _customers
                          .where((c) => c.id == _selectedCustomer!.id)
                          .firstOrNull;

                  return DropdownButtonFormField<Customer>(
                    initialValue: dropdownValue,
                    isExpanded: true,
                    decoration:
                        const InputDecoration(hintText: 'Select customer'),
                    items: _customers
                        .map((c) => DropdownMenuItem(
                              value: c,
                              child: Text(
                                '${c.name} • ${_customerMeta(c)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: (c) {
                      setState(() {
                        if (c != null) {
                          _fillCustomerFields(c);
                        }
                      });
                    },
                    validator: (v) =>
                        v == null ? 'Select a customer' : null,
                  );
                },
              ),
              if (_selectedCustomer != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _customerMeta(_selectedCustomer!),
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ] else ...[
              TextFormField(
                controller: _nameController,
                decoration:
                    const InputDecoration(labelText: 'Customer Name'),
                textInputAction: TextInputAction.next,
                onChanged: (value) {
                  setState(() {
                    _updateNameSuggestions(value);
                  });
                },
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Enter customer name'
                    : null,
              ),
              if (_nameSuggestions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Theme.of(context)
                          .colorScheme
                          .outlineVariant
                          .withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    children: _nameSuggestions
                        .map(
                          (customer) => ListTile(
                            dense: true,
                            leading: const Icon(
                              Icons.person_outline_rounded,
                              size: 18,
                            ),
                            title: Text(customer.name),
                            subtitle: Text(_customerMeta(customer)),
                            trailing: const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 14,
                            ),
                            onTap: () {
                              setState(() {
                                _fillCustomerFields(customer);
                                _nameSuggestions = [];
                              });
                            },
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                decoration:
                    const InputDecoration(labelText: 'Phone Number'),
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _addressController,
                      decoration:
                          const InputDecoration(labelText: 'Address'),
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _cityController,
                      decoration: const InputDecoration(
                          labelText: 'City / Village'),
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 24),

            // Date
            Text(
              'Date & Time',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(Icons.calendar_today_rounded,
                        size: 20,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant),
                    const SizedBox(width: 12),
                    Text(
                      DateFormat('dd MMM yyyy, hh:mm a').format(_date),
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // ============ INVOICE SECTION ============
            Text(
              'Invoice (optional)',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 8),
            _buildInvoiceSection(),
            const SizedBox(height: 24),

            // Note
            Text(
              'Note (optional)',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                hintText: 'Add a note...',
              ),
              maxLines: 3,
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 32),

            // Save Button
            SizedBox(
              height: 56,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _save,
                child: _isLoading
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 12),
                          Text('Saving...'),
                        ],
                      )
                    : Text(
                        _isEditing ? 'Update Entry' : 'Save Entry',
                        style: const TextStyle(fontSize: 16),
                      ),
              ),
            ),

            // Delete button for editing
            if (_isEditing && _existingTransaction != null) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Delete Entry'),
                        content: const Text(
                            'Are you sure you want to delete this entry?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text(
                              'Delete',
                              style: TextStyle(color: AppTheme.debt),
                            ),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await ref
                          .read(transactionListProvider.notifier)
                          .deleteTransaction(_existingTransaction!.id);
                      if (!context.mounted) return;
                      context.pop();
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.debt,
                    side: const BorderSide(color: AppTheme.debt),
                  ),
                  child: const Text('Delete Entry'),
                ),
              ),
            ],

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  /// Build the invoice upload/preview section
  Widget _buildInvoiceSection() {
    // Show existing uploaded invoice (from URL)
    if (_existingInvoiceUrl != null && _invoiceFile == null) {
      return Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppTheme.primary.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          children: [
            // Thumbnail
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
              child: Image.network(
                _existingInvoiceUrl!,
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 120,
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  child: const Center(
                    child: Icon(Icons.receipt_long_rounded, size: 40),
                  ),
                ),
              ),
            ),
            // Actions
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => _viewInvoice(_existingInvoiceUrl!),
                      icon: const Icon(Icons.fullscreen_rounded, size: 18),
                      label: const Text('View'),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: _showInvoiceSourcePicker,
                      icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                      label: const Text('Replace'),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: _removeInvoice,
                      icon: Icon(Icons.delete_outline_rounded,
                          size: 18, color: AppTheme.debt),
                      label: Text('Remove',
                          style: TextStyle(color: AppTheme.debt)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Show locally picked file preview
    if (_invoiceFile != null) {
      return Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppTheme.advance.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          children: [
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
              child: Image.file(
                _invoiceFile!,
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded,
                      color: AppTheme.advance, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Invoice ready to upload',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: AppTheme.advance,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _showInvoiceSourcePicker,
                    icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                    label: const Text('Change'),
                  ),
                  IconButton(
                    onPressed: _removeInvoice,
                    icon: Icon(Icons.close_rounded,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        size: 20),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // No invoice — show upload button
    return InkWell(
      onTap: _showInvoiceSourcePicker,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 28),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context)
                .colorScheme
                .outlineVariant
                .withValues(alpha: 0.5),
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.add_photo_alternate_rounded,
                  color: AppTheme.primary, size: 24),
            ),
            const SizedBox(height: 10),
            Text(
              'Upload Invoice',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primary,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Capture or pick from gallery',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _TypeButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: selected ? Border.all(color: color, width: 1.5) : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: selected ? color : Colors.grey, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: selected ? color : Colors.grey,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
