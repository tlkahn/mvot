class AddEditorialNotesToReadings < ActiveRecord::Migration[8.0]
  def change
    add_column :readings, :editorial_notes, :text
  end
end
