class MoveNotesFromLemmasToItems < ActiveRecord::Migration[8.0]
  def change
    add_column :items, :notes, :text
    remove_column :lemmas, :notes, :text
  end
end
