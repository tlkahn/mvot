# Records the editor's work on pp. 8-10 of manuscript A9, VBT 1.35-1.48 (issue #73). See script/a9_readings_p8_10.rb.
#
# The editor checked every line of these pages against the image, in sharada-htr. Every difference from the base text
# is here, spelling included. In VBT 1.39 it was the base text that was wrong, so that is corrected instead.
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

  # In VBT 1.39: the slip in the base text, in every script of the line, and the word it belongs to
  SLIP = "śūnyabhāvānāt"
  CORRECTED = { iast: "śūnyabhāvanāt", raw_line: "शून्यभावनात्", sharada: "𑆯𑆷𑆤𑇀𑆪𑆨𑆳𑆮𑆤𑆳𑆠𑇀" }.freeze
  SEGMENT = %w[शून्यभावानात् शून्यभावनात्].freeze

  BHAVANAT_NOTE = <<~TEXT.strip
    GRETIL prints śūnyabhāvānāt, which is not a word. Corrected to śūnyabhāvanāt on 2026-12-29, after A9 (p008.l09-l10, confirmed by the editor), KSTS and the Muktabodha e-texts M00271 and M00347. B28 (p014.l04) agrees, in a machine reading that is not checked yet.

    bhāvanāt is the ablative of the neuter bhāvana. The feminine bhāvanā would give bhāvanāyāḥ.
  TEXT

  # Field, value now, new value
  BHAVANAT = {
    form: %w[भावानात् भावनात्],
    lemma: %w[भावान भावन],
    iast: %w[bhāvānāt bhāvanāt],
    sharada: %w[𑆨𑆳𑆮𑆳𑆤𑆳𑆠𑇀 𑆨𑆳𑆮𑆤𑆳𑆠𑇀],
    gram: [ "masculine noun; ablative singular", "neuter noun; ablative singular" ],
    gloss: [ "from the state; from the experience", "from contemplating; from the contemplation" ],
    notes: [ nil, BHAVANAT_NOTE ]
  }.freeze

  # From issue #37
  PLUTA_NOTE = <<~TEXT.strip
    pluta: past participle of √plu "to float, swim, flow, leap" (IE *pleu- "flow, swim"; cf. Greek pléō, Latin pluit): "floated, overflowing", a vowel that floats on past its normal measure.

    Phonetics: the third vowel length, after hrasva (1 mātrā) and dīrgha (2): 3 mātrās or more (Pāṇini 1.2.27 ūkālo 'j jhrasvadīrghaplutaḥ). Used in calling from afar, in some Vedic recitation, and above all for oṃ, written o3m. plutānte: "at the end of the pluta", where the drawn-out sound of oṃ fades out.

    Non-dual Śaivism:
    1. Uccāra of oṃ: past a-u-m the sound passes through finer phases (bindu, ardhacandra, nirodhikā, nāda, nādānta, śakti, vyāpinī, samanā, unmanā), each in the usual scheme half as long as the one before; unmanā has no measure. pluta is the longest measured sound, so its end is the threshold from measured time to the timeless.
    2. Speech returning to its source: the supreme as prakāśa and vimarśa, vimarśa being parā vāk; following oṃ into silence retraces the descent vaikharī, madhyamā, paśyantī back to parā. uccāra means "raising up".
    3. The end as an opening: like the gap between breaths or thoughts in other VBh dhāraṇās, the anta of the pluta is a juncture between sound and silence; the method is to stay present exactly as the sound stops.
    4. The void: śūnya is not mere absence; Kṣemarāja warns against the śūnya-pramātṛ, identification with blankness as in deep sleep. Hence śūnyayā parayā śaktyā: the emptiness left when the sound fades is itself the supreme Śakti, and śūnyatām eti is merging into Bhairava.
    5. Context: VBT 1.39 opens the sound dhāraṇās; 1.41 (instrument sounds fading) and 1.42 (ardhendu, bindu, nāda, nādānta) continue the method.
  TEXT

  # Returns false if it stopped. With `apply` it saves all changes or none.
  def run(apply:, editor_email:)
    @work = Work.find_by!(slug: "vijnanabhairava")
    @records, @done, @conflicts = [], [], []

    READINGS.each { |entry| attempt { add_reading(*entry) } }
    attempt { correct_line(line_for("1.39")) }
    attempt { correct("VBT 1.39: segment #{SEGMENT.last}", segment(SEGMENT), original: SEGMENT) }
    attempt { correct("VBT 1.39: word #{BHAVANAT[:form].last}", word(SEGMENT, BHAVANAT[:form]), BHAVANAT) }
    attempt { correct("VBT 1.39: word प्लुत", word([ "प्लुतान्ते" ], [ "प्लुत" ]), notes: [ nil, PLUTA_NOTE ]) }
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

  def correct_line(line)
    where = "VBT 1.39: base text"
    line.iast = line.iast.to_s.sub(SLIP, CORRECTED[:iast])
    raise Conflict, "#{where}: neither #{SLIP} nor #{CORRECTED[:iast]} is in it" unless line.iast.include?(CORRECTED[:iast])
    # Validating a changed line also writes its other scripts
    raise Conflict, "#{where}: #{line.errors.full_messages.to_sentence}" if line.changed? && !line.valid?
    CORRECTED.each { |field, text| raise Conflict, "#{where}: #{field} does not have #{text}" unless line[field].to_s.include?(text) }

    line.skip_iast_sync = true # save what is shown
    line.changed? ? @records << [ where, line ] : @done << where
  end

  # Fields: name => [ value now, new value ]
  def correct(where, record, fields)
    expect(where, record, fields)
    record.assign_attributes(fields.transform_values(&:last))
    record.changed? ? @records << [ where, record ] : @done << where
  end

  def segment(texts)
    line_for("1.39").originals.find { |segment| segment.original.in?(texts) } || raise(Conflict, "VBT 1.39: no segment #{texts.join(" or ")}")
  end

  def word(segment_texts, forms)
    segment(segment_texts).items.find { |item| item.form.in?(forms) } || raise(Conflict, "VBT 1.39: no word #{forms.join(" or ")}")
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
