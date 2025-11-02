class AddTranslationWorkToTranslations < ActiveRecord::Migration[8.0]
  def change
    add_reference :translations, :translation_work, null: true, foreign_key: true
    add_index :translations, [ :translation_work_id, :line_id ]
  end
end
