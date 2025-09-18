class CreateLemmas < ActiveRecord::Migration[8.0]
  def change
    enable_extension "pg_trgm" unless extension_enabled?("pg_trgm")
    create_table :lemmas do |t|
      # If you want case-insensitive unique keys, switch to: t.citext :lemma, null: false
      t.text   :lemma,           null: false
      t.text   :iast
      t.text   :definition_html, null: false   # long scraped HTML (Postgres TEXT is effectively unbounded)
      t.jsonb  :metadata, null: false, default: {}  # flexible extra fields (sources, flags, etc.)
      t.text   :notes
      t.timestamps
    end

    # Main key for lookups:
    add_index :lemmas, :lemma, unique: true, name: "index_lemmas_on_lemma_unique"

    # Fast fuzzy lookups (trigram):
    add_index :lemmas, :lemma, using: :gin, opclass: :gin_trgm_ops, name: "index_lemmas_on_lemma_trgm"
    add_index :lemmas, :iast,  using: :gin, opclass: :gin_trgm_ops, name: "index_lemmas_on_iast_trgm"

  end
end
