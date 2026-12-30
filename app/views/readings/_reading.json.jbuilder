json.extract! reading, :id, :manuscript_id, :line_id,
              :lemma_text, :reading_text, :lemma_occurrence,
              :certainty, :witness_type, :folio_reference,
              :scripts, :lemma_context, :textual_features,
              :apparatus_notes, :collation_data, :images, :pdf_link,
              :created_at, :updated_at
json.url reading_url(reading, format: :json)
json.siglum reading.siglum
json.apparatus_entry reading.apparatus_entry
json.skim_url reading.manuscript_lines.any? ? nil : reading.skim_url

json.manuscript do
  json.id reading.manuscript.id
  json.title reading.manuscript.title
  json.primary_identifier reading.manuscript.primary_identifier
  json.url manuscript_url(reading.manuscript, format: :json)
end

json.line do
  json.id reading.line.id
  json.locus reading.line.locus
  json.raw_line reading.line.raw_line
  json.iast reading.line.iast
  json.url line_url(reading.line, format: :json)
end
