class RemoveObsoleteColumnsFromTranslations < ActiveRecord::Migration[8.0]
  def change
    # Remove obsolete columns now that translation metadata comes from translation_works
    remove_column :translations, :author, :string
    remove_column :translations, :source, :string
    remove_column :translations, :meta, :jsonb
    remove_column :translations, :language, :string

    # Remove the index on language since the column is being removed
    remove_index :translations, name: "index_translations_on_line_id_and_language", if_exists: true
  end
end
