class AddIastToLines < ActiveRecord::Migration[8.0]
  def change
    add_column :lines, :iast, :text
  end
end
