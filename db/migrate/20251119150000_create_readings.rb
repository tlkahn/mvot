class CreateReadings < ActiveRecord::Migration[8.0]
  def change
    create_table :readings do |t|
      # Associations
      t.references :manuscript, null: false, foreign_key: true
      t.references :line, null: false, foreign_key: true

      # Core reading data
      t.text :lemma_text, null: false # The base text this reading varies from
      t.text :reading_text, null: false # What this manuscript actually has (the variant)
      t.integer :lemma_occurrence # Only needed when lemma_text appears multiple times (0-indexed)

      # Classification
      t.string :certainty, null: false, default: "certain"
      t.string :witness_type, null: false, default: "primary"
      t.string :folio_reference

      # JSONB fields for flexible metadata
      t.jsonb :scripts, default: {} # {iast: "...", sharada: "...", lemma_iast: "..."}
      t.jsonb :lemma_context, default: {} # Position/context info (preceding/following text)
      t.jsonb :textual_features, default: {} # TEI-style attributes (hand, resp, type)
      t.jsonb :apparatus_notes, default: {} # Editorial notes (corrections, lacunae, etc.)
      t.jsonb :collation_data, default: {} # Stemmatic relationships (agreement_group, etc.)
      t.jsonb :images, default: {} # Manuscript image links (urls, iiif_manifest)
      t.jsonb :pdf_link, default: {} # Skim deep link: {url: "skim://...", page: 1, point: [x, y]}

      t.timestamps
    end

    # Indexes
    add_index :readings, [ :line_id, :lemma_text, :lemma_occurrence, :manuscript_id ],
              name: "index_readings_on_line_lemma_occurrence_ms"
    add_index :readings, [ :manuscript_id, :line_id ]
    add_index :readings, :reading_text, using: :gin, opclass: :gin_trgm_ops
    add_index :readings, :lemma_text, using: :gin, opclass: :gin_trgm_ops
    add_index :readings, :certainty
    add_index :readings, :witness_type
    add_index :readings, :collation_data, using: :gin
  end
end
