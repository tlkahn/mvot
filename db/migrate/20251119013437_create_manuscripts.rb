class CreateManuscripts < ActiveRecord::Migration[8.0]
  def change
    create_table :manuscripts do |t|
      t.references :work, null: false, foreign_key: true
      t.string :title
      t.integer :folios_count
      t.integer :pages_count
      t.string :completeness
      t.string :condition
      t.string :material
      t.jsonb :identifiers, default: {}
      t.jsonb :physical_attributes, default: {}
      t.jsonb :institution_info, default: {}
      t.jsonb :content_notes, default: {}
      t.jsonb :preservation_notes, default: {}

      t.timestamps
    end

    # Add GIN index for JSONB identifier lookups
    add_index :manuscripts, :identifiers, using: :gin
  end
end
