class AddPositionToLines < ActiveRecord::Migration[8.0]
  # Only for lines added between existing ones, for example 1955.5. Empty means the id is the position.
  def change
    add_column :lines, :position, :float
  end
end
