class AddCategorizationToWorks < ActiveRecord::Migration[8.0]
  def change
    add_column :works, :category, :string
    add_column :works, :subcategory, :string
    add_column :works, :meta, :jsonb, default: {}, null: false

    add_index :works, :category
    add_index :works, [ :category, :subcategory ]
  end
end
