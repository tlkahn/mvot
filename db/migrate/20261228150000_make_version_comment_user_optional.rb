class MakeVersionCommentUserOptional < ActiveRecord::Migration[8.0]
  def change
    change_column_null :version_comments, :user_id, true
  end
end
