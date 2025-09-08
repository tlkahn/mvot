class CreateItems < ActiveRecord::Migration[8.0]
  def change
    create_table :items do |t|
      t.references :original, null: false, foreign_key: { on_delete: :cascade }
      t.integer :seq,   null: false
      t.text    :form,  null: false   # padaccheda surface (sandhi-preserved)
      t.text    :lemma, null: false   # de-sandhied normalized stem
      t.string  :pos,   null: false
      t.string  :gram,  null: false
      t.text    :gloss, null: false
      t.index [ :original_id, :seq ], unique: true

      t.timestamps
    end
  end
end
