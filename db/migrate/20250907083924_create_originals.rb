class CreateOriginals < ActiveRecord::Migration[8.0]
  def change
    create_table :originals do |t|
      t.references :line, null: false, foreign_key: { on_delete: :cascade }
      t.text    :original, null: false
      t.integer :seq, null: false
      t.integer :start_char
      t.integer :end_char
      t.index [ :line_id, :seq ], unique: true

      t.timestamps
    end
  end
end
