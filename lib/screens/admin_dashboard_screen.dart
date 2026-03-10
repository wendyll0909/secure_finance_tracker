import 'package:flutter/material.dart';
import 'package:secure_finance_tracker/screens/admin_panel_screen.dart';
import 'package:secure_finance_tracker/screens/all_transactions_screen.dart';
import 'package:secure_finance_tracker/screens/security_logs_screen.dart';
import 'package:secure_finance_tracker/services/auth_service.dart';
import 'package:secure_finance_tracker/services/transaction_service.dart';
import 'package:secure_finance_tracker/models/transaction_model.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final TransactionService _transactionService = TransactionService();
  final AuthService _authService = AuthService();
  
  int _totalUsers = 0;
  int _activeUsers = 0;
  int _totalTransactions = 0;
  double _totalIncome = 0;
  double _totalExpense = 0;
  int _recentLogins = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAdminStats();
  }

  Future<void> _loadAdminStats() async {
    setState(() => _isLoading = true);
    
    try {
      // Get all users
      final users = await _authService.getAllUsers();
      _totalUsers = users.length;
      _activeUsers = users.where((u) => u.isActive).length;
      
      // Get all transactions
      final transactions = await _transactionService.getAllTransactionsForAdmin();
      
      _totalTransactions = transactions.length;
      
      // Calculate totals
      _totalIncome = transactions
          .where((t) => t.type == 'income')
          .fold(0, (sum, t) => sum + t.amount);
          
      _totalExpense = transactions
          .where((t) => t.type == 'expense')
          .fold(0, (sum, t) => sum + t.amount);
      
      // Count recent logins (last 24 hours)
      final oneDayAgo = DateTime.now().subtract(const Duration(days: 1));
      _recentLogins = users.where((u) => 
        u.lastLogin != null && u.lastLogin!.isAfter(oneDayAgo)
      ).length;
      
      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      print('Error loading admin stats: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading dashboard: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAdminStats,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadAdminStats,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Welcome message
                    const Text(
                      'Admin Dashboard',
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'System Overview',
                      style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 24),

                    // Stats Grid
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      childAspectRatio: 1.2,
                      children: [
                        _buildStatCard(
                          'Total Users',
                          _totalUsers.toString(),
                          Icons.people,
                          Colors.blue,
                        ),
                        _buildStatCard(
                          'Active Users',
                          _activeUsers.toString(),
                          Icons.person_outline,
                          Colors.green,
                        ),
                        _buildStatCard(
                          'Transactions',
                          _totalTransactions.toString(),
                          Icons.receipt_long,
                          Colors.orange,
                        ),
                        _buildStatCard(
                          'Recent Logins',
                          _recentLogins.toString(),
                          Icons.login,
                          Colors.purple,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Financial Overview
                    Card(
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Financial Overview',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildFinancialRow(
                              'Total Income',
                              _totalIncome,
                              Colors.green,
                            ),
                            const Divider(height: 24),
                            _buildFinancialRow(
                              'Total Expenses',
                              _totalExpense,
                              Colors.red,
                            ),
                            const Divider(height: 24),
                            _buildFinancialRow(
                              'Net Balance',
                              _totalIncome - _totalExpense,
                              (_totalIncome - _totalExpense) >= 0 
                                  ? Colors.green 
                                  : Colors.red,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Quick Actions for Admin
                    Card(
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Admin Actions',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildActionTile(
                              icon: Icons.people,
                              title: 'Manage Users',
                              subtitle: 'View and manage all users',
                              color: Colors.teal,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const AdminPanelScreen(),
                                  ),
                                ).then((_) => _loadAdminStats());
                              },
                            ),
                            const Divider(),
                           _buildActionTile(
  icon: Icons.receipt,
  title: 'View All Transactions',
  subtitle: 'See all user transactions',
  color: Colors.orange,
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const AllTransactionsScreen(),
      ),
    );
  },
),
                            const Divider(),
                            _buildActionTile(
  icon: Icons.security,
  title: 'Security Logs',
  subtitle: 'View security events',
  color: Colors.red,
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const SecurityLogsScreen(),
      ),
    );
  },
),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }

Widget _buildStatCard(String title, String value, IconData icon, Color color) {
  return Card(
    elevation: 4,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.all(8.0), // Reduced padding
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min, // Add this to minimize height
        children: [
          Icon(icon, color: color, size: 28), // Slightly smaller icon
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 20, // Slightly smaller font
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(
              fontSize: 11, // Smaller font
              color: Colors.grey.shade600,
            ),
            textAlign: TextAlign.center,
            maxLines: 2, // Allow wrapping
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    ),
  );
}

  Widget _buildFinancialRow(String label, double amount, Color color) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 16),
        ),
        Text(
          '\$${amount.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: color),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      onTap: onTap,
    );
  }
}