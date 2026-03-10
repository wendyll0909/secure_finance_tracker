
# Secure Finance Tracker

A secure personal finance management application built with Flutter and Firebase, demonstrating secure coding practices and comprehensive security features.

## Features

### Security Features
- ✅ Secure authentication with Firebase Auth
- ✅ Password hashing (bcrypt)
- ✅ Account lockout after 5 failed attempts
- ✅ Session management
- ✅ Role-based access control (User/Admin)
- ✅ Input validation and sanitization
- ✅ XSS prevention
- ✅ SQL injection protection (Firestore)
- ✅ Data encryption at rest and in transit
- ✅ Comprehensive logging
- ✅ Security event monitoring

### Application Features
- ✅ User registration and login
- ✅ Transaction management (add/edit/delete)
- ✅ Income/expense tracking
- ✅ Dashboard with statistics
- ✅ Category-based analytics
- ✅ Admin panel for user management
- ✅ Activity logging

## Technology Stack

- **Frontend**: Flutter (Dart)
- **Backend**: Firebase (Auth, Firestore)
- **Security**: bcrypt, TLS 1.3, Firestore Security Rules
- **Storage**: FlutterSecureStorage (local), Firebase (cloud)
- **Testing**: Flutter Test, Manual Testing
- **Code Quality**: Dart Analyzer, SonarLint, Dart Code Metrics

## Project Structure
lib/
├── models/ # Data models
│ ├── user_model.dart
│ └── transaction_model.dart
├── screens/ # UI screens
│ ├── splash_screen.dart
│ ├── login_screen.dart
│ ├── signup_screen.dart
│ ├── home_screen.dart
│ ├── dashboard_screen.dart
│ ├── add_transaction_screen.dart
│ ├── transaction_list_screen.dart
│ ├── profile_screen.dart
│ └── admin_panel_screen.dart
├── services/ # Business logic
│ ├── auth_service.dart
│ ├── transaction_service.dart
│ └── logging_service.dart
└── main.dart # Entry point


## Security Implementation

### Authentication
- Firebase Authentication with email/password
- Password policy enforcement (8+ chars, uppercase, number)
- Account lockout after 5 failed attempts
- Secure session storage using FlutterSecureStorage

### Authorization
- Role-based access control (User/Admin)
- Firestore security rules for data access
- Route guards for protected screens
- Data isolation between users

### Data Protection
- Passwords hashed via Firebase Auth
- Data encrypted in transit (TLS 1.3)
- Local storage encrypted
- No hardcoded credentials

### Input Validation
- All forms validated client-side
- Input sanitization for XSS prevention
- Data type validation
- Length and format checks

### Logging
- Login attempts logged
- Transaction activities logged
- Security events monitored
- Admin access audited

## Installation

### Prerequisites
- Flutter SDK (3.x)
- Firebase account
- Android Studio / VS Code

### Setup Instructions
1. Clone Repo
 bash
git clone https://github.com/yourusername/secure-finance-tracker.git
cd secure-finance-tracker

2. Install dependencies

flutter pub get

3. Configure Firebase

Create a Firebase project
Enable Email/Password authentication
Enable Firestore Database
Download google-services.json for Android
Place in android/app/

4. Generate Firebase options

flutterfire configure

5. Run the app

flutter run

Testing

Run Tests
# Run all tests
flutter test

# Run specific test file
flutter test test/auth_test.dart

Manual Test Cases
See TESTING_REPORT.md for comprehensive test cases.

Code Quality
Static Analysis

# Run Dart analyzer
flutter analyze

# Run Dart Code Metrics
flutter pub run dart_code_metrics:metrics lib

Audit Results
See CODE_AUDIT_REPORT.md for detailed audit results.

Security Policies
Detailed security policies available in SECURITY_POLICIES.md:

Password Policy

Login Attempt Policy

Data Encryption Policy

Access Control Policy

Input Validation Policy

Logging and Monitoring Policy

Backup and Recovery Policy

Incident Response Plan

Firebase Security Rules
See FIREBASE_RULES.md for complete security rules documentation.

Deployment
Build APK
# Debug build
flutter build apk --debug

# Release build
flutter build apk --release
Build App Bundle (Play Store)
flutter build appbundle

License
This project is licensed under the MIT License - see LICENSE file.

Acknowledgments
Flutter team for excellent framework

Firebase for secure backend services

Open source community for security tools

Contact
For security issues, please contact: security@example.com