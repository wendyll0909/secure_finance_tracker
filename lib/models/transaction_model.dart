import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum TransactionType {
  income,
  expense,
}

extension TransactionTypeExtension on TransactionType {
  String get name {
    switch (this) {
      case TransactionType.income:
        return 'Income';
      case TransactionType.expense:
        return 'Expense';
    }
  }

  Color get color {
    switch (this) {
      case TransactionType.income:
        return Colors.green;
      case TransactionType.expense:
        return Colors.red;
    }
  }

  IconData get icon {
    switch (this) {
      case TransactionType.income:
        return Icons.trending_up;
      case TransactionType.expense:
        return Icons.trending_down;
    }
  }
}

class TransactionModel {
  final String? id;
  final String userId;
  final String title;
  final double amount;
  final String type; // Changed from TransactionType enum to String for Firestore
  final String category;
  final DateTime date;
  final String? description;
  final DateTime createdAt;
  final DateTime? updatedAt;

  TransactionModel({
    this.id,
    required this.userId,
    required this.title,
    required this.amount,
    required this.type, // Now accepts 'income' or 'expense' as string
    required this.category,
    required this.date,
    this.description,
    required this.createdAt,
    this.updatedAt,
  });

  // Convert from Firestore document
  factory TransactionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    
    // Handle date conversion safely
    DateTime parseDate(dynamic dateField) {
      if (dateField == null) return DateTime.now();
      if (dateField is Timestamp) return dateField.toDate();
      if (dateField is DateTime) return dateField;
      return DateTime.now();
    }

    return TransactionModel(
      id: doc.id,
      userId: data['userId']?.toString() ?? '',
      title: data['title']?.toString() ?? '',
      amount: (data['amount'] is num) ? (data['amount'] as num).toDouble() : 0.0,
      type: data['type']?.toString() ?? 'expense', // Default to expense
      category: data['category']?.toString() ?? 'Other',
      date: parseDate(data['date']),
      description: data['description']?.toString(),
      createdAt: parseDate(data['createdAt']),
      updatedAt: data['updatedAt'] != null ? parseDate(data['updatedAt']) : null,
    );
  }

  // Convert to Firestore document - ensure all fields have correct types
  Map<String, dynamic> toFirestore() {
    final Map<String, dynamic> data = {
      'userId': userId,
      'title': title.trim(),
      'amount': amount, // Firestore accepts double
      'type': type, // Store as string: 'income' or 'expense'
      'category': category,
      'date': Timestamp.fromDate(date),
      'createdAt': Timestamp.fromDate(createdAt),
    };

    // Only add optional fields if they're not null
    if (description != null && description!.isNotEmpty) {
      data['description'] = description!.trim();
    }
    
    if (updatedAt != null) {
      data['updatedAt'] = Timestamp.fromDate(updatedAt!);
    }

    return data;
  }

  // Helper to create TransactionModel from form data
  factory TransactionModel.fromForm({
    required String userId,
    required String title,
    required double amount,
    required TransactionType transactionType,
    required String category,
    required DateTime date,
    String? description,
  }) {
    return TransactionModel(
      userId: userId,
      title: title,
      amount: amount,
      type: transactionType == TransactionType.income ? 'income' : 'expense',
      category: category,
      date: date,
      description: description,
      createdAt: DateTime.now(),
    );
  }

  // Get TransactionType enum from string
  TransactionType get transactionType {
    return type == 'income' ? TransactionType.income : TransactionType.expense;
  }

  // Create a copy with updated fields
  TransactionModel copyWith({
    String? id,
    String? userId,
    String? title,
    double? amount,
    String? type,
    String? category,
    DateTime? date,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      category: category ?? this.category,
      date: date ?? this.date,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}