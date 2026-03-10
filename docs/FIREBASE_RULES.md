# Firebase Security Rules Documentation

## Firestore Rules

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Helper functions
    function isAuthenticated() {
      return request.auth != null;
    }
    
    function isAdmin() {
      return isAuthenticated() && 
        get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'admin';
    }
    
    function isOwner(userId) {
      return isAuthenticated() && request.auth.uid == userId;
    }
    
    function isActive() {
      return isAuthenticated() && 
        get(/databases/$(database)/documents/users/$(request.auth.uid)).data.isActive == true;
    }
    
    // Users collection
    match /users/{userId} {
      // Read: Users can read their own data, admins can read all
      allow read: if isAuthenticated() && 
        (request.auth.uid == userId || isAdmin());
      
      // Write: Users can write their own data, limited fields
      allow write: if isAuthenticated() && request.auth.uid == userId && isActive() && 
        request.resource.data.diff(resource.data).affectedKeys()
          .hasOnly(['displayName', 'lastLogin']);
      
      // Create: Only during signup
      allow create: if isAuthenticated() && request.auth.uid == userId;
      
      // Delete: Only admins can delete/deactivate
      allow delete: if isAdmin();
    }
    
    // Transactions collection
    match /transactions/{transaction} {
      // Read: Users read their own, admins read all
      allow read: if isAuthenticated() && isActive() && 
        (resource.data.userId == request.auth.uid || isAdmin());
      
      // Write: Users write their own, admins write all
      allow write: if isAuthenticated() && isActive() && 
        (request.resource.data.userId == request.auth.uid || isAdmin()) &&
        request.resource.data.keys().hasAll(['userId', 'title', 'amount', 'type', 'date']) &&
        request.resource.data.title.size() < 100 &&
        request.resource.data.amount > 0 &&
        request.resource.data.amount < 1000000;
      
      // Create: Users create their own
      allow create: if isAuthenticated() && isActive() && 
        request.resource.data.userId == request.auth.uid;
      
      // Delete: Users delete their own, admins delete all
      allow delete: if isAuthenticated() && 
        (resource.data.userId == request.auth.uid || isAdmin());
    }
    
    // Activity logs collection
    match /activity_logs/{log} {
      // Read: Only admins can read logs
      allow read: if isAdmin();
      
      // Write: System can write, users cannot modify
      allow write: if false;
      
      // Create: Allow authenticated users to create logs
      allow create: if isAuthenticated();
    }
    
    // Security logs collection
    match /security_logs/{log} {
      // Read: Only admins can read security logs
      allow read: if isAdmin();
      
      // Write: Only system can write
      allow write: if false;
    }
  }
}

Storage Rules (if using Firebase Storage)
service firebase.storage {
  match /b/{bucket}/o {
    match /user_avatars/{userId}/{fileName} {
      allow read: if true;
      allow write: if request.auth != null && 
        request.auth.uid == userId &&
        request.resource.size < 5 * 1024 * 1024 && // 5MB limit
        request.resource.contentType.matches('image/.*');
    }
  }
}

Security Rules Test Cases

Test Case 1: User Data Access
// Test: User can read own data
setup: {
  uid: 'user123',
  role: 'user'
}
match: /users/user123
expect: allow read

// Test: User cannot read another user's data
setup: {
  uid: 'user123',
  role: 'user'
}
match: /users/user456
expect: deny read

Test Case 2: Admin Access

// Test: Admin can read all users
setup: {
  uid: 'admin123',
  role: 'admin'
}
match: /users/user456
expect: allow read

// Test: Admin can update any transaction
setup: {
  uid: 'admin123',
  role: 'admin'
}
match: /transactions/trans789
expect: allow write

Test Case 3: Transaction Validation

// Test: Valid transaction
setup: {
  uid: 'user123',
  role: 'user'
}
match: /transactions/new
expect: allow create
data: {
  userId: 'user123',
  title: 'Groceries',
  amount: 50.00,
  type: 'expense',
  date: '2024-01-01'
}

// Test: Invalid amount
setup: {
  uid: 'user123',
  role: 'user'
}
match: /transactions/new
expect: deny create
data: {
  userId: 'user123',
  title: 'Invalid',
  amount: -10,
  type: 'expense',
  date: '2024-01-01'
}

