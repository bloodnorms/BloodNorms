// ============================================================================
// BloodNorms | bank_console_screen.dart
// Blood Bank Console Screen — Thin Screen Composing Modular Tabs & Shell
// Orchestrates Stock, Confirm, Expected, Camps, and More tabs
// ============================================================================

import 'package:flutter/material.dart';
import '../../../../../shared/constants/blood_groups.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../widgets/index.dart';

class BankConsoleScreen extends StatefulWidget {
  const BankConsoleScreen({super.key});

  @override
  State<BankConsoleScreen> createState() => _BankConsoleScreenState();
}

class _BankConsoleScreenState extends State<BankConsoleScreen> {
  int _currentTab = 0;

  // Connected Banks loaded dynamically from Supabase
  List<Map<String, dynamic>> _banks = [];
  Map<String, dynamic>? _selectedBank;
  String _selectedBankId = '';
  String _selectedBankName = 'Select Blood Bank';

  // Stock State (8 groups x units)
  BloodComponentType _selectedComponent = BloodComponentType.wholeBlood;
  final Map<BloodGroup, int> _stock = {
    for (final bg in BloodGroup.values) bg: 0,
  };
  bool _isSavingStock = false;
  DateTime? _lastStockSyncAt;

  // Expected Donors & Camps from Supabase
  List<Map<String, dynamic>> _expectedDonors = [];
  List<CampModel> _bankCamps = [];
  bool _isLoadingExpected = false;
  bool _isLoadingCamps = false;

  @override
  void initState() {
    super.initState();
    _loadBanks();
    _loadExpectedDonors();
    _loadBankCamps();
  }

  Future<void> _loadBanks() async {
    try {
      final banks = await SupabaseService().getBanks();
      if (!mounted) return;
      if (banks.isNotEmpty) {
        setState(() {
          _banks = banks;
          _selectedBank = banks.first;
          _selectedBankId = banks.first['id']?.toString() ?? '';
          _selectedBankName = banks.first['name']?.toString() ?? 'Blood Bank';
        });
        await _loadLiveStock();
      }
    } catch (_) {}
  }

  void _showBankSelector() {
    showBankSelectorSheet(
      context: context,
      banks: _banks,
      selectedBankId: _selectedBankId,
      onBankSelected: (id, name) {
        final match = _banks.cast<Map<String, dynamic>?>().firstWhere(
          (b) => b?['id']?.toString() == id,
          orElse: () => null,
        );
        setState(() {
          _selectedBank = match;
          _selectedBankId = id;
          _selectedBankName = name;
          _lastStockSyncAt = null;
        });
        _loadLiveStock();
        _loadBankCamps();
      },
    );
  }

  Future<void> _loadExpectedDonors() async {
    setState(() => _isLoadingExpected = true);
    try {
      final donors = await SupabaseService().getExpectedDonors();
      if (mounted) {
        setState(() {
          _expectedDonors = donors;
          _isLoadingExpected = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingExpected = false);
    }
  }

  Future<void> _loadBankCamps() async {
    setState(() => _isLoadingCamps = true);
    try {
      final allCamps = await SupabaseService().getCamps();
      final filtered = _selectedBankId.isEmpty
          ? allCamps
          : allCamps
                .where((c) => c.bankId.isEmpty || c.bankId == _selectedBankId)
                .toList();
      if (mounted) {
        setState(() {
          _bankCamps = filtered;
          _isLoadingCamps = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingCamps = false);
    }
  }

  Future<void> _loadLiveStock() async {
    if (_selectedBankId.isEmpty) return;
    try {
      final liveStock = await SupabaseService().getBankStock(
        bankId: _selectedBankId,
        component: _selectedComponent.code,
      );
      if (mounted && liveStock.isNotEmpty) {
        setState(() {
          for (var entry in liveStock.entries) {
            final group = BloodGroup.fromString(entry.key);
            if (group != null) {
              _stock[group] = entry.value;
            }
          }
          _lastStockSyncAt = DateTime.now();
        });
      }
    } catch (_) {}
  }

  Future<void> _saveStock() async {
    if (_selectedBankId.isEmpty) {
      _showToast('Select a blood bank before saving stock.');
      return;
    }
    setState(() => _isSavingStock = true);
    try {
      final rows = _stock.entries.map((e) {
        return {
          'blood_group': e.key.label,
          'group': e.key.label,
          'component': _selectedComponent.code,
          'units': e.value,
        };
      }).toList();

      final updated = await SupabaseService().setBankStock(
        rows,
        bankId: _selectedBankId,
      );
      if (!mounted) return;
      setState(() {
        _isSavingStock = false;
        if (updated > 0) {
          _lastStockSyncAt = DateTime.now();
        }
      });
      _showToast(
        updated > 0
            ? 'Blood bank stock synced to Supabase ($updated groups).'
            : 'Unable to sync stock. Check staff permissions or connection.',
        isError: updated <= 0,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _isSavingStock = false);
        _showToast('Failed to update stock. Please retry.', isError: true);
      }
    }
  }

  void _showToast(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError
            ? BrandColors.statusError
            : BrandColors.textPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      body: IndexedStack(
        index: _currentTab,
        children: [
          StockTabView(
            selectedBankName: _selectedBankName,
            selectedComponent: _selectedComponent,
            stock: _stock,
            isSavingStock: _isSavingStock,
            lastUpdatedAt: _lastStockSyncAt,
            onRefreshUnchanged: _saveStock,
            onShowBankSelector: _showBankSelector,
            onComponentChanged: (val) {
              setState(() => _selectedComponent = val);
              _loadLiveStock();
            },
            onIncrement: (g) =>
                setState(() => _stock[g] = (_stock[g] ?? 0) + 1),
            onDecrement: (g) {
              if ((_stock[g] ?? 0) > 0) {
                setState(() => _stock[g] = _stock[g]! - 1);
              }
            },
            onSaveStock: _saveStock,
          ),
          ConfirmDonationTabView(
            onDonationConfirmed: () {
              _loadExpectedDonors();
              _loadLiveStock();
            },
          ),
          ExpectedDonorsTabView(
            expectedDonors: _expectedDonors,
            isLoadingExpected: _isLoadingExpected,
            onRefresh: _loadExpectedDonors,
          ),
          BankCampsTabView(
            bankCamps: _bankCamps,
            isLoadingCamps: _isLoadingCamps,
            selectedBankId: _selectedBankId,
            onCampUpdated: _loadBankCamps,
            onShowToast: (msg) => _showToast(msg),
          ),
          BankMoreTabView(selectedBank: _selectedBank),
        ],
      ),
      bottomNavigationBar: BankConsoleNavBar(
        currentTab: _currentTab,
        onTabSelected: (index) => setState(() => _currentTab = index),
      ),
    );
  }
}
