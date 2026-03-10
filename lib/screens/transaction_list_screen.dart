import 'package:flutter/material.dart';
import 'package:secure_finance_tracker/models/transaction_model.dart';
import 'package:secure_finance_tracker/services/transaction_service.dart';
import 'package:secure_finance_tracker/services/auth_service.dart';
import 'add_transaction_screen.dart';

class TransactionListScreen extends StatefulWidget {
  const TransactionListScreen({super.key});

  @override
  State<TransactionListScreen> createState() => _TransactionListScreenState();
}

class _TransactionListScreenState extends State<TransactionListScreen> {
  final TransactionService _transactionService = TransactionService();
  final AuthService _authService = AuthService();
  
  TransactionType? _selectedFilter;
  DateTime? _startDate;
  DateTime? _endDate;
  bool _showFilters = false;
  bool _isAdmin = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _checkAdminStatus();
  }

  Future<void> _checkAdminStatus() async {
    final isAdmin = await _authService.isAdmin();
    setState(() {
      _isAdmin = isAdmin;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isAdmin ? 'All Transactions' : 'My Transactions'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        bottom: _isAdmin ? _buildAdminSearchBar() : null,
        actions: [
          // Filter toggle button (only for non-admin or keep for all)
          IconButton(
            icon: Icon(_showFilters ? Icons.filter_list_off : Icons.filter_list),
            onPressed: () {
              setState(() {
                _showFilters = !_showFilters;
              });
            },
          ),
          // Refresh button
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {}); // Triggers stream rebuild
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Panel (for both admin and regular users)
          if (_showFilters) _buildFilterPanel(),
          
          // Transaction List
          Expanded(
            child: StreamBuilder<List<TransactionModel>>(
              stream: _isAdmin
                  ? _transactionService.getAllTransactionsStream()
                  : _transactionService.getUserTransactions(
                      startDate: _startDate,
                      endDate: _endDate,
                      type: _selectedFilter,
                    ),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline, size: 64, color: Colors.red),
                        const SizedBox(height: 16),
                        Text(
                          'Error: ${snapshot.error}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ],
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                var transactions = snapshot.data ?? [];

                // Apply filters
                if (_selectedFilter != null) {
                  final filterValue = _selectedFilter == TransactionType.income 
                      ? 'income' 
                      : 'expense';
                  transactions = transactions.where((t) => t.type == filterValue).toList();
                }

                if (_startDate != null && _endDate != null) {
                  transactions = transactions.where((t) {
                    return t.date.isAfter(_startDate!) && 
                           t.date.isBefore(_endDate!.add(const Duration(days: 1)));
                  }).toList();
                }

                // Apply search query for admin
                if (_isAdmin && _searchQuery.isNotEmpty) {
                  transactions = transactions.where((t) {
                    return t.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                           t.userId.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                           t.category.toLowerCase().contains(_searchQuery.toLowerCase());
                  }).toList();
                }

                if (transactions.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long,
                          size: 80,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _isAdmin 
                              ? 'No transactions found in the system'
                              : 'No transactions found',
                          style: TextStyle(
                            fontSize: 18,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        if (!_isAdmin) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Tap + to add your first transaction',
                            style: TextStyle(
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(8),
                  itemCount: transactions.length,
                  itemBuilder: (context, index) {
                    final transaction = transactions[index];
                    return _buildTransactionCard(transaction);
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: !_isAdmin 
          ? FloatingActionButton(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AddTransactionScreen(),
                  ),
                );
                if (result == true) {
                  // Transaction added, list will auto-update via stream
                }
              },
              backgroundColor: Colors.teal,
              child: const Icon(Icons.add),
            )
          : null, // No FAB for admin
    );
  }

  PreferredSizeWidget? _buildAdminSearchBar() {
    return PreferredSize(
      preferredSize: const Size.fromHeight(60),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: TextField(
          decoration: InputDecoration(
            hintText: 'Search by title, user ID, or category...',
            prefixIcon: const Icon(Icons.search, color: Colors.white),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
            filled: true,
            fillColor: Colors.white.withOpacity(0.2),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, color: Colors.white),
                    onPressed: () {
                      setState(() {
                        _searchQuery = '';
                      });
                    },
                  )
                : null,
          ),
          style: const TextStyle(color: Colors.white),
          onChanged: (value) {
            setState(() {
              _searchQuery = value;
            });
          },
        ),
      ),
    );
  }

  Widget _buildFilterPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.3),
            spreadRadius: 1,
            blurRadius: 3,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Filter Transactions',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          // Transaction type filter
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('All'),
                selected: _selectedFilter == null,
                onSelected: (selected) {
                  setState(() {
                    _selectedFilter = selected ? null : _selectedFilter;
                  });
                },
              ),
              FilterChip(
                label: const Text('Income'),
                selected: _selectedFilter == TransactionType.income,
                onSelected: (selected) {
                  setState(() {
                    _selectedFilter = selected ? TransactionType.income : null;
                  });
                },
                backgroundColor: Colors.green.shade50,
                selectedColor: Colors.green.shade200,
              ),
              FilterChip(
                label: const Text('Expense'),
                selected: _selectedFilter == TransactionType.expense,
                onSelected: (selected) {
                  setState(() {
                    _selectedFilter = selected ? TransactionType.expense : null;
                  });
                },
                backgroundColor: Colors.red.shade50,
                selectedColor: Colors.red.shade200,
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Date range filters
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () {
                    _selectDateRange(context);
                  },
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    _startDate == null
                        ? 'Select Date Range'
                        : '${_startDate!.day}/${_startDate!.month} - ${_endDate!.day}/${_endDate!.month}',
                  ),
                ),
              ),
              if (_startDate != null)
                IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    setState(() {
                      _startDate = null;
                      _endDate = null;
                    });
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _selectDateRange(BuildContext context) async {
    final DateTime? start = await showDatePicker(
      context: context,
      initialDate: _startDate ?? DateTime.now().subtract(const Duration(days: 30)),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: Colors.teal),
          ),
          child: child!,
        );
      },
    );

    if (start != null) {
      final DateTime? end = await showDatePicker(
        context: context,
        initialDate: start.add(const Duration(days: 30)),
        firstDate: start,
        lastDate: DateTime.now(),
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(primary: Colors.teal),
            ),
            child: child!,
          );
        },
      );

      if (end != null) {
        setState(() {
          _startDate = start;
          _endDate = end;
        });
      }
    }
  }

  Widget _buildTransactionCard(TransactionModel transaction) {
    // Convert string type to TransactionType for UI
    final transactionType = transaction.type == 'income' 
        ? TransactionType.income 
        : TransactionType.expense;
    
    final isIncome = transactionType == TransactionType.income;
    final amountColor = isIncome ? Colors.green : Colors.red;
    final amountPrefix = isIncome ? '+' : '-';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        leading: CircleAvatar(
          backgroundColor: amountColor.withOpacity(0.1),
          child: Icon(
            transactionType.icon,
            color: amountColor,
          ),
        ),
        title: Text(
          transaction.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isAdmin) ...[
              Text(
                'User: ${transaction.userId.substring(0, 8)}...',
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
            Text(transaction.category),
            const SizedBox(height: 4),
            Text(
              '${transaction.date.day}/${transaction.date.month}/${transaction.date.year}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '$amountPrefix\$${transaction.amount.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: amountColor,
              ),
            ),
            if (transaction.description != null)
              Icon(
                Icons.note,
                size: 16,
                color: Colors.grey.shade400,
              ),
          ],
        ),
        onTap: () {
          _showTransactionDetails(transaction);
        },
      ),
    );
  }

  void _showTransactionDetails(TransactionModel transaction) {
    // Convert string type to TransactionType for display
    final transactionType = transaction.type == 'income' 
        ? TransactionType.income 
        : TransactionType.expense;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(transaction.title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isAdmin) ...[
                _buildDetailRow('User ID', transaction.userId),
                const Divider(),
              ],
              _buildDetailRow('Amount', '\$${transaction.amount.toStringAsFixed(2)}'),
              _buildDetailRow('Type', transactionType.name),
              _buildDetailRow('Category', transaction.category),
              _buildDetailRow('Date', '${transaction.date.day}/${transaction.date.month}/${transaction.date.year}'),
              if (transaction.description != null) ...[
                const Divider(),
                const Text('Description:', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(transaction.description!),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('$label:', style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}