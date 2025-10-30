class ChangeWorkVisibility < ActiveRecord::Migration[8.0]
  def up
    # Add visibility column as integer for enum
    add_column :works, :visibility, :integer, default: 0, null: false

    # Migrate existing data: on_display true -> free (0), false -> hidden (2)
    execute <<-SQL
      UPDATE works SET visibility = CASE WHEN on_display THEN 0 ELSE 2 END
    SQL

    # Remove old on_display column
    remove_column :works, :on_display
  end

  def down
    # Add back on_display column
    add_column :works, :on_display, :boolean, default: true, null: false

    # Migrate data back: free (0) -> true, premium (1) -> false, hidden (2) -> false
    execute <<-SQL
      UPDATE works SET on_display = CASE WHEN visibility = 0 THEN true ELSE false END
    SQL

    # Remove visibility column
    remove_column :works, :visibility
  end
end
