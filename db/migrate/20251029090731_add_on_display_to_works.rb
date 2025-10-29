class AddOnDisplayToWorks < ActiveRecord::Migration[8.0]
  def change
    add_column :works, :on_display, :boolean, default: true, null: false
  end
end
