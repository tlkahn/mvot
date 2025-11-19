json.extract! manuscript, :id, :work_id, :title, :folios_count, :pages_count,
              :completeness, :condition, :material, :identifiers,
              :physical_attributes, :institution_info, :content_notes,
              :preservation_notes, :created_at, :updated_at
json.url manuscript_url(manuscript, format: :json)
json.work do
  json.id manuscript.work.id
  json.name manuscript.work.name
  json.url work_url(manuscript.work, format: :json)
end
