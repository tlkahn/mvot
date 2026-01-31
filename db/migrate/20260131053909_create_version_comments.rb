class CreateVersionComments < ActiveRecord::Migration[8.0]
  def change
    create_table :version_comments do |t|
      t.references :version, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.text :body, null: false

      t.timestamps
    end

    add_index :version_comments, [ :version_id, :created_at ]
  end
end
