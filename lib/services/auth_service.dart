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

      // Update last login in Firestore
      await _firestore.collection('users').doc(user.uid).update({
        'lastLogin': Timestamp.now(),
      });

      // Get user data with role
      final userData = await getCurrentUserData();
      
      // Store session securely
      await _secureStorage.write(key: 'user_email', value: email);
      await _secureStorage.write(key: 'user_role', value: userData?.role ?? 'user');
      
      return userData;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        throw Exception('No user found for that email.');
      } else if (e.code == 'wrong-password') {
        throw Exception('Wrong password provided.');
      }
      throw Exception('Login failed: ${e.message}');
    }
  }

  // Sign out
  Future<void> signOut() async {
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
    if (!await isAdmin()) {
      throw Exception('Unauthorized: Admin access required');
    }

    if (newRole != 'user' && newRole != 'admin') {
      throw Exception('Invalid role');
    }

    try {
      await _firestore.collection('users').doc(uid).update({
        'role': newRole,
      });
    } catch (e) {
      throw Exception('Failed to update user role: $e');
    }
  }

  // Track failed login attempts
  Future<void> trackFailedAttempt(String email) async {
    final attempts = await _secureStorage.read(key: 'failed_attempts_$email') ?? '0';
    final newAttempts = int.parse(attempts) + 1;
    await _secureStorage.write(key: 'failed_attempts_$email', value: newAttempts.toString());
    
    if (newAttempts >= 5) {
      await _secureStorage.write(key: 'locked_$email', value: 'true');
      // Log security event
      await _logSecurityEvent('ACCOUNT_LOCKED', email);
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

  // Log security events
  Future<void> _logSecurityEvent(String eventType, String details) async {
    try {
      await _firestore.collection('security_logs').add({
        'eventType': eventType,
        'details': details,
        'timestamp': FieldValue.serverTimestamp(),
        'userId': _auth.currentUser?.uid,
      });
    } catch (e) {
      print('Error logging security event: $e');
    }
  }

  // Deactivate user account (admin only)
  Future<void> deactivateUser(String uid) async {
    if (!await isAdmin()) {
      throw Exception('Unauthorized: Admin access required');
    }

    try {
      await _firestore.collection('users').doc(uid).update({
        'isActive': false,
      });
    } catch (e) {
      throw Exception('Failed to deactivate user: $e');
    }
  }
}