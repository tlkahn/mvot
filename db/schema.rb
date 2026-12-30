# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_30_145307) do
  create_table "items", force: :cascade do |t|
    t.bigint "original_id", null: false
    t.integer "seq", null: false
    t.text "form", null: false
    t.text "lemma", null: false
    t.string "pos", null: false
    t.string "gram", null: false
    t.text "gloss", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "iast"
    t.text "notes"
    t.text "sharada"
    t.index ["created_at"], name: "index_items_on_created_at"
    t.index ["form"], name: "index_items_on_form_btree"
    t.index ["lemma"], name: "index_items_on_lemma_btree"
    t.index ["original_id", "seq"], name: "index_items_on_original_id_and_seq", unique: true
    t.index ["original_id"], name: "index_items_on_original_id"
    t.index ["pos"], name: "index_items_on_pos"
  end

  create_table "lacunae", force: :cascade do |t|
    t.bigint "line_id", null: false
    t.bigint "manuscript_id", null: false
    t.string "start_locus", null: false
    t.string "end_locus"
    t.string "position_modifier"
    t.json "corrupt_segments", default: [], null: false
    t.text "raw_note", null: false
    t.string "note_fingerprint", null: false
    t.boolean "stale", default: false, null: false
    t.datetime "last_synced_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["line_id", "manuscript_id", "note_fingerprint"], name: "idx_lacunae_unique_note", unique: true
    t.index ["line_id"], name: "index_lacunae_on_line_id"
    t.index ["manuscript_id"], name: "index_lacunae_on_manuscript_id"
    t.index ["stale"], name: "index_lacunae_on_stale"
    t.index ["start_locus"], name: "index_lacunae_on_start_locus"
  end

  create_table "lemmas", force: :cascade do |t|
    t.text "lemma", null: false
    t.text "iast"
    t.text "definition_html", null: false
    t.json "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "sharada"
    t.index ["lemma"], name: "index_lemmas_on_lemma_unique", unique: true
  end

  create_table "lines", force: :cascade do |t|
    t.string "locus"
    t.text "raw_line", null: false
    t.text "translation_en"
    t.json "meta", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "work_id", null: false
    t.integer "originals_count", default: 0, null: false
    t.text "iast"
    t.text "critical_apparatus"
    t.json "critical_apparatus_data", default: {}, null: false
    t.text "sharada"
    t.integer "translations_count", default: 0, null: false
    t.json "adopted_variants", default: {}, null: false
    t.float "position"
    t.index ["created_at"], name: "index_lines_on_created_at"
    t.index ["originals_count"], name: "index_lines_on_originals_count"
    t.index ["work_id", "id"], name: "index_lines_on_work_id_and_id"
    t.index ["work_id"], name: "index_lines_on_work_id"
  end

  create_table "manuscript_line_places", force: :cascade do |t|
    t.integer "manuscript_line_id", null: false
    t.integer "line_id", null: false
    t.integer "position", null: false
    t.index ["line_id"], name: "index_manuscript_line_places_on_line_id"
    t.index ["manuscript_line_id", "line_id"], name: "index_manuscript_line_places_on_manuscript_line_id_and_line_id", unique: true
  end

  create_table "manuscript_lines", force: :cascade do |t|
    t.integer "manuscript_page_id", null: false
    t.string "key", null: false
    t.integer "position", null: false
    t.json "outline", null: false
    t.string "crop_sha256", null: false
    t.text "machine_reading"
    t.text "editor_reading"
    t.boolean "checked", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["manuscript_page_id", "key"], name: "index_manuscript_lines_on_manuscript_page_id_and_key", unique: true
  end

  create_table "manuscript_pages", force: :cascade do |t|
    t.integer "manuscript_id", null: false
    t.integer "number", null: false
    t.string "image", null: false
    t.integer "width", null: false
    t.integer "height", null: false
    t.integer "rotation", default: 0, null: false
    t.integer "duplicate_of"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["image"], name: "index_manuscript_pages_on_image"
    t.index ["manuscript_id", "number"], name: "index_manuscript_pages_on_manuscript_id_and_number", unique: true
  end

  create_table "manuscripts", force: :cascade do |t|
    t.bigint "work_id", null: false
    t.string "title"
    t.integer "folios_count"
    t.integer "pages_count"
    t.string "completeness"
    t.string "condition"
    t.string "material"
    t.json "identifiers", default: {}
    t.json "physical_attributes", default: {}
    t.json "institution_info", default: {}
    t.json "content_notes", default: {}
    t.json "preservation_notes", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["work_id"], name: "index_manuscripts_on_work_id"
  end

  create_table "originals", force: :cascade do |t|
    t.bigint "line_id", null: false
    t.text "original", null: false
    t.integer "seq", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "items_count", default: 0, null: false
    t.index ["created_at"], name: "index_originals_on_created_at"
    t.index ["items_count"], name: "index_originals_on_items_count"
    t.index ["line_id", "seq"], name: "index_originals_on_line_id_and_seq", unique: true
    t.index ["line_id"], name: "index_originals_on_line_id"
  end

  create_table "readings", force: :cascade do |t|
    t.bigint "manuscript_id", null: false
    t.bigint "line_id", null: false
    t.text "lemma_text", null: false
    t.text "reading_text", null: false
    t.integer "lemma_occurrence"
    t.string "certainty", default: "certain", null: false
    t.string "witness_type", default: "primary", null: false
    t.string "folio_reference"
    t.json "scripts", default: {}
    t.json "lemma_context", default: {}
    t.json "textual_features", default: {}
    t.json "apparatus_notes", default: {}
    t.json "collation_data", default: {}
    t.json "images", default: {}
    t.json "pdf_link", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "editorial_notes"
    t.index ["certainty"], name: "index_readings_on_certainty"
    t.index ["line_id", "lemma_text", "lemma_occurrence", "manuscript_id"], name: "index_readings_on_line_lemma_occurrence_ms"
    t.index ["line_id"], name: "index_readings_on_line_id"
    t.index ["manuscript_id", "line_id"], name: "index_readings_on_manuscript_id_and_line_id"
    t.index ["manuscript_id"], name: "index_readings_on_manuscript_id"
    t.index ["witness_type"], name: "index_readings_on_witness_type"
  end

  create_table "sanskrit_fragments", force: :cascade do |t|
    t.text "text", null: false
    t.string "text_hash", null: false
    t.json "analysis_data", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "devanagari"
    t.text "iast"
    t.text "sharada"
    t.string "detected_script"
    t.index ["text_hash"], name: "index_sanskrit_fragments_on_text_hash", unique: true
  end

  create_table "translation_works", force: :cascade do |t|
    t.string "language", null: false
    t.string "translator"
    t.string "publication"
    t.integer "importance", default: 0
    t.json "meta", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "work_id"
    t.index ["importance"], name: "index_translation_works_on_importance"
    t.index ["language"], name: "index_translation_works_on_language"
    t.index ["work_id", "language"], name: "index_translation_works_on_work_id_and_language"
    t.index ["work_id"], name: "index_translation_works_on_work_id"
  end

  create_table "translations", force: :cascade do |t|
    t.bigint "line_id", null: false
    t.text "content", null: false
    t.integer "display_order", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "translation_work_id"
    t.index ["line_id", "display_order"], name: "index_translations_on_line_id_and_display_order"
    t.index ["line_id"], name: "index_translations_on_line_id"
    t.index ["translation_work_id", "line_id"], name: "index_translations_on_translation_work_id_and_line_id"
    t.index ["translation_work_id"], name: "index_translations_on_translation_work_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  create_table "version_comments", force: :cascade do |t|
    t.bigint "version_id", null: false
    t.bigint "user_id"
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_version_comments_on_user_id"
    t.index ["version_id", "created_at"], name: "index_version_comments_on_version_id_and_created_at"
    t.index ["version_id"], name: "index_version_comments_on_version_id"
  end

  create_table "versions", force: :cascade do |t|
    t.string "versionable_type", null: false
    t.bigint "versionable_id", null: false
    t.bigint "user_id"
    t.string "event", null: false
    t.json "changes_data", default: {}, null: false
    t.json "object_snapshot", default: {}
    t.boolean "reviewed", default: false, null: false
    t.datetime "reviewed_at"
    t.bigint "reviewed_by_id"
    t.datetime "created_at", null: false
    t.datetime "discarded_at"
    t.index ["discarded_at"], name: "index_versions_on_discarded_at"
    t.index ["reviewed", "created_at"], name: "index_versions_on_reviewed_and_created_at"
    t.index ["reviewed_by_id"], name: "index_versions_on_reviewed_by_id"
    t.index ["user_id"], name: "index_versions_on_user_id"
    t.index ["versionable_type", "versionable_id", "created_at"], name: "index_versions_on_versionable_and_created_at"
    t.index ["versionable_type", "versionable_id"], name: "index_versions_on_versionable"
  end

  create_table "works", force: :cascade do |t|
    t.string "name"
    t.string "slug"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "lines_count", default: 0, null: false
    t.string "category"
    t.string "subcategory"
    t.json "meta", default: {}, null: false
    t.integer "visibility", default: 0, null: false
    t.bigint "vulgate_manuscript_id"
    t.bigint "user_id"
    t.index ["category", "subcategory"], name: "index_works_on_category_and_subcategory"
    t.index ["category"], name: "index_works_on_category"
    t.index ["lines_count"], name: "index_works_on_lines_count"
    t.index ["slug"], name: "index_works_on_slug", unique: true
    t.index ["user_id"], name: "index_works_on_user_id"
    t.index ["vulgate_manuscript_id"], name: "index_works_on_vulgate_manuscript_id"
  end

  add_foreign_key "items", "originals", on_delete: :cascade
  add_foreign_key "lacunae", "lines"
  add_foreign_key "lacunae", "manuscripts"
  add_foreign_key "lines", "works"
  add_foreign_key "manuscript_line_places", "lines", on_delete: :cascade
  add_foreign_key "manuscript_line_places", "manuscript_lines", on_delete: :cascade
  add_foreign_key "manuscript_lines", "manuscript_pages", on_delete: :cascade
  add_foreign_key "manuscript_pages", "manuscripts", on_delete: :cascade
  add_foreign_key "manuscripts", "works"
  add_foreign_key "originals", "lines", on_delete: :cascade
  add_foreign_key "readings", "lines"
  add_foreign_key "readings", "manuscripts"
  add_foreign_key "translation_works", "works"
  add_foreign_key "translations", "lines"
  add_foreign_key "translations", "translation_works"
  add_foreign_key "version_comments", "users"
  add_foreign_key "version_comments", "versions"
  add_foreign_key "versions", "users"
  add_foreign_key "versions", "users", column: "reviewed_by_id"
  add_foreign_key "works", "manuscripts", column: "vulgate_manuscript_id"
  add_foreign_key "works", "users"
end
