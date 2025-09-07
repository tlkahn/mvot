class AddWorkRefToLines < ActiveRecord::Migration[8.0]
  def up
    add_reference :lines, :work, null: true, foreign_key: true

    if column_exists?(:lines, :work)
      execute <<~SQL
        INSERT INTO works (name, slug, created_at, updated_at)
        SELECT DISTINCT work, regexp_replace(lower(work), '[^a-z0-9]+', '-', 'g'), NOW(), NOW()
        FROM lines WHERE work IS NOT NULL AND work <> '';
      SQL
      execute <<~SQL
        UPDATE lines l
        SET work_id = w.id
        FROM works w
        WHERE w.name = l.work;
      SQL
    end

    change_column_null :lines, :work_id, false

    # optional: drop old string column
    remove_column :lines, :work, :string if column_exists?(:lines, :work)
  end

  def down
    add_column :lines, :work, :string unless column_exists?(:lines, :work)
    if column_exists?(:lines, :work_id)
      execute <<~SQL
        UPDATE lines l
        SET work = w.name
        FROM works w
        WHERE l.work_id = w.id;
      SQL
    end
    remove_reference :lines, :work, foreign_key: true
    drop_table :works
  end
end
