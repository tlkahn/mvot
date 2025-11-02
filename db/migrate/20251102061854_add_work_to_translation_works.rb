class AddWorkToTranslationWorks < ActiveRecord::Migration[8.0]
  def change
    add_reference :translation_works, :work, null: true, foreign_key: true
    add_index :translation_works, [ :work_id, :language ]
  end
end
