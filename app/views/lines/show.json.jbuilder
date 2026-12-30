json.partial! "lines/line", line: @line
json.translation_en_html note_html(@line.translation_en, @line)
json.verse_lines verse_lines(texts_of(@line))
