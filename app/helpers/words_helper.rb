module WordsHelper
  # The attributes of a link to a word of the analysis. verse_script.js shows it in the other scripts, and a click shows
  # the rest of its data. A page has thousands of words, and each one twice, so they are made only once.
  def word_data(word, line)
    (@word_data ||= {}.compare_by_identity)[word] ||= begin
      data = word.slice(:id, :form, :lemma, :pos, :iast, :sharada, :gram, :gloss, :notes)
      data[:notes_html] = note_html(word.notes, line).to_str if line
      tag.attributes(data: { line_card_target: "token", action: "click->line-card#showItemDetails click->line-card#stop", **data.symbolize_keys })
    end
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
