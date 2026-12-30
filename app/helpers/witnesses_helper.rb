module WitnessesHelper
  def verse_name(line) = line.locus.presence || line.anchor_range || "line without a number"

  # What a line of a manuscript reads, and who says so
  def manuscript_line_reading(line)
    return [ line.editor_reading, "Checked by the editor" ] if line.checked
    return [ line.editor_reading, "Corrected by the editor, not checked" ] if line.editor_reading

    line.machine_reading.present? ? [ line.machine_reading, "Machine draft" ] : [ nil, "Not read" ]
  end
end
