class CreateLacunae < ActiveRecord::Migration[8.0]
  def change
    create_table :lacunae do |t|
      t.references :line, null: false, foreign_key: true, index: true
      t.references :manuscript, null: false, foreign_key: true, index: true

      # Locus information
      t.string :start_locus, null: false        # e.g., "1.4d", "1.14c"
      t.string :end_locus                        # e.g., "1.15b" (for ranges)
      t.string :position_modifier                # "post", "ante", "ad" (optional)

      # Corrupt text segments as JSONB array
      # Format: [{"pada": "a", "text": "ttvato"}, {"pada": "c", "text": "rā devo"}]
      t.jsonb :corrupt_segments, default: [], null: false

      # Original note for reference & change detection
      t.text :raw_note, null: false
      t.string :note_fingerprint, null: false   # SHA256 hash for change detection

      # Soft delete for sync
      t.boolean :stale, default: false, null: false
      t.datetime :last_synced_at, null: false

      t.timestamps
    end

    # Unique constraint to prevent duplicate notes
    add_index :lacunae, [ :line_id, :manuscript_id, :note_fingerprint ],
              unique: true,
              name: "idx_lacunae_unique_note"

    # For querying stale records
    add_index :lacunae, :stale

    # For locus-based queries
    add_index :lacunae, :start_locus
  end
end
