json.extract! item, :id, :original_id, :seq, :form, :lemma, :pos, :gram, :gloss, :notes, :created_at, :updated_at
json.notes_html note_html(item.notes, item.original.line)
json.url item_url(item, format: :json)
