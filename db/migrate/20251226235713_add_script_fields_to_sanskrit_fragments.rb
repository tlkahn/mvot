class AddScriptFieldsToSanskritFragments < ActiveRecord::Migration[8.0]
  def change
    add_column :sanskrit_fragments, :devanagari, :text
    add_column :sanskrit_fragments, :iast, :text
    add_column :sanskrit_fragments, :sharada, :text
    add_column :sanskrit_fragments, :detected_script, :string
  end
end
