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

ActiveRecord::Schema[8.0].define(version: 2026_12_24_120000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"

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
    t.index ["form"], name: "index_items_on_form", opclass: :gin_trgm_ops, using: :gin
    t.index ["form"], name: "index_items_on_form_btree"
    t.index ["lemma"], name: "index_items_on_lemma", opclass: :gin_trgm_ops, using: :gin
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
    t.jsonb "corrupt_segments", default: [], null: false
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
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "sharada"
    t.index ["iast"], name: "index_lemmas_on_iast_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["lemma"], name: "index_lemmas_on_lemma_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["lemma"], name: "index_lemmas_on_lemma_unique", unique: true
  end

  create_table "lines", force: :cascade do |t|
    t.string "locus"
    t.text "raw_line", null: false
    t.text "translation_en"
    t.jsonb "meta", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "work_id", null: false
    t.integer "originals_count", default: 0, null: false
    t.text "iast"
    t.text "critical_apparatus"
    t.jsonb "critical_apparatus_data", default: {}, null: false
    t.text "sharada"
    t.integer "translations_count", default: 0, null: false
    t.jsonb "adopted_variants", default: {}, null: false
    t.float "position"
    t.index ["created_at"], name: "index_lines_on_created_at"
    t.index ["critical_apparatus_data"], name: "index_lines_on_critical_apparatus_data", using: :gin
    t.index ["originals_count"], name: "index_lines_on_originals_count"
    t.index ["raw_line"], name: "index_lines_on_raw_line", opclass: :gin_trgm_ops, using: :gin
    t.index ["work_id", "id"], name: "index_lines_on_work_id_and_id"
    t.index ["work_id"], name: "index_lines_on_work_id"
  end

  create_table "manuscripts", force: :cascade do |t|
    t.bigint "work_id", null: false
    t.string "title"
    t.integer "folios_count"
    t.integer "pages_count"
    t.string "completeness"
    t.string "condition"
    t.string "material"
    t.jsonb "identifiers", default: {}
    t.jsonb "physical_attributes", default: {}
    t.jsonb "institution_info", default: {}
    t.jsonb "content_notes", default: {}
    t.jsonb "preservation_notes", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["identifiers"], name: "index_manuscripts_on_identifiers", using: :gin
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
    t.jsonb "scripts", default: {}
    t.jsonb "lemma_context", default: {}
    t.jsonb "textual_features", default: {}
    t.jsonb "apparatus_notes", default: {}
    t.jsonb "collation_data", default: {}
    t.jsonb "images", default: {}
    t.jsonb "pdf_link", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "editorial_notes"
    t.index ["certainty"], name: "index_readings_on_certainty"
    t.index ["collation_data"], name: "index_readings_on_collation_data", using: :gin
    t.index ["lemma_text"], name: "index_readings_on_lemma_text", opclass: :gin_trgm_ops, using: :gin
    t.index ["line_id", "lemma_text", "lemma_occurrence", "manuscript_id"], name: "index_readings_on_line_lemma_occurrence_ms"
    t.index ["line_id"], name: "index_readings_on_line_id"
    t.index ["manuscript_id", "line_id"], name: "index_readings_on_manuscript_id_and_line_id"
    t.index ["manuscript_id"], name: "index_readings_on_manuscript_id"
    t.index ["reading_text"], name: "index_readings_on_reading_text", opclass: :gin_trgm_ops, using: :gin
    t.index ["witness_type"], name: "index_readings_on_witness_type"
  end

  create_table "sanskrit_fragments", force: :cascade do |t|
    t.text "text", null: false
    t.string "text_hash", null: false
    t.jsonb "analysis_data", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "devanagari"
    t.text "iast"
    t.text "sharada"
    t.string "detected_script"
    t.index ["analysis_data"], name: "index_sanskrit_fragments_on_analysis_data", using: :gin
    t.index ["text_hash"], name: "index_sanskrit_fragments_on_text_hash", unique: true
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "translation_works", force: :cascade do |t|
    t.string "language", null: false
    t.string "translator"
    t.string "publication"
    t.integer "importance", default: 0
    t.jsonb "meta", default: {}, null: false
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
    t.string "password_digest", null: false
    t.integer "role", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.boolean "email_verified", default: false, null: false
    t.string "email_verification_token"
    t.datetime "email_verification_sent_at"
    t.string "edit_notification_preference", default: "immediate"
    t.datetime "last_edit_digest_sent_at"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["email_verification_token"], name: "index_users_on_email_verification_token", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "version_comments", force: :cascade do |t|
    t.bigint "version_id", null: false
    t.bigint "user_id", null: false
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
    t.jsonb "changes_data", default: {}, null: false
    t.jsonb "object_snapshot", default: {}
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
    t.jsonb "meta", default: {}, null: false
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
  add_foreign_key "manuscripts", "works"
  add_foreign_key "originals", "lines", on_delete: :cascade
  add_foreign_key "readings", "lines"
  add_foreign_key "readings", "manuscripts"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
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
