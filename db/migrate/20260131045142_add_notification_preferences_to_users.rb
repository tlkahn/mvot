class AddNotificationPreferencesToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :edit_notification_preference, :string, default: "immediate"
    add_column :users, :last_edit_digest_sent_at, :datetime
  end
end
