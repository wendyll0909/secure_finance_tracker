import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/transaction_model.dart';
import 'auth_service.dart';

class TransactionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final AuthService _authService = AuthService();

  // Get transactions stream for current user
  Stream<List<TransactionModel>> getUserTransactions({
    DateTime? startDate,
    DateTime? endDate,
    TransactionType? type,
  }) {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return Stream.value([]);

    Query query = _firestore
        .collection('transactions')
        .where('userId', isEqualTo: userId)
        .orderBy('date', descending: true);

    // Apply filters
    if (startDate != null) {
      query = query.where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate));
    }
    if (endDate != null) {
      query = query.where('date', isLessThanOrEqualTo: Timestamp.fromDate(endDate));
    }
    if (type != null) {
      query = query.where('type', isEqualTo: type == TransactionType.income ? 'income' : 'expense');
    }

    return query.snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => TransactionModel.fromFirestore(doc))
          .toList();
    });
  }

  // Get all transactions (admin only)
  Stream<List<TransactionModel>> getAllTransactions() async* {
    if (!await _authService.isAdmin()) {
      throw Exception('Unauthorized: Admin access required');
    }

    yield* _firestore
        .collection('transactions')
        .orderBy('date', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => TransactionModel.fromFirestore(doc))
              .toList();
        });
  }

  // Add new transaction
  Future<TransactionModel> addTransaction(TransactionModel transaction) async {
    try {
      // Validate transaction data
      _validateTransaction(transaction);

      final userId = _auth.currentUser?.uid;
      if (userId == null) throw Exception('User not authenticated');

      // Ensure userId matches current user
      final newTransaction = transaction.copyWith(
        userId: userId,
        createdAt: DateTime.now(),
      );

      final docRef = await _firestore.collection('transactions').add(
        newTransaction.toFirestore(),
      );

      // Log the transaction creation
      await _logTransactionActivity('CREATE', docRef.id, userId);

      return newTransaction.copyWith(id: docRef.id);
    } catch (e) {
      throw Exception('Failed to add transaction: $e');
    }
  }

  // Update transaction
  Future<void> updateTransaction(TransactionModel transaction) async {
    try {
      if (transaction.id == null) throw Exception('Transaction ID required');

      // Validate transaction data
      _validateTransaction(transaction);

      final userId = _auth.currentUser?.uid;
      if (userId == null) throw Exception('User not authenticated');

      // Check if user owns this transaction or is admin
      final doc = await _firestore.collection('transactions').doc(transaction.id).get();
      if (!doc.exists) throw Exception('Transaction not found');

      final isAdmin = await _authService.isAdmin();
      final docData = doc.data()!;
      
      if (docData['userId'] != userId && !isAdmin) {
        throw Exception('Unauthorized to edit this transaction');
      }

      // Update transaction
      await _firestore.collection('transactions').doc(transaction.id).update({
        ...transaction.copyWith(updatedAt: DateTime.now()).toFirestore(),
        'userId': docData['userId'], // Preserve original userId
      });

      // Log the update
      await _logTransactionActivity('UPDATE', transaction.id!, userId);
    } catch (e) {
      throw Exception('Failed to update transaction: $e');
    }
  }

  // Delete transaction
  Future<void> deleteTransaction(String transactionId) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) throw Exception('User not authenticated');

      // Check if user owns this transaction or is admin
      final doc = await _firestore.collection('transactions').doc(transactionId).get();
      if (!doc.exists) throw Exception('Transaction not found');

      final isAdmin = await _authService.isAdmin();
      final docData = doc.data()!;
      
      if (docData['userId'] != userId && !isAdmin) {
        throw Exception('Unauthorized to delete this transaction');
      }

      // Delete transaction
      await _firestore.collection('transactions').doc(transactionId).delete();

      // Log the deletion
      await _logTransactionActivity('DELETE', transactionId, userId);
    } catch (e) {
      throw Exception('Failed to delete transaction: $e');
    }
  }

  // Validate transaction data
  void _validateTransaction(TransactionModel transaction) {
    if (transaction.title.isEmpty) {
      throw Exception('Title cannot be empty');
    }
    if (transaction.title.length > 100) {
      throw Exception('Title too long (max 100 characters)');
    }
    if (transaction.amount <= 0) {
      throw Exception('Amount must be greater than 0');
    }
    if (transaction.amount > 1000000) {
      throw Exception('Amount exceeds maximum limit');
    }
    if (transaction.category.isEmpty) {
      throw Exception('Category cannot be empty');
    }
    if (transaction.date.isAfter(DateTime.now())) {
      throw Exception('Date cannot be in the future');
    }
    if (transaction.description != null && transaction.description!.length > 500) {
      throw Exception('Description too long (max 500 characters)');
    }
  }

  // Log transaction activity for audit trail
  Future<void> _logTransactionActivity(
    String action,
    String transactionId,
    String userId,
  ) async {
    try {
      await _firestore.collection('activity_logs').add({
        'action': action,
        'transactionId': transactionId,
        'userId': userId,
        'timestamp': FieldValue.serverTimestamp(),
        'userEmail': _auth.currentUser?.email,
      });
    } catch (e) {
      print('Error logging activity: $e'); // Don't throw, just log
    }
  }

  // Get transaction statistics
  Future<Map<String, double>> getTransactionStats() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) throw Exception('User not authenticated');

      final snapshot = await _firestore
          .collection('transactions')
          .where('userId', isEqualTo: userId)
          .get();

      double totalIncome = 0;
      double totalExpense = 0;

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final amount = (data['amount'] ?? 0).toDouble();
        if (data['type'] == 'income') {
          totalIncome += amount;
        } else {
          totalExpense += amount;
        }
      }

      return {
        'totalIncome': totalIncome,
        'totalExpense': totalExpense,
        'balance': totalIncome - totalExpense,
      };
    } catch (e) {
      throw Exception('Failed to get stats: $e');
    }
  }

  // Get transactions by category
  Future<Map<String, double>> getExpensesByCategory() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) throw Exception('User not authenticated');

      final snapshot = await _firestore
          .collection('transactions')
          .where('userId', isEqualTo: userId)
          .where('type', isEqualTo: 'expense')
          .get();

      final Map<String, double> categoryTotals = {};

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final category = data['category'] ?? 'Other';
        final amount = (data['amount'] ?? 0).toDouble();
        
        categoryTotals[category] = (categoryTotals[category] ?? 0) + amount;
      }

      return categoryTotals;
    } catch (e) {
      throw Exception('Failed to get category stats: $e');
    }
  }
}