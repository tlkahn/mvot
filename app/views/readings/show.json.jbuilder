json.partial! "readings/reading", reading: @reading
json.editorial_notes_html markdown(@reading.editorial_notes)
