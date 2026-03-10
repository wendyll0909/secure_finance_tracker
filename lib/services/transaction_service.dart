import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/transaction_model.dart';
import 'auth_service.dart';

class TransactionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final AuthService _authService = AuthService();

  // This method should be INSIDE the class (move it from outside)
// Add this method to get all transactions stream for admin
Stream<List<TransactionModel>> getAllTransactionsStream() {
  try {
    return _firestore
        .collection('transactions')
        .orderBy('date', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => TransactionModel.fromFirestore(doc))
              .toList();
        });
  } catch (e) {
    print('Error in getAllTransactionsStream: $e');
    return Stream.error('Failed to load transactions');
  }
}
  // Get transactions stream for current user
  Stream<List<TransactionModel>> getUserTransactions({
    DateTime? startDate,
    DateTime? endDate,
    TransactionType? type,
  }) {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return Stream.value([]);

    try {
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
            .where((transaction) => transaction.userId == userId) // Extra safety
            .toList();
      });
    } catch (e) {
      print('Error in getUserTransactions: $e');
      return Stream.error('Failed to load transactions');
    }
  }

  // Add new transaction
// Add new transaction
Future<TransactionModel> addTransaction(TransactionModel transaction) async {
  try {
    // Validate transaction data first
    _validateTransaction(transaction);

    final userId = _auth.currentUser?.uid;
    if (userId == null) throw Exception('User not authenticated');

    print('=== ADDING TRANSACTION ===');
    print('Transaction type: ${transaction.type}');
    print('Transaction amount: ${transaction.amount}');
    print('Transaction title: ${transaction.title}');

    // Create a clean transaction object for Firestore
    final newTransaction = TransactionModel(
      userId: userId,
      title: transaction.title.trim(),
      amount: transaction.amount,
      type: transaction.type, // Should be 'income' or 'expense'
      category: transaction.category,
      date: transaction.date,
      description: transaction.description?.trim(),
      createdAt: DateTime.now(),
    );

    // Debug print to see what we're sending
    final firestoreData = newTransaction.toFirestore();
    print('Saving transaction to Firestore: $firestoreData');

    // Verify type is correct
    if (firestoreData['type'] != 'income' && firestoreData['type'] != 'expense') {
      throw Exception('Invalid transaction type: ${firestoreData['type']}');
    }

    // Add to Firestore
    final docRef = await _firestore.collection('transactions').add(firestoreData);

    print('Transaction saved with ID: ${docRef.id}');

    // Log the transaction creation
    await _logTransactionActivity('CREATE', docRef.id, userId);

    return newTransaction.copyWith(id: docRef.id);
  } catch (e, stackTrace) {
    print('!!! Error in addTransaction: $e');
    print('Stack trace: $stackTrace');
    throw Exception('Failed to add transaction: ${e.toString()}');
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
      final docRef = _firestore.collection('transactions').doc(transaction.id);
      final doc = await docRef.get();
      
      if (!doc.exists) throw Exception('Transaction not found');

      final isAdmin = await _authService.isAdmin();
      final docData = doc.data()!;
      
      if (docData['userId'] != userId && !isAdmin) {
        throw Exception('Unauthorized to edit this transaction');
      }

      // Prepare update data
      final updateData = {
        'title': transaction.title.trim(),
        'amount': transaction.amount,
        'type': transaction.type,
        'category': transaction.category,
        'date': Timestamp.fromDate(transaction.date),
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      };

      // Add description only if not null
      if (transaction.description != null && transaction.description!.isNotEmpty) {
        updateData['description'] = transaction.description!.trim();
      }

      // Update transaction
      await docRef.update(updateData);

      // Log the update
      await _logTransactionActivity('UPDATE', transaction.id!, userId);
    } catch (e) {
      print('Error in updateTransaction: $e');
      throw Exception('Failed to update transaction: ${e.toString()}');
    }
  }

  // Delete transaction
  Future<void> deleteTransaction(String transactionId) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) throw Exception('User not authenticated');

      // Check if user owns this transaction or is admin
      final docRef = _firestore.collection('transactions').doc(transactionId);
      final doc = await docRef.get();
      
      if (!doc.exists) throw Exception('Transaction not found');

      final isAdmin = await _authService.isAdmin();
      final docData = doc.data()!;
      
      if (docData['userId'] != userId && !isAdmin) {
        throw Exception('Unauthorized to delete this transaction');
      }

      // Delete transaction
      await docRef.delete();

      // Log the deletion
      await _logTransactionActivity('DELETE', transactionId, userId);
    } catch (e) {
      print('Error in deleteTransaction: $e');
      throw Exception('Failed to delete transaction: ${e.toString()}');
    }
  }

// Add this method to TransactionService class
Future<List<TransactionModel>> getAllTransactionsForAdmin() async {
  try {
    if (!await _authService.isAdmin()) {
      throw Exception('Unauthorized: Admin access required');
    }
    
    final snapshot = await _firestore
        .collection('transactions')
        .orderBy('date', descending: true)
        .get();
    
    return snapshot.docs
        .map((doc) => TransactionModel.fromFirestore(doc))
        .toList();
  } catch (e) {
    print('Error getting all transactions: $e');
    throw Exception('Failed to load transactions');
  }
}
  // Validate transaction data
  void _validateTransaction(TransactionModel transaction) {
    final errors = <String>[];
    
    if (transaction.title.isEmpty) {
      errors.add('Title cannot be empty');
    } else if (transaction.title.length > 100) {
      errors.add('Title too long (max 100 characters)');
    }
    
    if (transaction.amount <= 0) {
      errors.add('Amount must be greater than 0');
    } else if (transaction.amount > 1000000) {
      errors.add('Amount exceeds maximum limit');
    }
    
    if (transaction.category.isEmpty) {
      errors.add('Category cannot be empty');
    }
    
    if (transaction.date.isAfter(DateTime.now())) {
      errors.add('Date cannot be in the future');
    }
    
    if (transaction.description != null && transaction.description!.length > 500) {
      errors.add('Description too long (max 500 characters)');
    }

    if (errors.isNotEmpty) {
      throw Exception(errors.join('\n'));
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
        final amount = (data['amount'] is num) ? (data['amount'] as num).toDouble() : 0.0;
        final type = data['type']?.toString() ?? '';
        
        if (type == 'income') {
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
      print('Error in getTransactionStats: $e');
      throw Exception('Failed to get stats');
    }
  }

  // Get expenses by category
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
        final category = data['category']?.toString() ?? 'Other';
        final amount = (data['amount'] is num) ? (data['amount'] as num).toDouble() : 0.0;
        
        categoryTotals[category] = (categoryTotals[category] ?? 0) + amount;
      }

      return categoryTotals;
    } catch (e) {
      print('Error in getExpensesByCategory: $e');
      throw Exception('Failed to get category stats');
    }
  }
}