class CreateTranslations < ActiveRecord::Migration[8.0]
  def change
    create_table :translations do |t|
      t.references :line, null: false, foreign_key: true
      t.text :content, null: false
      t.string :language, null: false, default: 'en'
      t.string :author
      t.string :source
      t.jsonb :meta, default: {}, null: false
      t.integer :display_order, default: 0

      t.timestamps
    end

    add_index :translations, [ :line_id, :language ]
    add_index :translations, [ :line_id, :display_order ]

    # Add counter cache to lines table
    add_column :lines, :translations_count, :integer, default: 0, null: false
  end
end
