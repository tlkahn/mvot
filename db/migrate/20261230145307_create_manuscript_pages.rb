# The pages of a manuscript, their lines, and the verses that each line holds, as sharada-htr writes them (#60)
class CreateManuscriptPages < ActiveRecord::Migration[8.1]
  def change
    create_table :manuscript_pages do |t|
      t.references :manuscript, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.integer :number, null: false
      t.string :image, null: false, index: true
      t.integer :width, null: false
      t.integer :height, null: false
      t.integer :rotation, null: false, default: 0
      t.integer :duplicate_of
      t.timestamps
      t.index [ :manuscript_id, :number ], unique: true
    end

    create_table :manuscript_lines do |t|
      t.references :manuscript_page, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.string :key, null: false
      t.integer :position, null: false
      t.json :outline, null: false
      t.string :crop_sha256, null: false
      t.text :machine_reading
      t.text :editor_reading
      t.boolean :checked, null: false, default: false
      t.timestamps
      t.index [ :manuscript_page_id, :key ], unique: true
    end

    create_table :manuscript_line_places do |t|
      t.references :manuscript_line, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :line, null: false, foreign_key: { on_delete: :cascade }
      t.integer :position, null: false
      t.index [ :manuscript_line_id, :line_id ], unique: true
    end
  end
end
