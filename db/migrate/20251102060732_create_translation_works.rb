class CreateTranslationWorks < ActiveRecord::Migration[8.0]
  def change
    create_table :translation_works do |t|
      t.string :language, null: false
      t.string :translator
      t.string :publication
      t.integer :importance, default: 0
      t.jsonb :meta, default: {}, null: false

      t.timestamps
    end

    add_index :translation_works, :language
    add_index :translation_works, :importance
  end
end
