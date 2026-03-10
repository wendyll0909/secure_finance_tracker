import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  // Stream of auth state changes with user role
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Get current user data from Firestore
  Future<UserModel?> getCurrentUserData() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists) {
        return UserModel.fromFirestore(doc.data()!, user.uid);
      }
    } catch (e) {
      print('Error getting user data: $e');
    }
    return null;
  }

  // Sign up with email and password
  Future<UserModel?> signUpWithEmail(String email, String password) async {
    try {
      // Create authentication user
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      
      final user = credential.user;
      if (user == null) throw Exception('Failed to create user');

      // Create user document in Firestore
      final userModel = UserModel(
        uid: user.uid,
        email: email,
        role: 'user', // Default role is 'user'
        createdAt: DateTime.now(),
        lastLogin: DateTime.now(),
        isActive: true,
      );

      await _firestore
          .collection('users')
          .doc(user.uid)
          .set(userModel.toFirestore());

      // Log successful signup
      await _logSecurityEvent(
        'USER_SIGNUP',
        'New user registered: $email',
        severity: 'INFO',
      );

      return userModel;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'weak-password') {
        throw Exception('The password provided is too weak.');
      } else if (e.code == 'email-already-in-use') {
        throw Exception('The account already exists for that email.');
      }
      throw Exception('Sign up failed: ${e.message}');
    } catch (e) {
      throw Exception('An unexpected error occurred');
    }
  }

  // Sign in with email and password
  Future<UserModel?> signInWithEmail(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      
      final user = credential.user;
      if (user == null) throw Exception('Login failed');

      // Check if account is active
      final userData = await getCurrentUserData();
      if (userData != null && !userData.isActive) {
        await _auth.signOut();
        await _logSecurityEvent(
          'DEACTIVATED_ACCOUNT_LOGIN_ATTEMPT',
          'Deactivated user attempted login: $email',
          severity: 'WARNING',
        );
        throw Exception('This account has been deactivated. Please contact admin.');
      }

      // Update last login in Firestore
      await _firestore.collection('users').doc(user.uid).update({
        'lastLogin': Timestamp.now(),
      });

      // Reset failed attempts on successful login
      await resetFailedAttempts(email);
      
      // Log successful login
      await _logSecurityEvent(
        'SUCCESSFUL_LOGIN',
        'User logged in: $email',
        severity: 'INFO',
      );
      
      // Store session securely
      await _secureStorage.write(key: 'user_email', value: email);
      await _secureStorage.write(key: 'user_role', value: userData?.role ?? 'user');
      
      return userData;
    } on FirebaseAuthException catch (e) {
      // Log failed login attempt with detailed error
      await _logFailedLoginAttempt(email, e.code, e.message ?? 'Unknown error');
      
      if (e.code == 'user-not-found') {
        throw Exception('Wrong password or email. Please try again.');
      } else if (e.code == 'wrong-password') {
        throw Exception('Wrong password or email. Please try again.');
      } else if (e.code == 'invalid-credential') {
        throw Exception('Wrong password or email. Please try again.');
      }
      throw Exception('Login failed: ${e.message}');
    }
  }

  // Sign out
  Future<void> signOut() async {
    final user = _auth.currentUser;
    if (user != null) {
      await _logSecurityEvent(
        'USER_LOGOUT',
        'User logged out: ${user.email}',
        severity: 'INFO',
      );
    }
    await _auth.signOut();
    await _secureStorage.deleteAll();
  }

  // Check if user is admin
  Future<bool> isAdmin() async {
    final userData = await getCurrentUserData();
    return userData?.isAdmin ?? false;
  }

  // Get all users (admin only)
  Future<List<UserModel>> getAllUsers() async {
    if (!await isAdmin()) {
      await _logSecurityEvent(
        'UNAUTHORIZED_ACCESS_ATTEMPT',
        'Non-admin tried to access user list',
        severity: 'WARNING',
      );
      throw Exception('Unauthorized: Admin access required');
    }

    try {
      final querySnapshot = await _firestore.collection('users').get();
      return querySnapshot.docs.map((doc) {
        return UserModel.fromFirestore(doc.data(), doc.id);
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch users: $e');
    }
  }

  // Update user role (admin only)
  Future<void> updateUserRole(String uid, String newRole) async {
    final adminUser = _auth.currentUser;
    if (!await isAdmin()) {
      await _logSecurityEvent(
        'UNAUTHORIZED_ROLE_CHANGE_ATTEMPT',
        'Non-admin tried to change user role',
        severity: 'WARNING',
      );
      throw Exception('Unauthorized: Admin access required');
    }

    if (newRole != 'user' && newRole != 'admin') {
      throw Exception('Invalid role');
    }

    try {
      // Get current user data to know old role
      final userDoc = await _firestore.collection('users').doc(uid).get();
      final oldRole = userDoc.data()?['role'] ?? 'user';
      
      // Update role
      await _firestore.collection('users').doc(uid).update({
        'role': newRole,
      });

      // Log role change with high severity
      await _logSecurityEvent(
        'ROLE_CHANGED',
        'User role changed: ${userDoc.data()?['email']} from $oldRole to $newRole by admin ${adminUser?.email}',
        severity: 'CRITICAL',
      );
    } catch (e) {
      throw Exception('Failed to update user role: $e');
    }
  }

  // Deactivate user account (admin only)
  Future<void> deactivateUser(String uid) async {
    final adminUser = _auth.currentUser;
    if (!await isAdmin()) {
      await _logSecurityEvent(
        'UNAUTHORIZED_DEACTIVATION_ATTEMPT',
        'Non-admin tried to deactivate user',
        severity: 'WARNING',
      );
      throw Exception('Unauthorized: Admin access required');
    }

    try {
      final userDoc = await _firestore.collection('users').doc(uid).get();
      
      await _firestore.collection('users').doc(uid).update({
        'isActive': false,
      });

      // Log deactivation
      await _logSecurityEvent(
        'USER_DEACTIVATED',
        'User deactivated: ${userDoc.data()?['email']} by admin ${adminUser?.email}',
        severity: 'CRITICAL',
      );
    } catch (e) {
      throw Exception('Failed to deactivate user: $e');
    }
  }

  // Reactivate user account (admin only)
  Future<void> reactivateUser(String uid) async {
    final adminUser = _auth.currentUser;
    if (!await isAdmin()) {
      await _logSecurityEvent(
        'UNAUTHORIZED_REACTIVATION_ATTEMPT',
        'Non-admin tried to reactivate user',
        severity: 'WARNING',
      );
      throw Exception('Unauthorized: Admin access required');
    }

    try {
      final userDoc = await _firestore.collection('users').doc(uid).get();
      
      await _firestore.collection('users').doc(uid).update({
        'isActive': true,
      });

      // Log reactivation
      await _logSecurityEvent(
        'USER_REACTIVATED',
        'User reactivated: ${userDoc.data()?['email']} by admin ${adminUser?.email}',
        severity: 'WARNING',
      );
    } catch (e) {
      throw Exception('Failed to reactivate user: $e');
    }
  }

  // Change password
  Future<void> changePassword(String currentPassword, String newPassword) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No user logged in');

    try {
      // Re-authenticate user
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      
      // Change password
      await user.updatePassword(newPassword);
      
      // Log password change
      await _logSecurityEvent(
        'PASSWORD_CHANGED',
        'Password changed for user: ${user.email}',
        severity: 'WARNING',
      );
      
    } catch (e) {
      if (e is FirebaseAuthException && e.code == 'wrong-password') {
        throw Exception('Current password is incorrect');
      }
      throw Exception('Failed to change password: $e');
    }
  }

  // Track failed login attempts
  Future<void> trackFailedAttempt(String email) async {
    final attempts = await _secureStorage.read(key: 'failed_attempts_$email') ?? '0';
    final newAttempts = int.parse(attempts) + 1;
    await _secureStorage.write(key: 'failed_attempts_$email', value: newAttempts.toString());
    
    // Log failed attempt (already logged in signInWithEmail, but we'll also track here for completeness)
    print('Tracked failed attempt #$newAttempts for $email');
    
    if (newAttempts >= 5) {
      await _secureStorage.write(key: 'locked_$email', value: 'true');
      // Log account lockout
      await _logSecurityEvent(
        'ACCOUNT_LOCKED',
        'Account locked after $newAttempts failed attempts: $email',
        severity: 'WARNING',
      );
    }
  }

  // Log failed login attempt directly to Firestore
  Future<void> _logFailedLoginAttempt(String email, String errorCode, String errorMessage) async {
    try {
      print('Logging failed login attempt for: $email');
      
      // Get current failed attempt count
      final attempts = await _secureStorage.read(key: 'failed_attempts_$email') ?? '0';
      final attemptCount = int.parse(attempts) + 1;
      
      await _firestore.collection('security_logs').add({
        'eventType': 'FAILED_LOGIN',
        'details': 'Failed login attempt for email: $email - Error: $errorCode',
        'severity': 'WARNING',
        'timestamp': FieldValue.serverTimestamp(),
        'userId': null, // No user ID since login failed
        'userEmail': email,
        'attemptCount': attemptCount,
        'errorCode': errorCode,
      });
      
      print('Failed login attempt logged successfully');
    } catch (e) {
      print('Error logging failed login attempt: $e');
    }
  }

  // Check if account is locked
  Future<bool> isAccountLocked(String email) async {
    final locked = await _secureStorage.read(key: 'locked_$email');
    return locked == 'true';
  }

  // Reset failed attempts
  Future<void> resetFailedAttempts(String email) async {
    await _secureStorage.delete(key: 'failed_attempts_$email');
    await _secureStorage.delete(key: 'locked_$email');
  }

  // Enhanced security logging with severity
  Future<void> _logSecurityEvent(
    String eventType, 
    String details, {
    String severity = 'INFO',
  }) async {
    try {
      final user = _auth.currentUser;
      print('Logging security event: $eventType - $details');
      
      await _firestore.collection('security_logs').add({
        'eventType': eventType,
        'details': details,
        'severity': severity,
        'timestamp': FieldValue.serverTimestamp(),
        'userId': user?.uid,
        'userEmail': user?.email,
      });
      
      print('Security event logged successfully');
    } catch (e) {
      print('Error logging security event: $e');
    }
  }

  // Get security logs (admin only)
  Stream<QuerySnapshot> getSecurityLogs() {
    return _firestore
        .collection('security_logs')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }
}