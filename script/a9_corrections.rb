# Corrects the readings of manuscript A9 (and a few others) at the beginning of the Vijñānabhairava, and can add the
# two speaker headings before VBT 1.22 and 1.24.
#
# Rebuilt on 2026-12-29 from the compiled copy of 2026-12-24 21:14 in tmp/cache/bootsnap. The code is the same,
# instruction by instruction. The original comments are lost, and these are new.
#
#   bin/rails runner script/a9_corrections.rb                only shows what would change
#   APPLY=yes bin/rails runner script/a9_corrections.rb      saves the changes, all or none
#
#   HEADINGS=yes          also adds the headings (needs the column lines.position)
#   EDITOR_EMAIL=...      the user who is named in the version history
#
# It saves nothing if there is a conflict, for example a reading that is no longer as expected. Changes that are
# already in the data are listed as DONE, so it can be run again.

module A9Corrections
  A9_PDF = "VijñānaBhairava_Sharada_RaghunathTemple_Uncatalogued_Almira_9_531_1694.pdf"
  Conflict = Class.new(StandardError)

  # Manuscripts, verse, [ lemma, reading ] now, [ lemma, reading ] corrected, other fields
  CORRECTIONS = [
    [ %w[A9 S999 S779 S2145 IM127 B28 C], "1.11", [ "cāsau", "cāsi" ], [ "cāsau", "cāpi" ] ],
    [ [ "A9" ], "1.11", [ "śabdarāśir", "śabdarāśai" ], [ "śabdarāśir", "śabdarāśair" ], { certainty: "uncertain", editorial_notes: :note_167 } ],
    [ [ "A9" ], "1.13", [ "pravṛttyartham", "pravṛttyatham" ], [ "arthaṃ", "artham" ] ],
    [ %w[A9 S999 S779 S1409 IM127 S617], "1.18", [ "śaktimator yadvad", "śaktimator yassād" ], [ "śaktimator yadvad", "śaktimator yasmād" ] ],
    # B28 and C have a different reading here
    [ [ "B28" ], "1.18", [ "śaktimator yadvad", "śaktimator yaddād" ], [ "śaktimator yadvad", "śaktimato yasmād" ], { certainty: "certain" } ],
    [ [ "C" ], "1.18", [ "śaktimator yadvad", "śaktimator yaddād" ], [ "śaktimator yadvad", "śaktimato yasmād" ], { certainty: "uncertain" } ],
    [ [ "A9" ], "1.23", [ "vasthā", "śakti" ], [ "vasthā bharitākārā", "śaktir bharitākārā" ] ]
  ].freeze

  # Manuscript, verse, lemma, reading, page and point in the PDF, other fields
  NEW_READINGS = [
    [ "A9", "1.8", "tamam", "tamaṃ", 1, [ 94, 926 ] ],
    [ "A9", "1.10", "dhyānārtham", "dhyānārthaṃ", 1, [ 207, 786 ] ],
    [ "A9", "1.10", "varṇitam", "varṇitaṃ", 1, [ 107, 724 ] ],
    [ "A9", "1.12", "nirodhikāḥ", "nirodhikaḥ", 2, [ 544, 930 ] ],
    [ "A9", "1.16", "pūjyaḥ kaś", "pūjyaẖ kaś", 3, [ 211, 889 ] ],
    [ "A9", "1.25", "viyadyugmānivartanāt", "viyadyugmanivarttanāt", 5, [ 225, 301 ], { editorial_notes: "The short a is also in the KSTS note from its manuscript ka (yugma-nivartanān), in Muktabodha M00271 (vidyādyugmanivartanāt) and in the quotation in the Svātantryadīpikā, M00668 (viyadyugmanivartanāt). It gives \"turning back\" where the base has \"not turning back\"." } ],
    [ "A9", "1.25", "bhairavyā", "bhairavaṃ", 5, [ 136, 269 ] ],
    [ "A9", "1.26", "bhairavarūpatā", "bhairavarūpadhṛt", 5, [ 182, 169 ] ],
    [ "A9", "1.12", "sambhinno", "saṃbhinno", 2, [ 467, 901 ] ],
    [ "A9", "1.14", "viśeṣinī", "viśeṣiṇī", 2, [ 531, 765 ] ],
    [ "A9", "1.19", "sattāyām prārambho 'yam", "sattāyāṃ prārambho yaṃ", 3, [ 202, 654 ] ],
    [ "A9", "1.20", "syāt śaivī", "syācchaivī", 4, [ 200, 400 ] ],
    [ "A9", "1.23", "katham", "kathaṃ", 4, [ 227, 135 ] ],
    [ "A9", "1.25", "bhairavasyettham", "bhairavasyetthaṃ", 5, [ 173, 269 ] ],
    [ "B28", "1.18", "śaktimator yadvad", "śaktimator yasmād", nil, nil, { witness_type: "corrected", editorial_notes: "Corrected from śaktimato yasmād: a small rya is written below the ya.", link_from: "śaktimato yasmād" } ]
  ].freeze

  # Text, number in the source (meta "seq"), verse before, verse after
  HEADINGS = [
    [ "śrīdevyuvāca .", 25, "1.21", "1.22" ],
    [ "śrībhairava uvāca .", 28, "1.23", "1.24" ]
  ].freeze

  module_function

  def run(apply:, headings:, editor_email:)
    @work = Work.find_by!(slug: "vijnanabhairava")
    @manuscripts = @work.manuscripts.index_by(&:siglum)
    @records, @done, @conflicts = [], [], []
    editor = User.find_by!(email: editor_email.strip.downcase) if editor_email.present?

    CORRECTIONS.each { |sigla, *rest| sigla.each { |siglum| attempt { correct(siglum, *rest) } } }
    attempt { move_adopted_variant("1.11", "śabdarāśir", "śabdarāśai", "śabdarāśair") }
    NEW_READINGS.each { |entry| attempt { add_reading(*entry) } }
    HEADINGS.each { |entry| attempt { add_heading(*entry) } } if headings
    report(headings: headings)

    return finish("Nothing saved: solve the conflicts first.", ok: false) if @conflicts.any?
    return finish("Nothing to do.") if @records.empty?
    return finish("Nothing saved. Run again with APPLY=yes to save these changes.") unless apply

    save(editor)
    finish("Saved #{@records.size} changes.")
  end

  def attempt
    yield
  rescue Conflict => e
    @conflicts << e.message
  end

  def correct(siglum, verse, now, new, fields = {})
    where = "#{siglum} #{verse}"
    readings = readings_for(siglum, verse)
    old = readings.select { |r| [ r.lemma_text, r.reading_text ] == now }
    if old.empty?
      return @done << "#{where}: #{new.last}" if readings.any? { |r| [ r.lemma_text, r.reading_text ] == new }
      raise Conflict, "#{where}: found neither \"#{now.last}\" nor \"#{new.last}\" for \"#{now.first}\""
    end
    raise Conflict, "#{where}: \"#{now.last}\" is there #{old.size} times" if old.size > 1

    reading = old.first
    check_lemma(reading.line, new.first)
    fields = fields.merge(editorial_notes: note_167(reading)) if fields[:editorial_notes] == :note_167
    reading.assign_attributes(lemma_text: new.first, reading_text: new.last, **fields)
    @records << [ where, reading ]
  end

  def add_reading(siglum, verse, lemma, text, page, point, fields = {})
    where = "#{siglum} #{verse}"
    type = fields.fetch(:witness_type, "primary")
    same = readings_for(siglum, verse).select { |r| r.lemma_text == lemma && r.witness_type == type }
    return @done << "#{where}: #{text}" if same.any? { |r| r.reading_text == text }
    raise Conflict, "#{where}: \"#{lemma}\" already has the reading \"#{same.first.reading_text}\"" if same.any?

    line = line_for(verse)
    check_lemma(line, lemma)
    link = page ? a9_link(page, point) : link_of(siglum, verse, fields[:link_from])
    @records << [ where, Reading.new(manuscript: manuscript(siglum), line: line, lemma_text: lemma, reading_text: text, pdf_link: link, **fields.except(:link_from)) ]
  end

  # The adopted reading of a verse is stored as text, so it has to follow the corrected reading
  def move_adopted_variant(verse, lemma, old, new)
    line = line_for(verse)
    case line.adopted_variants[lemma]
    when old
      others = line.readings.select { |r| r.lemma_text == lemma && r.reading_text == old && r.manuscript.siglum != "A9" }
      raise Conflict, "#{verse}: \"#{old}\" is adopted and also in #{others.map(&:siglum).join(", ")}" if others.any?
      line.adopted_variants = line.adopted_variants.merge(lemma => new)
      @records << [ "adopted reading #{verse}", line ]
    when new then @done << "adopted reading #{verse}: #{new}"
    end
  end

  # `seq` counts the lines of the source. The two headings are the gaps in it.
  def add_heading(iast, seq, verse_before, verse_after)
    raise Conflict, "heading \"#{iast}\": no column lines.position yet, it would appear after the last verse" unless Line.column_names.include?("position")

    before, after = line_for(verse_before), line_for(verse_after)
    there = @work.lines.to_a.find { |l| meta(l)["seq"] == seq }
    if there
      return @done << "heading before #{verse_after}: #{iast}" if there.iast == iast
      raise Conflict, "heading \"#{iast}\": position #{seq} is taken by line #{there.id}"
    end
    raise Conflict, "heading \"#{iast}\": position #{seq} is not between #{verse_before} and #{verse_after}" unless meta(before)["seq"] == seq - 1 && meta(after)["seq"] == seq + 1

    anchor = { "prev" => before.locus, "next" => after.locus, "gap_count" => 1, "gap_index" => 1 }
    @records << [ "heading before #{verse_after}", @work.lines.build(iast: iast, raw_line: iast, position: before.id + 0.5, meta: meta(before).merge("seq" => seq, "anchor" => anchor)) ]
  end

  def note_167(reading)
    note = reading.editorial_notes.to_s
    changes = {
      "śabdarāśai is best taken as śabdarāśai(ḥ), instrumental plural of" => "A9 reads śabdarāśai[r] na: the r is lost in a hole, and the ink now visible there is from p. 3 underneath. The n stands low, as the lower part of a conjunct does. śabdarāśair is the regular sandhi form of śabdarāśaiḥ before na, so the instrumental does not depend on a dropped visarga.\n\nThe form is the instrumental plural of",
      "the phrase na śabdarāśai na bhairavaḥ" => "the phrase na śabdarāśair na bhairavaḥ"
    }
    changes.each do |old, new|
      raise Conflict, "A9 1.11: the editorial note has changed, \"#{old}\" is not in it" unless note.include?(old)
      note = note.sub(old) { new }
    end
    note
  end

  def manuscript(siglum) = @manuscripts[siglum] || raise(Conflict, "no manuscript #{siglum}")

  def line_for(verse)
    @lines ||= {}
    @lines[verse] ||= @work.lines.includes(readings: :manuscript).find_by(locus: "VBT #{verse}") || raise(Conflict, "no line VBT #{verse}")
  end

  def readings_for(siglum, verse)
    ms = manuscript(siglum)
    line_for(verse).readings.select { |r| r.manuscript_id == ms.id }
  end

  def check_lemma(line, lemma)
    raise Conflict, "#{line.locus}: the base does not have \"#{lemma}\"" unless line.iast.to_s.include?(lemma)
  end

  # Some JSON columns hold JSON text inside a JSON string
  def decode(value)
    value = JSON.parse(value) while value.is_a?(String) && value.present?
    value.presence || {}
  rescue JSON::ParserError
    {}
  end

  def meta(line) = decode(line.meta)

  def a9_link(page, point)
    @a9_base ||= @manuscripts.fetch("A9").readings.map { |r| decode(r.pdf_link)["url"].to_s.split("#").first }
                             .find { |url| url.to_s.unicode_normalize(:nfc).end_with?(A9_PDF.unicode_normalize(:nfc)) } ||
      raise(Conflict, "no A9 reading links to #{A9_PDF}")
    { "url" => "#{@a9_base}#page=#{page}&point=#{point.join(",")}", "page" => page - 1, "point" => point.map(&:to_f) }
  end

  def link_of(siglum, verse, text)
    source = readings_for(siglum, verse).find { |r| r.reading_text == text } || raise(Conflict, "#{siglum} #{verse}: no reading \"#{text}\" to take the link from")
    decode(source.pdf_link)
  end

  def report(headings:)
    @records.each do |where, record|
      puts "#{record.new_record? ? "NEW   " : "CHANGE"} #{where}#{" (#{record.class.name.downcase} #{record.id})" unless record.new_record?}"
      fields = record.new_record? ? new_fields(record) : record.changes
      fields.each { |name, (old, new)| puts "         #{name}: #{"#{show(old)} -> " unless record.new_record?}#{show(new)}" }
    end
    @done.each { |text| puts "DONE   #{text}" }
    @conflicts.each { |text| puts "CONFLICT  #{text}" }
    puts
    puts "Left out: #{HEADINGS.size} speaker headings, which need the line order (branch line-order) (HEADINGS=yes)" unless headings
    puts "By hand: the note on S617 1.18 argues that yassād is a corruption of yadvad; it no longer fits"
  end

  def new_fields(record)
    names = record.is_a?(Line) ? %w[iast position meta] : %w[lemma_text reading_text certainty witness_type pdf_link editorial_notes]
    names.filter_map { |name| [ name, [ nil, record[name] ] ] if record[name].present? }
  end

  def show(value) = value.is_a?(String) ? value.inspect : value.to_json

  def save(editor)
    Thread.current[:version_user] = editor
    ActiveRecord::Base.transaction { @records.each { |_, record| record.save! } }
  ensure
    Thread.current[:version_user] = nil
  end

  def finish(message, ok: true)
    puts message
    ok
  end
end

yes = ->(name) { ENV[name] == "yes" }
ok = A9Corrections.run(apply: yes["APPLY"], headings: yes["HEADINGS"], editor_email: ENV["EDITOR_EMAIL"])
exit 1 unless ok
