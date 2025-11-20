class RemoveUnusedCharPositionsFromOriginals < ActiveRecord::Migration[8.0]
  def change
    remove_column :originals, :start_char, :integer
    remove_column :originals, :end_char, :integer
  end
end
