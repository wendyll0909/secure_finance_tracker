# Security Policies Documentation  
**Secure Finance Tracker**  
**Version:** 1.0  
**Last Updated:** March 11, 2026

## 1. Password Policy

### Requirements
- Minimum length: 8 characters
- Must contain at least one uppercase letter (A-Z)
- Must contain at least one number (0-9)
- Must contain at least one special character (!@#$%^&*)
- Maximum length: 128 characters
- Password expires: 90 days (enforced server-side where possible)
- Password history: Reuse of last 5 passwords prohibited (server-side recommended)

### Implementation
**Client-side (Flutter forms):**

```dart
// In login_screen.dart & signup_screen.dart
final passwordRegex = RegExp(
  r'^(?=.*[A-Z])(?=.*[0-9])(?=.*[!@#$$   %^&*])[a-zA-Z0-9!@#   $$%^&*]{8,128}$',
);

String? validatePassword(String? value) {
  if (value == null || value.isEmpty) {
    return 'Please enter a password';
  }
  if (!passwordRegex.hasMatch(value)) {
    return 'Password must be 8–128 characters long and include:\n'
           '• At least one uppercase letter\n'
           '• At least one number\n'
           '• At least one special character (!@#$%^&*)';
  }
  return null;
}

2. Login Attempt Policy

Account Lockout
 Maximum failed attempts: 5
 Lockout duration: 30 minutes
 Scope: Per email/account
 Admin override: Manual unlock possible via admin panel

Session Management
 Inactivity timeout: 30 minutes
 Maximum concurrent sessions: 1 (single active device)
 Token storage: flutter_secure_storage
 Invalidation triggers: password change, explicit sign-out, admin deactivation

Implementation Notes

Failed attempts tracked in secure storage: failed_attempts_<email> and locked_<email>
Reset on successful login via resetFailedAttempts()
Current implementation is client-side only → production recommendation: move lock state to Firestore + Cloud Function for cross-device enforcement

3. Data Encryption Policy

Data at Rest
 Passwords: Automatically hashed by Firebase Authentication (bcrypt)
 Sensitive user & transaction data: Firestore encryption at rest (Google-managed)
 Local tokens & counters: Encrypted via flutter_secure_storage

Data in Transit
 All communication: TLS 1.3 (enforced by Firebase SDK)
 Firebase SDK: End-to-end encrypted connections
 No sensitive data sent in plaintext

4. Access Control Policy

Role-Based Access Control (RBAC)
Role	  Permissions
Guest	  View public pages only
User	  CRUD own transactions, view own profile
Admin	  Manage users, view all transactions, view logs, system configuration

Principle of Least Privilege
 Users only have access to their own data
 Admin privileges only granted when necessary
 All access attempts are logged

5. Input Validation Policy

Validation Rules
 All user inputs must be validated on client and server
 Maximum input lengths enforced
 SQL injection prevention via parameterized queries
 XSS prevention via input sanitization
 File uploads restricted by type and size

Sanitization Methods
 HTML escaping for text fields
 Remove special characters where not needed
 Use Firebase Firestore which automatically sanitizes queries

6. Logging and Monitoring Policy

Logged Events
 Successful logins
 Failed login attempts
 Password changes
 Account lockouts
 Transaction creation/update/deletion
 Admin actions (role changes, user deactivation)
 System errors

Log Format
{
  "timestamp": "ISO 8601",
  "eventType": "string",
  "severity": "INFO|WARNING|CRITICAL",
  "userId": "string",
  "userEmail": "string",
  "action": "string",
  "resourceType": "string",
  "resourceId": "string",
  "details": "object",
  "ipAddress": "string"
}
Log Retention
 Activity logs: 90 days
 Security logs: 1 year
 Error logs: 30 days
 Audit trail: Permanent for compliance

7. Backup and Recovery Policy

Backup Schedule
 Full database backup: Daily at 02:00 AM
 Incremental backup: Every 6 hours
 Test restoration: Monthly

Backup Storage
 Encrypted backups stored in separate region
 3-2-1 backup rule: 3 copies, 2 different media, 1 off-site
 Retention period: 30 days for daily, 1 year for monthly

Recovery Procedures
 1.Incident detection triggers alert
 2.Security team assesses impact
 3.Restore from last clean backup
 4.Verify data integrity
 5.Resume operations
 6.Post-incident analysis

 8. Incident Response Plan

Detection
 Automated monitoring alerts
 User reports
 Anomaly detection

Classification
 CRITICAL: Data breach, unauthorized access
 HIGH: Multiple failed attempts, suspicious activity
 MEDIUM: Single failed attempt, policy violations
 LOW: Informational events

Response Steps
 Identify: Confirm incident and scope
 Contain: Isolate affected systems
 Eradicate: Remove threat
 Recover: Restore from backup
 Learn: Update policies and prevention

Communication Plan
 Internal: Security team notified within 15 minutes
 Management: Initial report within 1 hour
 Users: Notified if data affected (within 24 hours)
 Regulatory: Comply with applicable laws