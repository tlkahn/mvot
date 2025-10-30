class MarkExistingUsersAsVerified < ActiveRecord::Migration[8.0]
  def up
    # Mark all existing users as email verified
    # This is safe because this migration only runs once during the rollout
    # of the email verification feature, and we trust existing users
    User.update_all(email_verified: true)
  end

  def down
    # No need to revert, as we're not changing the verification status back
  end
end
