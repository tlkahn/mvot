# Records the editor's work on pp. 8-10 of manuscript A9, VBT 1.35-1.48 (issue #73). See script/a9_readings_p8_10.rb.
#
# The editor checked every line of these pages against the image, in sharada-htr. Every difference from the base text
# is here, spelling included.
class A9Pages8To10
  Conflict = Class.new(StandardError)

  # Verse, lemma, reading, line in sharada-htr (page and line of the PDF), note
  READINGS = [
    [ "1.35", "prakāśate", "prakāśyate", "p008.l01", "Passive for the middle." ],
    [ "1.37", "sambhūta", "saṃbhūta", "p008.l04" ],
    [ "1.38", "karṇe 'bhagna", "karṇebhagna", "p008.l07", "No avagraha." ],
    [ "1.38", "param", "paraṃ", "p008.l08" ],
    [ "1.40", "bhūto 'sau", "bhūtosau", "p009.l03", "No avagraha." ],
    [ "1.42", "ardhendubindunādāntaḥ śūnyoccārād", "ardhendubindunādāntaśūnyoccārād", "p009.l07-l08", "No visarga: one compound, ardhendu-bindu-nāda-anta-śūnya-uccārāt, \"from the utterance of the half-moon, point, resonance, (its) end and the void\"." ],
    [ "1.43", "sarvam", "sarvaṃ", "p009.l10" ],
    [ "1.43", "pravartate", "pravartayet", "p009.l10", "Causative optative. The editor read ye and a final t on the crop." ],
    [ "1.45", "hṛcchūnyam", "hṛcchūnyaṃ", "p010.l03" ],
    [ "1.46", "tanūdeśe", "tanūddeśe", "p010.l05", "dd: tanu-uddeśe, \"in a spot of the body\"." ]
  ].freeze

  # Returns false if it stopped. With `apply` it saves all changes or none.
  def run(apply:, editor_email:)
    @work = Work.find_by!(slug: "vijnanabhairava")
    @records, @done, @conflicts = [], [], []

    READINGS.each { |entry| attempt { add_reading(*entry) } }
    report

    return finish("Nothing saved: solve the conflicts first.", ok: false) if @conflicts.any?
    return finish("Nothing to do.") if @records.empty?
    return finish("Nothing saved. Run again with APPLY=yes to save these changes.") unless apply

    editor = User.find_by(email: editor_email.to_s.strip.downcase)
    return finish("Nothing saved: EDITOR_EMAIL has to name a user, for the history.", ok: false) unless editor

    save(editor)
    finish("Saved #{@records.size} changes.")
  end

  private

  def attempt
    yield
  rescue Conflict => e
    @conflicts |= [ e.message ]
  end

  def add_reading(verse, lemma, text, folio, note = nil)
    where = "A9 #{verse}: #{lemma} -> #{text}"
    line = line_for(verse)
    raise Conflict, "#{line.locus}: the base does not have \"#{lemma}\"" unless line.iast.to_s.include?(lemma)

    fields = { reading_text: text, folio_reference: folio, certainty: "certain", editorial_notes: note }
    there = line.readings.where(manuscript: a9, lemma_text: lemma, witness_type: "primary").to_a
    return @records << [ where, line.readings.new(manuscript: a9, lemma_text: lemma, **fields) ] if there.empty?

    there.each { |reading| expect(where, reading, fields.transform_values { |value| [ value ] }) }
    @done << where
  end

  # Every field must have one of the values in its list
  def expect(where, record, fields)
    fields.each do |name, values|
      next if values.any? { |value| value.presence == record[name].presence }
      raise Conflict, "#{where}: #{name} is #{record[name].inspect}, not #{values.map(&:inspect).join(" or ")}"
    end
  end

  def a9
    @a9 ||= @work.manuscripts.find { |manuscript| manuscript.siglum == "A9" } || raise(Conflict, "no manuscript A9")
  end

  def line_for(verse)
    @work.lines.find_by(locus: "VBT #{verse}") || raise(Conflict, "no line VBT #{verse}")
  end

  def report
    @records.each do |where, record|
      puts "#{record.new_record? ? "NEW   " : "CHANGE"} #{where}#{" (#{record.class.name.downcase} #{record.id})" unless record.new_record?}"
      if record.new_record?
        record.attributes.compact_blank.except("line_id", "manuscript_id").each { |name, value| puts "         #{name}: #{value.inspect}" }
      else
        record.changes.each { |name, (old, new)| puts "         #{name}: #{old.inspect} -> #{new.inspect}" }
      end
    end
    @done.each { |text| puts "DONE   #{text}" }
    @conflicts.each { |text| puts "CONFLICT  #{text}" }
    puts
  end

  def save(editor)
    ActiveRecord::Base.transaction do
      @records.each do |_, record|
        old = record.versions.ids
        record.save!
        # mvot has no accounts, so a new version has no user
        record.versions.where.not(id: old).update_all(user_id: editor.id)
      end
    end
  end

  def finish(message, ok: true)
    puts message
    ok
  end
end
