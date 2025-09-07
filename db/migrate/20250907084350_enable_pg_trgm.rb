class EnablePgTrgm < ActiveRecord::Migration[8.0]
  def change
    enable_extension "pg_trgm" unless extension_enabled?("pg_trgm")
    add_index :lines, :raw_line, using: :gin, opclass: :gin_trgm_ops
    add_index :items, :form,     using: :gin, opclass: :gin_trgm_ops
    add_index :items, :lemma,    using: :gin, opclass: :gin_trgm_ops
  end
end
