class AddSharadaToLinesItemsAndLemmas < ActiveRecord::Migration[8.0]
  def change
    add_column :lines, :sharada, :text
    add_column :items, :sharada, :text
    add_column :lemmas, :sharada, :text
  end
end
