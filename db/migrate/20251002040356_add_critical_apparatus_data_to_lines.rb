class AddCriticalApparatusDataToLines < ActiveRecord::Migration[8.0]
  def change
    add_column :lines, :critical_apparatus_data, :jsonb, default: {}, null: false
    add_index :lines, :critical_apparatus_data, using: :gin
  end
end
