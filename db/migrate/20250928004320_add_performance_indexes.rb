class AddPerformanceIndexes < ActiveRecord::Migration[8.0]
  def change
    # Composite index for common queries that filter by work_id and order by id
    add_index :lines, [ :work_id, :id ], name: "index_lines_on_work_id_and_id"

    # Index for created_at timestamps (useful for temporal queries and ordering)
    add_index :lines, :created_at
    add_index :originals, :created_at
    add_index :items, :created_at

    # Index on items.lemma for exact lookups (complement to existing gin index for fuzzy search)
    add_index :items, :lemma, name: "index_items_on_lemma_btree"

    # Index on items.form for exact lookups (complement to existing gin index)
    add_index :items, :form, name: "index_items_on_form_btree"

    # Composite index for items by pos (part of speech) queries
    add_index :items, :pos
  end
end
