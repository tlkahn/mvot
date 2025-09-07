class CreateWorks < ActiveRecord::Migration[8.0]
  def change
    create_table :works do |t|
      t.string :name
      t.string :slug

      t.timestamps
    end
    add_index :works, :slug, unique: true
  end
end
