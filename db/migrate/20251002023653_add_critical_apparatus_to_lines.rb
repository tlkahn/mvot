class AddCriticalApparatusToLines < ActiveRecord::Migration[8.0]
  def change
    add_column :lines, :critical_apparatus, :text
  end
end
