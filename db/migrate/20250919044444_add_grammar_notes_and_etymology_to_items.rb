class AddGrammarNotesAndEtymologyToItems < ActiveRecord::Migration[8.0]
  def change
    add_column :items, :grammar_notes, :text
    add_column :items, :etymology, :text
  end
end
