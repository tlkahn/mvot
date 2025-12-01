class AddAdoptedVariantsToLines < ActiveRecord::Migration[8.0]
  def change
    add_column :lines, :adopted_variants, :jsonb, default: {}, null: false
  end
end
