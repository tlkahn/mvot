class CreateLines < ActiveRecord::Migration[8.0]
  def change
    create_table :lines do |t|
      t.string :work, null: false
      t.string :locus
      t.text   :raw_line, null: false
      t.text :translation_en
      t.jsonb :meta, null: false, default: {}

      t.timestamps
    end
  end
end
