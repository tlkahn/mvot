module WordsHelper
  # A word of the analysis. The popover (shared/_word_note) shows and edits its note, verse_script.js shows it in the other
  # scripts. A page has thousands of words, and each one twice, so the attributes are made only once.
  def analysis_word(word, line, css)
    attributes = (@word_attributes ||= {}.compare_by_identity)[word] ||= begin
      data = { line_card_target: "token", item_id: word.id, form: word.form, iast: word.iast, sharada: word.sharada }
      noted = { tabindex: 0, role: "button", data: data.merge(notes: word.notes, notes_html: word_note_html(word, line).to_str) } if word.notes.present?
      tag.attributes(noted || { data: data })
    end
    css += " has-note" if word.notes.present?
    %(<span class="#{css}" #{attributes}>#{h word.form}</span>).html_safe
  end

  # The full terms are in the tooltip
  def word_grammar(word)
    short, full = GrammarTerms.short(word.pos, word.gram), [ word.pos, word.gram ].compact_blank.uniq.join(": ")
    tag.abbr(short, class: "word-grammar", title: (full if full != short))
  end

  # The word of the verse => which reading is adopted for it
  def adopted_readings(line)
    line.adopted_variants.to_h.flat_map do |lemma, reading|
      lemma.split.map { |word| [ word, "Adopted: #{reading} (from: #{lemma})" ] }
    end.reverse.to_h
  end
end
