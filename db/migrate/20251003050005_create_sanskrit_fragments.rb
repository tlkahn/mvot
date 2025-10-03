class CreateSanskritFragments < ActiveRecord::Migration[8.0]
  def change
    create_table :sanskrit_fragments do |t|
      t.text :text, null: false
      t.string :text_hash, null: false
      t.jsonb :analysis_data, default: {}, null: false

      t.timestamps
    end
    add_index :sanskrit_fragments, :text_hash, unique: true
    add_index :sanskrit_fragments, :analysis_data, using: :gin
  end
end
