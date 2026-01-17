# User Authentication & Management

This document describes the user authentication and management system for MVOT.

## Overview

MVOT uses a custom authentication system built with Rails' `has_secure_password` and bcrypt. The system supports:

- User registration with email verification
- Login/logout sessions
- Password reset via email
- Password change (when logged in)
- Role-based access control (RBAC)
- Admin user management
- Work ownership

## User Roles

Users have one of four roles, stored as an integer enum:

| Role | Value | Description |
|------|-------|-------------|
| `guest` | 0 | Default role for new users. Limited access. |
| `verified` | 1 | Email-verified users with standard access. |
| `premium_user` | 2 | Premium users with access to premium content. |
| `admin` | 3 | Administrators with full access to all features. |

### Role Helpers

```ruby
user.guest?        # => true/false
user.verified?     # => true/false
user.premium_user? # => true/false
user.admin?        # => true/false
```

## Authentication Flows

### Registration

1. User visits `/signup`
2. User submits email, password, and password confirmation
3. System creates user with `guest` role and `email_verified: false`
4. System generates email verification token
5. System sends verification email via `UserMailer.email_verification`
6. User is redirected to home with instructions to check email

### Email Verification

1. User clicks verification link in email (`/verify_email/:token`)
2. System validates token exists and is not expired (24-hour expiry)
3. System sets `email_verified: true` and clears token
4. User is redirected to login page

To resend verification email:
- POST to `/resend_verification` with `email` parameter

### Login

1. User visits `/login`
2. User submits email and password
3. System validates credentials and checks `email_verified: true`
4. System creates session with `session[:user_id]`
5. User is redirected to home page

**Note:** Unverified users cannot log in and will see an error message.

### Logout

1. User clicks logout (DELETE `/logout`)
2. System clears `session[:user_id]`
3. User is redirected to home page

### Password Reset (Forgot Password)

1. User visits `/password_reset`
2. User submits email address
3. System generates reset token (2-hour expiry) and sends email
4. User clicks link in email (`/password_reset/:token/edit`)
5. User submits new password and confirmation
6. System updates password and clears token
7. User is redirected to login page

**Security:** The system always shows a success message regardless of whether the email exists, to prevent email enumeration.

### Password Change (When Logged In)

1. Logged-in user visits `/password`
2. User submits current password, new password, and confirmation
3. System validates current password
4. System updates password
5. User is redirected to home page

## Authorization (RBAC)

### Controller Helpers

Available in all controllers:

```ruby
current_user   # Returns the logged-in User or nil
logged_in?     # Returns true if user is logged in
admin?         # Returns true if user is an admin

require_login! # Before action: redirects to login if not logged in
require_admin! # Before action: redirects to home if not admin
```

### View Helpers

Available in all views:

```erb
<% if logged_in? %>
  Welcome, <%= current_user.email %>
<% end %>

<% if admin? %>
  <%= link_to "Admin Panel", admin_users_path %>
<% end %>
```

### Protected Resources

The following resources require admin access for modifications:

| Controller | Admin-Only Actions |
|------------|-------------------|
| `WorksController` | new, create, edit, update, destroy, edit_all, update_all |
| `LinesController` | new, create, edit, update, destroy, ingest, adopt_variant, unadopt_variant |
| `ManuscriptsController` | new, create, edit, update, destroy |
| `ReadingsController` | new, create, edit, update, destroy, generate_editorial_notes |
| `ItemsController` | new, create, edit, update, destroy |
| `OriginalsController` | new, create, edit, update, destroy |
| `TranslationWorksController` | new, create, edit, update, destroy |
| `Admin::MarkdownImportsController` | all actions |
| `Admin::TransliterationsController` | all actions |
| `Admin::UsersController` | all actions |

## Admin User Management

Admins can manage users at `/admin/users`:

- **View all users**: List with email, role, verification status, and creation date
- **Edit user**: Change role and email verification status
- **Reset password**: Trigger password reset email for any user

### Routes

```
GET    /admin/users              # List all users
GET    /admin/users/:id/edit     # Edit user form
PATCH  /admin/users/:id          # Update user
POST   /admin/users/:id/reset_password  # Send password reset email
```

## Work Ownership

Works can optionally belong to a user:

```ruby
work.user          # => User or nil
user.works         # => Collection of works owned by user
```

When a work is created by a logged-in user, it is automatically assigned to that user:

```ruby
# In WorksController#create
@work.user = current_user
```

## Routes Reference

### Authentication Routes

```
GET    /login                    # Login form
POST   /login                    # Create session
DELETE /logout                   # Destroy session

GET    /signup                   # Registration form
POST   /signup                   # Create user

GET    /verify_email/:token      # Verify email
POST   /resend_verification      # Resend verification email

GET    /password_reset           # Request password reset form
POST   /password_reset           # Send password reset email
GET    /password_reset/:token/edit  # New password form
PATCH  /password_reset/:token/edit  # Update password

GET    /password                 # Change password form (requires login)
PATCH  /password                 # Update password (requires login)
```

### Admin Routes

```
GET    /admin/users              # List users
GET    /admin/users/:id/edit     # Edit user
PATCH  /admin/users/:id          # Update user
POST   /admin/users/:id/reset_password  # Reset user password
```

## User Model

### Schema

```ruby
create_table :users do |t|
  t.string :email, null: false
  t.string :password_digest, null: false
  t.integer :role, default: 0  # guest
  t.boolean :email_verified, default: false
  t.string :email_verification_token
  t.datetime :email_verification_sent_at
  t.string :reset_password_token
  t.datetime :reset_password_sent_at
  t.timestamps
end
```

### Validations

- Email: required, unique, valid email format
- Password: minimum 6 characters (only validated when present)
- Email is normalized to lowercase and stripped of whitespace

### Methods

```ruby
# Password reset
user.generate_password_reset_token!  # Generates token and sets timestamp
user.password_reset_expired?         # True if token is nil or > 2 hours old

# Email verification
user.generate_email_verification_token!  # Generates token and sets timestamp
user.email_verification_expired?         # True if token is nil or > 24 hours old
user.verify_email!                       # Sets email_verified and clears token
```

## Email Templates

### Email Verification

Sent when user registers. Contains:
- Greeting with user's email
- Verification link
- 24-hour expiry notice

### Password Reset

Sent when user requests password reset. Contains:
- Greeting with user's email
- Password reset link
- 2-hour expiry notice
- Notice that email can be ignored if not requested

## Security Considerations

### CSRF Protection

All forms include CSRF tokens. The application uses Rails' default CSRF protection.

### Password Storage

Passwords are hashed using bcrypt via `has_secure_password`.

### Token Security

- Tokens are generated using `SecureRandom.urlsafe_base64(32)` (256 bits)
- Tokens have time-based expiry (2 hours for password reset, 24 hours for email verification)
- Tokens are cleared after successful use

### Email Enumeration Prevention

- Password reset always shows success message regardless of email existence
- Resend verification for non-existent emails shows success message

### Session Security

- Sessions use Rails' default signed and encrypted cookies
- Session is cleared on logout

## Testing

Run authentication tests:

```bash
# All auth-related tests
bin/rails test test/models/user_test.rb \
  test/controllers/sessions_controller_test.rb \
  test/controllers/registrations_controller_test.rb \
  test/controllers/email_verifications_controller_test.rb \
  test/controllers/password_resets_controller_test.rb \
  test/controllers/passwords_controller_test.rb \
  test/controllers/admin/users_controller_test.rb \
  test/mailers/user_mailer_test.rb

# Just user model tests
bin/rails test test/models/user_test.rb

# Just controller tests
bin/rails test test/controllers/sessions_controller_test.rb
```

### Test Fixtures

Test users are defined in `test/fixtures/users.yml`:

| Fixture | Email | Role | Verified |
|---------|-------|------|----------|
| `admin` | admin@example.com | admin | Yes |
| `verified_user` | verified@example.com | verified | Yes |
| `premium_user` | premium@example.com | premium_user | Yes |
| `unverified_user` | unverified@example.com | guest | No |
| `password_reset_user` | reset@example.com | verified | Yes |
| `expired_reset_user` | expired_reset@example.com | verified | Yes |
| `expired_verification_user` | expired_verification@example.com | guest | No |

All test users have password: `password123`

## Configuration

### Email Configuration

Configure Action Mailer in `config/environments/*.rb`:

```ruby
config.action_mailer.default_url_options = { host: 'your-domain.com' }
config.action_mailer.delivery_method = :smtp
# ... SMTP settings
```

The default sender is configured in `app/mailers/application_mailer.rb`:

```ruby
default from: "noreply@mvot.app"
```

## Troubleshooting

### User can't log in

1. Check if email is verified: `User.find_by(email: 'user@example.com').email_verified?`
2. Check if password is correct
3. Check for typos in email (emails are case-insensitive)

### Password reset email not received

1. Check spam folder
2. Verify email configuration in environment
3. Check `User.find_by(email: 'user@example.com').reset_password_token` exists

### Creating an admin user

Via Rails console:

```ruby
User.create!(
  email: 'admin@example.com',
  password: 'secure_password',
  password_confirmation: 'secure_password',
  role: :admin,
  email_verified: true
)
```

Or promote an existing user:

```ruby
User.find_by(email: 'user@example.com').update!(role: :admin)
```
