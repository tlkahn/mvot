json.partial! "readings/reading", reading: @reading
json.editorial_notes_html note_html(@reading.editorial_notes, @reading.line)
