class AddCounterCaches < ActiveRecord::Migration[8.0]
  def change
    # Add counter cache columns
    add_column :works, :lines_count, :integer, default: 0, null: false
    add_column :lines, :originals_count, :integer, default: 0, null: false
    add_column :originals, :items_count, :integer, default: 0, null: false

    # Add indexes for counter cache columns (useful for sorting/filtering)
    add_index :works, :lines_count
    add_index :lines, :originals_count
    add_index :originals, :items_count

    # Reset counter caches for existing records
    reversible do |dir|
      dir.up do
        Work.find_each { |work| Work.reset_counters(work.id, :lines) }
        Line.find_each { |line| Line.reset_counters(line.id, :originals) }
        Original.find_each { |original| Original.reset_counters(original.id, :items) }
      end
    end
  end
end
