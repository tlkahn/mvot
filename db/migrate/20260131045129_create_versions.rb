class CreateVersions < ActiveRecord::Migration[8.0]
  def change
    create_table :versions do |t|
      t.references :versionable, polymorphic: true, null: false
      t.references :user, foreign_key: true, null: true
      t.string :event, null: false
      t.jsonb :changes_data, null: false, default: {}
      t.jsonb :object_snapshot, default: {}
      t.boolean :reviewed, null: false, default: false
      t.datetime :reviewed_at
      t.references :reviewed_by, foreign_key: { to_table: :users }
      t.datetime :created_at, null: false
    end

    add_index :versions, [ :versionable_type, :versionable_id, :created_at ],
              name: "index_versions_on_versionable_and_created_at"
    add_index :versions, [ :reviewed, :created_at ],
              name: "index_versions_on_reviewed_and_created_at"
  end
end
