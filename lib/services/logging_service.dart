import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class LoggingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Log user activity
  Future<void> logActivity({
    required String action,
    required String resourceType,
    String? resourceId,
    Map<String, dynamic>? details,
  }) async {
    try {
      final user = _auth.currentUser;
      
      await _firestore.collection('activity_logs').add({
        'userId': user?.uid,
        'userEmail': user?.email,
        'action': action,
        'resourceType': resourceType,
        'resourceId': resourceId,
        'details': details,
        'timestamp': FieldValue.serverTimestamp(),
        'ipAddress': null, // Can't get IP in Flutter, but included for structure
      });
    } catch (e) {
      print('Error logging activity: $e');
    }
  }

  // Log security events
  Future<void> logSecurityEvent({
    required String eventType,
    required String severity, // 'INFO', 'WARNING', 'CRITICAL'
    required String message,
    Map<String, dynamic>? details,
  }) async {
    try {
      final user = _auth.currentUser;
      
      await _firestore.collection('security_logs').add({
        'eventType': eventType,
        'severity': severity,
        'message': message,
        'userId': user?.uid,
        'userEmail': user?.email,
        'details': details,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error logging security event: $e');
    }
  }

  // Get activity logs (admin only)
  Stream<QuerySnapshot> getActivityLogs({
    DateTime? startDate,
    DateTime? endDate,
    String? userId,
  }) {
    Query query = _firestore
        .collection('activity_logs')
        .orderBy('timestamp', descending: true);

    if (startDate != null) {
      query = query.where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate));
    }
    if (endDate != null) {
      query = query.where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(endDate));
    }
    if (userId != null) {
      query = query.where('userId', isEqualTo: userId);
    }

    return query.snapshots();
  }

  // Get security logs (admin only)
  Stream<QuerySnapshot> getSecurityLogs({
    DateTime? startDate,
    DateTime? endDate,
    String? severity,
  }) {
    Query query = _firestore
        .collection('security_logs')
        .orderBy('timestamp', descending: true);

    if (startDate != null) {
      query = query.where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate));
    }
    if (endDate != null) {
      query = query.where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(endDate));
    }
    if (severity != null) {
      query = query.where('severity', isEqualTo: severity);
    }

    return query.snapshots();
  }
}