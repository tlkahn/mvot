class AddIastToItems < ActiveRecord::Migration[8.0]
  def change
    add_column :items, :iast, :text
  end
end
